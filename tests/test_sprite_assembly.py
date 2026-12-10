"""Regressions for the reusable full-body sprite cutter."""
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

from PIL import Image

from tools.sprite_assets import assembly

ROOT = Path(__file__).resolve().parents[1]


class SpriteAssemblyTests(unittest.TestCase):
    def example(self, path):
        reference = Image.new("RGBA", (8, 8))
        reference.paste("#77cccc", (2, 1, 5, 3))
        reference.paste("#cc7700", (2, 3, 5, 6))
        reference.save(path / "normalized.png")
        spec = {
            "reference": "normalized.png",
            "frame_origin": [3, 6],
            "joints": {"neck": [3, 2]},
            "layers": ["core", "head"],
            "parts": {
                "head": {"pivot": "neck", "polygon": [[1, 0], [5, 0], [5, 2], [1, 2]]},
                "core": {"pivot": [3, 4], "underlay": [["neck", 1]]},
            },
        }
        recipe = path / "assembly.json"
        recipe.write_text(json.dumps(spec))
        return recipe, spec, reference

    def test_layer_pixels_recompose_and_hidden_pixels_are_inside_upper_layer(self):
        with TemporaryDirectory() as temp:
            folder = Path(temp)
            recipe, _, reference = self.example(folder)
            parts_dir = folder / "parts"
            layout = assembly.build(recipe, parts_dir)
            composite = Image.new("RGBA", reference.size)
            for name, spec in layout["parts"].items():
                with Image.open(parts_dir / f"{name}.png") as part:
                    left, top, _, _ = spec["crop"]
                    px, py = spec["pivot"]
                    self.assertEqual([left + px, top + py], list(spec["reference_point"]))
                    if name == "core":
                        self.assertEqual(part.getpixel((3 - left, 2 - top))[3], 255)
                    composite.alpha_composite(part, (left, top))
            self.assertEqual(composite.tobytes(), reference.tobytes())

    def test_rejects_unassigned_and_empty_parts_before_writing_files(self):
        with TemporaryDirectory() as temp:
            folder = Path(temp)
            recipe, spec, _ = self.example(folder)
            output = folder / "parts"
            spec["parts"]["core"]["polygon"] = [[0, 0], [1, 0], [1, 1]]
            recipe.write_text(json.dumps(spec))
            with self.assertRaisesRegex(ValueError, "unassigned"):
                assembly.build(recipe, output)
            self.assertFalse(output.exists())

            spec["parts"]["core"].pop("polygon")
            spec["parts"]["head"]["polygon"] = [[5, 4], [6, 4], [6, 5]]
            recipe.write_text(json.dumps(spec))
            with self.assertRaisesRegex(ValueError, "no visible pixels"):
                assembly.build(recipe, output)
            self.assertFalse(output.exists())

    def test_init_creates_working_recipe_and_map_without_overwriting(self):
        with TemporaryDirectory() as temp:
            folder = Path(temp)
            _, _, reference = self.example(folder)
            recipe = folder / "draft.json"
            reference_path = folder / "normalized.png"
            command = [sys.executable, ROOT / "tools/sprite_assets/assembly.py", "init", reference_path, recipe]
            result = subprocess.run(command, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            grid = folder / "previews" / "assembly-coordinates.png"
            with Image.open(grid) as preview:
                self.assertGreater(preview.width, reference.width)
            self.assertEqual(assembly.build(recipe, folder / "parts")["frame_origin"], (3, 6))
            result = subprocess.run(command, capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(b"already exists", result.stderr)

    def test_dragon_recipe_reproduces_all_deployed_textures_and_layout(self):
        with TemporaryDirectory() as temp:
            output = Path(temp)
            dragon = ROOT / "art_work/dragon/v001/assembly.json"
            layout = assembly.build(dragon, output)
            existing = ROOT / "assets/variants/dragon/v001/refit"
            self.assertEqual(len(layout["parts"]), 16)
            for name in [*(f"{key}.png" for key in layout["parts"]), "layout.json"]:
                self.assertEqual((output / name).read_bytes(), (existing / name).read_bytes(), name)


if __name__ == "__main__":
    unittest.main()
