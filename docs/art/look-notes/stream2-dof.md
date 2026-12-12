# stream2 depth of field: the cliff stays readable (per-area look overrides)

Job dof. stream2's camera sits ~11 m behind the angler (camera offsets y 5.0 / z 11.0),
so the cut cliff (water ends at z -4.6) is ~20-21 m from the lens and the top tier /
tree line is ~27 m. The global `data/look.json` DOF numbers were tuned for the old
stream (angler ~12 m from the lens, cliff ~16 m): the drift far edge landed at
fly + 2 m (~19 m) and the idle far edge at angler + 8 m (~20 m), i.e. right AT the
cliff, so it melted into beige fog in both states. Octopath blurs the far
background hard, but this cliff is the area's landmark, so it must stay readable.

## Fix: `data/areas/stream2.json` gains a "look" override (dof_* keys only)

```json
"look": {
    "dof_band_far_m": 5.0,        // was 2.0: drift far edge = fly + 5 m (~22 m), past the cliff
    "dof_idle_band_far_m": 12.0,  // was 8.0: idle far edge = angler + 12 m (~24 m), past the cliff
    "dof_far_transition": 4.0     // was 1.2: wider ramp, cliff edge stays crisp, top tier goes soft
}
```

The near edge is untouched (split mode: min(subject, fly) - 1 m, floored at 0.5 m),
so the foreground strip (~6.4 m in front of the lens) still blurs hard and the
tilt-shift look survives. The top tier (z -11 .. -14, ~27-30 m) is now well past
the far edge and inside the 4 m transition ramp, so it goes soft while the cliff
faces sit at or inside the sharp edge.

Renders: baseline `shots/m9/s2dof-0/`, final `shots/m9/s2dof-1/` (scenario
`tests/scenarios/look_stream2_dof.json`, one round sufficed).

## Frame notes (both frames opened)

- `dof_idle.png` (final): angler sharp at the centre; the whole cliff face shows
  its layered stone cell texture and hard top edges across both frames; the tree
  line / top tier above it is visibly soft and hazy; the dark foreground strip at
  the bottom is blurred; water glints stay crisp.
- `dof_drift.png` (final): focus moved to the fly over the deep pool; the fly and
  the line are sharp (checked in a pixel crop), the water glitter is crisp, the
  cliff 4 m behind the fly still reads as layered stone with visible edges, and
  the top tier stays soft.

Untouched: `data/look.json`, every other field of `stream2.json`, all code, and
the camera angle (Topher's call).