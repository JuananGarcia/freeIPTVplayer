#!/usr/bin/env python3
"""Pack PNG files into a Windows .ico.

Windows Vista and later accept PNG data embedded directly in an ICO entry, so
no BMP conversion (and therefore no image library) is needed.

Usage: pack_ico.py <output.ico> <input.png> [<input.png> ...]
"""

from __future__ import annotations

import struct
import sys
from pathlib import Path


def png_dimensions(data: bytes) -> tuple[int, int]:
    """Read width and height from a PNG's IHDR chunk."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    # 8-byte signature, 4-byte length, 4-byte 'IHDR', then width and height.
    width, height = struct.unpack(">II", data[16:24])
    return width, height


def pack(output: Path, sources: list[Path]) -> None:
    images = []
    for source in sources:
        data = source.read_bytes()
        width, height = png_dimensions(data)
        if width > 256 or height > 256:
            raise ValueError(f"{source}: ICO entries cap at 256 px")
        images.append((width, height, data))

    # Smallest first keeps the directory tidy and matches what tooling emits.
    images.sort(key=lambda item: item[0])

    count = len(images)
    # ICONDIR: reserved, type (1 = icon), image count.
    header = struct.pack("<HHH", 0, 1, count)

    # Each ICONDIRENTRY is 16 bytes; image data follows the whole directory.
    offset = len(header) + 16 * count
    entries = bytearray()
    payload = bytearray()

    for width, height, data in images:
        entries += struct.pack(
            "<BBBBHHII",
            width % 256,   # 0 means 256
            height % 256,
            0,             # palette size: 0 for PNG/true colour
            0,             # reserved
            1,             # colour planes
            32,            # bits per pixel
            len(data),
            offset,
        )
        payload += data
        offset += len(data)

    output.write_bytes(header + bytes(entries) + bytes(payload))
    print(f"  wrote {output} ({count} sizes, {len(payload) // 1024} KB)")


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 1
    pack(Path(sys.argv[1]), [Path(p) for p in sys.argv[2:]])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
