"""Draw original, deterministic RGBA pixel art. Run from any directory."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
import math

import foundry_art
import hostile_art
import rook_art

ASSETS = Path(__file__).resolve().parents[2] / "assets"
INK, RUBBER, STEEL = "#09101a", "#192431", "#394b58"
PALETTES = {
    "rook": ("#82523b", "#c9864f", "#f0c484", "#69efe0"),
    "rivet": ("#603246", "#af4962", "#ee8792", "#ffbf91"),
    "sentry": ("#374667", "#646997", "#aba9e0", "#ff8197"),
    "bulwark": ("#65573b", "#99804d", "#dbb977", "#ff8a61"),
    "kite": ("#345066", "#628d9c", "#adbbba", "#ffd47c"),
    "warden": ("#583042", "#90495b", "#c87879", "#ff714f"),
}


def save(im, name):
    path = ASSETS / (name + ".png")
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, optimize=True)


def canvas(w, h):
    im = Image.new("RGBA", (w, h))
    return im, ImageDraw.Draw(im)


def plate(d, points, base, light):
    d.polygon(points, fill=base, outline=INK)
    start, end = points[:2]
    d.line([(start[0] + 1, start[1] + 1), (end[0] - 1, end[1] + 1)], fill=light)


def part_art():
    for name, (dark, mid, light, glow) in PALETTES.items():
        im, d = canvas(24, 18)
        plate(d, [(5, 2), (16, 2), (22, 7), (22, 13), (17, 16), (5, 16), (1, 11), (1, 6)], mid, light)
        d.polygon([(16, 8), (21, 8), (21, 13), (16, 15), (6, 15), (4, 11)], fill=dark)
        d.polygon([(7, 6), (20, 6), (22, 8), (17, 11), (7, 10)], fill=INK)
        d.line((9, 8, 19, 8), fill=glow, width=2)
        d.rectangle((3, 7, 5, 12), fill=STEEL)
        d.point((11, 8), fill="#f3fff5")
        if name in ("rivet", "warden"):
            d.polygon([(3, 5), (3, 0), (8, 2), (10, 5)], fill=light, outline=INK)
        save(im, f"parts/{name}_head")

        im, d = canvas(32, 28)
        plate(d, [(6, 3), (23, 3), (30, 8), (30, 17), (24, 24), (20, 26), (8, 26), (1, 19), (1, 9)], mid, light)
        d.polygon([(4, 14), (11, 13), (17, 20), (26, 15), (28, 18), (22, 24), (9, 24), (4, 20)], fill=dark)
        d.polygon([(10, 8), (25, 7), (27, 10), (24, 15), (17, 18), (11, 14)], fill=INK)
        d.polygon([(14, 9), (23, 9), (24, 11), (21, 14), (15, 14)], fill=STEEL)
        d.line((15, 11, 22, 11), fill=glow, width=2)
        for y in (17, 20, 23):
            d.line((6, y, 10, y + 1), fill=RUBBER)
        for pt in [(5, 8), (27, 12), (12, 22), (23, 19)]:
            d.point(pt, fill=light)
        if name in ("warden", "bulwark"):
            d.line((2, 12, 7, 7, 12, 7), fill=light, width=2)
            d.rectangle((20, 19, 24, 20), fill=light)
        save(im, f"parts/{name}_core")

        im, d = canvas(17, 24)
        d.ellipse((2, 9, 13, 21), fill=RUBBER, outline=INK)
        plate(d, [(4, 2), (12, 2), (15, 6), (14, 12), (9, 15), (3, 12), (1, 7)], mid, light)
        plate(d, [(5, 14), (12, 13), (16, 17), (15, 21), (11, 23), (5, 21), (3, 18)], STEEL, light)
        d.line((6, 9, 11, 9), fill=dark, width=2)
        d.point((12, 16), fill=glow)
        save(im, f"parts/{name}_arm")

        im, d = canvas(20, 27)
        d.ellipse((2, 0, 13, 13), fill=STEEL, outline=INK)
        d.line((5, 8, 4, 21), fill=RUBBER, width=6)
        plate(d, [(6, 4), (13, 4), (16, 8), (15, 15), (11, 19), (5, 17), (3, 10)], mid, light)
        d.polygon([(8, 13), (14, 11), (14, 15), (10, 17), (6, 16)], fill=dark)
        plate(d, [(5, 19), (11, 19), (15, 21), (19, 23), (19, 26), (2, 26), (1, 23)], STEEL, light)
        d.line((3, 25, 17, 25), fill=RUBBER)
        d.point((10, 10), fill=glow)
        save(im, f"parts/{name}_leg")

        im, d = canvas(20, 23)
        plate(d, [(4, 2), (12, 2), (17, 7), (15, 17), (11, 21), (3, 21), (1, 15), (1, 7)], STEEL, light)
        d.rectangle((1, 8, 5, 18), fill=INK)
        for y in (9, 12, 15):
            d.line((2, y, 5, y), fill=glow)
        d.polygon([(9, 5), (14, 7), (12, 16), (8, 19), (6, 14)], fill=dark)
        save(im, f"parts/{name}_booster")

        im, d = canvas(22, 15)
        plate(d, [(5, 2), (16, 2), (21, 6), (20, 10), (15, 13), (4, 13), (1, 9), (1, 6)], mid, light)
        d.rectangle((4, 7, 17, 9), fill=dark)
        d.line((16, 6, 19, 6), fill=glow)
        save(im, f"parts/{name}_shoulder")

    for name, glow in [("pulse", "#6df6e2"), ("blade", "#82f6ff"), ("cannon", "#ffb76c")]:
        im, d = canvas(34, 16)
        if name == "blade":
            d.polygon([(7, 12), (9, 6), (30, 2), (33, 4), (29, 8), (12, 13)], fill="#287b9a", outline=INK)
            d.line((11, 10, 29, 4, 32, 4), fill=glow, width=2)
            d.line((13, 9, 30, 4), fill="#e0fffd")
            plate(d, [(1, 7), (8, 7), (12, 10), (8, 14), (1, 14)], STEEL, "#92b6b7")
        else:
            nose = 32 if name == "cannon" else 26
            plate(d, [(3, 3), (nose, 3), (33, 5), (33, 10), (nose, 12), (10, 12), (6, 15), (3, 14), (0, 9)], STEEL, "#a2bab9")
            d.rectangle((31, 5, 32, 9), fill=glow)
            d.line((10, 8, 27, 8), fill=INK, width=3)
            for x in ([13, 18, 23] if name == "cannon" else [15, 18]):
                d.line((x, 7, x, 9), fill=glow)
            if name == "cannon":
                d.rectangle((7, 3, 10, 11), fill="#a6784f")
                d.rectangle((25, 4, 29, 10), fill="#82543a")
        save(im, f"parts/{name}")
        badge, b = canvas(48, 28)
        outline = [(4, 0), (43, 0), (47, 4), (47, 22), (42, 27), (0, 27), (0, 4)]
        b.polygon(outline, fill="#1a2a36", outline="#516b76")
        b.line((2, 24, 14, 24), fill=glow)
        badge.alpha_composite(im, (7, 5))
        save(badge, f"ui/{name}")


def backgrounds():
    rng = Random(714)
    im, d = canvas(640, 360)
    for y in range(360):
        d.line((0, y, 640, y), fill=(15 + y // 23, 25 + y // 16, 39 + y // 13))
    for i in range(58):
        x, y = rng.randrange(640), rng.randrange(144)
        d.point((x, y), fill=rng.choice(["#4b6273", "#719498", "#a5a38a"]))
    d.ellipse((481, 39, 546, 104), fill="#b1a48a")
    d.ellipse((498, 32, 553, 94), fill="#142030")
    for i in range(30):
        x, y = rng.randrange(640), rng.randrange(104, 209)
        d.line((x, y, x + rng.randrange(10, 125), y), fill="#293d4c")
    save(im, "backgrounds/sky")
    im, d = canvas(640, 360)
    for palette, horizon in [("#223544", 199), ("#192b38", 234), ("#142431", 268)]:
        x = -18
        while x < 640:
            w = rng.randrange(14, 46)
            y = horizon - rng.randrange(8, 84)
            d.polygon([(x, 359), (x, y + 6), (x + 5, y + 6), (x + 6, y),
                       (x + w - 8, y), (x + w, y + 14), (x + w, 359)], fill=palette)
            if rng.random() < .5:
                d.line((x + w // 2, y, x + w // 2, y - 13), fill=palette)
            for _ in range(6):
                px, py = x + rng.randrange(w), y + rng.randrange(13, 76)
                d.line((px, py, px + 2, py), fill=rng.choice([palette, "#485662", "#685850"]))
            x += w + rng.randrange(3, 12)
    save(im, "backgrounds/city")
    im, d = canvas(640, 360)
    for x in (65, 281, 541):
        d.polygon([(x, 289), (x + 14, 202), (x + 105, 156), (x + 105, 163), (x + 23, 209),
                   (x + 18, 289)], fill="#101e29")
        d.line((x + 15, 201, x + 104, 157), fill="#344651")
        d.line((x + 103, 162, x + 103, 190), fill="#53616a")
        d.rectangle((x + 98, 191, x + 107, 195), fill="#a0784f")
        for y in range(224, 283, 10):
            d.line((x + 10, y, x + 31, y + 2), fill="#263644")
    for x, y, w in [(0, 253, 103), (110, 269, 99), (238, 242, 74),
                    (343, 251, 115), (469, 228, 45), (522, 267, 118)]:
        d.polygon([(x, 359), (x, y + 10), (x + 12, y), (x + w - 7, y),
                   (x + w, y + 7), (x + w, 359)], fill="#14232e")
        d.line((x + 10, y + 1, x + w - 7, y + 1), fill="#34434a")
        for px in range(x + 10, x + w - 8, 9):
            d.rectangle((px, y + 14, px + 3, y + 27), fill=rng.choice(
                ["#223745", "#324451", "#4c4740"]))
    save(im, "backgrounds/works")

    im, d = canvas(640, 360)
    for y in range(360):
        d.line((0, y, 640, y), fill=(12 + y // 33, 21 + y // 24, 29 + y // 17))
    d.polygon([(334, 293), (334, 99), (396, 39), (554, 39), (615, 101), (615, 293)], fill="#283f48", outline="#4a6269", width=2)
    d.polygon([(346, 289), (346, 105), (400, 51), (548, 51), (601, 106), (601, 289)], fill="#182932", outline="#101923", width=2)
    for i in range(12):
        y = 66 + i * 18
        left = max(348, 401 - (y - 52))
        right = min(598, 548 + (y - 52))
        d.line((left, y, right, y), fill="#263c46")
        for x in range(left + 9, right, 27):
            d.line((x, y + 1, x, y + 13), fill="#1e323b")
    for x in (333, 595):
        d.rectangle((x, 106, x + 18, 284), fill="#283b43", outline="#0b121c")
        d.line((x + 4, 120, x + 4, 280), fill="#688084")
        for y in range(132, 266, 25):
            d.rectangle((x + 9, y, x + 13, y + 9), fill="#987051")
    for y in (16, 25, 31, 309):
        d.line((0, y, 640, y), fill="#2b4149")
    for y in (288, 297, 311, 328, 348):
        d.line((0, y, 640, y), fill="#3a5058")
    for x in range(-160, 880, 57):
        d.line((471 + int((x - 471) * .37), 285, x, 360), fill="#30464e")
    d.ellipse((362, 259, 586, 312), fill="#101d28", outline="#577078", width=2)
    d.ellipse((377, 265, 571, 304), outline="#3f5a62", width=1)
    d.ellipse((406, 268, 541, 297), outline="#a16e4e", width=1)
    for x in range(386, 565, 17):
        d.line((x, 293, x + 5, 293), fill="#c99a66")
    for x in (366, 567):
        d.rectangle((x, 110, x + 12, 166), fill="#0f1d27", outline="#425760")
        d.line((x + 4, 118, x + 4, 154), fill="#5ea7a1", width=2)
    d.line((409, 64, 542, 64), fill="#9a7658", width=2)
    for x in range(384, 565, 9):
        d.line((x, 319, x + 5, 316), fill="#6f5949", width=2)
    save(im, "backgrounds/hangar")


def tiles_and_effects():
    rng = Random(2108)
    im, d = canvas(64, 16)
    for x in range(0, 64, 16):
        d.rectangle((x, 0, x + 15, 15), fill="#2b3a48")
        d.line((x, 0, x + 15, 0), fill="#78898a")
        d.line((x, 2, x + 15, 2), fill="#52626c")
        d.line((x + 1, 6, x + 1, 15), fill="#18232e")
        d.line((x, 15, x + 15, 15), fill="#101823")
        d.point((x + 13, 4), fill="#bd9467")
        for i in range(4):
            px, py = x + rng.randrange(3, 13), rng.randrange(5, 14)
            d.line((px, py, px + rng.randrange(1, 3), py), fill="#41515a")
    for x in range(33, 48, 5):
        d.line((x, 4, x - 3, 7), fill="#b18353", width=2)
    for x in range(50, 63, 4):
        d.rectangle((x, 7, x + 1, 13), fill="#101823")
    save(im, "tiles/deck")
    im, d = canvas(128, 32)
    for f in range(4):
        x, r = f * 32 + 16, 4 + f * 3
        for j in range(9):
            a = j * math.tau / 9 + f * .21
            dx, dy = math.cos(a), math.sin(a)
            d.line((x + int(dx * r / 2), 16 + int(dy * r / 2), x + int(dx * r), 16 + int(dy * r)),
                   fill=["#fff6a2", "#ffc776", "#e88857", "#9c5a49"][f], width=2 if f < 2 else 1)
        if f < 3:
            d.polygon([(x - r, 16), (x, 15 - r // 2), (x + r, 16), (x, 17 + r // 2)],
                      fill=["#f8fff0", "#ffe5af", "#b97355"][f])
    save(im, "effects/burst")
    for name, tint in [("pulse", "#6bf9df"), ("cannon", "#ffb365"), ("enemy", "#ff7883"), ("warning", "#fe8a68")]:
        im, d = canvas(22, 12)
        d.polygon([(1, 6), (6, 4), (16, 3), (21, 6), (16, 8), (6, 8)], fill=tint, outline=INK)
        d.line((9, 5, 18, 5), fill="#fff6d1")
        save(im, f"effects/{name}")
    im, d = canvas(20, 17)
    d.polygon([(2, 8), (5, 3), (16, 3), (19, 7), (17, 14), (3, 14)], fill="#304d51", outline="#0b141d")
    d.line((4, 6, 16, 6), fill="#63e3bf", width=2)
    d.line((7, 11, 12, 11), fill="#d8f6a9")
    save(im, "effects/loot")


def extra_art():
    im, d = canvas(64, 64)
    d.polygon([(8, 1), (55, 1), (62, 8), (62, 55), (55, 62), (8, 62), (1, 55), (1, 8)],
              fill="#15242e", outline="#586f77", width=2)
    d.line((13, 8, 37, 8), fill="#f0ac70", width=2)
    head = Image.open(ASSETS / "parts/rook_head.png").resize((48, 36), Image.Resampling.NEAREST)
    im.alpha_composite(head, (8, 14))
    d.line((25, 54, 51, 54), fill="#69efe0", width=2)
    save(im, "ui/icon")

    dust, d = canvas(96, 20)
    for frame in range(4):
        ox = frame * 24
        for n, (cx, py) in enumerate([(4, 12), (10, 10), (16, 7), (21, 11), (13, 15)]):
            x = ox + cx
            y = py - frame
            r = max(1, 3 - frame // 2)
            d.polygon([(x-r, y+r), (x-r, y-1), (x, y-r),
                       (x+r, y), (x+r, y+r), (x-1, y+r+1)],
                      fill=[(125, 136, 128, 155), (107, 124, 126, 135), (81, 102, 112, 115), (63, 82, 94, 65)][frame])
            d.point((x, y-r), fill=(182, 162, 127, 136 - frame * 26))
    save(dust, "effects/dust")

    thrust, d = canvas(128, 14)
    for frame in range(4):
        ox = frame * 32
        reach = (24, 30, 27, 22)[frame]
        d.polygon([(ox, 3), (ox + 7, 1), (ox + reach, 6), (ox + 11, 12), (ox, 10)],
                  fill=(40, 144, 155, 185))
        d.polygon([(ox, 4), (ox + 9, 3), (ox + reach - 4, 6), (ox + 9, 10), (ox, 9)],
                  fill=(81, 232, 210, 202))
        d.line((ox + 1, 6, ox + reach // 2, 6), fill="#edfff5", width=2)
        d.point((ox + 30, 6 + frame % 2), fill="#4da9ae")
    save(thrust, "effects/thrust")


if __name__ == "__main__":
    part_art()
    rook_art.build(ASSETS / "parts")
    hostile_art.build(ASSETS / "parts")
    backgrounds()
    foundry_art.build(ASSETS)
    tiles_and_effects()
    extra_art()
