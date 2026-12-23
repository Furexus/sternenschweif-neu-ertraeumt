#!/usr/bin/env python3
"""Hintergrund des Inventars, der Charaktererschaffung und der Credits: nahtlos kachelbare Bruchsteinmauer (96 x 96,
eigene Grafik, vollständig berechnet: Steine unterschiedlicher Größe, Licht von links oben, raue Oberfläche).

    python tools/ziegel_grafik.py        -> godot/assets/eigen/ui/character_screen/background_tile_update.png
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ZIEL = Path(__file__).resolve().parents[1] / "godot/assets/eigen/ui/character_screen/background_tile_update.png"
N = 96
# dunkel -> hell
FARBEN = np.array([(14, 2, 2), (26, 6, 3), (38, 8, 3), (50, 11, 3), (63, 14, 4), (77, 20, 5), (92, 29, 7), (108, 41, 10),
                   (126, 56, 16), (146, 74, 28)])
FUGE, SCHATTEN = (10, 3, 6), (20, 14, 26)
# Lagen: (Höhe, Breiten der Steine, Versatz); je Lage zusammen 96
LAGEN = [(17, (31, 22, 43), 5), (13, (24, 39, 33), 20), (20, (44, 27, 25), 11), (14, (20, 34, 42), 31), (19, (37, 35, 24), 2),
         (13, (29, 41, 26), 17)]


def rauschen(rng, weite):
    """Nahtloses, weiches Rauschen: Zufallsraster mit `weite` Feldern, an den Rändern fortgesetzt"""
    g = rng.random((weite, weite))
    p = np.arange(N) * weite / N
    i, f = p.astype(int), p % 1
    f = f * f * (3 - 2 * f)
    j = (i + 1) % weite
    oben = g[i][:, i] * (1 - f) + g[i][:, j] * f
    unten = g[j][:, i] * (1 - f) + g[j][:, j] * f
    return oben * (1 - f[:, None]) + unten * f[:, None]


def mauer(seed=7):
    rng = np.random.RandomState(seed)
    bild = np.zeros((N, N, 3), np.uint8)
    bild[:] = FUGE
    flaeche = rauschen(rng, 12) * 0.5 + rauschen(rng, 32) * 0.35 + rng.random((N, N)) * 0.15
    y0 = 0
    for hoehe, breiten, x0 in LAGEN:
        for breite in breiten:
            grund = rng.uniform(2.4, 4.6)
            schraeg = rng.uniform(-0.6, 0.6)
            ecken = rng.randint(1, 4, 4)
            for y in range(hoehe - 1):
                for x in range(breite - 1):
                    l, r, o, u = x, breite - 2 - x, y, hoehe - 2 - y
                    if l + o < ecken[0] or r + o < ecken[1] or l + u < ecken[2] or r + u < ecken[3]:
                        continue
                    py, px = (y0 + y) % N, (x0 + x) % N
                    wert = grund + (flaeche[py, px] - 0.5) * 6 + schraeg * (x / breite - 0.5) * 2
                    wert += 2.4 * (o == 0) + 1.6 * (l == 0) + 0.8 * (o == 1) - 1.6 * (u == 0) - 1.4 * (r == 0) - 0.6 * (u == 1)
                    if u == 0 and flaeche[py, px] < 0.42:
                        bild[py, px] = SCHATTEN
                    else:
                        bild[py, px] = FARBEN[int(np.clip(round(wert), 0, len(FARBEN) - 1))]
            # ein paar Meißelspuren: kurze Schrägen, oben hell, darunter dunkel
            for _ in range(rng.randint(1, 4)):
                x, y = rng.randint(4, max(5, breite - 9)), rng.randint(3, hoehe - 4)
                for i in range(rng.randint(3, 7)):
                    if x + i < breite - 3 and 2 < y - i // 2:
                        bild[(y0 + y - i // 2) % N, (x0 + x + i) % N] = FARBEN[min(9, int(grund) + 3)]
                        bild[(y0 + y - i // 2 + 1) % N, (x0 + x + i) % N] = FARBEN[max(0, int(grund) - 2)]
            x0 += breite
        y0 += hoehe
    return Image.fromarray(bild)


if __name__ == "__main__":
    ziel = Path(sys.argv[1]) if len(sys.argv) > 1 else ZIEL
    mauer().save(ziel)
    print(ziel)
