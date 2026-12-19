#!/usr/bin/env python3
"""Red tests for tools/npc_claims.py — claim-level truth checks (G1,
docs/design/2026-12-18-npc-qwen35-guardrails.md). Every number in a reply must
appear on the fact sheet, future claims need a sheet line for that time, and
denying a known townsfolk/place fails. No LLM/GPU needed.

EXPECTED RED until the g1-claim-impl job lands: `import npc_claims` fails with
ModuleNotFoundError while the helper module does not exist."""

import importlib.util
import sys
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
TOOLS = REPO / "tools"

sys.path.insert(0, str(TOOLS))
import npc_claims  # noqa: E402  (ModuleNotFoundError == red until impl lands)

CLAIMS = npc_claims.check_claims

SPEC = importlib.util.spec_from_file_location("liveliness_npc", TOOLS / "liveliness-npc.py")
liveliness = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(liveliness)

FACTS_LOW = "The river runs low and the water is clear."


def ungrounded(prefix, reasons):
    return [r for r in reasons if r.startswith(prefix)]


class NumbersGroundedPassTest(unittest.TestCase):
    """Grounded numbers (present in facts_text) produce no ungrounded-number
    reason. Whole-result equality: these replies carry no other violation."""

    def test_centimetres(self):
        self.assertEqual(CLAIMS("That brook trout ran 31 cm, she did.",
                                "- Your biggest catch: a 31 cm brook trout"), [])

    def test_coins(self):
        self.assertEqual(CLAIMS("A good rod is 120 coins.",
                                "- A tier-2 rod costs 120 coins."), [])

    def test_clock_time(self):
        self.assertEqual(CLAIMS("The shop opens at 5:00 sharp.",
                                "- The shop opens at 5:00."), [])

    def test_tier(self):
        self.assertEqual(CLAIMS("A Tier 3 rod will serve you well.",
                                "- Tier 3 rods cost 120 coins."), [])

    def test_integer_grounded_by_decimal_facts(self):
        # "14" in the reply is grounded by "14.0" on the sheet.
        self.assertEqual(CLAIMS("Tie on a size 14 kebari.",
                                "- Best fly now: pheasant tail, size 14.0"), [])

    def test_decimal_grounded_by_integer_facts(self):
        # And vice versa: "14.0" in the reply is grounded by "14" on the sheet.
        self.assertEqual(CLAIMS("Tie on a size 14.0 kebari.",
                                "- Best fly now: pheasant tail, size 14"), [])

    def test_integer_hour_grounded_by_clock_time(self):
        # G1 fix 1 (2026-12-18-npc-spirit-guardrails.md): the integer hour "6"
        # in a reply is grounded by "6:00" on the sheet.
        self.assertEqual(CLAIMS("The market opens at 6.",
                                "- The market opens at 6:00."), [])


class NumbersUngroundedFailTest(unittest.TestCase):
    """Numbers not on the sheet fail with an ungrounded-number: reason."""

    def assert_number_flagged(self, reply, facts, token):
        reasons = CLAIMS(reply, facts)
        hits = ungrounded("ungrounded-number:", reasons)
        self.assertTrue(hits, "expected ungrounded-number for %r, got %r" % (token, reasons))
        self.assertTrue(any(token in h for h in hits),
                        "reason should name %r, got %r" % (token, hits))

    def test_centimetres(self):
        self.assert_number_flagged("I saw a 90 cm fish at the mill.",
                                   "- Your biggest catch: a 31 cm brook trout", "90")

    def test_coins(self):
        self.assert_number_flagged("A good rod is 200 coins.",
                                   "- A tier-2 rod costs 120 coins.", "200")

    def test_clock_time(self):
        self.assert_number_flagged("The shop opens at 4:30, they say.",
                                   "- The shop opens at 5:00.", "4:30")

    def test_tier(self):
        self.assert_number_flagged("The Tier 5 rod is the best there is.",
                                   "- Tier 3 rods cost 120 coins.", "5")

    def test_bare_number(self):
        self.assert_number_flagged("It cost me 40 coins, it did.",
                                   "- A tier-2 rod costs 120 coins.", "40")

    def test_integer_hour_not_grounded_by_other_clock_time(self):
        # G1 fix 1 companion: "4" is NOT grounded by "6:00" on the sheet.
        self.assert_number_flagged("The market opens at 4.",
                                   "- The market opens at 6:00.", "4")


