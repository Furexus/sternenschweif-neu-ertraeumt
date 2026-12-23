#!/usr/bin/env python3
"""schrift_celtic.py - Akzentbuchstaben und Sonderzeichen für die Pixelart-Schrift CelticTime (G17.7).

`godot/assets/eigen/fonts/CelticTime_ger.ttf` (vom Nutzer geliefert, Überschriften und Werte im Charakterbildschirm,
in der Erschaffung und im Einrichtungsbildschirm) kennt nur ASCII, Umlaute, ß und einige Zeichen aus Latin-1 (114
Glyphen). Fehlende Zeichen zeichnet Godot mit einer Systemschrift in anderer Größe. Die Schrift ist auf einem Raster
von 64 Einheiten gezeichnet (16 px bei Größe 16, je Pixel ein Quadrat); dieses Skript

1. liest jede vorhandene Glyphe als Pixelbild (Mitte jeder Rasterzelle innen oder außen),
2. ergänzt mit derselben Logik wie bei FONT.NVF (`tools/schrift_zusatz.py`) Akzentbuchstaben, zusammengesetzte
   Zeichen (Æ, „…“, „->“ für →, „<<“ für «) und Zuordnungen (Ø → O …),
3. schreibt die neuen Glyphen als Rechtecke je Pixelreihe zurück in dieselbe Datei.

Vorhandene Glyphen bleiben unverändert; ein zweiter Lauf fügt nichts mehr hinzu.

  python tools/schrift_celtic.py [--pruefen]
"""

import os
import sys

from fontTools.pens.pointInsidePen import PointInsidePen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

import schrift_zusatz

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DATEI = os.path.join(REPO, "godot", "assets", "eigen", "fonts", "CelticTime_ger.ttf")
PIXEL = 64
OBEN = 512          # Oberkante von Zeile 0: eine Zeile über den Großbuchstaben (7 Pixel hoch), wie Zeile 0 bei FONT.NVF
UNTEN = -192        # Unterlänge (3 Pixel)


def lesen(font, name):
    """Glyphe als schrift_zusatz.Glyphe (Zeilen ab OBEN) und Breite in Pixeln"""
    gs = font.getGlyphSet()
    glyf = font["glyf"][name]
    breite = -(-glyf.xMax // PIXEL) if glyf.numberOfContours else 0
    zeilen = []
    for r in range((OBEN - UNTEN) // PIXEL):
        y = OBEN - PIXEL * r - PIXEL // 2
        zeile = ""
        for x in range(breite):
            pen = PointInsidePen(gs, (x * PIXEL + PIXEL // 2, y))
            gs[name].draw(pen)
            zeile += "#" if pen.getResult() else "."
        zeilen.append(zeile)
    return schrift_zusatz.Glyphe(zeilen), breite


def uhrzeigersinn(font, name):
    """Laufrichtung der Umrisse der Schrift (am Punkt) – neue Rechtecke laufen genauso"""
    glyf = font["glyf"][name]
    koord, enden, _ = glyf.getCoordinates(font["glyf"])
    punkte = list(koord)[: enden[0] + 1]
    flaeche = sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in zip(punkte, punkte[1:] + punkte[:1]))
    return flaeche < 0


def zeichnen(glyphe, im_uhrzeigersinn):
    pen = TTGlyphPen(None)
    for i, zeile in enumerate(glyphe.zeilen):
        y1 = OBEN - PIXEL * (i + glyphe.oben)
        y0 = y1 - PIXEL
        x = 0
        while x < len(zeile):
            if zeile[x] != "#":
                x += 1
                continue
            anfang = x
            while x < len(zeile) and zeile[x] == "#":
                x += 1
            a, b = anfang * PIXEL, x * PIXEL
            ecken = [(a, y0), (a, y1), (b, y1), (b, y0)]
            if not im_uhrzeigersinn:
                ecken.reverse()
            pen.moveTo(ecken[0])
            for ecke in ecken[1:]:
                pen.lineTo(ecke)
            pen.closePath()
    return pen.glyph()


def main():
    font = TTFont(DATEI)
    cmap = font.getBestCmap()
    vorhanden, namen = {}, {}
    for code, name in cmap.items():
        if code < 0x20 or code == 0x3000:
            continue
        glyphe, _ = lesen(font, name)
        vorhanden[chr(code)] = glyphe
        namen[chr(code)] = name
    neu, gleich = schrift_zusatz.ergaenzen(vorhanden, True, 1, schatten=False, muster=0)
    neu = {z: g for z, g in neu.items() if not 0x300 <= ord(z) < 0x370}   # kombinierende Zeichen: Godot zeichnet sie nicht
    if "--pruefen" in sys.argv:
        print(f"{os.path.relpath(DATEI, REPO)}: {len(cmap)} Zeichen, es fehlen {len(neu)} (+{len(gleich)} Zuordnungen)")
        sys.exit(1 if neu or gleich else 0)
    richtung = uhrzeigersinn(font, cmap[ord(".")])
    reihenfolge = list(font.getGlyphOrder())
    for z, glyphe in neu.items():
        name = "uni%04X" % ord(z)
        font["glyf"][name] = zeichnen(glyphe, richtung)
        if name not in reihenfolge:
            reihenfolge.append(name)
        font["hmtx"][name] = ((glyphe.breite + 1) * PIXEL if glyphe.breite else 0, 0)
        namen[z] = name
    font.setGlyphOrder(reihenfolge)
    font["glyf"].glyphOrder = reihenfolge
    for z, ziel in gleich.items():
        namen[z] = namen[ziel]
    for tabelle in font["cmap"].tables:
        if tabelle.isUnicode():
            for z in list(neu) + list(gleich):
                tabelle.cmap[ord(z)] = namen[z]
    for glyph_name in neu:
        font["glyf"][namen[glyph_name]].recalcBounds(font["glyf"])
    font.save(DATEI)
    print(f"{os.path.relpath(DATEI, REPO)}: {len(neu)} Glyphen und {len(gleich)} Zuordnungen ergänzt, "
          f"jetzt {len(font.getBestCmap())} Zeichen")


if __name__ == "__main__":
    main()
