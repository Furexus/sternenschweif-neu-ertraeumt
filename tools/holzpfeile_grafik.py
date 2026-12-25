#!/usr/bin/env python3
"""holzpfeile_grafik.py - Pfeilknöpfe des Inventars (Heldenwechsel, Beutefach, Eselfach) als Holzbrettchen mit heller Pfeilkerbe.

Eigene Grafiken nach godot/assets/eigen/ui/character_screen/: gui_char_arrow_left/right.png (13 x 64) und donkey_arrow_out/in.png
(24 x 64), je mit einer helleren Fassung *_hover.png unter der Maus. Die Dateien heißen nach der Seite des Portraits, an der sie
stehen: „left“ und „out“ zeigen nach rechts. Danach Godot --import.

  python tools/holzpfeile_grafik.py [--vorschau screens/holzpfeile.png]
"""
import argparse
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parent.parent
UI = REPO / "godot/assets/eigen/ui"
ZIEL = UI / "character_screen"
HOEHE = 64
SPITZE = 5   # so weit läuft das Brettchen spitz zu
RAND = (42, 20, 6)
LICHT = (247, 206, 134)
SCHATTEN = (122, 66, 22)
HOLZ = [(214, 152, 78), (204, 140, 68), (192, 128, 58), (208, 146, 72)]
MASER = (170, 106, 44)
KERBE = (255, 244, 208)
KERBE_RAND = (84, 40, 10)
NAGEL = (74, 70, 72)
NAGEL_LICHT = (196, 192, 188)


def breite_bei(y, breite):
    """Breite des Brettchens in Zeile y: an den Enden schmaler, zur Mitte hin spitz"""
    halb = min(y, HOEHE - 1 - y) / (HOEHE / 2 - 1)
    return round(breite - SPITZE + SPITZE * halb)


def brett(breite, esel=None):
    bild = Image.new("RGBA", (breite, HOEHE))
    innen = {(x, y) for y in range(1, HOEHE - 1) for x in range(breite_bei(y, breite))}
    for x, y in innen:
        nachbarn = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
        if any(n not in innen for n in nachbarn):
            farbe = RAND
        elif (x, y - 1) in innen and (x, y - 2) not in innen or x == 1:
            farbe = LICHT
        elif (x + 2, y) not in innen or (x, y + 2) not in innen:
            farbe = SCHATTEN
        else:
            # Maserung laengs, leicht geschwungen
            welle = x + (1 if (y // 9) % 2 else 0)
            farbe = MASER if welle % 4 == 2 and y % 13 not in (4, 5) else HOLZ[(x + y // 7) % len(HOLZ)]
        bild.putpixel((x, y), farbe + (255,))
    for y in (6, HOEHE - 8):
        for dx, dy, farbe in ((0, 0, NAGEL_LICHT), (1, 0, NAGEL), (0, 1, NAGEL), (1, 1, RAND)):
            bild.putpixel((3 + dx, y + dy), farbe + (255,))
    # Pfeilkerbe in der Mitte bzw. ueber und unter dem Esel
    for mitte in ([HOEHE // 2] if esel is None else [18, HOEHE - 19]):
        gross = 5 if esel is None else 3
        links = 4 if esel is None else breite // 2 - 2
        kerbe = {(links + x, mitte + y) for x in range(gross) for y in range(-(gross - 1 - x), gross - x)}
        for x, y in kerbe:
            for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if n not in kerbe and n in innen:
                    bild.putpixel(n, KERBE_RAND + (255,))
        for p in kerbe:
            bild.putpixel(p, KERBE + (255,))
    return bild


def heller(bild):
    r, g, b, a = bild.split()
    return Image.merge("RGBA", [k.point(lambda v: min(255, round(v * 1.18 + 10))) for k in (r, g, b)] + [a])


def alle():
    esel = Image.open(UI / "hud/pack_donkey.png").convert("RGBA")
    rechts, rechts_breit = brett(13), brett(24, esel)
    bilder = {}
    for name, zeigt_rechts, breit in (("gui_char_arrow_left", True, False), ("gui_char_arrow_right", False, False),
                                      ("donkey_arrow_out", True, True), ("donkey_arrow_in", False, True)):
        bild = (rechts_breit if breit else rechts).copy()
        if not zeigt_rechts:
            bild = bild.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if breit:   # der Esel selbst wird nicht gespiegelt
            x = 3 if zeigt_rechts else bild.width - esel.width - 3
            bild.alpha_composite(esel, (x, (HOEHE - esel.height) // 2))
        bilder[name] = bild
        bilder[name + "_hover"] = heller(bild)
    return bilder


if __name__ == "__main__":
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--vorschau", help="zusätzlich alle Bilder vergrößert auf Papierfarbe")
    a = a.parse_args()
    bilder = alle()
    for name, bild in bilder.items():
        bild.save(ZIEL / f"{name}.png")
    if a.vorschau:
        bogen = Image.new("RGBA", (30 * len(bilder), 70), (145, 73, 16, 255))
        for i, bild in enumerate(bilder.values()):
            bogen.alpha_composite(bild, (30 * i + 3, 3))
        bogen.resize((bogen.width * 6, bogen.height * 6), 0).save(a.vorschau)
