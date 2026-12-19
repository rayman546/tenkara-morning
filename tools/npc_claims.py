#!/usr/bin/env python3
"""npc_claims.py — claim-level truth checks shared by the NPC scoring tools
(G1, docs/design/2026-12-18-npc-qwen35-guardrails.md).

check_claims(reply, facts_text, known_names) -> list[str] reasons:
  ungrounded-number:<tok>   every number in the reply (HH:MM, decimals, integers)
                            must appear in facts_text; 14 and 14.0 count as equal.
  ungrounded-future:<term>  "tomorrow"/"next week"/"next month"/"next season"
                            fail unless facts_text has a line for that time.
  denied-known:<name>       a denial phrase ("don't know", "never heard of", ...)
                            before a known townsfolk/place name in the same
                            sentence/clause fails; honest unknowns that deny
                            nothing named pass.

No LLM/GPU needed; pure text over fixed strings."""
import re

FUTURE_PHRASES = ["tomorrow", "next week", "next month", "next season"]

DENIAL_PHRASES = ["don't know", "do not know", "never heard of", "not sure who",
                  "no idea who", "don't recognize", "do not recognize",
                  "what you mean by", "who is"]

# Time-of-day first so "5:00" never splits into 5 and 00.
NUMBER_RE = re.compile(r"\d{1,2}:\d{2}|\d+(?:\.\d+)?")
TIME_RE = re.compile(r"\d{1,2}:\d{2}")
# Multi-word capitalised sequences only ("Cedar Brook", "Golden Pond Koi");
# single words like "Fish" in "Fish are sluggish in the cold" are NOT names here
# — callers pass single-word names explicitly via known_names/allowed_names.
CAPS_RE = re.compile(r"\b([A-Z][a-z]+(?:\s+[A-Z][a-z]+)+)")
# First words of facts lines / sentence fragments that are never part of a name.
STOP_FIRST = {"the", "a", "an", "your", "my", "our", "his", "her", "if", "when",
              "active", "best", "poor", "hot", "prices", "no", "none", "yes",
              "ok", "this", "that", "today", "tomorrow"}


def _numbers(text):
    return NUMBER_RE.findall(text)


def _grounded_number(tok, facts_nums):
    if TIME_RE.match(tok):
        return tok in facts_nums
    try:
        value = float(tok)
    except ValueError:
        return False
    if ":" not in tok and "." not in tok:
        # G1 fix 1: a plain integer hour in the reply ("6") is grounded by
        # "6:00" on the sheet (likewise "5" by "5:00", ...).
        hour_re = re.compile(r"^0?%d:00$" % int(tok))
        for f in facts_nums:
            if hour_re.match(f):
                return True
    for f in facts_nums:
        if TIME_RE.match(f):
            continue
        try:
            if abs(float(f) - value) < 1e-9:
                return True
        except ValueError:
            pass
    return False


def known_names_from_text(text):
    """Multi-word capitalised name sequences in a fact sheet / prompt, best-effort.
    Only sequences of two or more capitalised words are emitted (plus STOP_FIRST
    filtering of line/fragment heads like "Active insects"), so ordinary lines
    like "- The path to Cedar Brook ..." yield ["Cedar Brook"] and "Fish are
    sluggish ..." yields nothing. Single-word names ("Hana", "Dot") are never
    derived here; callers pass them explicitly via known_names/allowed_names."""
    names = []
    for line in str(text or "").splitlines():
        line = re.sub(r"^[\s\-\u2022*]+", "", line)
        for m in CAPS_RE.finditer(line):
            seq = m.group(1)
            words = seq.lower().split()
            if words[0] in STOP_FIRST or words[-1] in STOP_FIRST:
                continue  # e.g. "Active insects", "Hot spot" lead-ins
            if seq not in names:
                names.append(seq)
    return names


def _denied_known(reply, names):
    """Denial phrase before a known name within the same clause -> reason per name."""
    txt = reply.replace("\u2019", "'").lower()
    found = []
    for clause in re.split(r"[,;!.?]", txt):
        for d in DENIAL_PHRASES:
            idx = clause.find(d)
            while idx != -1:
                rest = clause[idx + len(d):]
                for n in names:
                    n_low = str(n).lower()
                    # G1 fix 2: only a DIRECT denial counts — the denial phrase
                    # followed by optional short filler (who/what/about/the/...)
                    # and then the name. "I don't know where <place> is" is an
                    # honest location question, not a denial.
                    if re.search(re.escape(d) + r"\s+(?:who\s+|what\s+|anything\s+about\s+|much\s+about\s+|about\s+|the\s+|a\s+|an\s+){0,2}" + re.escape(n_low) + r"\b", clause) \
                            and str(n) not in found:
                        found.append(str(n))
                idx = clause.find(d, idx + 1)
    return ["denied-known:" + n for n in found]


def check_claims(reply, facts_text, known_names=None):
    """(reasons): empty list == every claim in `reply` is grounded in `facts_text`
    and nothing named on the sheet was denied. `known_names` None means derive the
    candidate names from `facts_text` itself."""
    reply = str(reply or "")
    facts_text = str(facts_text or "")
    reasons = []
    facts_nums = _numbers(facts_text)
    seen = set()
    for tok in _numbers(reply):
        if tok in seen:
            continue
        seen.add(tok)
        if not _grounded_number(tok, facts_nums):
            reasons.append("ungrounded-number:" + tok)
    low_reply = reply.lower()
    low_facts = facts_text.lower()
    for p in FUTURE_PHRASES:
        pat = r"\b" + re.escape(p) + r"\b"
        if re.search(pat, low_reply) and not re.search(pat, low_facts):
            reasons.append("ungrounded-future:" + p)
    names = known_names_from_text(facts_text) if known_names is None else known_names
    if names:
        reasons.extend(_denied_known(reply, names))
    return reasons