# bank_boulders_mossy (large_prop). Metres. Forward = +Y, up = +Z. Origin at ground centre, Z = 0.
# Three stepped faceted boulders (tall-mid-low, left to right) with moss caps and dark base stones.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict()  # the "large_prop" preset applies; narrowed by verify() below

b = Builder("bank_boulders_mossy")
ROCK = b.mat_tex("boulder_rock", "boulder_granite", tile=1.0, fallback=(0.32, 0.32, 0.33))
MOSS = b.mat_tex("moss", "tex_stream_grass_bank", tile=0.8, fallback=(0.42, 0.52, 0.16))
DARK = b.mat("base_stone", (0.08, 0.085, 0.09), 0, 0.9)

# Boulders: each sunk 0.15 m below Z 0 (centre z = height/2 - 0.15).
b.rock("boulder_tall", (1.25, 1.15, 1.55), (-0.45, -0.10, 0.625), ROCK, seed=4108, points=20, rot=(8, -6, 18))
b.rock("boulder_mid", (1.05, 0.95, 1.00), (0.38, 0.08, 0.35), ROCK, seed=4109, points=18, rot=(-5, 10, -25))
b.rock("boulder_low", (0.85, 0.75, 0.65), (0.78, 0.35, 0.195), ROCK, seed=4110, points=16, rot=(6, 8, 32))

# Moss caps: flatter rocks on top of each boulder, same x/y/rot, slightly wider than the top.
b.rock("moss_cap_tall", (1.35, 1.20, 0.55), (-0.45, -0.10, 1.16), MOSS, seed=4208, points=16, rot=(8, -6, 18))
b.rock("moss_cap_mid", (1.08, 0.98, 0.42), (0.43, 0.08, 0.74), MOSS, seed=4209, points=16, rot=(-5, 10, -25))
b.rock("moss_cap_low", (0.95, 0.85, 0.32), (0.78, 0.35, 0.54), MOSS, seed=4210, points=14, rot=(6, 8, 32))

# Base stones: dark wedges, points=10, overlapping their boulders.
b.rock("stone_base_1", (0.36, 0.30, 0.24), (-0.88, 0.25, 0.08), DARK, seed=4111, points=10, rot=(4, -12, 40))
b.rock("stone_base_2", (0.32, 0.28, 0.22), (-0.02, 0.62, 0.07), DARK, seed=4112, points=10, rot=(-8, 5, -15))
b.rock("stone_base_3", (0.28, 0.24, 0.18), (0.98, -0.06, 0.06), DARK, seed=4113, points=10, rot=(10, 6, 65))

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.35, seed=4108, bottom_dirt=0.7, tint=(0.30, 0.28, 0.25))
verify(ob, dict(width=(2.0, 2.8), length=(1.2, 2.0), height=(1.25, 1.6)), preset="large_prop")
export_glb(ob, os.path.join(OUT, "bank_boulders_mossy.glb"))
contact_sheet(ob, os.path.join(OUT, "bank_boulders_mossy_sheet.png"))