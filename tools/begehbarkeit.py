# -*- coding: utf-8 -*-
"""begehbarkeit.py - Ist ein Feldmodell begehbar?

Regel: Der Rand eines Quadrats mit halber Feldbreite um den Zielpunkt (16 Punkte je Seite, 1/32 Feld Schrittweite)
muss vollständig auf den Bodenpolygonen des Feldes liegen. Bodenpolygone sind die Flächen des Feldmodells mit Flag
0x80. Ohne solche Fläche ist ein Feld nie betretbar (Wände, Häuser, Sumpfboden).

Vereinfachung: geprüft wird ein Feld allein, Mittelpunkt (0,0); ein Quadrat von +-42 Modelleinheiten (172/4) liegt
immer im eigenen Feld.

Aufruf: python tools/begehbarkeit.py MODELL.3D [...]   nltmap.ist_begehbar nutzt diese Regel für den Export.
"""
import os
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(REPO, "tools"))
import nlt3d   # noqa: E402

HALB = 172 / 4.0      # halbe Seitenlänge des Prüfquadrats
PUNKTE = 16


def _innen(x, z, poly):
    c = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            c = not c
    return c


def _auf_rand(x, z, poly, eps=0.01):
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if min(x1, x2) - eps <= x <= max(x1, x2) + eps and min(z1, z2) - eps <= z <= max(z1, z2) + eps:
            if abs((x2 - x1) * (z - z1) - (z2 - z1) * (x - x1)) <= eps * (abs(x2 - x1) + abs(z2 - z1) + 1):
                return True
    return False


def bodenpolygone(pfad):
    modell, _ = nlt3d.load(pfad)
    if not modell:
        return []
    v = modell["vertices"]
    return [[(v[i]["pos"][0], v[i]["pos"][2]) for i in f["vertices"]]
            for f in modell["faces"] if f["flags"] & 0x80]


def begehbar(datei, root=None):
    pfad = os.path.join(root or os.path.join(REPO, "extracted", "STAR", "3D"), datei)
    if not os.path.exists(pfad):
        return None
    polys = bodenpolygone(pfad)
    if not polys:
        return False
    pkt = []
    for i in range(PUNKTE + 1):
        t = -HALB + 2 * HALB * i / PUNKTE
        pkt += [(t, -HALB), (t, HALB), (-HALB, t), (HALB, t)]
    return all(any(_innen(x, z, p) or _auf_rand(x, z, p) for p in polys) for x, z in pkt)


def main():
    for m in sys.argv[1:]:
        print("%-14s %s" % (m, {True: "begehbar", False: "gesperrt", None: "(fehlt)"}[begehbar(m)]))


if __name__ == "__main__":
    main()
