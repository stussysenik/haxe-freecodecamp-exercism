#!/usr/bin/env python3
"""Writes the home-screen icons: ink field, one light rule — the caret the app is named for.

Run once (`python3 tools/icon.py`); the PNGs are committed. Kept here so the mark is a
statement of the design rather than a binary nobody can re-derive, and so a change to the
grays is a two-line edit rather than a trip through an image editor.

No dependencies: a PNG is a zlib stream of filtered scanlines plus three chunks.
"""

import struct
import zlib
from pathlib import Path

INK = 0x11  # same gray as --ink in style.css
PAPER = 0xF2  # the rule, one step off white


def png(size: int) -> bytes:
    # The rule sits on the baseline of an imaginary line of text: a wide, thin underscore.
    left, right = round(size * 0.22), round(size * 0.78)
    top, bottom = round(size * 0.60), round(size * 0.68)

    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter: none
        for x in range(size):
            lit = top <= y < bottom and left <= x < right
            raw.append(PAPER if lit else INK)

    def chunk(kind: bytes, body: bytes) -> bytes:
        return (struct.pack(">I", len(body)) + kind + body
                + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF))

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 0, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
            + chunk(b"IEND", b""))


if __name__ == "__main__":
    public = Path(__file__).resolve().parent.parent / "public"
    for size in (180, 192, 512):
        (public / f"icon-{size}.png").write_bytes(png(size))
        print(f"public/icon-{size}.png")
