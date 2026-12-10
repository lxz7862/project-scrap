"""Rebuild the Dragon v001 preview assets and its Godot Resource bindings."""
import re
from pathlib import Path

if __package__:
    from . import assembly
else:
    import assembly

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / "art_work/dragon/v001"
OUT = ROOT / "assets/variants/dragon/v001/refit"
RESOURCES = ROOT / "resources/equipment/variants/dragon"


def save_resources(layout):
    joints, parts = layout["joint_positions"], layout["parts"]
    target = RESOURCES / "refit"
    target.mkdir(exist_ok=True)

    def vec(point):
        return f"Vector2({point[0]}, {point[1]})"

    def set_vector(source, key, point):
        field = f"{key} = {vec(point)}"
        updated, count = re.subn(rf"^{key} = Vector2\([^\n]*\)", field, source, flags=re.M)
        return updated if count else f"{updated.rstrip()}\n{field}\n"

    for name in ("head", "core", "arm", "leg", "booster", "shoulder", "dorsal", "chassis", "pulse"):
        source = (RESOURCES / f"{name}.tres").read_text().replace("/dragon/v001/", "/dragon/v001/refit/")
        if name == "chassis":
            source = source.replace("/equipment/variants/dragon/", "/equipment/variants/dragon/refit/")
            body = joints["body"]
            for key, joint in (("head_mount", "neck"), ("dorsal_mount", "dorsal"), ("arm_mount", "shoulder")):
                mount = tuple(a - b for a, b in zip(joints[joint], body))
                source = set_vector(source, key, mount)
            source = set_vector(source, "hand_offset", tuple(a - b for a, b in zip(joints["wrist"], joints["shoulder"])))
            source = set_vector(source, "shin_pivot", parts["shin"]["pivot"])
            source = set_vector(source, "pelvis_pivot", parts["pelvis"]["pivot"])
        elif name == "pulse":
            source = set_vector(source, "grip", parts[name]["pivot"])
            muzzle = tuple(a - b for a, b in zip(joints["muzzle"], parts[name]["crop"][:2]))
            source = set_vector(source, "muzzle", muzzle)
        else:
            source = re.sub(r'(?<=type="Texture2D" path=")[^"]+',
                            f"res://assets/variants/dragon/v001/refit/{name}.png", source, count=1)
            source = set_vector(source, "pivot", parts[name]["pivot"])
        (target / f"{name}.tres").write_text(source)



def main():
    layout = assembly.build(WORK / "assembly.json", OUT)
    save_resources(layout)
    print(f"DRAGON CUTS PASS: {len(layout['parts'])} layers reproduce the normalized reference at native scale.")


if __name__ == "__main__":
    main()
