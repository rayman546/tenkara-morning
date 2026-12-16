# J1 review frames — swimming fish on the catch card and in the notebook (re-shoot after j1-layout-impl)

Scenario `tests/scenarios/j1_swim.json`, `GSHOT_FAST=1 tools/gshot` into
`/home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-j1-swim/` (old frames overwritten).
Catch panel forced directly via `Fishing.current_catch` + `Fishing.state`; notebook opened with the
`notebook` action, jumped to the Catalog tab, then scrolled (`ensure_control_visible`) so the ito
still card is in view. No WARN/TIMEOUT from gshot (only the usual RID-leak noise on headless exit).

## Frame-by-frame (every frame opened)

- **01_catch_minnow_a.png** — Catch panel over Cedar Brook: cream panel with the pond minnow swim
  frame, head left, dark lateral stripe, dorsal fin up, tail right (folded, angled slightly down).
  Fish crisp (nearest filter, hard pixel edges, no blur), fully inside the panel, nothing clipped by
  the frame or buttons. Label "Landed: Pond Minnow (Tier 1, 14.2 cm)", "Sells for 10 coins.",
  Keep/Release buttons, bottom "K keep · R release" bar all render. Layout holds.
- **02_catch_minnow_b.png** — Same panel 0.3 s later, same minnow, same size and position, still
  crisp and unclipped. The swim pose differs from 01_a. Strong changes (pixel-diff): the **tail** —
  caudal fin flares and lifts (folded-down in a, spread-up in b) — the **caudal peduncle** (the dark
  band behind the body bends with the tail), the **pectoral fin** behind the gill cover and the
  **anal fin** (lower rear fin) both move. There are also faint edge-level differences (single-digit
  channel deltas) along the **head/gill-cover outline**, the **dorsal fin edges** and the **pelvic
  fin**; the **eye/eye region is effectively unchanged** — it is the least-changed part of the fish
  at every threshold. So the swim loop visibly animates the catch card: bold rear-body/fin motion,
  hairline contour shifts elsewhere.
- **03_catch_bluegill.png** — Panel swapped to bluegill (swim sheet): deep-bodied, vertical barring,
  orange belly and fin wash. Crisp, unclipped, same panel. Layout holds.
- **04_catch_ito_still.png** — Ito, no swim sheet, so the still fallback draws: a long silver huchen
  centered in the reserved icon box with generous cream margin above and below (the box keeps the
  swim footprint). The still is **visibly smaller than the swim fish**: measured ink bounding boxes
  are ~136×50 px for the ito vs ~268×112 (minnow) and ~246×162 (bluegill) at 1600×900 — roughly
  half the width and less than a third of the height. **Catch panel is the same height for minnow
  (01) and ito (04):** the cream panel bounding box measures pixel-identical (x 580–1019, y 267–632,
  439×365) in 01, 02, 03 and 04 — the layout fix holds across swim and still cards even though the
  art inside the box differs in size.
- **05_notebook.png** — Field Notebook, Catalog tab, scrolled down so still-fallback cards are
  visible. Four visible rows: a row with three dark uncaught silhouettes beside the lit **Golden
  Pond Koi (74.0 cm)** swim card; a row with the lit **Oikawa (Pale Chub) (12.0 cm)** still card
  beside three dark silhouettes; an all-dark silhouette row; and a row with a dark silhouette, the
  lit **Ito (Japanese Huchen) (88.0 cm)** still card, and two more dark silhouettes. Header reads
  "Record Catches — Cedar Brook: Ito (88.0 cm) | Mirror Pond: None yet". **Observed row alignment:
  swim and still cards align** — every row has uniform card height, the icon box is the same size on
  swim cards (koi) and still cards (oikawa, ito), icons are centered in it, and the name labels sit
  on one baseline across the row; the still fish simply draws smaller inside the shared box (as on
  the catch panel). All icons crisp; uncaught species render as dark silhouettes labelled "???".
  Caveat stated plainly: this single frame proves the swim and still icons **render** aligned; it
  cannot prove the notebook icons animate.

## Rough edges (honest)

- Notebook animation is unverifiable from a static shot; the 01/02 a/b pair proves animation only
  for the catch card (same SwimIcon component, but observed in one place only).
- The ito still's small ink (~136×50) inside the shared reserved box leaves a lot of empty cream —
  consistent with the layout contract, but the size gap vs swim species is large.
- The background water animates between shots regardless, so frame diffs must be restricted to the
  fish box (done here: fish-region diff only).
