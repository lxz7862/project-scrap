#!/usr/bin/env python3
"""Draw the articulated M2 fleet directly on its final world-pixel grids.

Run with .local/art/bin/python, then run sprite_assets/job.py prepare and apply
on art_work/expansion/v003_m2/job.json. The JSON layout uses PNG coordinates
(including padding) for pivots and anatomical, unit-length offsets for the rig.
"""
import json
import math
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / "art_work/expansion/v003_m2"
DEST = ROOT / "assets/variants/hd1x/v001"

INK, JOINT, STEEL, GREY, SILVER, WHITE = (
    "#131c24", "#293946", "#47576b", "#708299", "#a1b1bc", "#d5dee8"
)
TEAL, ICE, ICE_LIT = "#298faa", "#7aebf3", "#b8fffb"
AMBER, GOLD = "#e3a334", "#ffe89a"
RED, ROSE = "#cc5364", "#ffad86"

# Shadow, face, lit plane and specular edge. All inks are in the project palette.
RAMPS = {
    "ochre": ("#72531f", "#ba7c2e", "#e3a334", "#f9cc85"),
    "rust": ("#442a39", "#a33b53", "#cc5364", "#e97977"),
    "indigo": ("#2c2f50", "#525782", "#7976a4", "#a2a2be"),
    "brass": ("#474236", "#706442", "#b4a268", "#f9cc85"),
    "navy": ("#293447", "#3c5170", "#496a93", "#9fbfd7"),
    "ash": ("#293946", "#47576b", "#708299", "#a1b1bc"),
    "olive": ("#474236", "#676b3f", "#94975c", "#b4a268"),
    "ice": ("#3c5170", "#769ac0", "#9fbfd7", "#c7e5ef"),
    "pearl": ("#40436c", "#7976a4", "#a2a2be", "#f4f3e9"),
    "cerulean": ("#293447", "#496a93", "#769ac0", "#c7e5ef"),
}


@dataclass(frozen=True)
class Frame:
    name: str
    height: int
    paint: str
    optics: tuple
    build: float  # Lateral mass. Height and IK chain lengths are independent.
    head: str
    shoulder: str
    pack: str
    gun: str

    @property
    def u(self):
        return self.height / 68


FRAMES = (
    Frame("rook_hd", 68, "ochre", (TEAL, ICE, ICE_LIT), 1.0, "rook", "badge", "turbine", ""),
    Frame("rivet", 47, "rust", (RED, ROSE, GOLD), .94, "pick", "spike", "riveter", "cleaver"),
    Frame("sentry", 50, "indigo", (RED, ROSE, WHITE), .93, "scope", "dish", "antenna", "rail"),
    Frame("bulwark", 64, "brass", ("#ba7c2e", GOLD, WHITE), 1.22, "bunker", "bastion", "bunker", "bore"),
    Frame("kite", 39, "cerulean", (TEAL, ICE, ICE_LIT), .91, "bird", "vane", "swept", "needle"),
    Frame("stalker", 49, "ash", (RED, "#e97977", ROSE), .81, "knife", "spike", "scythe", "talon"),
    Frame("mortar", 59, "olive", ("#ba7c2e", AMBER, GOLD), 1.12, "mask", "rack", "tubes", "mortar"),
    Frame("wasp", 34, "ochre", (TEAL, ICE, ICE_LIT), 1.02, "insect", "vane", "insect", "stinger"),
    Frame("aegis_guard", 62, "navy", (TEAL, ICE, ICE_LIT), 1.13, "knight", "shield", "shield", "gauntlet"),
    Frame("warden", 118, "rust", ("#a33b53", "#e97977", GOLD), 1.15, "crown", "furnace", "chimney", "siege"),
    Frame("valkyrie", 96, "ice", (TEAL, ICE, ICE_LIT), .94, "bird", "vane", "feathers", "lance"),
    Frame("helios", 110, "cerulean", (TEAL, ICE, ICE_LIT), 1.15, "reactor", "cryo", "reactor", "cryo"),
    Frame("dreadnought", 116, "ash", ("#ba7c2e", AMBER, GOLD), 1.23, "engine", "cowcatcher", "engine", "locomotive"),
    Frame("seraph", 108, "pearl", ("#ba7c2e", "#fbd05d", GOLD), .94, "diadem", "reliquary", "astral", "spear"),
)


