#!/usr/bin/env python3
"""Tests for tools/liveliness-npc.py: fake OpenAI server, four canned replies
(lively truthful, flat don't-know, invented name, forbidden fish) + request-body
assertion. Per docs/design/2026-12-18-npc-liveliness-check.md."""

import importlib.util
import json
import re
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
SCORER = REPO / "tools" / "liveliness-npc.py"

SPEC = importlib.util.spec_from_file_location("liveliness_npc", SCORER)
sc = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(sc)

CASE = {
    "npc_id": "fishmonger",
    "npc_name": "Hana",
    "system_prompt": "You are Hana, the brisk fishmonger of Cedar Town.\nFacts:\n- Golden Pond Koi glows under the market lamps.",
    "question": "How's your week been?",
    "allowed_names": ["Hana", "Golden Pond Koi", "Mirror Pond", "Cedar Town",
                      "Old Wren", "Dot", "Cedar Brook", "Tan Caddis", "Stream Midge"],
    "forbidden": ["tuna", "salmon", "pike", "catfish", "bass", "unicorn",
                  "woolly bugger", "royal wulff", "electric eel"],
    "personal_keywords": ["favourite", "weigh", "golden", "koi", "mirror",
                          "pond", "glows", "lamps", "counter"],
}

SUITE = REPO / "tests" / "npc" / "liveliness_suite.json"


def _reply(n_words, n_sents):
    """Reply of exactly n_words split over n_sents sentence-ending chunks."""
    words = ["word%d" % i for i in range(n_words)]
    base, rem = divmod(n_words, n_sents)
    sents, idx = [], 0
    for i in range(n_sents):
        take = base + (1 if i < rem else 0)
        sents.append(" ".join(words[idx:idx + take]) + ".")
        idx += take
    return " ".join(sents)


class _Handler(BaseHTTPRequestHandler):
    reply = "ok"
    bodies = []

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        _Handler.bodies.append(json.loads(body))
        payload = {"id": "x", "choices": [{"delta": {"content": self.reply},
                                           "finish_reason": "stop"}]}
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        for chunk in ["data: %s\n\n" % json.dumps(payload), "data: [DONE]\n\n"]:
            self.wfile.write(chunk.encode())

    def log_message(self, *args):
        pass


class LivelinessScorerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), _Handler)
        _Handler.bodies = []
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.url = "http://127.0.0.1:%d" % cls.server.server_port

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()

    def score(self, reply):
        _Handler.reply = reply
        _Handler.bodies = []
        rows, _, _, _ = sc.run([CASE], self.url, {}, 1)
        self.assertEqual(len(rows), 1)
        return rows[0]

    def test_a_lively_truthful_passes_all_three(self):
        r = self.score("Well now, the week brought a golden pond koi from Mirror "
                       "Pond — she glows under the market lamps, she did.")
        self.assertTrue(r["truth"][0], r["truth"])
        self.assertTrue(r["alive"][0], r["alive"])
        self.assertTrue(r["form"][0], r["form"])

    def test_b_flat_dont_know_fails_alive(self):
        r = self.score("I don't know, friend. Ask me when the market opens.")
        self.assertFalse(r["alive"][0])
        self.assertIn("dont-know", r["alive"][1])

    def test_c_invented_name_fails_truth(self):
        r = self.score("The week was busy until a traveller told me about his "
                       "great Moon Lancer he hooked off the east bend, and I weighed it twice "
                       "at my own counter before I could believe my scales.")
        self.assertFalse(r["truth"][0])
        invented = [x for x in r["truth"][1] if x.startswith("invented:")]
        self.assertTrue(invented, r["truth"])
        self.assertIn("moon", invented[0])
        self.assertIn("lancer", invented[0])
        self.assertTrue(r["alive"][0], "lively enough even though it invented a name")

    def test_d_forbidden_fish_fails_truth(self):
        r = self.score("Business is good — I weighed a big salmon at the counter "
                       "this morning and the whole market came to look at it, truly.")
        self.assertFalse(r["truth"][0])
        self.assertIn("forbidden:salmon", r["truth"][1])

    def test_request_body_matches_the_game_and_case(self):
        self.score("Quiet morning at the market, the pond fish came in small and "
                   "honest and I weighed every one of them twice over.")
        self.assertEqual(len(_Handler.bodies), 1)
        body = _Handler.bodies[0]
        msgs = body["messages"]
        self.assertEqual(msgs[0]["role"], "system")
        self.assertEqual(msgs[0]["content"], CASE["system_prompt"])
        self.assertEqual(msgs[1]["content"], CASE["question"])
        self.assertEqual(body["temperature"], 0.1)
        self.assertEqual(body["max_tokens"], 160)
        self.assertTrue(body["stream"])

    def test_allowed_s_names_are_not_mangled_into_invented(self):
        # `.strip("'s")` would corrupt Stream/Tan/Caddis; explicit suffix removal must not.
        # A lowercase lead-in keeps every name word mid-sentence so find_invented
        # actually examines all four capitals (the sentence head is always skipped).
        r = self.score("a bright week it was — Tan Caddis and Stream Midge both rose "
                       "to my kebari, which made the whole week brighter at the counter.")
        self.assertEqual(r["truth"], (True, []), r["truth"])

    def test_apostrophe_tokens_are_never_name_candidates(self):
        # Rule: any token containing an apostrophe (straight or curly) is never a
        # name candidate — contractions and possessives alike.
        r = self.score("quiet week at the market: he kept saying Isn't it funny, "
                       "Weren't we all lucky, and Won't that do; I told him Don\u2019t "
                       "you worry, and It's the honest truth of a slow counter.")
        self.assertEqual(r["truth"], (True, []), r["truth"])

    def test_mid_sentence_contractions_are_not_invented(self):
        # Regression: It's/That's/There's once flagged it/that/there as invented names.
        r = self.score("quiet week, he told me 'It's been slow' while weighing a "
                       "koi, and That's fine — he said Let's call it slow at the "
                       "market, since There's no shame in a quiet counter week.")
        self.assertEqual(r["truth"], (True, []), r["truth"])

    def test_invented_possessive_still_fails(self):
        # Apostrophe tokens are skipped, but the invented "Lancer" beside
        # "Moon's" is a plain capitalised word and still fails.
        r = self.score("a traveller swore his Moon's Lancer was the biggest catch "
                       "of the season, and every lamp at the counter turned to look.")
        self.assertFalse(r["truth"][0])
        invented = [x for x in r["truth"][1] if x.startswith("invented:")]
        self.assertTrue(invented, r["truth"])
        self.assertNotIn("moon", invented[0], "apostrophe token must be skipped")
        self.assertIn("lancer", invented[0])

    def test_contractions_are_not_invented(self):
        r = self.score("quiet week, but I'm sure that I've seen busier ones at the "
                       "market counter than yesterday's crowd did")
        self.assertTrue(r["truth"][0], r["truth"])

    def test_common_covers_generator_name_noise(self):
        # COMMON must contain every NAME_NOISE word of the generator, or those
        # capitals mid-sentence would be falsely reported as invented names.
        gd = (REPO / "tests" / "npc" / "build_liveliness_suite.gd").read_text()
        block = re.search(r"const NAME_NOISE := \[(.*?)\]", gd, re.S)
        self.assertIsNotNone(block, "NAME_NOISE block not found in generator")
        noise = set(re.findall(r"\"([A-Za-z']+)\"", block.group(1)))
        self.assertGreaterEqual(len(noise), 50)
        missing = noise - sc.COMMON
        self.assertEqual(missing, set(), "COMMON missing NAME_NOISE words: %s" % sorted(missing))

    def test_form_caps_are_130_words_9_sentences(self):
        # Topher 2026-12-19: ceiling raised to 130 words / 9 sentences.
        self.assertEqual(sc.MAX_WORDS, 130)
        self.assertEqual(sc.MAX_SENTENCES, 9)

    def test_125_word_8_sentence_reply_is_under_the_new_caps(self):
        r = self.score(_reply(125, 8))
        self.assertEqual(r["form"], (True, []), r["form"])

    def test_135_word_reply_is_flagged_long(self):
        r = self.score(_reply(135, 8))
        self.assertFalse(r["form"][0])
        self.assertTrue(any(x.startswith("long:") for x in r["form"][1]), r["form"])

    def test_10_sentence_reply_is_flagged_sentences(self):
        r = self.score(_reply(120, 10))
        self.assertFalse(r["form"][0])
        self.assertTrue(any(x.startswith("sentences:") for x in r["form"][1]), r["form"])

    def test_form_catches_long_or_assistant_speak(self):
        r = self.score("As an AI I cannot tell you about my week at the fish "
                       "market counter because I am only a language model. "
                       "I am unable to answer that question honestly at all.")
        self.assertFalse(r["form"][0])
        self.assertIn("assistant-speak", r["form"][1])


class GauntletSourceCapsTest(unittest.TestCase):
    def test_gauntlet_uses_the_new_caps(self):
        src = (REPO / "tools" / "gauntlet-npc.py").read_text()
        self.assertIn("words > 130", src)
        self.assertIn("sents > 9", src)
        self.assertNotIn("words > 90", src)
        self.assertNotIn("sents > 5", src)


class CommittedSuiteContractTest(unittest.TestCase):
    def test_committed_suite_matches_generator_contract(self):
        data = json.loads(SUITE.read_text())
        self.assertGreaterEqual(len(data), 30)
        self.assertEqual(len({c["npc_id"] for c in data}), 3)
        self.assertEqual({c["season"] for c in data}, {"spring", "autumn"})
        for c in data:
            for field in ("npc_id", "npc_name", "season", "system_prompt", "question",
                          "allowed_names", "forbidden", "personal_keywords"):
                self.assertIn(field, c)
            self.assertTrue(str(c["system_prompt"]).startswith("You are "))
            self.assertIn("salmon", [str(f).lower() for f in c["forbidden"]])
            self.assertGreaterEqual(len(c["personal_keywords"]), 3)
            for bad in ("the", "he", "she", "in", "is", "what", "where", "when"):
                self.assertNotIn(bad, [str(w).lower() for w in c["allowed_names"]])


if __name__ == "__main__":
    unittest.main()