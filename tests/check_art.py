"""Validate core PNG dimensions and the independent parts used by the rig."""
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[1] / "assets"
REQUIRED = {
    **{f"parts/rook_{slot}.png": size for slot, size in zip(
        ("head", "core", "arm", "leg", "booster", "shoulder", "shin", "pelvis"),
        ((22, 16), (34, 29), (20, 24), (18, 21), (23, 30), (25, 14), (23, 22), (24, 13)))},
    **{f"parts/{gun}.png": (34, 16) for gun in ("pulse", "blade", "cannon")},
    "backgrounds/sky.png": (640, 360), "backgrounds/city.png": (640, 360),
    "backgrounds/works.png": (640, 360), "backgrounds/hangar.png": (640, 360),
    **{f"backgrounds/foundry_{zone}.png": (640, 360) for zone in range(1, 6)},
    "tiles/foundry.png": (64, 96),
    "tiles/deck.png": (64, 16), "effects/burst.png": (128, 32),
    "effects/dust.png": (96, 20), "effects/thrust.png": (128, 14), "ui/icon.png": (64, 64),
}


def valid_png_header(file, size):
    header = file.read_bytes()[:26]
    return (len(header) == 26 and header.startswith(b"\x89PNG\r\n\x1a\n")
            and struct.unpack(">IIBB", header[16:26]) == (*size, 8, 6))


def main():
    problems = []
    for path, size in REQUIRED.items():
        file = ROOT / path
        if not file.is_file():
            problems.append(f"{path}: missing")
            continue
        if not valid_png_header(file, size):
            problems.append(f"{path}: expected {size} RGBA PNG")
    vfx = ROOT / "effects" / "pixelfx"
    manifest = vfx / "sheets.json"
    if not manifest.is_file():
        problems.append("effects/pixelfx/sheets.json: missing")
    else:
        items = json.loads(manifest.read_text())["fx"]
        expected = {"pulse_flash", "cannon_flash", "slash", "enemy_slash", "impact",
                    "blast", "wreck", "guard", "collect"}
        if not expected.issubset(items):
            problems.append("PixelFx action mapping is incomplete")
        industrial = {"pad_ready", "jump_burst", "updraft_flow", "rail_flash",
                      "scatter_flash", "plasma_flash", "cryo_flash", "missile_launch",
                      "plasma_round", "cryo_round", "rail_round", "missile_round"}
        if not industrial.issubset(items):
            problems.append("PixelFx industrial device and weapon clips are incomplete")
        for name in ("jump_burst", "rail_flash"):
            if items.get(name, {}).get("source", "").split("/")[0] in {"nature", "arcane"}:
                problems.append(f"{name}: expected a mechanical PixelFx source")
        sector_feedback = {"slag_jet", "arc_discharge", "live_rail_arc", "cryo_plume", "orbital_column",
                           "flux_field", "barrier_field", "hazard_marker", "hazard_base", "aim_track", "attack_signal",
                           "warp_flash", "spawn_portal", "boss_slam", "boss_open", "alloy_cleave",
                           "cryo_floor_burst", "cryo_impact", "laser_sweep_hit", "orbital_strike", "aegis_ready",
                           "hostile_tracer", "hostile_shell", "hostile_missile", "hostile_frost", "hostile_wave"}
        for name in sorted(sector_feedback):
            if not items.get(name, {}).get("source", "").startswith("scrap/"):
                problems.append(f"{name}: expected a dedicated mechanical PixelFx source")
        for name, item in items.items():
            file = vfx / f"{name}.png"
            w, h = item["cell"]
            columns, frames = item["columns"], item["frames"]
            px, py = item["pivot"]
            if not (1 < frames and 0 < columns <= frames and 0 <= px < w and 0 <= py < h):
                problems.append(f"{name}: invalid frame layout or pivot")
                continue
            size = (columns * w, ((frames + columns - 1) // columns) * h)
            if not file.is_file():
                problems.append(f"{name}: missing atlas")
            elif not valid_png_header(file, size):
                problems.append(f"{name}: expected {size} RGBA atlas")
    if problems:
        raise SystemExit("\n".join(problems))
    print(f"ART PASS: {len(REQUIRED)} core textures and {len(items)} PixelFx atlases")


if __name__ == "__main__":
    main()
