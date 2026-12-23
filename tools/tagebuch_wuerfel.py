#!/usr/bin/env python3
"""Symbol des Würfelprotokolls im Tagebuch (A117): zwei Knochenwürfel, 24 x 24, eigene Pixelgrafik.

    python tools/tagebuch_wuerfel.py      -> godot/assets/eigen/ui/diary/rolls.png
"""
from pathlib import Path
from PIL import Image

ZIEL = Path(__file__).resolve().parent.parent / "godot" / "assets" / "eigen" / "ui" / "diary" / "rolls.png"
FARBEN = {"#": (58, 40, 24), "o": (244, 234, 206), "s": (206, 188, 150), "d": (164, 140, 104), "r": (168, 24, 20),
          "b": (40, 28, 20)}
# Vorderseite o, rechte Seite d, Oberseite s; Augen r (die Eins) und b
WUERFEL_GROSS = ["..############",
                 ".#ssssssssss##",
                 "#sssssssssss#d",
                 "############dd",
                 "#oooooooooo#dd",
                 "#obboooobbo#dd",
                 "#obboooobbo#dd",
                 "#oooooooooo#dd",
                 "#oooooooooo#dd",
                 "#obboooobbo#dd",
                 "#obboooobbo#d#",
                 "#oooooooooo##.",
                 "############.."]
WUERFEL_KLEIN = ["..#########",
                 ".#sssssss##",
                 "#########d#",
                 "#ooooooo#d#",
                 "#ooooooo#d#",
                 "#ooorroo#d#",
                 "#ooorroo#d#",
                 "#ooooooo#d#",
                 "#ooooooo##.",
                 "#########.."]


def main() -> None:
    bild = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for zeilen, x0, y0 in ((WUERFEL_KLEIN, 12, 1), (WUERFEL_GROSS, 1, 10)):
        for y, zeile in enumerate(zeilen):
            for x, zeichen in enumerate(zeile):
                if zeichen in FARBEN:
                    bild.putpixel((x0 + x, y0 + y), FARBEN[zeichen] + (255,))
    ZIEL.parent.mkdir(parents=True, exist_ok=True)
    bild.save(ZIEL)
    print("geschrieben:", ZIEL)


if __name__ == "__main__":
    main()