class Canvas:
    """Map design landmarks to final native pixels before any raster operations."""

    def __init__(self, width, height, frame):
        self.w, self.h = max(5, round(width)), max(5, round(height))
        self.im = Image.new("RGBA", (self.w, self.h))
        self.d = ImageDraw.Draw(self.im)
        self.dark, self.base, self.light, self.edge = RAMPS[frame.paint]
        self.low, self.glow, self.hot = frame.optics

    def xy(self, x, y):
        return (round((self.w - 1) * x / 100), round((self.h - 1) * y / 100))

    def poly(self, fill, *points, outline=True):
        self.d.polygon([self.xy(*p) for p in points], fill, INK if outline else None)

    def line(self, fill, *points, width=1):
        self.d.line([self.xy(*p) for p in points], fill, width)

    def rect(self, fill, x0, y0, x1, y1, outline=False):
        self.d.rectangle((self.xy(x0, y0), self.xy(x1, y1)), fill, INK if outline else None)

    def oval(self, fill, x0, y0, x1, y1, rim=INK):
        self.d.ellipse((self.xy(x0, y0), self.xy(x1, y1)), fill, rim)

    def lamp(self, x0, y0, x1, y1):
        self.line(self.low, (x0, y0), (x1, y1), width=3 if self.w >= 28 else 1)
        self.line(self.glow, (x0, y0), (x1, y1))
        self.line(self.hot, ((x0 + 2*x1)/3, (y0 + 2*y1)/3), (x1, y1))

    def screw(self, x, y):
        px, py = self.xy(x, y)
        if self.w >= 21:
            self.d.line((px, py, px + 1, py + 1), INK)
        self.d.point((px, py), self.edge)

    def vents(self, x0, y0, x1, y1, count):
        """Slotted horizontal louvers spaced at least two native pixels apart."""
        a, b = self.xy(x0, y0), self.xy(x1, y1)
        n = min(count, (b[1] - a[1]) // 2 + 1)
        for i in range(n):
            y = round(a[1] + (b[1]-a[1])*i/max(1, n-1))
            self.d.line((a[0], y+1, b[0], y), INK)
            if self.w > 30 and i % 2 == 0:
                self.d.point((a[0]+1, y), GREY)

    def finish(self, pivot):
        # One orthogonally connected outline, including isolated tabs and tips.
        im = ImageOps.expand(self.im, 2, (0, 0, 0, 0))
        alpha = im.getchannel("A")
        inside = alpha
        for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, -1)):
            inside = ImageChops.darker(inside, ImageChops.offset(alpha, dx, dy))
        im.paste(INK, mask=ImageChops.subtract(alpha, inside))
        return im, [pivot[0]+2, pivot[1]+2]


def head(f):
    widths = {"scope": 25, "bird": 25, "knife": 25, "reactor": 21, "engine": 24}
    c = Canvas(widths.get(f.head, 21)*f.u*f.build, 16*f.u, f)
    form = f.head
    shapes = {
        "rook": [(3, 47), (18, 23), (54, 12), (80, 20), (94, 45), (99, 65), (74, 94), (30, 96), (9, 80)],
        "pick": [(0, 20), (35, 32), (68, 24), (90, 43), (99, 60), (83, 90), (30, 96), (11, 72)],
        "scope": [(3, 42), (19, 26), (53, 26), (69, 41), (96, 39), (100, 72), (75, 75), (62, 92), (16, 91), (4, 73)],
        "bunker": [(0, 47), (18, 20), (70, 15), (97, 32), (98, 75), (75, 93), (16, 88), (1, 74)],
        "bird": [(0, 4), (35, 25), (70, 26), (98, 48), (79, 74), (62, 96), (28, 84), (10, 62)],
        "knife": [(1, 7), (53, 29), (75, 33), (96, 54), (56, 95), (28, 84), (37, 56)],
        "mask": [(0, 36), (21, 15), (72, 13), (90, 34), (99, 65), (85, 94), (36, 95), (6, 74)],
        "insect": [(3, 34), (29, 17), (73, 22), (100, 52), (82, 83), (50, 94), (12, 75)],
        "knight": [(0, 43), (18, 17), (55, 9), (83, 30), (98, 51), (80, 82), (64, 100), (27, 83), (9, 68)],
        "crown": [(0, 47), (9, 39), (12, 2), (32, 25), (47, 21), (69, 24), (81, 0), (86, 28), (99, 50), (92, 77), (62, 100), (23, 87), (7, 65)],
        "reactor": [(2, 31), (22, 13), (79, 14), (97, 34), (96, 73), (82, 90), (50, 96), (15, 84), (2, 66)],
        "engine": [(0, 46), (13, 23), (27, 23), (31, 12), (79, 11), (86, 29), (98, 44), (98, 79), (74, 90), (27, 95), (1, 75)],
        "diadem": [(0, 0), (37, 36), (52, 31), (64, 20), (75, 0), (78, 36), (98, 50), (75, 68), (62, 100), (44, 79), (25, 61)],
    }
    c.poly(c.base, *shapes[form])
    c.poly(c.light, (13, 45), (28, 27), (61, 24), (79, 31), (86, 40), (56, 42), (28, 54), outline=False)
    c.line(c.edge, (24, 34), (40, 27), (62, 27))
    if form in ("reactor", "scope", "insect", "engine"):
        c.oval(JOINT, 43, 35, 94, 80)
        c.oval(c.low, 53, 41, 87, 73)
        c.oval(c.glow, 58, 46, 80, 68, rim=None)
        c.line(c.hot, (62, 48), (70, 47))
        if form == "engine":
            c.rect(STEEL, 9, 49, 37, 77, True)
            c.vents(13, 49, 30, 70, 4)
        else:
            c.vents(12, 54, 34, 75, 3)
    else:
        c.poly(JOINT, (26, 54), (84, 40), (93, 48), (83, 62), (50, 72), (32, 65))
        c.lamp(50, 57, 84, 48)
        c.line(c.dark, (36, 72), (55, 83), (72, 72))
        if form in ("diadem", "bird", "crown"):
            c.line(c.edge, (9, 22), (28, 39))
    if form in ("rook", "scope", "mask"):
        c.line(INK, (17, 54), (14, 5), (11, 0), width=max(1, round(f.u*2)))
        c.line(c.edge, (15, 31), (14, 7))
    if c.w > 25:
        c.line(JOINT, (22, 58), (20, 71), (29, 79))
        c.screw(27, 49)
        c.line(SILVER, (58, 87), (70, 79))
    return c.finish(c.xy(49, 56))


