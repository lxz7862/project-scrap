#!/usr/bin/env python3
"""Prepare, apply, verify, or roll back a versioned Godot sprite job."""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

from PIL import Image, ImageChops, ImageColor, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
UPSTREAM = "https://github.com/Hugo-Dz/spritefusion-pixel-snapper"
REVISION = "02f9315d73d3219274d17767b36d9a231a6b1f4b"
LOCAL_UPSTREAM = ROOT / ".local/spritefusion/upstream"
TEXTURE_REF = re.compile(r'^\[ext_resource\s+[^\n]+\]$', re.MULTILINE)
KEY = re.compile(r"^[a-z][a-z0-9_]*$")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def file_sha(path):
    return sha(path.read_bytes())


def inside(root, value):
    path = (root / value).resolve()
    if not path.is_relative_to(root):
        raise ValueError(f"path is outside {root.name}: {value}")
    return path


def atomic_write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        temp.write(data)
    Path(temp.name).replace(path)


def write_json(path, value):
    atomic_write(path, (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode())


def field_match(text, name):
    if not KEY.fullmatch(name):
        raise ValueError(f"unsafe Godot property name: {name}")
    if "\n[resource]\n" not in text:
        raise ValueError("expected a Godot text Resource")
    head, body = text.split("\n[resource]\n", 1)
    pattern = re.compile(rf"^{name}\s*=\s*([^\n]+)$", re.MULTILINE)
    return head, body, pattern, list(pattern.finditer(body))


def texture_path(text, name):
    head, _, _, matches = field_match(text, name)
    match = re.fullmatch(r'ExtResource\("([^"]+)"\)', matches[0][1]) if len(matches) == 1 else None
    if match is None:
        raise ValueError(f"{name} has no single texture reference")
    for ext in TEXTURE_REF.finditer(head):
        properties = dict(re.findall(r'(\w+)="([^"]+)"', ext[0]))
        if properties.get("id") == match[1] and properties.get("type") == "Texture2D":
            return properties["path"]
    raise ValueError(f"{name} does not resolve to a Texture2D")


def bind_texture(text, name, path, anchors):
    texture_path(text, name)
    head, body, pattern, matches = field_match(text, name)
    ext_id = re.fullmatch(r'ExtResource\("([^"]+)"\)', matches[0][1])[1]
    previous = f'ExtResource("{ext_id}")'
    # Preserve other fields sharing the previous texture, such as an inventory icon.
    if text.count(previous) == 1:
        def repoint(match):
            line = match[0]
            if f'id="{ext_id}"' not in line:
                return line
            line = re.sub(r'\suid="[^"]+"', "", line)
            return re.sub(r'path="[^"]+"', f'path="{path}"', line)
        head = TEXTURE_REF.sub(repoint, head)
    else:
        ext_id = f"scrap_{name}"
        if f'id="{ext_id}"' in head:
            raise ValueError(f"external ID collision for {name}")
        head = head.rstrip() + f'\n[ext_resource type="Texture2D" path="{path}" id="{ext_id}"]\n'
        head = re.sub(r"load_steps=(\d+)", lambda m: f"load_steps={int(m[1]) + 1}", head, count=1)
        body = pattern.sub(f'{name} = ExtResource("{ext_id}")', body)
    for property_name, point in anchors.items():
        if not KEY.fullmatch(property_name):
            raise ValueError(f"unsafe Godot vector property: {property_name}")
        line = f"{property_name} = Vector2({point[0]}, {point[1]})"
        setter = re.compile(rf"^{property_name}\s*=\s*[^\n]+$", re.MULTILINE)
        body = setter.sub(line, body) if setter.search(body) else body.rstrip() + "\n" + line + "\n"
    return head + "\n[resource]\n" + body


def alpha_mask(image):
    return image.getchannel("A").point(lambda value: 255 if value >= 128 else 0)


def validate_sprite(image, spec, palette):
    if image.mode != "RGBA" or image.size != tuple(spec["canvas"]):
        raise ValueError(f"expected RGBA canvas {spec['canvas']}, got {image.mode} {image.size}")
    alpha = image.getchannel("A")
    box = alpha.getbbox()
    if not box or min(box[0], box[1], image.width - box[2], image.height - box[3]) < 1:
        raise ValueError("expected a nonempty silhouette and a one-pixel transparent margin")
    if any(alpha.histogram()[1:255]):
        raise ValueError("alpha must be binary after final placement")
    colors = {(r, g, b) for _, (r, g, b, a) in image.getcolors(image.width * image.height) if a}
    if len(colors) < 3 and not spec.get("flat_colors"):
        raise ValueError("fewer than three opaque colors")
    if not colors <= palette:
        raise ValueError(f"unexpected colors outside shared palette: {sorted(colors - palette)}")
    if box[2] - box[0] < spec.get("minimum_width", 3) or box[3] - box[1] < spec.get("minimum_height", 3):
        raise ValueError("silhouette is too small")
    for name, (x, y) in spec.get("anchors", {}).items():
        if not (0 <= x < image.width and 0 <= y < image.height):
            raise ValueError(f"{name} anchor outside canvas")
        neighborhood = (max(0, x - 1), max(0, y - 1), min(image.width, x + 2), min(image.height, y + 2))
        if not alpha.crop(neighborhood).getbbox():
            raise ValueError(f"{name} anchor does not meet the silhouette ({x}, {y})")
    if all(name in spec.get("anchors", {}) for name in ("grip", "muzzle")):
        anchors = spec["anchors"]
        if spec["facing"] == "right" and anchors["grip"][0] >= anchors["muzzle"][0]:
            raise ValueError("right-facing muzzle must be ahead of grip")
    return list(box)


def open_image(path):
    with Image.open(path) as source:
        return source.convert("RGBA")


def crop_source(path, spec):
    source = open_image(path)
    if "crop" in spec:
        left, top, right, bottom = spec["crop"]
    elif "grid" in spec:
        column, row, cols, rows = spec["grid"]
        left, right = column * source.width // cols, (column + 1) * source.width // cols
        top, bottom = row * source.height // rows, (row + 1) * source.height // rows
    else:
        left, top, right, bottom = 0, 0, *source.size
    if not (0 <= left < right <= source.width and 0 <= top < bottom <= source.height):
        raise ValueError("crop is outside the ImageGen original")
    sprite = source.crop((left, top, right, bottom))
    box = alpha_mask(sprite).getbbox()
    if not box or min(box[0], box[1], sprite.width - box[2], sprite.height - box[3]) < 2:
        raise ValueError("source crop is empty, opaque, or clips the silhouette")
    return sprite.crop(box)


def command(args, log, timeout=100, env=None):
    try:
        result = subprocess.run([str(arg) for arg in args], cwd=ROOT, capture_output=True,
                                text=True, timeout=timeout, check=False, env=env)
    except subprocess.TimeoutExpired as exc:
        raise ValueError(f"command timed out, see {log}") from exc
    output = result.stdout + result.stderr
    atomic_write(log, output.encode())
    if result.returncode or re.search(r"^(?:SCRIPT ERROR|ERROR):", output, re.MULTILINE):
        raise ValueError(f"command failed, see {log}")
    return output


def configured(job_path):
    job = json.loads(job_path.read_text())
    catalog = json.loads((ROOT / "art_work/targets.json").read_text())
    for key in ("family", "version"):
        if not KEY.fullmatch(job[key]):
            raise ValueError(f"invalid {key} slug")
    specs = {}
    for name, overrides in job["assets"].items():
        if not KEY.fullmatch(name):
            raise ValueError(f"invalid asset slug {name}")
        target = overrides["target"]
        specs[name] = {**catalog["targets"][target], **overrides}
        if specs[name]["facing"] not in ("right", "left"):
            raise ValueError(f"{name}: facing must be right or left")
    palette = catalog["palettes"][job["palette"]]
    output_dir = ROOT / "assets/variants" / job["family"] / job["version"]
    if job.get("standalone_parts") or job.get("variant_parts"):
        if any(spec.get("resource") for spec in specs.values()):
            raise ValueError("an unbound parts job cannot rebind existing Godot resources")
    if job.get("standalone_parts"):
        output_dir = ROOT / "assets/parts"
    return job, specs, palette, output_dir


def compare_images(root, names, previews):
    rows = []
    for name in names:
        original = open_image(root / "inputs" / f"{name}.png")
        snapped = open_image(root / "official" / f"{name}.png")
        final = open_image(root / "ready" / f"{name}.png")
        rows.append((name, original, snapped, final))
    sheet = Image.new("RGB", (750, 38 + len(rows) * 115), "#121f2a")
    draw = ImageDraw.Draw(sheet)
    for x, title in [(117, "INPUT TO CLI"), (327, "OFFICIAL PIXEL SNAPPER"), (540, "GODOT CANVAS (1X + 3X)")]:
        draw.text((x, 12), title, fill="#edf4ed")
    for index, (name, *images) in enumerate(rows):
        y = 36 + 115 * index
        draw.rectangle((8, y, 741, y + 109), fill="#213441")
        draw.text((15, y + 14), name, fill="#ffbc77")
        for col, image in enumerate(images):
            x = (117, 327, 540)[col]
            size = max(1, min(3, 152 // image.width, 87 // image.height))
            if col == 0:
                image.thumbnail((155, 84), Image.Resampling.LANCZOS)
            else:
                image = image.resize((image.width * size, image.height * size), Image.Resampling.NEAREST)
            sheet.paste(image, (x, y + 10), image)
        native = images[-1]
        if native.width <= 45 and native.height <= 32:
            sheet.paste(native, (690, y + 14), native)
    sheet.save(previews / "normalization.png", optimize=True)


def prepare(job_path, snapper):
    root = job_path.parent
    job, specs, palette, _ = configured(job_path)
    if (root / "applied.json").is_file():
        raise ValueError("this version was already applied; choose a new job version to regenerate")
    revision = None
    if snapper is None:
        revision = subprocess.check_output(["git", "-C", LOCAL_UPSTREAM, "rev-parse", "HEAD"], text=True).strip()
        if revision != REVISION:
            raise ValueError(f"expected upstream {REVISION}, found {revision}")
        snapper = LOCAL_UPSTREAM / "target/release/spritefusion-pixel-snapper"
    snapper = Path(snapper).resolve()
    help_text = subprocess.check_output([snapper, "--help"], text=True)
    if "Sprite Fusion Pixel Snapper" not in help_text or "--pixel-size" not in help_text:
        raise ValueError("use the official Sprite Fusion Pixel Snapper CLI")
    dirs = {name: root / name for name in ("inputs", "official", "ready", "logs", "previews")}
    for path in dirs.values():
        path.mkdir(exist_ok=True)
    step = job["pixel_size"]
    colors = {ImageColor.getrgb("#" + color) for color in palette}
    receipt = {"job_sha256": file_sha(job_path), "catalog_sha256": file_sha(ROOT / "art_work/targets.json"),
               "reference_sha256": file_sha(inside(root, job["reference"])),
               "normalizer": {"source": UPSTREAM, "revision": revision,
                              "version_banner": help_text.splitlines()[0], "binary_sha256": file_sha(snapper),
                              "pixel_size": step, "palette": palette}, "assets": {}}
    problems = []
    for name, spec in specs.items():
        source = inside(root, spec["source"])
        native = crop_source(source, spec)
        target_w, target_h = spec["content"]
        scale = min(target_w / native.width, target_h / native.height)
        prepared_size = max(1, round(native.width * scale * step)), max(1, round(native.height * scale * step))
        padded = Image.new("RGBA", (prepared_size[0] + step * 8, prepared_size[1] + step * 8))
        sampling = Image.Resampling.NEAREST if job.get("native_pixels") else Image.Resampling.LANCZOS
        padded.alpha_composite(native.resize(prepared_size, sampling), (step * 4, step * 4))
        prepared = dirs["inputs"] / f"{name}.png"
        official = dirs["official"] / f"{name}.png"
        final_path = dirs["ready"] / f"{name}.png"
        padded.save(prepared)
        args = [snapper, prepared, official, "--pixel-size", str(step), "--palette", ",".join(palette)]
        log = dirs["logs"] / f"{name}-pixel-snapper.log"
        try:
            output = command(args, log)
            result = open_image(official)
            result.putalpha(alpha_mask(result))
            box = result.getbbox()
            if not box:
                raise ValueError("Pixel Snapper produced an empty image")
            result = result.crop(box)
            if job.get("native_pixels") and (result.size != native.size or result.tobytes() != native.tobytes()):
                raise ValueError("Pixel Snapper changed the authored native grid or palette")
            canvas = Image.new("RGBA", tuple(spec["canvas"]))
            offset = tuple(spec.get("offset", ((canvas.width - result.width) // 2, (canvas.height - result.height) // 2)))
            if (min(offset) < 1 or offset[0] + result.width >= canvas.width or offset[1] + result.height >= canvas.height):
                raise ValueError(f"official output {result.size} at {offset} does not fit canvas {canvas.size}")
            canvas.alpha_composite(result, offset)
            if job.get("outline"):
                alpha = canvas.getchannel("A")
                border = alpha.copy()
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    border = ImageChops.lighter(border, ImageChops.offset(alpha, dx, dy))
                ImageDraw.Draw(border).rectangle((0, 0, canvas.width - 1, canvas.height - 1), outline=0)
                canvas.paste(job["outline"], mask=ImageChops.subtract(border, alpha))
            canvas.save(final_path)
            box = validate_sprite(canvas, spec, colors)
        except ValueError as exc:
            problems.append(f"{name}: {exc}")
            continue
        binding = spec.get("resource")
        resource = inside(ROOT, binding) if binding else None
        receipt["assets"][name] = {
            "target": spec["target"], "source_sha256": file_sha(source), "input_sha256": file_sha(prepared),
            "official_sha256": file_sha(official), "official_output_size": open_image(official).size,
            "canvas_sha256": file_sha(final_path), "visible_bounds": box, "facing": spec["facing"],
            "anchors": spec.get("anchors", {}), "previous_texture": texture_path(resource.read_text(), spec["property"]) if resource else None,
            "resource_sha256": file_sha(resource) if resource else None,
            "command": ["spritefusion-pixel-snapper", str(prepared.relative_to(root)), str(official.relative_to(root)),
                        "--pixel-size", str(step), "--palette", ",".join(palette)],
            "output": output.strip(),
        }
        print(f"SNAPPED {name}: {tuple(box)} on {canvas.size}")
    if all((dirs["ready"] / f"{name}.png").exists() for name in specs):
        compare_images(root, specs, dirs["previews"])
    if problems:
        raise ValueError("\n".join(problems))
    write_json(root / "prepared.json", receipt)


def find_godot():
    binary = os.environ.get("GODOT_BIN") or ROOT / ".local/Godot.app/Contents/MacOS/Godot"
    if not os.environ.get("GODOT_BIN") and not binary.is_file():
        binary = shutil.which("godot")
    if not binary:
        raise ValueError("Godot unavailable: set GODOT_BIN")
    return binary


def verify_godot(root, job):
    binary = find_godot()
    common = [binary, "--headless", "--path", ROOT]
    command([*common, "--editor", "--import"], root / "logs/godot-import.log", timeout=160)
    scripts = job.get("tests", [{"script": "tests/run.gd", "expect": "GAME PASS", "frames": 240}])
    for test in scripts:
        script = inside(ROOT, test["script"])
        log = root / "logs" / f"godot-{script.stem}.log"
        output = command([*common, "--fixed-fps", "60", "--quit-after", test["frames"], "--script", script], log)
        if test["expect"] not in output:
            raise ValueError(f"Godot completion marker missing: {log}")
    comparison = job.get("idle_compare")
    if comparison:
        verify_idle_compare(binary, root, comparison)


def verify_idle_compare(binary, root, settings):
    target = root / "previews" / "idle-assembly.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    env = {**os.environ,
           "SCRAP_COMPARE_SCENE": "res://" + inside(ROOT, settings["scene"]).relative_to(ROOT).as_posix(),
           "SCRAP_COMPARE_REFERENCE": str(inside(root, settings["reference"])),
           "SCRAP_COMPARE_OUTPUT": str(target),
           "SCRAP_COMPARE_ANCHOR_X": str(settings["anchor_x"]),
           "SCRAP_COMPARE_BASELINE": str(inside(root, settings["baseline"])) if settings.get("baseline") else "",
           "SCRAP_COMPARE_EXACT": "1" if settings.get("exact", False) else "0"}
    log = root / "logs" / "godot-idle-compare.log"
    output = command([binary, "--path", ROOT, "--disable-vsync", "--quit-after", 600,
                      "--script", "res://tools/sprite_assets/compare_idle.gd"], log, env=env)
    if "SPRITE COMPARE PASS" not in output:
        raise ValueError(f"Godot completion marker missing: {log}")


def apply(job_path):
    root = job_path.parent
    job, specs, palette, output_dir = configured(job_path)
    if (root / "applied.json").exists() and not job.get("standalone_parts"):
        raise ValueError("version already applied; create a new version or roll this one back")
    receipt = json.loads((root / "prepared.json").read_text())
    if (receipt["job_sha256"] != file_sha(job_path)
            or receipt["catalog_sha256"] != file_sha(ROOT / "art_work/targets.json")
            or receipt["reference_sha256"] != file_sha(inside(root, job["reference"]))):
        raise ValueError("job, target spec, or reference changed since preparation")
    colors = {ImageColor.getrgb("#" + color) for color in palette}
    pending = root / "transaction.json"
    if pending.exists():
        raise ValueError("an interrupted apply is pending; roll it back first")
    replacements, originals, textures = {}, {}, {}
    for name, spec in specs.items():
        if not spec.get("resource") and not (job.get("standalone_parts") or job.get("variant_parts")):
            continue
        record = receipt["assets"][name]
        ready = root / "ready" / f"{name}.png"
        source = inside(root, spec["source"])
        official = root / "official" / f"{name}.png"
        if (record["canvas_sha256"] != file_sha(ready) or record["source_sha256"] != file_sha(source)
                or record["official_sha256"] != file_sha(official)):
            raise ValueError(f"source, official result, or final candidate changed for {name}")
        validate_sprite(open_image(ready), spec, colors)
        destination = output_dir / f"{name}.png"
        if destination.exists() and file_sha(destination) != record["canvas_sha256"]:
            raise ValueError(f"versioned texture already exists with different content: {destination}")
        textures[destination] = ready.read_bytes()
        if not spec.get("resource"):
            continue
        resource = inside(ROOT, spec["resource"])
        if file_sha(resource) != record["resource_sha256"]:
            raise ValueError(f"Godot resource changed concurrently: {resource.relative_to(ROOT)}")
        originals.setdefault(resource, resource.read_bytes())
        text = replacements.get(resource, originals[resource].decode())
        res_path = f"res://{destination.relative_to(ROOT).as_posix()}"
        anchors = {field: spec["anchors"][anchor] for field, anchor in spec.get("bind_anchors", {}).items()}
        replacements[resource] = bind_texture(text, spec["property"], res_path, anchors)
    if not textures:
        raise ValueError("job has no Godot targets")
    stamps = {
        str(path.relative_to(ROOT)): {"previous": sha(originals[path]), "applied": sha(text.encode())}
        for path, text in replacements.items()
    }
    for resource, contents in originals.items():
        atomic_write(root / "backups" / resource.relative_to(ROOT), contents)
    write_json(pending, {
        "assets": {path.stem: str(path.relative_to(ROOT)) for path in textures},
        "resources": stamps, "tests": job.get("tests", ["tests/run.gd"]),
        "idle_compare": job.get("idle_compare"),
    })
    try:
        for destination, data in textures.items():
            if not destination.exists():
                atomic_write(destination, data)
        for resource, text in replacements.items():
            atomic_write(resource, text.encode())
        verify_godot(root, job)
    except BaseException:
        restore_references(root, stamps, allow_unwritten=True)
        pending.replace(root / "failed-apply.json")
        raise
    pending.replace(root / "applied.json")
    print(f"APPLIED {len(textures)} textures; Godot verification passed.")


def restore_references(root, stamps, allow_unwritten=False):
    restore = {}
    for name, record in stamps.items():
        resource = inside(ROOT, name)
        backup = inside(root / "backups", name)
        current = file_sha(resource)
        if allow_unwritten and current == record["previous"]:
            continue
        if current != record["applied"] or file_sha(backup) != record["previous"]:
            raise ValueError(f"refusing to overwrite a modified resource or backup: {name}")
        restore[resource] = backup.read_bytes()
    for resource, contents in restore.items():
        atomic_write(resource, contents)
    return len(restore)


def rollback(job_path):
    root = job_path.parent
    pending = root / "transaction.json"
    interrupted = pending.is_file()
    ledger_path = pending if interrupted else root / "applied.json"
    ledger = json.loads(ledger_path.read_text())
    count = restore_references(root, ledger["resources"], allow_unwritten=interrupted)
    ledger_path.replace(root / "rolled-back.json")
    print(f"RESTORED {count} resource files. Versioned artwork and records are retained.")


@contextmanager
def project_lock():
    path = ROOT / ".local/sprite-assets.lock"
    path.parent.mkdir(exist_ok=True)
    with path.open("a+b") as lock:
        if os.name == "nt":
            import msvcrt

            if lock.seek(0, os.SEEK_END) == 0:
                lock.write(b"\0")
                lock.flush()
            lock.seek(0)
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl

            fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("prepare", "apply", "rollback"))
    parser.add_argument("job", type=Path)
    parser.add_argument("--snapper", type=Path, help="explicit path to the official CLI")
    args = parser.parse_args()
    job_path = inside(ROOT / "art_work", args.job.resolve())
    if args.action == "prepare":
        prepare(job_path, args.snapper)
    else:
        with project_lock():
            if args.action == "apply":
                apply(job_path)
            else:
                rollback(job_path)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, KeyError) as exc:
        raise SystemExit(f"SPRITE JOB FAILED: {exc}") from exc
