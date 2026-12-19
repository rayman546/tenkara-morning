#!/usr/bin/env python3
"""Generate the five weather HUD icons (clear/overcast/rain/snow/fog).

Deterministic PIL pixel art in the flat warm outlined style of
icon_moon.png / icon_sunrise.png: 36x32 RGBA, transparent background,
~1 px dark-brown outline, flat fills with a light/dark shade pair.

Run:  python3 art/gen_weather_icons.py
Then: godot --headless --path . --import   (creates the .import sidecars)
"""
import os

from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "ui")
W, H = 36, 32

# Palette family: warm outline (same tone as icon_moon's #965541), warm light
# greys for cloud/mist, warm sun.
OUTLINE = (150, 85, 65, 255)       # #965541, matches icon_moon outline
SUN = (254, 221, 108, 255)         # icon_sunrise body
SUN_HI = (255, 243, 196, 255)      # warm highlight
SUN_LO = (253, 180, 84, 255)       # warm shade
CLOUD = (232, 226, 214, 255)       # warm light grey (cloud body)
CLOUD_HI = (248, 244, 236, 255)    # cloud highlight
CLOUD_LO = (184, 176, 164, 255)    # cloud shade
RAIN = (127, 178, 229, 255)        # muted blue drops (readable, cool accent)
RAIN_HI = (190, 220, 248, 255)
SNOW = (238, 244, 252, 255)        # near-white flakes


def new_icon() -> Image.Image:
    return Image.new("RGBA", (W, H), (0, 0, 0, 0))


def outline_shape(mask_fn) -> Image.Image:
    """Draw a 1 px dark outline around every pixel where mask_fn(x, y) is True,
    by scanning the pixel grid directly (deterministic, no antialiasing)."""
    img = new_icon()
    d = ImageDraw.Draw(img)
    for y in range(H):
        for x in range(W):
            if mask_fn(x, y):
                continue
            # outline pixel: orthogonally adjacent to shape
            if (
                (0 <= x - 1 < W and mask_fn(x - 1, y))
                or (0 <= x + 1 < W and mask_fn(x + 1, y))
                or (0 <= y - 1 < H and mask_fn(x, y - 1))
                or (0 <= y + 1 < H and mask_fn(x, y + 1))
            ):
                d.point((x, y), fill=OUTLINE)
    return img


def fill_shape(mask_fn, color_fn) -> Image.Image:
    img = new_icon()
    d = ImageDraw.Draw(img)
    for y in range(H):
        for x in range(W):
            if mask_fn(x, y):
                d.point((x, y), fill=color_fn(x, y))
    return img


def compose(layers) -> Image.Image:
    img = new_icon()
    for layer in layers:
        img.alpha_composite(layer)
    return img


# --- sun / clear -----------------------------------------------------------

CX, CY = 18, 16
DISC_R = 6

# Eight uniform 3 px spokes (4 axis, 4 diagonal). Every ray sits one px clear
# of the body outline (own outline, then a transparent pixel, then the body
# outline), so all eight keep the same 1 px transparent gap.
RAYS = {
    "N": [(18, y) for y in (4, 5, 6)],
    "S": [(18, y) for y in (26, 27, 28)],
    "W": [(x, 16) for x in (6, 7, 8)],
    "E": [(x, 16) for x in (28, 29, 30)],
    "NE": [(24, 10), (25, 9), (26, 8)],
    "NW": [(12, 10), (11, 9), (10, 8)],
    "SE": [(24, 22), (25, 23), (26, 24)],
    "SW": [(12, 22), (11, 23), (10, 24)],
}


def in_disc(x, y, cx=CX, cy=CY, r=DISC_R):
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def icon_clear() -> Image.Image:
    ray_px = [p for ray in RAYS.values() for p in ray]

    def body(x, y):
        return in_disc(x, y)

    def rays(x, y):
        return (x, y) in ray_px

    def sun_color(x, y):
        if (x - CX) + (y - CY) < -4:
            return SUN_HI
        if (x - CX) + (y - CY) > 5:
            return SUN_LO
        return SUN

    return compose(
        [
            # one outline pass over body+rays so the rays are outlined too
            outline_shape(lambda x, y: body(x, y) or rays(x, y)),
            fill_shape(rays, lambda x, y: SUN),
            fill_shape(body, sun_color),
        ]
    )


# --- cloud shapes ----------------------------------------------------------

