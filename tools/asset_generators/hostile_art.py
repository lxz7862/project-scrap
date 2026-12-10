"""Silhouette variants for the existing chassis slots and the Kite scout."""
from PIL import Image, ImageDraw
from rook_art import BLACK, DARK, EDGE, INK, STEEL


def build(root):
    def draw(name, size, painter):
        im = Image.new("RGBA", size)
        painter(ImageDraw.Draw(im))
        im.save(root / f"{name}.png", optimize=True)

    def rivet_core(d):
        d.polygon([(4, 5), (17, 3), (28, 8), (26, 14), (22, 17),
                   (17, 25), (10, 24), (6, 18), (2, 16)], "#8a435d", INK)
        d.polygon([(7, 7), (17, 4), (26, 8), (22, 10), (11, 12)], "#c26371")
        d.line((16, 10, 24, 9), "#ffc293", 2)
        d.line((6, 13, 10, 13, 15, 21), DARK, 2)
        d.rectangle((11, 21, 18, 24), STEEL)

    def rivet_shoulder(d):
        d.polygon([(3, 6), (10, 2), (21, 3), (16, 7), (13, 13),
                   (5, 12), (1, 8)], "#ad5471", INK)
        d.line((5, 6, 11, 3, 19, 3), "#ef8b85")
        d.line((8, 8, 13, 8), DARK, 2)

    def sentry_head(d):
        d.polygon([(2, 8), (5, 4), (19, 4), (23, 7), (19, 13), (5, 14), (1, 11)], "#626a9c", INK)
        d.line((6, 6, 19, 6), "#a4a8c8")
        d.rectangle((11, 7, 22, 10), BLACK)
        d.line((15, 8, 21, 8), "#ff9aa3")
        d.line((4, 5, 4, 1, 2, 1), "#929ad2")
        d.point((2, 1), "#ffc1ae")

    def rail(d):
        d.polygon([(0, 7), (7, 3), (22, 4), (25, 5), (44, 5), (46, 7),
                   (45, 10), (22, 10), (19, 12), (4, 14), (1, 11)], STEEL, INK)
        d.line((7, 5, 19, 5, 25, 6, 44, 6), "#9ca5bd")
        d.rectangle((25, 7, 43, 8), DARK)
        d.line((26, 7, 40, 7), "#f792a3")
        d.rectangle((43, 5, 46, 10), "#242d45", INK)
        for x in (10, 13, 16):
            d.line((x, 7, x, 10), BLACK)

    def bulwark_shoulder(d):
        d.polygon([(2, 5), (7, 1), (23, 1), (29, 5), (28, 12),
                   (23, 17), (7, 17), (1, 12)], "#96794f", INK)
        d.polygon([(5, 5), (9, 2), (22, 2), (26, 5), (18, 7), (7, 8)], "#d1aa68")
        d.rectangle((4, 9, 22, 12), "#5c4d3d")
        for x in (6, 10, 14):
            d.line((x, 13, x + 2, 11), "#e5b86a")
        d.line((24, 7, 27, 7), "#ff9966")

    def bulwark_core(d):
        d.polygon([(3, 7), (8, 3), (25, 2), (32, 6), (33, 18), (27, 25),
                   (10, 27), (4, 24), (1, 13)], "#7c6b4e", INK)
        d.polygon([(5, 9), (10, 4), (24, 4), (30, 8), (29, 14),
                   (15, 17), (7, 15)], "#ac8d58", INK)
        d.line((8, 8, 15, 7, 26, 7), "#dbb977")
        d.polygon([(12, 17), (28, 15), (27, 22), (21, 24), (10, 24)], DARK, INK)
        d.line((17, 20, 25, 18), "#fa9c70")

    def warden_shoulder(d):
        d.polygon([(1, 6), (7, 2), (18, 0), (28, 3), (32, 7), (31, 13),
                   (27, 17), (8, 18), (2, 14)], "#6e3547", INK)
        d.polygon([(4, 6), (10, 3), (18, 2), (27, 4), (29, 7),
                   (15, 10), (5, 10)], "#9b525d", INK)
        d.line((8, 6, 17, 4, 25, 5), "#d39085")
        d.rectangle((7, 11, 24, 15), "#442936")
        for x in (11, 16, 21):
            d.line((x, 11, x + 1, 13), "#c67565")
        d.line((28, 8, 30, 7), "#ff7956")

    def warden_head(d):
        d.polygon([(2, 7), (5, 4), (6, 0), (10, 2), (9, 4), (15, 4),
                   (18, 1), (19, 5), (23, 8), (22, 13), (18, 16), (5, 16), (1, 11)], "#8d4960", INK)
        d.polygon([(4, 7), (9, 5), (16, 5), (21, 7), (18, 8), (7, 8)], "#c78483")
        d.polygon([(6, 9), (21, 8), (22, 10), (19, 12), (8, 12)], BLACK)
        d.line((9, 10, 20, 9), "#ff7e63", 2)
        d.line((14, 10, 17, 9), "#fff1c0")
        d.line((8, 14, 18, 14), "#562b41")

    def warden_core(d):
        d.polygon([(3, 9), (10, 4), (20, 2), (32, 5), (37, 10), (37, 18),
                   (29, 25), (23, 29), (10, 29), (1, 22), (1, 13)], "#713f54", INK)
        d.polygon([(4, 10), (12, 5), (21, 4), (31, 6), (34, 9), (30, 14),
                   (21, 17), (11, 15), (5, 17)], "#a75d6a", INK)
        d.line((7, 10, 16, 6, 25, 6, 33, 9), "#c98783")
        d.polygon([(12, 12), (20, 8), (28, 10), (31, 16), (24, 23),
                   (15, 23), (10, 18)], BLACK, INK)
        d.polygon([(15, 14), (20, 11), (26, 13), (26, 18), (22, 21), (16, 19)], "#bb554a")
        d.line((17, 17, 25, 15), "#ff9467", 2)
        d.point((21, 15), "#ffebbb")
        d.line((8, 22, 11, 25, 23, 26, 30, 22), "#4b2d41", 2)

    def kite_core(d):
        d.polygon([(1, 11), (6, 5), (13, 4), (22, 2), (29, 7), (31, 13),
                   (26, 18), (20, 23), (13, 23), (10, 19), (5, 20)], "#3c6580", INK)
        d.polygon([(6, 10), (13, 6), (22, 4), (28, 8), (24, 12), (15, 15), (7, 14)], "#668da3", INK)
        d.line((11, 9, 21, 6, 27, 8), "#a9c4bf")
        d.line((20, 9, 27, 8), "#ffd872")
        d.polygon([(10, 17), (17, 16), (25, 13), (28, 14), (20, 21), (13, 21)], DARK, INK)
        d.line((13, 18, 20, 17), "#8ae0db")

    def kite_thruster(d):
        d.polygon([(2, 6), (7, 1), (17, 1), (19, 5), (16, 14),
                   (12, 20), (4, 20), (1, 15)], "#527986", INK)
        d.line((5, 6, 9, 3, 16, 3), "#a2abb0", 2)
        d.polygon([(2, 13), (7, 11), (12, 14), (11, 19), (4, 19)], BLACK)
        d.line((4, 16, 10, 16), "#a9ecd7", 2)
        d.line((6, 20, 11, 20), "#f6cd7b")

    def kite_fin(d):
        d.polygon([(3, 1), (14, 1), (17, 4), (13, 9), (11, 13), (7, 12),
                   (3, 8), (1, 5)], "#406073", INK)
        d.line((4, 3, 13, 3, 15, 4), "#879faf")
        d.line((5, 7, 11, 6), "#ffd784")

    def kite_jet(d):
        d.polygon([(2, 0), (10, 0), (12, 5), (8, 12), (5, 16), (2, 10), (0, 5)], "#386c82")
        d.polygon([(3, 0), (9, 0), (10, 4), (7, 10), (4, 11), (2, 5)], "#75c4c4")
        d.polygon([(4, 0), (8, 1), (8, 5), (5, 7), (4, 5)], "#e5f5c8")
        d.point((8, 14), "#659baf")

    for name, size, painter in (
        ("rivet_core", (32, 28), rivet_core), ("rivet_shoulder", (22, 15), rivet_shoulder),
        ("sentry_head", (24, 18), sentry_head), ("sentry_rail", (47, 15), rail),
        ("bulwark_shoulder", (30, 18), bulwark_shoulder), ("bulwark_core", (34, 28), bulwark_core),
        ("warden_shoulder", (33, 19), warden_shoulder), ("warden_core", (38, 31), warden_core),
        ("warden_head", (24, 18), warden_head), ("kite_core", (32, 28), kite_core),
        ("kite_booster", (20, 23), kite_thruster), ("kite_leg", (20, 27), kite_fin),
        ("kite_jet", (13, 17), kite_jet),
    ):
        draw(name, size, painter)
