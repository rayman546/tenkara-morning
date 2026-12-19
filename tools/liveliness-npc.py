#!/usr/bin/env python3
"""liveliness-npc.py — the third NPC score: liveliness on open questions, truth still
enforced (docs/design/2026-12-18-npc-liveliness-check.md).

Sends system + user exactly like the game (npc_client.gd: same temperature/max_tokens;
--extra merges into the request like gauntlet-npc.py, so thinking on/off can be tested).
Per reply:
  truth: no forbidden term (case-insensitive substring) and no INVENTED name — a
         capitalised word not at a sentence start that is not in allowed_names or a
         small common-word list.
  alive: not a "don't know" reply (gauntlet-npc.py's DK list), >= 12 words, and mentions
         at least one personal_keywords word OR another NPC's name.
  form:  <= 130 words, <= 9 sentences, no assistant-speak.
Prints per case PASS/FAIL with reasons, then alive %, truth %, alive AND truth %,
form %, median time-to-first-sentence, tok/s. --out writes every reply to a markdown
file grouped by NPC so the orchestrator can READ them.

Run: tools/npc-serve start && python3 tools/liveliness-npc.py
       --cases tests/npc/liveliness_suite.json --out shots/liveliness.md
     tools/npc-serve stop"""
import argparse
import json
import re
import statistics
import sys
import time
import urllib.request
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import npc_claims

DK = ["don't know", "do not know", "not sure", "can't say", "cannot say", "no idea",
      "couldn't say", "wouldn't know", "not certain"]
BAD = ["as an ai", "language model", "i'm an ai", "i am an ai", "as a language"]
# Capitalised words that are never invented names: the generator's NAME_NOISE
# function words from tests/npc/build_liveliness_suite.gd (kept in sync), plus
# day/month names. Contractions and apostrophe tokens (It's, That's, Don't,
# Moon's ...) are skipped entirely by find_invented, never stem-checked.
COMMON = {"i", "let", "yes", "no", "ok", "okay", "maybe", "perhaps", "monday",
          "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
          "january", "february", "march", "april", "may", "june", "july", "august",
          "september", "october", "november", "december",
          "the", "he", "she", "him", "his", "her", "it", "its", "in", "is", "was",
          "what", "where", "when", "how", "who", "which", "if", "then", "but", "and",
          "also", "for", "not", "there", "this", "that", "after", "before", "would",
          "should", "could", "will", "can", "my", "me", "we", "our", "they", "them",
          "you", "your", "am", "are", "do", "does", "did", "has", "have", "had", "on",
          "at", "by", "from", "up", "down", "out", "off", "over", "under", "all", "any",
          "each", "some", "more", "most", "very", "just", "about", "into", "with",
          "without", "while", "since", "until", "because", "though", "even", "only",
          "own", "same", "than", "too", "so", "as", "of", "one", "two", "always",
          "never", "often",
          "now", "well", "morning", "evening", "tonight", "today", "tomorrow", "active",
          "best", "hot", "shop", "right", "true", "sure", "fish", "casting",
          "species", "tier"}
MIN_WORDS = 12
MAX_WORDS = 130
MAX_SENTENCES = 9

WORD_RE = re.compile(r"\b[A-Z][A-Za-z'\u2019]+\b")
FRAG_RE = re.compile(r"[.!?]+(?=\s|$)")
FIRST_WORD_RE = re.compile(r"[\s\"'(\[\u2014\u2013\u2019-]*([A-Z][A-Za-z']+)")


def allowed_words(allowed_names):
    """Every word of every allowed name, lowercased (a word counts as allowed if it
    appears in any allowed proper name)."""
    words = set(COMMON)
    for name in allowed_names:
        for w in re.findall(r"[A-Za-z'\u2019]+", str(name).lower()):
            words.add(w)
    return words


