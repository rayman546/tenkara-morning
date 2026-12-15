# Look notes: foreground props (blurred grass, ferns, reeds, logs, rocks)

Job: look-foreground. Trait 1 of `docs/archive/art/hd2d-look-target.md` — the Octopath
diorama has huge blurry bushes/rocks in front of the lens (`zoom_106.png`);
before this job the near bank had nothing to blur. New `ForegroundProps`
(`game/scripts/world/foreground_props.gd`) builds a seeded strip per area from
the area json `foreground` block (kinds, spacing_m) and the new look.json
`foreground_depth_m` / `foreground_leaf_darken` (0.55) / `foreground_z_jitter_m`
(0.3) keys: props at y=0 across the area width + 3 m each side, z jitter,
gaps, no colliders. `area_base` builds it in `_ready` after the camera and sets
`Foreground.global_position.z = Camera3D z − foreground_depth_m` at the end of
`_process`, so the strip rides in front of the lens while the children keep
their world x. Leaf colours = season foliage * 0.55 with a per-kind tint
factor (grass neutral, fern a cool lift), darker than the bank. Hub:
grass/fern/rock; stream: grass, fern, reeds, log, rock; pond: grass, reeds,
fern.

I am the crew agent for this vision job: every frame cited below was opened
with the image reader. Numbers are from `tools/look_stats.py` on the
delivered 1280x720 frames in `shots/m6/fg/`.

**What the detail boxes actually measure:** the loop's boxes sit at rows
~440-580, ABOVE the prop band (rows ~628-720 at the very bottom of the
frame). They measure the near-bank ground texture, so they are a
no-regression check for this job, not evidence of the foreground — the
foreground evidence is the frames themselves (and the full-frame std/dark/sat,
which the dark prop band does nudge).

## Rounds

Round 1 — first build: depth 7.0 m, grass 0.22-0.45 m blades (5-9/clump),
fern fronds 0.32-0.5 m, reeds 0.72-1.05 m, gap skip 22%, spacing 1.15 m.

Round 2 — grass 0.30-0.55 m, ferns 0.40-0.6 m fronds (0.16 x 0.06 section),
reeds 0.78-1.08 m, gap skip 14%. Only sizes/density changed; the seed is
fixed (20261214) so prop kinds/positions are identical between rounds.

Round 3 — review fix-up: `foreground_depth_m` 7.0 → **6.4** (closer to the
lens, stronger near blur — see the geometry note below); grass material now
gets the foliage colour at build time and `apply_foliage()` keeps each
material's per-kind tint (previously a season change would have flattened
fern to grass); dead `foreground_leaf_darken()`/`foreground_z_jitter_m()`
accessors deleted (the raw look.json dict is read in `build()`); the
`foreground_depth_m()` fallback aligned to the shipped value.

Blur geometry (round 3, the shipped state): the idle camera sits
(-x, 6.4, angler_z + 9.2); the strip at `foreground_depth_m` 6.4 is
√(6.4² + 6.4²) ≈ **9.05 m** from the camera (±0.2 m over the z jitter,
8.83-9.24 m). The idle near-blur edge is the subject distance −
`dof_band_near_m` ≈ 11.21 − 1.0 = 10.21 m with a 2 m near transition
(`dof_near_transition`), so the props sit **~1.0-1.4 m into the transition —
roughly 50-70% of the way to full near blur, i.e. strongly but partially
blurred**, not at the fully-blurred floor. At the earlier 7.0 m depth they
were only ~0.7 m (≈35%) in; that is why the depth dropped.

| check (rounds: 1 / 2 / 3) | golden_stream_idle | golden_stream_drift | golden_pond_idle | golden_hub_idle |
|---|---|---|---|---|
| detail stream 450,450,620,560 (min 3) | 6.96 / 6.96 / 6.96 | — | — | — |
| detail stream 1130,440,1260,560 (min 3) | 6.29 / 6.29 / 6.29 | — | — | — |
| detail pond 450,450,600,560 (min 3) | — | — | 6.76 / 6.76 / 6.75 | — |
| detail pond 900,440,1250,560 (min 3) | — | — | 7.25 / 7.47 / 7.42 | — |
| detail hub 400,450,600,560 (min 3) | — | — | — | 7.30 / 7.30 / 7.30 |
| detail hub 1080,500,1280,580 (min 3) | — | — | — | 7.47 / 7.47 / 7.47 |
| full-frame std (min 45) | 46.2 / 46.4 / 46.4 | 45.4 / 45.3 / 45.3 | 45.0 / 45.2 / 45.3 | 49.6 / 49.6 / 49.6 |
| full-frame dark% (min 15) | 29.8 / 29.7 / 29.3 | 29.0 / 28.9 / 28.5 | 26.6 / 26.6 / 26.7 | 27.5 / 27.6 / 27.3 |
| full-frame sat (min 100) | 140.5 / 140.4 / 140.7 | 144.1 / 144.2 / 144.5 | 136.0 / 136.0 / 136.1 | 133.3 / 133.4 / 133.5 |