def core(f):
    c = Canvas(30*f.u*f.build, 28*f.u, f)
    angular = f.shoulder in ("vane", "spike", "reliquary")
    c.poly(JOINT, (2, 26), (14, 10), (43, 2), (77, 6), (97, 23),
           (99, 52), (80, 78), (66, 96), (31, 99), (8, 78), (0, 50))
    c.poly(c.base, (2, 27), (29, 8), (65, 6), (90, 17), (98, 35), (82, 57), (60, 77), (32, 77), (13, 63))
    c.poly(c.light, (6, 27), (31, 12), (63, 10), (81, 16), (64, 26), (41, 30), (21, 41), outline=False)
    c.line(c.edge, (12, 26), (32, 14), (52, 12))
    c.poly(c.dark, (7, 42), (23, 37), (44, 40), (47, 61), (30, 70), (13, 58))
    c.vents(16, 44, 30, 55, 3)
    if f.pack in ("reactor", "chimney", "engine", "turbine"):
        c.oval(INK, 45, 21, 91, 69)
        c.oval(c.edge, 49, 25, 87, 65, rim=STEEL)
        c.oval(JOINT, 54, 29, 84, 61)
        c.oval(c.low, 60, 35, 78, 55)
        c.oval(c.glow, 64, 39, 76, 51, rim=None)
        c.line(c.hot, (66, 40), (72, 41))
    elif angular:
        c.poly(c.dark, (37, 36), (75, 20), (96, 26), (82, 44), (54, 66), (44, 59))
        c.lamp(51, 51, 81, 32)
        c.line(c.light, (55, 64), (81, 47))
    else:
        c.poly(JOINT, (40, 32), (79, 21), (92, 27), (85, 54), (57, 65), (40, 55))
        c.vents(50, 35, 81, 51, 3)
        c.lamp(57, 58, 77, 51)
    c.poly(c.dark, (19, 69), (34, 72), (56, 83), (79, 66), (70, 85), (56, 95), (36, 91))
    c.line(GREY, (25, 78), (40, 88), (54, 89))
    c.screw(15, 33)
    c.screw(89, 33)
    if c.w >= 37:
        c.line(c.dark, (29, 16), (36, 27), (41, 29))
        c.line(c.edge, (70, 11), (83, 16))
        c.line(STEEL, (12, 65), (18, 72))
        for x in (25, 32, 39):
            c.line(SILVER, (x, 70), (x+3, 74))
    return c.finish(c.xy(50, 50))


def pelvis(f):
    c = Canvas(24*f.u*f.build, 13*f.u, f)
    c.poly(JOINT, (0, 35), (17, 5), (71, 1), (94, 16), (100, 54), (87, 95), (61, 83), (48, 98), (31, 84), (6, 90))
    c.poly(c.base, (4, 35), (19, 15), (80, 13), (93, 28), (75, 50), (23, 60))
    c.line(c.edge, (17, 31), (30, 21), (58, 19))
    c.poly(c.dark, (31, 50), (56, 41), (72, 51), (58, 88), (42, 83))
    c.line(c.light, (39, 57), (57, 52))
    c.screw(17, 67)
    return c.finish(c.xy(50, 46))


