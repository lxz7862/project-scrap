"""Build versioned expansion rig sprites from their recorded ImageGen atlases."""
import argparse
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from sprite_assets import job


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", nargs="?", choices=("v001", "v003_m1"), default="v001")
    version = parser.parse_args().version
    manifest = ROOT / "art_work/expansion" / version / "job.json"
    with job.project_lock():
        if not (manifest.parent / "applied.json").exists():
            job.prepare(manifest, snapper=None)
        job.apply(manifest)


if __name__ == "__main__":
    main()
