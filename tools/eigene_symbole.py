#!/usr/bin/env python3
"""Eigene Aktionssymbole der 3D-Ansicht und der Gebäude (24 x 24, keine Originaldaten), Nummern ab 900 (`Hud.OWN_ICONS_FROM`).

    python tools/eigene_symbole.py      -> godot/assets/eigen/ui/icons/900.png (Faust: Streit suchen, A126)
"""
from pathlib import Path
from PIL import Image

ZIEL = Path(__file__).resolve().parent.parent / "godot" / "assets" / "eigen" / "ui" / "icons"
FARBEN = {".": (0, 0, 0), "k": (44, 20, 12), "h": (248, 208, 168), "m": (224, 164, 120), "d": (176, 108, 72), "s": (120, 64, 40),
          "r": (156, 28, 24), "R": (204, 52, 40), "q": (100, 12, 16), "y": (252, 216, 72), "o": (240, 136, 32), "w": (255, 248, 200)}
FAUST = [
    "........................",
    "..y..........y.......y..",
    "...y...kkkk..y......y...",
    "....y.khhhmkkkk....y....",
    ".....khhhhmmhhhkkk......",
    ".....khhhmmkhhhmmhkk....",
    "yy...khhmmdkhhmmkhhmk.yy",
    ".....khmmddkhmmdkhhmkk..",
    ".....kmmddskmmddkhmmkhk.",
    "....kkkddsskmddskmmdkhmk",
    "...khhhkkkskddsskmddkmmk",
    "...khhhhhmmkkkssksdskmdk",
    "...kmhhhhmmmdkkkkkssksdk",
    "...kmmmmmmmdddskmmkkkssk",
    "....kdmmmmddddskmmmddkk.",
    "....kddddddddskmmmmdddk.",
    ".y...kssssssskmmmmdddsk.",
    "y.....kkkkkkkmmmmdddssk.",
    ".......kdmmmmmmmdddssk..",
    "........kddmmmmdddssk...",
    "........kRRRRRRrrrqqk...",
    ".......kRRRRRRrrrrqqqk..",
    ".......krrrrrrrrrqqqqk..",
    "........kkkkkkkkkkkkk...",
]
SYMBOLE = {900: FAUST}


def main() -> None:
    ZIEL.mkdir(parents=True, exist_ok=True)
    for nummer, zeilen in SYMBOLE.items():
        bild = Image.new("RGBA", (24, 24), (0, 0, 0, 255))
        for y, zeile in enumerate(zeilen):
            assert len(zeile) == 24, (nummer, y, len(zeile))
            for x, zeichen in enumerate(zeile):
                bild.putpixel((x, y), FARBEN[zeichen] + (255,))
        bild.save(ZIEL / f"{nummer:03d}.png")
        print(ZIEL / f"{nummer:03d}.png")


if __name__ == "__main__":
    main()
