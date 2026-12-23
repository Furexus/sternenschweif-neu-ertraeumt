#!/usr/bin/env python3
"""Symbol des Abschnitts „Gegner“ im Tagebuch (A97, ES-1): ein Totenschädel, 24 x 24, eigene Pixelgrafik.

    python tools/tagebuch_gegner.py      -> godot/assets/eigen/ui/diary/enemies.png
"""
from pathlib import Path
from PIL import Image

ZIEL = Path(__file__).resolve().parent.parent / "godot" / "assets" / "eigen" / "ui" / "diary" / "enemies.png"
FARBEN = {"#": (58, 40, 24), "o": (244, 234, 206), "s": (206, 188, 150), "d": (164, 140, 104), "r": (168, 24, 20),
          "b": (40, 28, 20)}
SCHAEDEL = ["......########......",
            "....##oooooooo##....",
            "...#oooooooooooo#...",
            "..#ooooooooooooos#..",
            "..#ooooooooooooss#..",
            ".#oooooooooooooosd#.",
            ".#oooooooooooooosd#.",
            ".#oobbbbooobbbbosd#.",
            ".#obbbbbbobbbbbbsd#.",
            ".#obbrrbbobbrrbbsd#.",
            ".#obbrrbbobbrrbbsd#.",
            ".#oobbbbooobbbbssd#.",
            "..#ooooobbbooosssd#.",
            "..##ooobbbbbooss##..",
            "....#oooooooosd#....",
            "....#obobobobsd#....",
            "....#obobobobsd#....",
            "....#oooooooosd#....",
            ".....#sssssssd#.....",
            "......########......"]


def main() -> None:
    bild = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for y, zeile in enumerate(SCHAEDEL):
        for x, zeichen in enumerate(zeile):
            if zeichen in FARBEN:
                bild.putpixel((x + 2, y + 2), FARBEN[zeichen] + (255,))
    ZIEL.parent.mkdir(parents=True, exist_ok=True)
    bild.save(ZIEL)
    print("geschrieben:", ZIEL)


if __name__ == "__main__":
    main()
