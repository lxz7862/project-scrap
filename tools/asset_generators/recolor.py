"""Replace exact RGB palette entries in one PNG while preserving its alpha."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageColor


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("palette", type=Path, help='JSON object, for example {"#68513a":"#434f72"}')
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    entries = json.loads(args.palette.read_text())
    colors = {
        ImageColor.getcolor(before, "RGB"): ImageColor.getcolor(after, "RGB")
        for before, after in entries.items()
    }
    with Image.open(args.source) as source:
        image = source.convert("RGBA")
    for y in range(image.height):
        for x in range(image.width):
            r, g, b, alpha = image.getpixel((x, y))
            if alpha and (r, g, b) in colors:
                image.putpixel((x, y), (*colors[r, g, b], alpha))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.output, optimize=True)


if __name__ == "__main__":
    main()