def arm(f):
    wrist = {"dreadnought": 32, "seraph": 27}.get(f.name, round(16*f.u))
    c = Canvas(15*f.u*f.build, wrist+9*f.u, f)
    c.poly(STEEL, (27, 0), (68, 1), (87, 11), (89, 31), (68, 49), (87, 57), (96, 77),
           (77, 92), (64, 100), (32, 96), (16, 85), (21, 63), (31, 52), (8, 37), (5, 19))
    c.oval(JOINT, 15, 4, 78, 34)
    c.poly(c.base, (9, 17), (28, 6), (70, 9), (83, 19), (72, 39), (46, 50), (20, 37))
    c.line(c.light, (18, 20), (37, 12), (65, 14))
    c.line(c.dark, (21, 31), (41, 39), (62, 33))
    c.oval(JOINT, 28, 42, 74, 60)
    c.line(SILVER, (39, 50), (55, 47))
    c.poly(c.base, (24, 63), (55, 55), (80, 58), (94, 74), (76, 85), (29, 84))
    c.line(c.edge, (32, 66), (56, 60), (71, 61))
    c.rect(JOINT, 32, 82, 76, 94, True)
    c.line(GREY, (44, 87), (64, 86))
    c.screw(76, 73)
    return c.finish((round(c.w*.48), round(3*f.u)))


def leg(f):
    c = Canvas(15*f.u*f.build, 20*f.u+1, f)
    c.poly(JOINT, (23, 0), (65, 0), (92, 12), (98, 39), (74, 69), (69, 89), (47, 100), (17, 93), (4, 72), (7, 39))
    c.oval(STEEL, 20, 3, 71, 32)
    c.poly(c.base, (9, 28), (26, 12), (61, 9), (87, 21), (87, 44), (63, 67), (26, 77), (11, 62))
    c.poly(c.light, (20, 29), (32, 18), (64, 14), (76, 21), (59, 32), (36, 36), outline=False)
    c.line(c.edge, (25, 26), (40, 18), (60, 17))
    c.line(c.dark, (22, 46), (28, 65), (40, 61))
    if c.w > 22:
        c.vents(56, 37, 71, 49, 3)
        c.screw(22, 37)
    c.oval(STEEL, 19, 71, 68, 94)
    c.line(GREY, (33, 78), (49, 77))
    return c.finish((round(c.w*.44), round(2*f.u)))


def shin(f):
    sole = round(18*f.u)
    pivot_y = max(1, round(3*f.u)-1)
    c = Canvas(22*f.u*f.build, sole+pivot_y+1, f)
    c.poly(JOINT, (17, 9), (35, 0), (59, 2), (72, 17), (67, 61), (81, 72),
           (97, 80), (100, 92), (90, 100), (7, 100), (1, 88), (4, 73), (12, 63))
    c.poly(c.base, (16, 18), (35, 7), (55, 10), (65, 24), (57, 58), (45, 76), (13, 73), (12, 50))
    c.poly(c.light, (20, 20), (35, 12), (53, 15), (52, 27), (30, 40), (18, 46), outline=False)
    c.line(c.edge, (22, 21), (35, 15), (50, 16))
    c.line(c.dark, (27, 51), (46, 41), (43, 52), (29, 58))
    if c.w > 24:
        c.line(STEEL, (17, 44), (15, 63), (21, 68))
        c.screw(50, 29)
    c.poly(STEEL, (9, 76), (30, 70), (52, 75), (62, 69), (78, 77),
           (91, 80), (96, 86), (71, 88), (44, 84), (20, 88), (5, 85))
    c.line(SILVER, (56, 78), (67, 76), (82, 80))
    c.line(INK, (12, 94), (84, 94))
    if f.pack in ("engine", "bunker", "chimney") and c.w > 18:
        for x in (16, 33, 50, 67, 84):
            c.line(GREY, (x, 87), (x+4, 90))
    return c.finish((round(c.w*.37), pivot_y))


