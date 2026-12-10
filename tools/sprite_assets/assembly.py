"""Cut a normalized full-body sprite into reusable parts on one pixel grid."""
import argparse
from io import BytesIO
import json
from pathlib import Path

from PIL import Image, ImageDraw

if __package__:
    from . import job
else:
    import job


def read_recipe(recipe):
    return json.loads(recipe.read_text())


def read_reference(path):
    with Image.open(path) as source:
        if source.format != "PNG":
            raise ValueError("use a normalized PNG, such as ready/assembly.png")
        design = source.convert("RGBA")
    alpha = design.getchannel("A")
    if alpha.getextrema() != (0, 255) or any(alpha.histogram()[1:255]):
        raise ValueError("the normalized reference needs transparent background and binary alpha")
    return design


def point(values, size, name):
    if (not isinstance(values, (list, tuple)) or len(values) != 2
            or any(type(value) is not int or not 0 <= value <= limit for value, limit in zip(values, size))):
        raise ValueError(f"{name}: expected two integer coordinates within the reference")
    return tuple(values)


def joint_or_point(value, joints, size, name):
    if isinstance(value, str):
        if value not in joints:
            raise ValueError(f"{name}: unknown joint {value!r}")
        return joints[value]
    return point(value, size, name)


def partition(design, parts):
    masks = {}
    remaining = []
    for name, part in parts.items():
        polygon = part.get("polygon")
        if polygon is None:
            remaining.append(name)
            continue
        if len(polygon) < 3:
            raise ValueError(f"{name}: a polygon needs at least three points")
        polygon = [point(vertex, design.size, name) for vertex in polygon]
        mask = Image.new("1", design.size)
        ImageDraw.Draw(mask).polygon(polygon, fill=1)
        masks[name] = mask.load()
    if len(remaining) > 1:
        raise ValueError("only one part may receive the remaining visible pixels")
    fallback = remaining[0] if remaining else None
    owners = {}
    alpha = design.getchannel("A").load()
    left, top, right, bottom = design.getbbox()
    for y in range(top, bottom):
        for x in range(left, right):
            if alpha[x, y] == 0:
                continue
            owner = next((name for name, mask in masks.items() if mask[x, y]), fallback)
            if owner is None:
                raise ValueError(f"unassigned visible pixel at ({x}, {y})")
            owners[x, y] = owner
    missing = parts.keys() - set(owners.values())
    if missing:
        raise ValueError(f"no visible pixels assigned to: {', '.join(sorted(missing))}")
    return owners


def colored_underlay(part, joints, size):
    for center, radius in part.get("underlay", []):
        if type(radius) is not int or radius < 1:
            raise ValueError("underlay radius must be a positive integer")
        yield joint_or_point(center, joints, size, "underlay center"), radius


def validate_layer_names(parts, layers):
    if not parts or any(not job.KEY.fullmatch(name) for name in parts):
        raise ValueError("part names must start with a lowercase letter and use letters, digits or underscores")
    if len(layers) != len(parts) or set(layers) != set(parts):
        raise ValueError("layers must list every part exactly once, back to front")


def build(recipe_path, output, review=None):
    recipe = read_recipe(recipe_path)
    source = job.inside(recipe_path.resolve().parent, recipe["reference"])
    design = read_reference(source)
    frame = point(recipe["frame_origin"], design.size, "frame_origin")
    joints = {name: point(value, design.size, name) for name, value in recipe.get("joints", {}).items()}
    parts, order = recipe["parts"], recipe["layers"]
    validate_layer_names(parts, order)
    if source in {(output / f"{part}.png").resolve() for part in parts}:
        raise ValueError("output must not replace the normalized reference")
    if (output / "layout.json").resolve() == recipe_path.resolve():
        raise ValueError("output must not replace the assembly recipe")
    owners = partition(design, parts)
    indices = {name: index for index, name in enumerate(order)}
    stack = Image.new("RGBA", design.size)
    crops, sprites = {}, {}
    pixels = design.load()
    # Neutral joint colors used by the PROJECT SCRAP palette.
    joint_light = (39, 55, 66, 255)
    joint_dark = (10, 17, 26, 255)
    for name in order:
        part = parts[name]
        z = indices[name]
        pivot = joint_or_point(part["pivot"], joints, design.size, name)
        layer = Image.new("RGBA", design.size)
        layer_pixels = layer.load()
        for (cx, cy), radius in colored_underlay(part, joints, design.size):
            for (x, y), owner in owners.items():
                distance = (x - cx) ** 2 + (y - cy) ** 2
                if indices[owner] > z and distance <= radius ** 2:
                    layer_pixels[x, y] = joint_light if distance < (radius - 1) ** 2 else joint_dark
        for coordinate, owner in owners.items():
            if owner == name:
                layer_pixels[coordinate] = pixels[coordinate]
        left, top, right, bottom = layer.getbbox()
        box = (min(left, pivot[0]) - 1, min(top, pivot[1]) - 1,
               max(right, pivot[0] + 1) + 1, max(bottom, pivot[1] + 1) + 1)
        sprites[name] = layer.crop(box)
        crops[name] = {"crop": box, "pivot": [pivot[0] - box[0], pivot[1] - box[1]],
                       "reference_point": pivot, "z": z}
        # Validate the cropped output using the same origin consumers must restore.
        stack.alpha_composite(sprites[name], box[:2])
    if (stack.getchannel("A").tobytes() != design.getchannel("A").tobytes()
            or any(stack.getpixel(coordinate) != pixels[coordinate] for coordinate in owners)):
        raise ValueError("the cropped layers fail to recompose the normalized reference at 1x")
    source_id = source.relative_to(job.ROOT).as_posix() if source.is_relative_to(job.ROOT) else recipe["reference"]
    layout = {"source": source_id, "frame_origin": frame, "joint_positions": joints, "parts": crops}
    for name, sprite in sprites.items():
        write_png(output / f"{name}.png", sprite)
    job.write_json(output / "layout.json", layout)
    if review is not None:
        write_png(review, coordinate_map(design, frame, joints))
    return layout


