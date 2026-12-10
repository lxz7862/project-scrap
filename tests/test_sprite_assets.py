"""Regressions in texture reference changes and fail-closed sprite validation."""
import importlib.util
from pathlib import Path
import unittest

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("sprite_job", ROOT / "tools/sprite_assets/job.py")
job = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(job)


class SpriteJobTests(unittest.TestCase):
    def test_rebind_only_changes_selected_field_even_with_shared_external_texture(self):
        source = (
            '[gd_resource type="Resource" load_steps=2 format=3]\n\n'
            '[ext_resource type="Texture2D" uid="uid://old" path="res://assets/parts/pulse.png" id="old"]\n\n'
            '[resource]\nsprite = ExtResource("old")\nicon = ExtResource("old")\ndamage = 13\n'
        )
        result = job.bind_texture(source, "sprite", "res://assets/variants/sample.png", {})
        self.assertEqual(job.texture_path(result, "sprite"), "res://assets/variants/sample.png")
        self.assertEqual(job.texture_path(result, "icon"), "res://assets/parts/pulse.png")
        self.assertIn("damage = 13", result)

    def test_validation_rejects_opaque_edge_or_missing_anchor(self):
        image = Image.new("RGBA", (16, 16))
        image.paste((10, 17, 26, 255), (0, 2, 14, 12))
        with self.assertRaisesRegex(ValueError, "transparent margin"):
            job.validate_sprite(image, {"canvas": [16, 16], "anchors": {}}, {(10, 17, 26)})
        image.paste((0, 0, 0, 0), (0, 0, 1, 16))
        with self.assertRaisesRegex(ValueError, "grip"):
            job.validate_sprite(image, {"canvas": [16, 16], "anchors": {"grip": [1, 14]}, "flat_colors": True}, {(10, 17, 26)})


if __name__ == "__main__":
    unittest.main()