All detail numbers above are the ground-texture no-regression check (boxes
above the prop band, see the caveat); they barely move across rounds because
the bank shader texture dominates them.

What I SEE, per frame (round 3 frames unless noted):

- **golden_stream_idle**: dark blurred clumps along the very bottom edge —
  a leaning grass/reed silhouette bottom-left, dark tufts bottom-centre, a
  reed-like clump bottom-right (~10-20% of frame height, clear gaps of bank
  between them). Round 3's clumps are a touch larger and softer-edged than
  round 2's (stronger near blur); round 1's were thin with wide gaps. Soft,
  dark against the sunlit bank. The angler is centred, sharp, fully clear
  from hat to boots; reach ring and the NPC on the right sharp too. No prop
  crosses above his feet.
- **golden_stream_drift**: same strip, same placement while the camera
  follows the angler; dark blurred reed silhouette bottom-right, grass tuft
  bottom-centre, all below the sharp angler and the rod/line. Clear.
- **golden_pond_idle**: dark blurred grass silhouettes along the bottom
  (centre-left and centre) below the pond and lily pads; the pond's own
  mid-water reeds stay sharp-ish up-frame. Angler sharp and fully clear.
- **golden_hub_idle**: dark blurred tufts along the bottom edge (left,
  centre, right) over the brown hub ground — round 1 they were barely there;
  rounds 2-3 read as distinct dark clumps. Angler, stall and NPC sharp and
  clear.
- **zoom_106.png (reference)**: blurred bushes/rocks fill roughly the bottom
  third of the frame as big soft green masses with darker leaf clusters,
  characters sharp well above them.
- **ot1_02.jpg (reference)**: small blurred foreground bush/rock shapes at
  the bottom edge (~10-15% of height) plus a blurry crate at the very bottom;
  characters and buildings sharp above.

Verdict vs references: our props match the ot1_02 scale (bottom 10-20%,
gaps, never a wall) and are clearly blurred and dark like zoom_106's, but
they are spikier and much darker than the reference's chunky green masses —
see Still differs.

## Still differs

- **Clump shape**: ours are spiky blade/frond silhouettes; zoom_106's bushes
  are rounded, chunky green masses. A rounder foliage primitive (squashed
  spheres for the clump body, blades on top) would read closer.
- **Value**: ours sit near-silhouette (foliage * 0.55 against the dark
  vignette, especially on the hub's brown ground where they barely read);
  the reference foreground keeps visible green/dark-green modelling. Raising
  `foreground_leaf_darken` toward ~0.65-0.7 or adding a per-clump lighter
  tone would help; left dark because the brief asked for "darker than the
  bank".
- **Scale/coverage**: zoom_106's foreground covers ~30-40% of frame height
  with big overlapping masses; ours is capped at the bottom 10-20% by the
  never-cover-the-angler rule at this camera height. We match ot1_02, not
  zoom_106's coverage.
- **Blur strength is partial by design at this depth**: at `foreground_depth_m`
  6.4 the props sit ~50-70% into the 2 m near transition, so they are soft
  but not at the fully-blurred floor a shallower edge (or a bigger
  `dof_amount`) could give. Going closer than ~6 m starts eating the
  bottom-frame margin (prop bases approach the frame-bottom cut-off).
- **Logs are rarely seen**: the stream strip is seeded, and no log landed in
  a camera-centred gap in these frames; log/rock presence in the bottom
  band is UNVERIFIED by eye (the code paths build and the tests pass, but no
  delivered frame shows a foreground log or rock clearly).
- **The strip does not slide yet in these captures**: the golden scenarios
  keep the angler still, so the "children keep world x, strip tracks camera
  z" behaviour is only proven by the unit tests, not by a moving frame.