def write_png(path, image):
    buffer = BytesIO()
    image.save(buffer, format="PNG")
    job.atomic_write(path, buffer.getvalue())


def coordinate_map(design, frame, joints):
    scale, margin = 8, 28
    grid = Image.new("RGBA", (design.width * scale + margin, design.height * scale + margin), "#162733")
    grid.alpha_composite(design.resize((design.width * scale, design.height * scale), Image.Resampling.NEAREST),
                         (margin, margin))
    draw = ImageDraw.Draw(grid, "RGBA")
    for x in range(0, design.width + 1, 8):
        offset = margin + x * scale
        draw.line((offset, margin - 3, offset, grid.height), fill="#557080")
        draw.text((offset + 2, 9), str(x), fill="#dceaea")
    for y in range(0, design.height + 1, 8):
        offset = margin + y * scale
        draw.line((margin - 3, offset, grid.width, offset), fill="#557080")
        draw.text((3, offset + 1), str(y), fill="#dceaea")
    for name, (x, y) in {**joints, "frame": frame}.items():
        cx, cy = margin + x * scale, margin + y * scale
        draw.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill="#83f7db")
        label = name.replace("_", " ")
        lx = min(cx + 5, round(grid.width - draw.textlength(label) - 4))
        ly = min(cy - 6, grid.height - 13)
        draw.text((lx, ly), label, fill="#efffff", stroke_width=1, stroke_fill="#111820")
    return grid


def init(reference_path, recipe_path):
    recipe_path = recipe_path.resolve()
    if recipe_path.exists():
        raise ValueError(f"recipe already exists: {recipe_path}")
    reference_path = job.inside(recipe_path.parent, reference_path.resolve())
    design = read_reference(reference_path)
    left, top, right, bottom = design.getbbox()
    frame = ((left + right) // 2, bottom)
    joint = (frame[0], (top + bottom) // 2)
    job.write_json(recipe_path, {"reference": reference_path.relative_to(recipe_path.parent).as_posix(),
                                "frame_origin": frame, "joints": {"body": joint},
                                "layers": ["core"], "parts": {"core": {"pivot": "body"}}})
    write_png(recipe_path.parent / "previews/assembly-coordinates.png", coordinate_map(design, frame, {}))


def capture(recipe_path, scene):
    recipe = read_recipe(recipe_path)
    work = recipe_path.parent
    settings = {**recipe.get("idle_compare", {}), "reference": recipe["reference"]}
    if not scene and not settings.get("scene"):
        raise ValueError("provide --scene or set idle_compare.scene in the recipe")
    if scene:
        settings["scene"] = scene
    design = read_reference(job.inside(work, recipe["reference"]))
    x, y = point(recipe["frame_origin"], design.size, "frame_origin")
    if y != design.getbbox()[3]:
        raise ValueError("frame_origin y must be the exclusive bottom of the reference silhouette for Godot capture")
    settings["anchor_x"] = x
    job.verify_idle_compare(job.find_godot(), work, settings)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    starter = sub.add_parser("init", help="start a recipe and create a coordinate map")
    starter.add_argument("reference", type=Path)
    starter.add_argument("recipe", type=Path)
    cutter = sub.add_parser("build", help="cut, reassemble at 1x, and export PNGs and pivots")
    cutter.add_argument("recipe", type=Path)
    cutter.add_argument("--output", type=Path)
    renderer = sub.add_parser("capture", help="compare the normalized reference against a connected Godot preview")
    renderer.add_argument("recipe", type=Path)
    renderer.add_argument("--scene")
    args = parser.parse_args()
    recipe = args.recipe.resolve()
    try:
        if args.command == "init":
            init(args.reference, recipe)
            print(f"ASSEMBLY STARTED: {recipe}")
        elif args.command == "build":
            output = args.output or recipe.parent / "parts"
            layout = build(recipe, output, recipe.parent / "previews/assembly-joints.png")
            print(f"ASSEMBLY PASS: {len(layout['parts'])} layers reproduce the reference at 1x -> {output}")
        else:
            capture(recipe, args.scene)
            print(f"ASSEMBLY CAPTURE PASS: {recipe.parent / 'previews/idle-assembly.png'}")
    except (OSError, ValueError, TypeError, KeyError) as error:
        parser.exit(1, f"ASSEMBLY ERROR: {error}\n")


if __name__ == "__main__":
    main()