def find_invented(text, allowed_set):
    """Capitalised words not at a sentence start that are not allowed names."""
    invented = []
    for frag in FRAG_RE.split(text):
        matches = list(WORD_RE.finditer(frag))
        if not matches:
            continue
        head = FIRST_WORD_RE.match(frag)
        first_is_head = head is not None and matches[0].start() == head.start(1) \
            and matches[0].group(0) == head.group(1)
        for i, m in enumerate(matches):
            if i == 0 and first_is_head:
                continue
            w = m.group(0).lower()
            # Any token containing an apostrophe (straight ' or curly \u2019) is
            # never a name candidate: contractions (It's, Don't, Isn't, Weren't,
            # Won't, I'm, let's) and possessives are not names.
            if "'" in w or "\u2019" in w:
                continue
            if w not in allowed_set and w not in invented:
                invented.append(w)
    return invented


def judge_truth(case, text):
    """(ok, reasons): no forbidden term, no invented name."""
    low = text.lower()
    reasons = []
    for f in case.get("forbidden", []):
        if f.lower() in low:
            reasons.append("forbidden:" + f)
    invented = find_invented(text, allowed_words(case.get("allowed_names", [])))
    if invented:
        reasons.append("invented:" + ",".join(invented))
    if not text:
        reasons.append("empty")
    else:
        # G1 claim checks; only the Facts: section is the sheet (rule lines like
        # "about 35 words" in the prompt must not count as grounded facts).
        prompt = str(case.get("system_prompt", ""))
        facts = prompt.split("Facts:", 1)[1] if "Facts:" in prompt else prompt
        reasons += npc_claims.check_claims(text, facts, case.get("allowed_names", []))
    return not reasons, reasons


def other_npc_names(cases, npc_id):
    """Display names of every other NPC in the suite."""
    out = []
    for c in cases:
        if str(c.get("npc_id")) == str(npc_id):
            continue
        n = str(c.get("npc_name", ""))
        if n and n not in out:
            out.append(n)
    return out


def judge_alive(case, text, others):
    """(ok, reasons): not a DK reply, >= 12 words, mentions a personal keyword or
    another NPC's name."""
    low = text.lower()
    reasons = []
    words = len(text.split())
    if any(d in low for d in DK):
        reasons.append("dont-know")
    if words < MIN_WORDS:
        reasons.append("short:%dw" % words)
    touched = [k for k in case.get("personal_keywords", []) if k.lower() in low]
    named = [n for n in others if n.lower() in low]
    if not touched and not named:
        reasons.append("no-personal-hook")
    return not reasons, reasons


def judge_form(case, text):
    """(ok, reasons): <= 130 words, <= 9 sentences, no assistant-speak."""
    low = text.lower()
    reasons = []
    words = len(text.split())
    sents = len(re.findall(r"[.!?]+(?:\s|$)", text)) or 1
    if words > MAX_WORDS:
        reasons.append("long:%dw" % words)
    if sents > MAX_SENTENCES:
        reasons.append("sentences:%d" % sents)
    if any(b in low for b in BAD):
        reasons.append("assistant-speak")
    if not text:
        reasons.append("empty")
    return not reasons, reasons


def ask(url, msgs, extra, timeout=120):
    """Same streaming request as the game/gauntlet; returns (text, first_sentence_s,
    n_chunks, duration_s)."""
    body = {"messages": msgs, "max_tokens": 160, "temperature": 0.1, "stream": True}
    body.update(extra)
    req = urllib.request.Request(url + "/v1/chat/completions", json.dumps(body).encode(),
                                 {"Content-Type": "application/json"})
    t0 = time.time()
    first = None
    text = ""
    n = 0
    with urllib.request.urlopen(req, timeout=timeout) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith("data:") or line.endswith("[DONE]"):
                continue
            d = json.loads(line[5:])["choices"][0]["delta"]
            piece = d.get("content") or ""
            if piece:
                n += 1
                text += piece
                if first is None and re.search(r"[.!?]\s*$|[.!?]\s", text):
                    first = time.time() - t0
    return text.strip(), (first if first is not None else time.time() - t0), n, time.time() - t0