def shoulder(f):
    form = f.shoulder
    dims = {"bastion": (26, 19), "shield": (24, 27), "vane": (23, 16),
            "furnace": (24, 18), "cowcatcher": (26, 18), "reliquary": (22, 17)}
    w, h = dims.get(form, (23, 16))
    c = Canvas(w*f.build*f.u, h*f.u, f)
    if form in ("furnace", "cowcatcher"):
        c.dark, c.base, c.light, c.edge = RAMPS["brass"]
    if form in ("spike", "vane", "reliquary"):
        c.poly(c.base, (0, 4), (35, 12), (61, 16), (87, 36), (99, 56), (85, 71), (59, 73), (34, 95), (24, 69), (10, 56))
        c.poly(c.light, (10, 15), (30, 20), (61, 26), (85, 43), (56, 40), (33, 48), outline=False)
        c.line(c.edge, (16, 20), (53, 28), (69, 35))
        c.poly(c.dark, (20, 51), (49, 43), (77, 53), (66, 62), (34, 81))
        c.line(c.light, (33, 61), (51, 52))
        if form == "reliquary":
            c.oval("#72531f", 52, 31, 76, 58)
            c.oval(GOLD, 58, 38, 71, 51, rim=None)
    elif form == "dish":
        c.oval(c.dark, 1, 12, 98, 86)
        c.oval(c.base, 4, 10, 91, 71)
        c.line(c.edge, (12, 39), (32, 21), (60, 17))
        c.rect(JOINT, 30, 56, 75, 81, True)
        c.lamp(40, 63, 66, 61)
    elif form == "shield":
        c.poly(c.dark, (3, 21), (21, 6), (72, 2), (94, 18), (97, 48), (66, 85), (39, 100), (13, 73))
        c.poly(c.base, (9, 24), (25, 12), (71, 9), (87, 21), (85, 48), (61, 69), (40, 86), (18, 67))
        c.poly(c.light, (12, 24), (29, 14), (68, 13), (41, 32), (20, 52), outline=False)
        c.line(c.edge, (22, 22), (39, 15), (66, 12))
        c.poly(JOINT, (27, 43), (42, 48), (77, 25), (69, 43), (42, 67))
        c.lamp(43, 56, 69, 38)
        c.screw(27, 66)
        c.screw(73, 22)
    else:
        c.poly(c.dark, (0, 39), (10, 19), (29, 5), (65, 0), (86, 13),
               (98, 34), (98, 61), (80, 83), (37, 94), (11, 97), (2, 79))
        c.poly(c.base, (3, 40), (16, 20), (35, 9), (68, 6), (86, 19), (94, 33), (86, 58), (51, 63), (17, 78), (4, 71))
        c.poly(c.light, (8, 39), (19, 23), (42, 12), (65, 10), (77, 16), (60, 23), (40, 28), (19, 48), outline=False)
        c.line(c.edge, (15, 35), (27, 22), (49, 14), (61, 14))
        c.line(c.dark, (28, 56), (55, 43), (83, 40))
        c.line(c.light, (44, 66), (70, 58), (86, 57))
        if form in ("rack", "cryo"):
            for x in (31, 53, 75):
                c.oval(JOINT, x-7, 32, x+7, 51)
                c.line(c.glow, (x-1, 38), (x+3, 37))
        elif form in ("cowcatcher", "bastion", "furnace"):
            for x in (26, 40, 54):
                c.line(c.edge, (x, 75), (x+8, 64))
            if c.w >= 29:
                c.line(INK, (57, 12), (69, 25), (68, 37))
                c.line(c.light, (61, 12), (73, 25))
        else:
            c.rect(JOINT, 52, 40, 75, 51)
            c.lamp(56, 44, 70, 44)
        c.screw(10, 57)
        c.screw(86, 37)
    return c.finish(c.xy(56, 38))


def feather_pack(c, astral):
    # Individual vanes are painted back-to-front. Clear notches remain between tips.
    if astral:
        c.oval("#72531f", 43, 0, 99, 54)
        c.oval(c.light, 47, 4, 95, 49, rim=GOLD)
        c.oval((0, 0, 0, 0), 53, 11, 89, 43, rim=INK)
        c.line(GOLD, (56, 8), (70, 4), (78, 5))
        blades = [
            ((73, 43), (39, 13), (17, 7), (6, 0), (19, 22), (56, 48)),
            ((75, 44), (37, 30), (3, 22), (15, 42), (55, 56)),
            ((73, 45), (37, 40), (0, 39), (9, 54), (51, 63)),
            ((76, 42), (38, 48), (2, 61), (14, 68), (53, 66)),
            ((77, 43), (44, 54), (5, 83), (24, 81), (64, 65)),
            ((81, 41), (54, 58), (23, 99), (45, 89), (70, 65)),
        ]
    else:
        blades = [
            ((78, 48), (50, 24), (10, 1), (13, 15), (30, 31), (58, 48)),
            ((75, 51), (40, 34), (0, 20), (6, 35), (29, 47), (55, 56)),
            ((77, 51), (44, 44), (1, 39), (13, 51), (35, 61), (61, 63)),
            ((79, 50), (43, 53), (7, 62), (14, 68), (38, 72), (64, 63)),
            ((80, 50), (48, 61), (17, 84), (27, 86), (48, 78), (69, 66)),
            ((84, 48), (58, 64), (33, 100), (48, 92), (64, 77), (74, 66)),
        ]
    for index, points in enumerate(blades):
        c.poly(c.base if index % 2 == 0 else c.light, *points)
        root, mid, tip = points[:3]
        cx, cy = (root[0]+mid[0])//2, (root[1]+mid[1])//2
        c.line(c.edge, (tip[0]+3, tip[1]+3), (mid[0], mid[1]+3), (cx, cy+3))
        c.line(c.dark, (mid[0]+5, mid[1]+8), (cx+3, cy+8), root)
    c.poly(c.dark, (49, 34), (63, 27), (85, 37), (99, 48), (95, 61), (72, 63), (60, 55))
    c.poly(c.base, (51, 36), (63, 29), (84, 39), (86, 44), (70, 50), (60, 46))
    c.oval("#72531f", 66, 38, 93, 61)
    c.oval(JOINT, 70, 42, 89, 56, rim=GOLD)
    c.oval(c.glow, 76, 46, 84, 52, rim=None)
    c.line(c.edge, (58, 35), (64, 32), (75, 36))


