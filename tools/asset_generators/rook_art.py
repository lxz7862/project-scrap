"""Modular ROOK chassis plates. Coordinates are the in-game 1x pixels."""
from PIL import Image, ImageDraw

INK = "#0a111a"
BLACK = "#131e28"
DARK = "#273742"
STEEL = "#475962"
EDGE = "#819092"
DEEP = "#744237"
ORANGE = "#c27d49"
GOLD = "#e4a867"
LIT = "#f7cd94"
TEAL = "#74eedb"
WHITE = "#d2fff2"


def build(root):
    def part(slot, size, paint):
        image = Image.new("RGBA", size)
        paint(ImageDraw.Draw(image))
        image.save(root / f"rook_{slot}.png", optimize=True)

    def head(d):
        d.polygon([(1, 6), (4, 3), (10, 2), (17, 3), (20, 7), (20, 11),
                   (16, 14), (6, 14), (3, 11), (1, 11)], ORANGE, INK)
        d.polygon([(4, 5), (10, 3), (16, 4), (17, 6), (7, 6)], GOLD)
        d.polygon([(6, 7), (19, 7), (18, 10), (9, 10)], INK)
        d.line((10, 8, 19, 8), TEAL, 1)
        d.line((16, 8, 18, 8), WHITE, 1)
        d.line((8, 12, 16, 12), DEEP, 2)
        d.rectangle((2, 5, 4, 10), DARK)
        d.point((3, 7), EDGE)
        d.line((5, 4, 5, 0), DARK)
        d.point((5, 0), GOLD)

    def core(d):
        d.polygon([(5, 3), (14, 1), (27, 3), (32, 8), (31, 16), (25, 22),
                   (20, 27), (12, 27), (7, 23), (3, 16), (1, 8)], DARK, INK)
        d.polygon([(4, 7), (13, 3), (26, 5), (30, 9), (27, 16), (19, 23),
                   (11, 22), (5, 17)], ORANGE, INK)
        d.line([(5, 8), (13, 4), (25, 6), (28, 9)], GOLD)
        d.polygon([(13, 8), (24, 7), (27, 10), (22, 16), (14, 17),
                   (10, 12)], BLACK, INK)
        d.line((15, 10, 23, 10), TEAL, 2)
        d.line((17, 10, 22, 10), WHITE)
        d.polygon([(8, 16), (13, 19), (23, 17), (20, 22), (12, 23)], DEEP)
        d.polygon([(10, 24), (22, 24), (19, 27), (12, 27)], STEEL, INK)
        for x in (13, 17, 20):
            d.point((x, 25), EDGE)
        d.rectangle((3, 10, 5, 14), BLACK)
        d.point((6, 9), LIT)
        d.point((27, 12), LIT)

    def pelvis(d):
        d.polygon([(5, 1), (17, 1), (22, 5), (20, 10), (15, 11),
                   (13, 9), (9, 9), (7, 11), (2, 10), (1, 5)], DARK, INK)
        d.rectangle((7, 2, 17, 5), DEEP)
        d.line((8, 3, 16, 3), GOLD)
        d.polygon([(9, 6), (16, 6), (15, 9), (10, 9)], BLACK)
        d.line((11, 7, 14, 7), TEAL)
        for x in (4, 18):
            d.rectangle((x, 5, x + 1, 6), EDGE)

    def arm(d):
        d.polygon([(5, 1), (12, 1), (17, 5), (16, 10), (12, 14),
                   (15, 17), (14, 22), (7, 23), (4, 19), (5, 13),
                   (2, 9), (2, 5)], STEEL, INK)
        d.polygon([(4, 4), (10, 2), (16, 5), (13, 10), (7, 11),
                   (3, 8)], ORANGE, INK)
        d.line((5, 5, 12, 4), GOLD)
        d.rectangle((6, 12, 11, 16), BLACK, INK)
        d.rectangle((8, 13, 10, 15), EDGE)
        d.polygon([(7, 17), (13, 17), (14, 20), (10, 22), (6, 21)], DARK, INK)
        d.point((11, 19), TEAL)

    def thigh(d):
        d.polygon([(3, 1), (11, 1), (15, 5), (14, 13), (11, 19),
                   (5, 20), (1, 16), (1, 7)], DARK, INK)
        d.polygon([(4, 4), (11, 3), (14, 6), (11, 13), (6, 16),
                   (3, 13)], ORANGE, INK)
        d.line((5, 5, 10, 4), GOLD)
        d.line((5, 10, 7, 14), DEEP, 2)
        d.line((3, 14, 3, 16), EDGE)
        d.rectangle((5, 15, 10, 18), BLACK)
        d.rectangle((7, 16, 9, 17), EDGE)

    def shin(d):
        d.polygon([(5, 1), (12, 1), (16, 5), (15, 13), (18, 16), (22, 17),
                   (22, 20), (20, 21), (2, 21), (0, 19), (1, 15),
                   (3, 13), (3, 5)], STEEL, INK)
        d.polygon([(6, 4), (12, 3), (15, 6), (13, 13), (10, 17),
                   (4, 16), (4, 8)], ORANGE, INK)
        d.line((6, 5, 12, 4), GOLD)
        d.line((7, 11, 11, 10), DEEP, 2)
        d.line((7, 7, 9, 7), TEAL)
        d.line([(2, 17), (5, 16), (11, 17), (19, 18)], EDGE)
        d.line((2, 20, 20, 20), BLACK)

    def booster(d):
        d.polygon([(5, 2), (15, 1), (21, 5), (21, 17), (17, 25),
                   (12, 29), (3, 27), (1, 22), (1, 8)], DARK, INK)
        d.polygon([(6, 4), (16, 3), (19, 7), (17, 20), (14, 24),
                   (8, 23), (6, 16)], STEEL, INK)
        d.line((7, 5, 15, 4), EDGE)
        d.line((12, 5, 16, 6), GOLD)
        d.rectangle((2, 9, 6, 21), BLACK)
        for y in (10, 14, 18):
            d.line((3, y, 6, y), TEAL, 2)
        d.polygon([(4, 23), (12, 24), (12, 27), (5, 27)], BLACK, INK)
        d.line((5, 25, 10, 26), EDGE)

    def shoulder(d):
        d.polygon([(1, 5), (6, 2), (19, 1), (24, 4), (24, 8),
                   (17, 12), (5, 13), (1, 10)], ORANGE, INK)
        d.polygon([(4, 5), (17, 2), (22, 4), (17, 6), (5, 8)], GOLD)
        d.line((5, 10, 17, 8), DEEP, 2)
        d.line((20, 7, 23, 6), TEAL)
        d.point((6, 6), LIT)

    for name, size, painter in (
        ("head", (22, 16), head), ("core", (34, 29), core),
        ("arm", (20, 24), arm), ("leg", (18, 21), thigh),
        ("shin", (23, 22), shin), ("pelvis", (24, 13), pelvis),
        ("booster", (23, 30), booster), ("shoulder", (25, 14), shoulder),
    ):
        part(name, size, painter)
