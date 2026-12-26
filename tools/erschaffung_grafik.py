#!/usr/bin/env python3
"""Eigene Pixelgrafiken der Charaktererschaffung nach godot/assets/eigen/ui/character_generation/ (eigene Arbeit, im Repo;
weiß wie Sichern und Laden):

  undo.png, redo.png   Rückgängig und Vorwärts (15 × 13): gebogener Pfeil nach links bzw. rechts

    python tools/erschaffung_grafik.py
"""
from pathlib import Path

from PIL import Image

ZIEL = Path(__file__).resolve().parent.parent / "godot/assets/eigen/ui/character_generation"
PFEIL = [
    "....#..........",
    "...##..........",
    "..###..........",
    ".##########....",
    "############...",
    ".############..",
    "..###.....###..",
    "...##......###.",
    "....#......###.",
    "...........###.",
    "..........###..",
    ".....########..",
    ".....######....",
]


def main():
    bild = Image.new("RGBA", (len(PFEIL[0]), len(PFEIL)))
    for y, zeile in enumerate(PFEIL):
        for x, z in enumerate(zeile):
            if z == "#":
                bild.putpixel((x, y), (255, 255, 255, 255))
    bild.save(ZIEL / "undo.png")
    bild.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(ZIEL / "redo.png")


if __name__ == "__main__":
    main()