def engine_pack(c):
    # Steam chest, cab glazing, paired exhaust stacks, and a visible four-axle bogie.
    c.poly(JOINT, (0, 46), (9, 34), (13, 11), (34, 10), (39, 28), (75, 28),
           (89, 36), (99, 44), (96, 82), (54, 98), (10, 95), (1, 78))
    for x in (49, 67):
        c.rect(STEEL, x, 7, x+9, 34, True)
        c.rect(c.dark, x-2, 2, x+11, 9, True)
        c.line(SILVER, (x+2, 12), (x+2, 24))
    c.poly("#706442", (3, 40), (11, 14), (33, 14), (40, 39), (36, 62), (3, 64))
    c.line("#dcad65", (7, 38), (14, 20), (28, 19))
    c.rect(INK, 10, 29, 31, 44)
    c.line("#9fbfd7", (13, 31), (28, 31))
    c.line("#706442", (21, 32), (21, 41))
    c.poly("#702d48", (39, 28), (68, 28), (85, 34), (90, 51), (80, 65), (40, 66))
    c.line("#cc5364", (44, 35), (71, 35))
    c.line("#b4a268", (44, 62), (81, 59))
    c.poly(STEEL, (4, 65), (65, 65), (88, 61), (96, 71), (86, 82), (59, 91), (9, 89))
    for x in (13, 32, 51, 70):
        c.oval(INK, x-9, 67, x+9, 86)
        c.oval(GREY, x-5, 70, x+5, 82)
    c.line(STEEL, (14, 79), (69, 77))
    c.lamp(7, 50, 17, 50)


def reactor_pack(c):
    # The power halo is a pierced torus. Its bore stays transparent behind the hull.
    c.oval(c.dark, 0, 0, 98, 98)
    c.oval(c.base, 3, 3, 95, 94)
    c.oval(c.light, 6, 6, 92, 91, rim=JOINT)
    c.oval(c.dark, 14, 14, 85, 84)
    c.oval(STEEL, 17, 17, 82, 81)
    c.oval((0, 0, 0, 0), 23, 23, 76, 76)
    for angle in (-133, -92, -51, 0, 43, 87, 132, 177):
        a = math.radians(angle)
        ux, uy = math.cos(a), math.sin(a)
        c.line(JOINT, (49+29*ux, 49+29*uy), (49+48*ux, 49+48*uy), width=2)
        pts = [(49+41*math.cos(math.radians(n)), 49+41*math.sin(math.radians(n)))
               for n in range(angle+6, angle+26, 4)]
        c.line(c.glow, *pts, width=2)
    c.poly(JOINT, (54, 58), (62, 48), (78, 48), (99, 61), (98, 78), (74, 78))
    c.line(SILVER, (63, 54), (78, 53), (90, 61))


