#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""palette_godot.py - Farbtabellen (LUT) für den Palettenbegrenzer der 3D-Ansicht (G3.5d).

Je Szenenpalette des Originals (TOWNPAL, NATPAL, BIN1PAL, BING2PAL, FIN1PAL-FIN3PAL, PHEXTEMP,
BLUT; Feld 4 der Orts- und Dungeontabellen des Originals, aus `extracted/STAR/AIF/*_palette.json`)
und für alle zusammen (ALL) eine 3D-Farbtabelle mit 32 Stufen je Kanal: Zelle (r, g, b) enthält die nächstgelegene Palettenfarbe (Abstand nach
"redmean"). Gespeichert als PNG 1024 x 32: x = b * 32 + r, y = g. Der Shader
`locations/sky/palette_limit.gdshader` schlägt jede Bildfarbe darin nach.

    python tools/palette_godot.py
    python tools/palette_godot.py -o godot/assets/nlt/ui/palettes
"""

import argparse
import json
import os

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
QUELLE = os.path.join(REPO, "extracted", "STAR", "AIF")
ZIEL = os.path.join(REPO, "godot", "assets", "nlt", "ui", "palettes")
SZENENPALETTEN = ["TOWNPAL", "NATPAL", "BIN1PAL", "BING2PAL", "FIN1PAL", "FIN2PAL", "FIN3PAL", "PHEXTEMP",
                  "BLUT"]
STUFEN = 32


def farben(datei):
    werte = [c for c in json.load(open(datei, encoding="utf-8"))["colors"] if c]
    return sorted(set(werte))


def lut(palette):
    pal = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in palette], dtype=np.float32)
    achse = (np.arange(STUFEN, dtype=np.float32) + 0.5) * 256.0 / STUFEN
    b, g, r = np.meshgrid(achse, achse, achse, indexing="ij")
    zellen = np.stack([r.ravel(), g.ravel(), b.ravel()], axis=1)
    bild = np.zeros((zellen.shape[0], 3), dtype=np.uint8)
    for start in range(0, zellen.shape[0], 4096):
        teil = zellen[start:start + 4096, None, :]
        rmean = (teil[..., 0] + pal[None, :, 0]) / 2.0
        d = teil - pal[None, :, :]
        abstand = (2 + rmean / 256) * d[..., 0] ** 2 + 4 * d[..., 1] ** 2 + (2 + (255 - rmean) / 256) * d[..., 2] ** 2
        bild[start:start + 4096] = pal[np.argmin(abstand, axis=1)].astype(np.uint8)
    # Reihenfolge der Zellen: b außen, g, r innen -> (b, g, r); Bild x = b * 32 + r, y = g
    wuerfel = bild.reshape(STUFEN, STUFEN, STUFEN, 3)
    return np.concatenate([wuerfel[i] for i in range(STUFEN)], axis=1)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-o", "--out", default=ZIEL)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    alle = set()
    dateien = [os.path.join(QUELLE, n + "_palette.json") for n in SZENENPALETTEN]
    dateien = [d for d in dateien if os.path.exists(d)]
    if not dateien:
        raise SystemExit("Keine Szenenpaletten in %s (erst tools/nlt.py unpack)." % QUELLE)
    for datei in dateien:
        name = os.path.basename(datei)[:-len("_palette.json")]
        palette = farben(datei)
        alle.update(palette)
        Image.fromarray(lut(palette)).save(os.path.join(a.out, name + "_lut.png"))
        print("%s: %d Farben" % (name, len(palette)))
    Image.fromarray(lut(sorted(alle))).save(os.path.join(a.out, "ALL_lut.png"))
    print("ALL: %d Farben -> %s" % (len(alle), a.out))


if __name__ == "__main__":
    main()