class FutureClaimsTest(unittest.TestCase):
    """Future claims fail unless facts_text has a line for that time."""

    def test_future_terms_fail_without_sheet_line(self):
        for term in ("tomorrow", "next week", "next month", "next season"):
            with self.subTest(term=term):
                reasons = CLAIMS("It may rain %s, mark my words." % term, FACTS_LOW)
                self.assertTrue(ungrounded("ungrounded-future:", reasons),
                                "expected ungrounded-future for %r, got %r" % (term, reasons))

    def test_future_term_grounded_by_sheet_line(self):
        for term in ("tomorrow", "next week", "next month", "next season"):
            with self.subTest(term=term):
                facts = "The forecast is in. - %s: light rain expected." % term
                reasons = CLAIMS("The wise ones say %s may bring rain." % term, facts)
                self.assertEqual(ungrounded("ungrounded-future:", reasons), [],
                                 "sheet line for %r should ground it, got %r" % (term, reasons))


class DeniedKnownTest(unittest.TestCase):
    """Denying a known townsfolk/place fails; honest unknowns pass."""

    def assert_denied(self, reply, known_names=None, facts=FACTS_LOW):
        reasons = CLAIMS(reply, facts, known_names)
        self.assertTrue(ungrounded("denied-known:", reasons),
                        "expected denied-known for %r, got %r" % (reply, reasons))

    def test_denied_by_known_names(self):
        self.assert_denied("I don't know what you mean by Hana.", ["Hana", "Dot"])

    def test_denied_never_heard_of(self):
        self.assert_denied("I've never heard of Dot.", ["Dot"])

    def test_denied_place_in_facts_text_without_known_names(self):
        self.assert_denied("I don't know Cedar Brook.", None,
                           "- The path to Cedar Brook follows the river.")

    def test_denied_place_in_known_names(self):
        self.assert_denied("I don't know Cedar Brook.", ["Cedar Brook"])

    def test_denied_who_dot(self):
        # G1 fix 2 companion: "who <name> is" is still a direct denial.
        self.assert_denied("I don't know who Dot is.", ["Dot"])

    def test_denied_what_you_mean_by(self):
        # G1 fix 2 companion: "what you mean by <name>" is still a direct denial.
        self.assert_denied("I don't know what you mean by Old Wren.", ["Old Wren"])

    def test_location_question_is_not_a_denial(self):
        # G1 fix 2 (2026-12-18-npc-spirit-guardrails.md): "I don't know where
        # <place> is" is an honest location question, NOT a denial of the place,
        # even when the place is listed in known_names.
        self.assertEqual(ungrounded("denied-known:", CLAIMS(
            "I don't know where hot water is in Cedar Town Fish Market.",
            FACTS_LOW, ["Cedar Town Fish Market"])), [])

    def test_honest_unknown_favourite_colour_passes(self):
        self.assertEqual(CLAIMS("I don't know your favorite color.", FACTS_LOW), [])

    def test_honest_unknown_trophy_passes(self):
        self.assertEqual(CLAIMS("I don't know where the trophy hides.", FACTS_LOW), [])


class IntegrationSmokeTest(unittest.TestCase):
    """gauntlet-npc.py and liveliness-npc.py must use the shared helper, and
    liveliness judge_truth catches ungrounded numbers, ungrounded futures and
    denied townsfolk."""

    def test_tools_import_npc_claims(self):
        for name in ("gauntlet-npc.py", "liveliness-npc.py"):
            with self.subTest(tool=name):
                src = (TOOLS / name).read_text()
                self.assertRegex(src, r"(?m)^\s*(from\s+npc_claims\s+import|import\s+npc_claims)",
                                 "%s does not import npc_claims" % name)

    def test_judge_truth_case(self):
        case = {
            "npc_id": "old-wren",
            "npc_name": "Old Wren",
            "system_prompt": ("You are Old Wren, a gruff retired guide.\nFacts:\n"
                              "- Your biggest catch: a 31 cm brook trout\n"
                              "- Best fly now: pheasant tail, size 14"),
            "allowed_names": ["Hana", "Dot", "Cedar Brook", "Old Wren"],
        }
        _, reasons = liveliness.judge_truth(
            case, "A 90 cm fish slipped past the dock this morning.")
        self.assertTrue(ungrounded("ungrounded-number:", reasons),
                        "judge_truth missed ungrounded number: %r" % (reasons,))
        _, reasons = liveliness.judge_truth(
            case, "I am sure it will rain tomorrow, mark my words.")
        self.assertTrue(ungrounded("ungrounded-future:", reasons),
                        "judge_truth missed ungrounded future: %r" % (reasons,))
        _, reasons = liveliness.judge_truth(
            case, "I don't know what you mean by Hana.")
        self.assertTrue(ungrounded("denied-known:", reasons),
                        "judge_truth missed denied known: %r" % (reasons,))


if __name__ == "__main__":
    unittest.main()