#!/usr/bin/env python3
"""
inventar_grafik.py - eigene Pixelgrafiken des Inventarbildschirms (keine Originaldaten)

Erzeugt nach godot/assets/eigen/ui/character_screen/:
- combat_socket.png: Kreissockel 27 x 27 für AT, PA und BP (Farbe und Form wie im Mockup des Nutzers, 11.11.2026)

    python tools/inventar_grafik.py
"""
import os

from PIL import Image

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(WURZEL, "godot", "assets", "eigen", "ui", "character_screen")
SOCKEL_FARBE = (63, 16, 17, 255)
# Halbe Breite je Zeile der oberen Hälfte (Zeile 0 bis 13); die untere Hälfte spiegelt
SOCKEL_ZEILEN = [3, 6, 7, 8, 9, 10, 11, 12, 12, 12, 13, 13, 13, 13]


def sockel():
    groesse = 27
    bild = Image.new("RGBA", (groesse, groesse), (0, 0, 0, 0))
    mitte = groesse // 2
    for y in range(groesse):
        halb = SOCKEL_ZEILEN[min(y, groesse - 1 - y)]
        for x in range(mitte - halb, mitte + halb + 1):
            bild.putpixel((x, y), SOCKEL_FARBE)
    bild.save(os.path.join(ZIEL, "combat_socket.png"))


def main():
    os.makedirs(ZIEL, exist_ok=True)
    sockel()
    print("geschrieben:", os.path.relpath(ZIEL, WURZEL))


if __name__ == "__main__":
    main()