def booster(f):
    form = f.pack
    dims = {
        "turbine": (21, 29), "riveter": (22, 24), "antenna": (21, 33), "bunker": (22, 29),
        "swept": (31, 31), "scythe": (31, 36), "tubes": (27, 35), "insect": (32, 29),
        "shield": (26, 30), "chimney": (25, 31), "feathers": (40, 44), "reactor": (35, 35),
        "engine": (34, 28), "astral": (43, 48),
    }
    w, h = dims[form]
    c = Canvas(w*f.u, h*f.u, f)
    pivot = (74, 54)
    if form in ("feathers", "astral"):
        feather_pack(c, form == "astral")
        pivot = (87, 54)
    elif form == "reactor":
        reactor_pack(c)
        pivot = (86, 66)
    elif form == "engine":
        engine_pack(c)
        pivot = (86, 59)
    elif form in ("swept", "scythe", "insect", "shield"):
        c.poly(c.base, (0, 0), (24, 11), (68, 26), (89, 40), (99, 61), (81, 77), (56, 61), (35, 43), (17, 30))
        c.line(c.edge, (7, 8), (29, 19), (61, 32), (82, 45))
        c.poly(c.dark, (12, 26), (42, 39), (68, 44), (88, 54), (83, 64), (60, 60), (32, 46))
        if form in ("insect", "swept", "scythe"):
            c.poly(c.base, (10, 96), (21, 70), (54, 51), (78, 40), (93, 54), (80, 67), (54, 74), (34, 80))
            c.line(c.light, (21, 82), (39, 69), (65, 58))
        c.oval(JOINT, 61, 37, 99, 70)
        c.oval(c.glow, 72, 46, 87, 60)
        c.line(c.hot, (76, 49), (82, 49))
        pivot = (83, 56)
    else:
        c.poly(JOINT, (1, 30), (16, 21), (54, 18), (86, 23), (98, 41), (89, 80), (70, 98), (19, 94), (3, 78))
        if form in ("tubes", "chimney", "antenna", "riveter"):
            for i, x in enumerate((14, 39)):
                top = 0 if i == 1 else 7
                c.rect(STEEL, x, top, x+16, 41, True)
                c.rect(c.dark, x-2, top, x+17, top+9, True)
                c.line(GREY, (x+4, top+10), (x+4, 30))
        else:
            c.poly(STEEL, (11, 32), (21, 4), (67, 0), (79, 11), (84, 34))
            c.line(SILVER, (22, 15), (29, 7), (60, 5))
        c.poly(c.base, (13, 33), (32, 21), (72, 23), (88, 38), (79, 71), (64, 83), (25, 81), (12, 64))
        c.line(c.light, (20, 34), (36, 26), (67, 27))
        c.poly(STEEL, (3, 47), (14, 38), (34, 40), (39, 66), (29, 83), (7, 78))
        c.vents(12, 46, 27, 69, 4)
        for y in (49, 61):
            c.lamp(13, y, 24, y)
        c.rect(JOINT, 39, 36, 69, 59, True)
        c.vents(44, 41, 62, 55, 4)
        c.line(c.edge, (46, 74), (65, 74), (73, 64))
        c.screw(76, 41)
    return c.finish(c.xy(*pivot))


def weapon(f):
    specs = {
        # Native physical receiver grip-to-emitter distance. Late bosses use exact combat sockets.
        "cleaver": (19, -6, 10), "rail": (23, -2, 8), "bore": (24, -3, 13),
        "needle": (15, -2, 7), "talon": (22, -6, 12), "mortar": (25, -4, 16),
        "stinger": (13, -2, 7), "gauntlet": (19, -2, 14), "siege": (51, -4, 21),
        "lance": (42, -3, 14), "cryo": (43, -2, 18),
        "locomotive": (58, -2, 22), "spear": (62, 0, 18),
    }
    dx, dy, h = specs[f.gun]
    gx = max(3, round(dx*.16))
    gy = round(h*.60)
    c = Canvas(gx+dx+1, h, f)
    tip_y = round(100*(gy+dy)/(c.h-1))
    if f.gun in ("cleaver", "talon", "spear", "lance"):
        c.poly(STEEL, (0, 49), (9, 35), (21, 41), (28, 37), (43, 40), (54, 29), (73, 22), (100, tip_y),
               (77, 57), (57, 69), (39, 72), (27, 62), (17, 66), (12, 85), (8, 87), (8, 64), (0, 61))
        c.poly(c.base, (16, 33), (23, 22), (31, 31), (36, 55), (29, 79), (23, 88), (20, 59))
        c.line(c.edge, (21, 32), (25, 36), (29, 56))
        if f.gun == "spear":
            c.poly(c.light, (42, 49), (62, 28), (81, 35), (100, tip_y), (76, 62), (60, 76))
            c.line(c.edge, (53, 47), (63, 36), (81, 42))
            c.line(c.glow, (48, 55), (65, 49), (92, tip_y))
            c.line(c.dark, (63, 66), (77, 55), (89, tip_y))
            c.oval(GOLD, 32, 43, 42, 64)
        elif f.gun == "lance":
            c.poly(c.light, (37, 45), (62, 30), (76, 25), (100, tip_y), (83, 49), (55, 60))
            c.line(c.glow, (45, 48), (78, 39), (93, tip_y))
        else:
            c.poly(c.light, (36, 44), (56, 28), (81, 17), (100, tip_y), (71, 47), (49, 63))
            c.line(c.glow, (49, 55), (79, 33), (94, tip_y))
    else:
        heavy = f.gun in ("bore", "mortar", "siege", "cryo", "locomotive", "gauntlet")
        c.poly(STEEL, (0, 44), (7, 23), (26, 19), (43, 25), (50, 34), (84, 34), (93, 25), (100, 30),
               (100, 68), (89, 73), (50, 72), (42, 83), (28, 80), (26, 94), (12, 97), (8, 78), (0, 73))
        c.poly(c.base, (1, 42), (10, 21), (31, 19), (44, 30), (46, 60), (36, 74), (13, 71), (6, 62))
        c.line(c.light, (7, 39), (15, 27), (33, 26), (40, 31))
        c.poly(JOINT, (42, 41), (53, 37), (96, 37), (98, 50), (95, 67), (51, 66), (42, 59))
        c.line(SILVER, (47, 41), (55, 38), (89, 38))
        c.lamp(55, 50, 90, 50)
        c.poly(STEEL, (93, 27), (100, 30), (100, 67), (94, 73), (91, 61), (91, 40))
        c.line(GREY, (94, 36), (97, 36))
        c.rect(INK, 15, 43, 37, 62)
        c.vents(18, 46, 33, 56, 2)
        if heavy and c.w > 35:
            if f.gun == "siege":
                for x in (57, 68, 79):
                    c.rect("#72531f", x, 45, x+5, 62)
                    c.line(AMBER, (x+1, 49), (x+1, 56))
            if f.gun == "cryo":
                for x in (47, 57, 67):
                    c.poly(c.light, (x, 33), (x+4, 20), (x+7, 25), (x+6, 56), (x+2, 71), (x, 61))
            if f.gun == "locomotive":
                c.rect("#72531f", 16, 7, 38, 26, True)
                c.line(AMBER, (19, 12), (34, 12))
                for x in (48, 55, 62):
                    c.line(GREY, (x, 62), (x+2, 68))
    # Add a recessed physical emitter at the exact grip-relative combat coordinate.
    if f.gun not in ("cleaver", "talon", "spear", "lance"):
        xx, yy = gx+dx, gy+dy
        c.d.line((xx-2, yy, xx, yy), c.hot)
    return (*c.finish((gx, gy)), [gx+dx+2, gy+dy+2])


