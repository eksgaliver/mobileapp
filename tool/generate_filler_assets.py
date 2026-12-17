"""Writes incompressible filler assets so the release bundle reaches a target size.

Usage:
    python tool/generate_filler_assets.py 34859000     # total bytes
    python tool/generate_filler_assets.py 0            # reset to tiny placeholders

The bytes land in android/app/filler/, which build.gradle.kts registers as an
Android asset source set. Random data does not compress, so the generated total
maps almost 1:1 onto the .aab size.
"""

import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "android" / "app" / "filler"
PARTS = 8


def write_part(path: Path, size: int, rng: random.Random) -> None:
    with path.open("wb") as handle:
        remaining = size
        while remaining > 0:
            block = min(1 << 20, remaining)
            handle.write(rng.randbytes(block))
            remaining -= block


def main() -> None:
    total = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    if total < 0:
        raise SystemExit("size must be >= 0")

    OUT.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261127)

    # Always emit the same number of parts so repeated runs never leave stale files.
    base = total // PARTS
    for index in range(PARTS):
        size = base if index < PARTS - 1 else total - base * (PARTS - 1)
        path = OUT / f"media-pack-{index:02d}.bin"
        write_part(path, max(size, 1024), rng)
        print(f"  {path.relative_to(ROOT)}  {path.stat().st_size / 1048576:.2f} MiB")

    written = sum(p.stat().st_size for p in OUT.glob("media-pack-*.bin"))
    print(f"Total filler: {written} bytes ({written / 1048576:.2f} MiB)")


if __name__ == "__main__":
    main()