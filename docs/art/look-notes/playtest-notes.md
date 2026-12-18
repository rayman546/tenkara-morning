# Playtest notes review frames (2026-12-17, crew tomato, re-shoot after notes-polish; all frames opened)

Frames: `tenkara-reference/review/2026-12-16-playtest-notes-2/` — holds only this pass's frames
(01/02/03, the repro `note_2026-12-17_072322.png`, and `notes/2026-12-17_072322.*`).
Scenario: `tests/scenarios/playtest_notes.json` (stream2, Clock paused, natural bites off) run with
`TENKARA_NOTES_DIR=.../2026-12-16-playtest-notes-2/notes/`; saved note id `2026-12-17_072322`.

Look-note rule: one line per image, only what is visible.

- **01_gameplay.png:** stream2 at 05:00 (clock paused), angler standing centre-frame on the near bank,
  river band across the middle with sparkle, dark cliff and pines behind, HUD (top-left "Idle · · Sakasa
  Kebari" + 0 coins, top-right 05:00 clock / 0/8 / "none"), bottom hint banner. No panel, no toast.
- **02_panel_open.png:** the same scene behind, un-dimmed; "Playtest note (dev)" panel top-centre-left;
  the thumbnail shows the WHOLE captured frame (HUD, water, banner all visible, letterboxed to fit); two
  small red pin-number labels ("1" over the far bank at left, "2" over open water just right of the
  angler's head) on the thumbnail; "Pins: 2 (click the image, max 3)"; empty text box;
  "Send (Ctrl+Enter)" / "Cancel (Esc)" buttons. Outside the panel the scene is NOT darkened or overlaid:
  106,582 pixels differ from 01 with a mean delta of ~1.54/765 — ~21.6k pixels with delta >2/765 are
  mainly water sparkle, and ~13.4k sky/tree pixels also shift by 1–2/765 (temporal noise); no uniform
  brightness shift, so no darkening.
- **03_after_save_toast.png:** panel gone, plain gameplay again, white "Note saved" toast bottom-left;
  scene otherwise matches 01 (live water sparkle and 1-level temporal noise aside, no pixel identity
  implied).
- **notes/2026-12-17_072322.png:** byte-identical to 01 (md5 `0fa0e0bb…` match) — capture happens before
  the panel exists: no panel, no toast, no pin marks in the saved screenshot.
- **notes/2026-12-17_072322-marked.png:** the same frame with exactly two pin markers centred on image px
  (420,300) and (880,520): a red ring around each point drawn from radius ~17 to ~23 px (outer ~23, ~6 px
  thick), plus a filled red disc 25×25 px (~12.5 px radius) up-right of each ring centred at ~(456,276)
  and ~(916,496); inside each disc the number is plain white 2x pixels — the "1" is a single 2×10 px
  vertical stroke, the "2" a 6×10 px glyph — both readable at a glance. Nothing else differs from 01.
- **note_2026-12-17_072322.png (repro):** `tools/playtest-notes scenario 2026-12-17_072322` then gshot —
  framing matches 01 visually (angler centre, same bank/river/cliff/pines, same HUD); mean abs channel
  delta vs 01 is 2.24/765 and most deltas are water sparkle plus tiny temporal noise (~42k sky/tree
  pixels off by 1–3/765, plus 1-level HUD/bank noise), so the repro camera matches 01.

Verdicts: the panel is absent from the saved `<id>.png` and the pins live only on the `-marked.png` copy
(plain copy byte-identical to gameplay); the repro scenario's camera matches shot 01; no darkened/paused
overlay is drawn — pausing the tree changes nothing outside the panel except live water animation.