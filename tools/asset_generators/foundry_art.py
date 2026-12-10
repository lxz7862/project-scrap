"""Paint the field's transparent 1x industrial scenery and reusable material tiles."""
from random import Random
from PIL import Image, ImageDraw

ZONES = (
    ("#182b38", "#233e48", "#45585c", "#9d7953"),
    ("#1c303d", "#2b4350", "#4e6871", "#b19364"),
    ("#252925", "#373c38", "#565952", "#ac8851"),
    ("#282f42", "#37445b", "#546477", "#9d8061"),
    ("#292730", "#412f39", "#694b52", "#b47567"),
)


def build(root):
    for zone, (shade, main, edge, signal) in enumerate(ZONES):
        im = Image.new("RGBA", (640, 360))
        d = ImageDraw.Draw(im)
        rng = Random(500 + zone)
        if zone in (0, 1):
            for x, height, width in [(36, 104, 150), (223, 144, 122), (395, 122, 82), (494, 91, 118)]:
                y = 284 - height
                d.polygon([(x, 337), (x, y + 13), (x + 17, y + 13),
                           (x + 17, y), (x + width - 21, y), (x + width, y + 15),
                           (x + width, 337)], fill=shade)
                d.line((x + 18, y, x + width - 21, y), fill=main, width=2)
                for lx in range(x + 12, x + width - 11, 18):
                    d.line((lx, y + 21, lx, 312), fill=main, width=2)
                    if rng.randrange(3) == 0:
                        d.rectangle((lx + 4, y + 27, lx + 8, y + 29), fill=signal)
            for x in (120, 430):
                y = 120 if zone == 0 else 146
                d.polygon([(x, 344), (x + 4, y + 20), (x + 16, y),
                           (x + 29, y + 11), (x + 31, 344)], fill=main)
                d.line((x + 17, y + 2, x + 152, y - 30), fill=edge, width=2)
                d.line((x + 23, y + 12, x + 152, y - 26), fill=main, width=3)
                for j in range(6):
                    xx = x + 31 + 19 * j
                    d.line((xx, y - j * 5, xx + 9, y + 7 - j * 5), fill=edge)
                d.line((x + 143, y - 23, x + 143, y + 24), fill=edge)
                d.rectangle((x + 140, y + 25, x + 146, y + 28), fill=signal)
        elif zone == 3:
            for x, y in [(11, 167), (173, 142), (347, 174), (511, 121)]:
                d.polygon([(x, 338), (x, y + 36), (x + 16, y + 31), (x + 27, y + 43),
                           (x + 40, y), (x + 60, y + 8), (x + 71, y + 25),
                           (x + 98, y + 24), (x + 121, y + 62), (x + 121, 338)], fill=shade)
                d.line((x + 34, 305, x + 52, y + 8, x + 80, y + 26), fill=main, width=5)
                d.line((x + 76, 327, x + 76, y + 39, x + 114, y + 63), fill=edge, width=2)
                d.line((x + 83, y + 52, x + 99, y + 66), fill=signal)
                for offset in (75, 98, 134):
                    d.line((x + 6, y + offset, x + 98, y + offset - 17), fill=main, width=2)
        else:
            d.rectangle((0, 91, 639, 330), fill=shade)
            d.line((0, 91, 640, 91), fill=main, width=3)
            for x in range(-47, 700, 105):
                d.polygon([(x, 331), (x, 109), (x + 13, 91), (x + 76, 91),
                           (x + 95, 110), (x + 95, 331)], fill=main)
                d.polygon([(x + 7, 331), (x + 7, 115), (x + 21, 100), (x + 70, 100),
                           (x + 89, 115), (x + 89, 331)], fill=shade)
                d.line((x + 14, 126, x + 14, 286), fill=edge, width=2)
                for y in (140, 184, 233, 276):
                    d.line((x + 15, y, x + 84, y - 3), fill=main, width=1)
                d.rectangle((x + 36, 116, x + 62, 120), fill=signal)
                d.rectangle((x + 19, 284, x + 84, 314), fill=main)
            for y in (72, 79, 257):
                d.line((0, y, 640, y), fill=edge if y == 79 else shade, width=2)
        im.save(root / "backgrounds" / f"foundry_{zone + 1}.png", optimize=True)

    im = Image.new("RGBA", (64, 96))
    d = ImageDraw.Draw(im)
    # Four variants per row: deck, grate, viaduct, tunnel roof, container, rubble.
    palettes = (
        ("#2b3941", "#50616a", "#8d9a98", "#131e27"),
        ("#303d47", "#6b7880", "#adb7a6", "#16232b"),
        ("#3d4548", "#666b62", "#bec3aa", "#252d30"),
        ("#43423a", "#646150", "#9f9a7d", "#202521"),
        ("#553c2d", "#805d3f", "#c7a36b", "#2c2a26"),
        ("#3a444a", "#606b6a", "#999f8f", "#242d34"),
    )
    for row, (base, metal, highlight, black) in enumerate(palettes):
        y = row * 16
        for v in range(4):
            x = v * 16
            d.rectangle((x, y, x + 15, y + 15), fill=base)
            d.line((x, y, x + 15, y), fill=highlight)
            d.line((x, y + 2, x + 15, y + 2), fill=metal)
            d.line((x + 1, y + 4, x + 1, y + 14), fill=black)
            d.line((x, y + 15, x + 15, y + 15), fill=black)
            d.point((x + 13, y + 4), fill=highlight)
            if row in (0, 1, 2):
                for px in (4, 8, 12):
                    d.line((x + px, y + 6, x + px - 1, y + 12), fill=black, width=2)
                if v == 1:
                    d.line((x + 4, y + 2, x + 9, y + 2), fill="#d9ab66")
            elif row == 4:
                d.rectangle((x + 5, y + 5, x + 7, y + 12), fill=metal)
                d.line((x + 8, y + 5, x + 8, y + 12), fill=black)
            else:
                d.line((x + 3, y + 7 + v, x + 7, y + 5, x + 10, y + 10), fill=metal)
                d.point((x + 12, y + 12), fill=black)
    im.save(root / "tiles" / "foundry.png", optimize=True)
