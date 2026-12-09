#!/usr/bin/env python3
"""Paints over the thin lime border the emulator's screencap has on every edge
of a screenshot taken under the integration test.

Each border pixel row or column is replaced by the one just inside it, so the
image keeps its size (1480 x 3322 for the Play shots).

    tool/clean_android_border.py <png> [<png> ...]
"""
import sys

from PIL import Image

BORDER = 7  # px: 3 solid plus the blended edge


def clean(path: str) -> None:
    image = Image.open(path).convert("RGB")
    width, height = image.size
    pixels = image.load()
    for y in range(height):
        for x in range(BORDER):
            pixels[x, y] = pixels[BORDER, y]
            pixels[width - 1 - x, y] = pixels[width - 1 - BORDER, y]
    for x in range(width):
        for y in range(BORDER):
            pixels[x, y] = pixels[x, BORDER]
            pixels[x, height - 1 - y] = pixels[x, height - 1 - BORDER]
    image.save(path)


if __name__ == "__main__":
    for name in sys.argv[1:]:
        clean(name)