def elite_crest():
    c = Canvas(15, 11, FRAMES[0])
    c.poly("#72531f", (0, 16), (35, 47), (49, 0), (68, 42), (100, 1), (91, 65), (67, 90), (37, 96), (9, 70))
    c.line("#fbd05d", (12, 38), (36, 61), (48, 28), (63, 61), (88, 27))
    c.line(GOLD, (26, 60), (43, 72))
    c.oval(RED, 39, 61, 66, 90)
    return c.finish((6, 8))


PAINTERS = (head, core, pelvis, arm, shoulder, leg, shin, booster)


def build():
    source_dir = WORK/"native_sources"
    source_dir.mkdir(parents=True, exist_ok=True)
    DEST.mkdir(parents=True, exist_ok=True)
    catalog = json.loads((ROOT/"art_work/targets.json").read_text())
    colors = set(catalog["palettes"]["expansion"])
    layout = {}
    assets = {}

    def save(name, image, base_target, anchors):
        box = image.getchannel("A").getbbox()
        for count, color in image.getcolors(image.width*image.height):
            if color[3] and bytes(color[:3]).hex() not in colors:
                raise ValueError(f"{name} has out-of-palette color {color}")
        image.save(source_dir/(name+".png"))
        assets[name] = {"target": base_target, "resource": None, "source": f"native_sources/{name}.png",
                        "canvas": list(image.size), "content": [box[2]-box[0], box[3]-box[1]],
                        "offset": list(box[:2]), "anchors": anchors}

    for f in FRAMES:
        record = {"unit": f.u, "pivots": {}}
        for paint in PAINTERS:
            slot = paint.__name__
            image, pivot = paint(f)
            record["pivots"][slot] = pivot
            save(f"{f.name}_{slot}", image, f"rook.{slot}", {"pivot": pivot})
        if f.gun:
            image, grip, muzzle = weapon(f)
            record.update(grip=grip, muzzle=muzzle)
            save(f"{f.name}_weapon", image, "weapon.pulse", {"grip": grip, "muzzle": muzzle})
        layout[f.name] = record

    image, pivot = elite_crest()
    save("elite_crest", image, "rook.head", {"pivot": pivot})
    job = {"family": "hd1x", "version": "v001", "reference": "reference.png",
           "generator": "tools/asset_generators/hd1x_mecha_art.py", "design_source": "source.png",
           "prompt_file": "prompt.txt", "palette": "expansion", "pixel_size": 4, "native_pixels": True, "variant_parts": True,
           "assets": assets, "idle_compare": {"reference": "rook_design_1x.png",
                                              "scene": "tests/scenes/m2_stock_rook.tscn", "anchor_x": 48}}
    (WORK/"job.json").write_text(json.dumps(job, indent=2)+"\n")
    (DEST/"layout.json").write_text(json.dumps(layout, indent=2)+"\n")
    print(f"Drew {len(assets)} native sprites for {len(layout)} frames.")


if __name__ == "__main__":
    build()
