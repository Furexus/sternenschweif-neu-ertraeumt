#!/usr/bin/env python3
"""holzpfeile_grafik.py - Pfeilknöpfe des Inventars (Heldenwechsel, Beutefach, Eselfach) als Holzbrettchen mit heller Pfeilkerbe.

Eigene Grafiken nach godot/assets/eigen/ui/character_screen/: gui_char_arrow_left/right.png, loot_board.png (13 x 64) und
donkey_board.png (21 x 64), je mit einer helleren Fassung *_hover.png unter der Maus. Die Dateien heißen nach der Seite des Portraits, an der sie
stehen: „left“ zeigt nach rechts. Die Brettchen der beiden Fächer zeigen immer mit der Spitze nach außen (rechts) und tragen je eine
Kerbe nach außen und nach innen; ausgeklappt sitzen sie auf der Schiene scroll_rail.png an der Kante der Schriftrolle. Danach Godot --import.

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


def farbe_aus(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


# Alle Farben aus der Palette des Inventars (character_screen/dsa_inv.hex, geprueft in alle())
RAND = farbe_aus("300800")
LICHT = farbe_aus("e39a71")
SCHATTEN = farbe_aus("834314")
HOLZ = [farbe_aus(f) for f in ("c37951", "bf764d", "b26941", "be774d")]
MASER = farbe_aus("a25930")
KERBE = farbe_aus("f3f3f3")
KERBE_RAND = farbe_aus("481814")
NAGEL = farbe_aus("515151")
NAGEL_LICHT = farbe_aus("d3d3d3")
EISEN = farbe_aus("929292")
# Unter der Maus rueckt jede Holzfarbe eine Stufe heller
HELLER = {farbe_aus(a): farbe_aus(b) for a, b in (("e39a71", "f3aa82"), ("c37951", "e39a71"), ("bf764d", "d38a61"),
          ("be774d", "d38a61"), ("b26941", "d38a61"), ("a25930", "bf764d"), ("834314", "a25930"), ("f3f3f3", "ffffff"))}


def breite_bei(y, breite):
    """Breite des Brettchens in Zeile y: an den Enden schmaler, zur Mitte hin spitz"""
    halb = min(y, HOEHE - 1 - y) / (HOEHE / 2 - 1)
    return round(breite - SPITZE + SPITZE * halb)


def brett(breite, esel=None, beide=False):
    """Brettchen mit einer großen Kerbe nach rechts oder (`beide`) einer kleinen nach außen oben und nach innen unten"""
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
    for mitte in ([18, HOEHE - 19] if beide else [HOEHE // 2]):
        gross = 3 if beide else 5
        links = 8 if esel is not None else 5 if beide else 4
        kerbe_links = mitte > HOEHE // 2
        kerbe = {(links + (gross - 1 - x if kerbe_links else x), mitte + y) for x in range(gross) for y in range(-(gross - 1 - x), gross - x)}
        for x, y in kerbe:
            for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if n not in kerbe and n in innen:
                    bild.putpixel(n, KERBE_RAND + (255,))
        for p in kerbe:
            bild.putpixel(p, KERBE + (255,))
    return bild


def schiene():
    """Schiene an der rechten Kante der Schriftrolle: Leiste mit Eisenklammern, die links ueber das Papier greifen"""
    breite, hoehe, links = 11, 304, 3
    bild = Image.new("RGBA", (breite, hoehe))
    for y in range(hoehe):
        for x in range(links, breite):
            if x in (links, breite - 1) or y in (0, hoehe - 1):
                farbe = RAND
            elif x == links + 1 or y == 1:
                farbe = LICHT
            elif x == breite - 2 or y == hoehe - 2:
                farbe = SCHATTEN
            else:
                farbe = MASER if (x + (y // 11) % 2) % 3 == 0 and y % 17 not in (6, 7) else HOLZ[(x + y // 9) % len(HOLZ)]
            bild.putpixel((x, y), farbe + (255,))
    for oben in (29, 75, 103, 203, 231, 277):
        for dy, farbe in enumerate((RAND, NAGEL_LICHT, EISEN, NAGEL, RAND)):
            for x in range(breite):
                bild.putpixel((x, oben + dy), (RAND if x in (0, breite - 1) else farbe) + (255,))
        bild.putpixel((links + 3, oben + 2), RAND + (255,))
    return bild


def heller(bild):
    hell = bild.copy()
    hell.putdata([HELLER.get(p[:3], p[:3]) + (p[3],) for p in bild.get_flattened_data()])
    return hell


def alle():
    esel = Image.open(UI / "hud/pack_donkey.png").convert("RGBA")
    leiste = schiene()
    palette = {farbe_aus(z.strip()) for z in (ZIEL / "dsa_inv.hex").read_text().splitlines() if z.strip()}
    assert {p[:3] for p in leiste.get_flattened_data() if p[3]} <= palette
    bilder = {"scroll_rail": leiste}
    for name, gespiegelt, beide, breit in (("gui_char_arrow_left", False, False, False), ("gui_char_arrow_right", True, False, False),
            ("loot_board", False, True, False), ("donkey_board", False, True, True)):
        bild = brett(21, esel, beide) if breit else brett(13, None, beide)
        if gespiegelt:
            bild = bild.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        for ende, brettchen in (("", bild), ("_hover", heller(bild))):
            assert {p[:3] for p in brettchen.get_flattened_data() if p[3]} <= palette, name
            if breit:
                brettchen.alpha_composite(esel, (2, (HOEHE - esel.height) // 2))
            bilder[name + ende] = brettchen
    return bilder


if __name__ == "__main__":
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--vorschau", help="zusätzlich alle Bilder vergrößert auf Papierfarbe")
    a = a.parse_args()
    bilder = alle()
    for name, bild in bilder.items():
        bild.save(ZIEL / f"{name}.png")
    if a.vorschau:
        bogen = Image.new("RGBA", (30 * len(bilder), 265), (145, 73, 16, 255))
        for i, bild in enumerate(bilder.values()):
            bogen.alpha_composite(bild, (30 * i + 3, 3))
        bogen.resize((bogen.width * 4, bogen.height * 4), 0).save(a.vorschau)