# Hand-authored cloud silhouette (verified on the pixel grid, no circle
# unions): smooth rounded puffs, flat bottom at y=19, x 5..30.
# Fill rows are inclusive x-ranges; y=8 keeps a 2 px notch (x 15..16)
# between the left puff (apex y=8) and the tall right puff (apex y=4).
CLOUD_ROWS = {
    4: ((21, 26),),
    5: ((19, 28),),
    6: ((18, 29),),
    7: ((17, 30),),
    8: ((9, 14), (17, 30)),
    9: ((7, 30),),
    10: ((6, 30),),
    11: ((5, 30),),
    12: ((5, 30),),
    13: ((5, 30),),
    14: ((5, 30),),
    15: ((5, 30),),
    16: ((5, 30),),
    17: ((5, 30),),
    18: ((5, 30),),
    19: ((5, 30),),
}


def _cloud_mask(x, y):
    return any(x0 <= x <= x1 for x0, x1 in CLOUD_ROWS.get(y, ()))


def _cloud_color(x, y):
    if y >= 17:
        return CLOUD_LO
    if (x - 22) ** 2 + (y - 7) ** 2 <= 25 or (x - 11) ** 2 + (y - 10) ** 2 <= 16:
        return CLOUD_HI
    return CLOUD


def cloud_layers(dy=0):
    """Outline+fill for the cloud, translated DOWN by `dy` px (dy>=0 keeps it
    inside the canvas; mask samples at y-dy so the shape never clips at y=0)."""
    def m(x, y):
        return _cloud_mask(x, y - dy)

    def c(x, y):
        return _cloud_color(x, y - dy)

    return [outline_shape(m), fill_shape(m, c)]


def icon_overcast() -> Image.Image:
    # cloud alone (fill y 4..19), shifted down to sit centred in the 32 px
    # canvas (fill y 8..23, outline y 7..24)
    return compose(cloud_layers(dy=4))


def icon_rain() -> Image.Image:
    layers = cloud_layers(dy=0)  # cloud fill y 4..19, bottom outline y=20

    # three slim streaks (2 px fill, y 23..26, all sharing top y=23) with a
    # transparent row (y=21) plus their own outline (y=22) below the cloud's
    # bottom outline, so no drop connects to the cloud outline
    for cx0 in (9, 17, 25):
        def streak(x, y, cx0=cx0):
            return 23 <= y <= 26 and cx0 <= x <= cx0 + 1

        layers.append(outline_shape(streak))
        # highlight on top, darker blue below (lighter = leading edge)
        layers.append(
            fill_shape(streak, lambda x, y: RAIN_HI if y <= 24 else RAIN)
        )
    return compose(layers)


def icon_snow() -> Image.Image:
    layers = cloud_layers(dy=0)  # cloud fill y 4..19, bottom outline y=20

    # three small plus-shaped flakes below the cloud, all sharing top y=25
    # (outline from y=24, so the cloud outline never touches a flake)
    for fx, fy in ((9, 26), (18, 26), (27, 26)):
        def flake(x, y, fx=fx, fy=fy):
            return (x == fx and abs(y - fy) <= 1) or (y == fy and abs(x - fx) <= 1)

        layers.append(outline_shape(flake))
        layers.append(fill_shape(flake, lambda x, y: SNOW))
    return compose(layers)


def icon_fog() -> Image.Image:
    # three 3 px-tall mist bars with stepped (rounded) ends built into the
    # mask so the 1 px outline follows the rounding instead of boxing it
    bars = [
        (7, 6, 28),    # x0, y0, x1  (rows y0..y0+2)
        (4, 14, 30),
        (9, 22, 25),
    ]

    def rounded(x, y, x0, y0, x1):
        if not (y0 <= y <= y0 + 2 and x0 <= x <= x1):
            return False
        if (y == y0 or y == y0 + 2) and (x == x0 or x == x1):
            return False  # clipped corners -> stepped, rounded ends
        return True

    def m(x, y):
        return any(rounded(x, y, x0, y0, x1) for x0, y0, x1 in bars)

    def c(x, y):
        for x0, y0, x1 in bars:
            if rounded(x, y, x0, y0, x1):
                return CLOUD_HI if y == y0 else CLOUD
        return CLOUD

    return compose([outline_shape(m), fill_shape(m, c)])


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    icons = {
        "icon_weather_clear.png": icon_clear(),
        "icon_weather_overcast.png": icon_overcast(),
        "icon_weather_rain.png": icon_rain(),
        "icon_weather_snow.png": icon_snow(),
        "icon_weather_fog.png": icon_fog(),
    }
    for name, img in icons.items():
        path = os.path.normpath(os.path.join(OUT_DIR, name))
        img.save(path)
        print("wrote", path, img.size)


if __name__ == "__main__":
    main()