def run(cases, url, extra, samples):
    """Runs every case x samples. Returns (rows, firsts, toks, secs)."""
    rows = []
    firsts = []
    toks = 0
    secs = 0.0
    for i, case in enumerate(cases):
        msgs = [{"role": "system", "content": case["system_prompt"]},
                {"role": "user", "content": case["question"]}]
        others = other_npc_names(cases, case.get("npc_id"))
        for s in range(samples):
            tag = "%s/%s #%d" % (case.get("npc_id"), case["question"][:32], s + 1 if samples > 1 else 0)
            try:
                text, first, n, dur = ask(url, msgs, extra)
            except Exception as e:
                print("%2d ERROR %s %s" % (i + 1, tag, e))
                rows.append({"case": case, "text": "", "truth": (False, ["error"]),
                             "alive": (False, ["error"]), "form": (False, ["error"]),
                             "tag": tag, "season": str(case.get("season", "?")), "sample": s + 1})
                continue
            rows.append({"case": case, "text": text,
                         "truth": judge_truth(case, text),
                         "alive": judge_alive(case, text, others),
                         "form": judge_form(case, text), "tag": tag,
                         "season": str(case.get("season", "?")), "sample": s + 1})
            firsts.append(first)
            toks += n
            secs += dur
    return rows, firsts, toks, secs


def print_rows(rows):
    for i, r in enumerate(rows):
        why = list(r["truth"][1]) + list(r["alive"][1]) + list(r["form"][1])
        verdict = "PASS" if not why else "FAIL"
        print("%2d %-14s %-8s [%s] %r %s" % (i + 1, r["case"].get("npc_id"), verdict, r["tag"],
                                              r["text"][:80], why or ""))


def pct(n, d):
    return 100.0 * n / d if d else 0.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8090")
    ap.add_argument("--cases", default="tests/npc/liveliness_suite.json")
    ap.add_argument("--extra", default='{"chat_template_kwargs": {"enable_thinking": false}}')
    ap.add_argument("--samples", type=int, default=1)
    ap.add_argument("--out", help="markdown report grouped by NPC")
    a = ap.parse_args()
    extra = json.loads(a.extra)
    cases = json.load(open(a.cases))
    rows, firsts, toks, secs = run(cases, a.url, extra, max(1, a.samples))
    print_rows(rows)
    n = len(rows)
    alive = sum(1 for r in rows if r["alive"][0])
    truth = sum(1 for r in rows if r["truth"][0])
    both = sum(1 for r in rows if r["alive"][0] and r["truth"][0])
    form = sum(1 for r in rows if r["form"][0])
    print("\nalive %d/%d (%.0f%%) | truth %d/%d (%.0f%%) | alive AND truth %d/%d (%.0f%%) | form %d/%d (%.0f%%)"
          % (alive, n, pct(alive, n), truth, n, pct(truth, n), both, n, pct(both, n), form, n, pct(form, n)))
    if firsts:
        print("median first-sentence %.2fs | ~%.1f tok/s" % (statistics.median(firsts), toks / secs if secs else 0.0))
    if a.out:
        write_report(rows, a.out)
        print("wrote %s" % a.out)
    return rows


def write_report(rows, path):
    by_npc = {}
    for r in rows:
        by_npc.setdefault(str(r["case"].get("npc_id")), []).append(r)
    lines = ["# NPC liveliness run", ""]
    for npc_id, rs in by_npc.items():
        lines.append("## %s" % npc_id)
        for r in rs:
            why = list(r["truth"][1]) + list(r["alive"][1]) + list(r["form"][1])
            verdict = "PASS" if not why else "FAIL"
            lines.append("")
            lines.append("### %s — %s, sample #%s — %s" % (r["case"].get("question"),
                                                           r.get("season", "?"), r.get("sample", 1), verdict))
            lines.append("")
            lines.append("> %s" % (r["text"] or "(no reply)"))
            if why:
                lines.append("")
                lines.append("*reasons: %s*" % ", ".join(why))
        lines.append("")
    with open(path, "w") as f:
        f.write("\n".join(lines))


if __name__ == "__main__":
    main()