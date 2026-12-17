# fight-cues dark line: the riffle/lower water-box seam in stream2

## What it is

Not fight visuals at all — it is the **gap between two water boxes in the
stream2 area data**, exposed where the sloped "riffle" box meets the flat
"lower" box at world **x = -1.8 m**.

`data/areas/stream2.json` splits the water into three boxes: `upper`
(x -18..-5, level 0.55), `riffle` (x -5..-1.8, `level_x [0.55, 0.0]`),
`lower` (x -1.8..18, level 0.0). `area_base.gd:_build_waters()`
(game/scripts/area_base.gd:2861) makes each entry a plain box
(area_base.gd:2885), then fakes the riffle slope by **rotating the whole
riffle box about its centre**:

```gdscript
mi.rotation_degrees.z = -rad_to_deg(atan((l0 - l1) / span))   # area_base.gd:2893  (-9.75°)
```

A box rotated about its centre no longer butts against its axis-aligned
neighbours: at x = -1.8 the riffle's top corner sits ~3 mm above the lower
water surface and its end face is ~1.2 cm clear of the lower box's side,
opening a wedge-shaped slit along z. The camera sees straight into the dark
unlit interior/background through that slit → a thin, near-vertical dark
line across the water. (The same artifact exists at the x = -5
upper/riffle seam; in these frames it is not clearly visible at this
camera angle.)

## Evidence

- Measured in `2026-12-16-fight-cues/01_fight_sweetspot.png`: line runs
  (734, 470) → (701, 650) (1600×900), left of the angler, crossing the
  water only.
- Probe (scratch gshot run, fight state replicated, viewport 1600×900):
  projecting the seam point (x=-1.8, y=0) gives **(734, 469) → (662, 876)**
  — an exact match to the measured line. The x=-5 seam projects to
  (481, 427) → (281, 657); pixel scan finds no line there in frame 01.
- Also plainly visible in a no-fight idle probe of the same area (same
  seam, same slit), and identical in the `fight-cues-2` re-shoot (those
  frames are pixel-identical at the sampled rows — deterministic re-render).
- Ruled out as sources: the fishing line (separate orange catenary, drawn
  by the `_line_chain` ribbon), `_drag_wake_mesh` (ripples, hidden on a
  clean drift), `_fly_marker`, `_reach_ring_mesh` (white ellipse around the
  angler, visible only in the idle probe), `_accuracy_circle_mesh`,
  `_beat_arc_mesh`/`_beat_marker`, lane/bounds gizmos — none of these draw
  a static dark line, and `Fishing.fight` lateral bounds
  (`min/max_lateral_x`, fight.gd:19-20, `set_lateral_bounds` fight.gd:229)
  are data-only with no visuals.
- The line is absent from the 2026-12-16-rod-line-v2 stream frames because
  those were shot at a different spot ("Deep Pool", different camera/fish),
  not because anything was fixed: the slit is still built the same way.

**Verdict: not intended.** Unintended geometry seam, not a fight cue.

## Proposed fix (one line)

Build the riffle as a real wedge (quad strip whose top runs l0→l1 with
vertical end caps flush to the neighbours) instead of rotating a box —
quick alternative: extend the riffle box ~5 cm into each neighbour along x
so the rotated box overlaps and no slit can open.
