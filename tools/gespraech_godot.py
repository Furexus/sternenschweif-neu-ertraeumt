#!/usr/bin/env python3
"""Grafiken des Gesprächsfensters (G6.6) aus TALKMASK.AIF nach godot/assets/nlt/ui/talk/.

Das Original (320 × 200) hat links die helle Steinfläche für Portrait und Text, rechts die dunklere für die
Stichwörter, dazwischen eine 6 Pixel breite Trennleiste, oben rechts im linken Teil das Tagebuch-Symbol.
Für das 16:9-Fenster in Godot (640 × 360, alle Pixel 1:1 wie im Original; nur die Flächen sind größer) entstehen
daraus:

  stone_light.png   kachelbare Steinfläche (aus der linken Fläche, Ränder überblendet, auf ihre Farben zurückgesetzt)
  stone_dark.png    dieselbe Fläche abgedunkelt wie die rechte Seite (Farben der rechten Fläche)
  divider.png       die Trennleiste (6 Pixel breit, senkrecht kachelbar)
  book.png          das Tagebuch-Symbol (41 × 28 ab 170, 6)
  book_pressed.png  dasselbe mit grünem Ring einen Pixel innen (so zeigt es das Original nach dem Anklicken)

Quelle ist die von `tools/nlt.py unpack` erzeugte extracted/STAR/AIF/TALKMASK.png. Nur ungefähr wie das
Original, nicht pixelgleich (Nutzerwunsch: „ungefähr reicht“).

    python tools/gespraech_godot.py
"""
import argparse
import os

import numpy as np
from PIL import Image

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
QUELLE = os.path.join(WURZEL, "extracted", "STAR", "AIF", "TALKMASK.png")
ZIEL = os.path.join(WURZEL, "godot", "assets", "nlt", "ui", "talk")

# Ausschnitt der linken Steinfläche ohne Rand und Buch (x0, y0, x1, y1)
HELL = (6, 38, 206, 194)
# Ausschnitt der rechten Fläche (nur für ihre Farben und Helligkeit)
DUNKEL = (225, 8, 314, 194)
# Trennleiste zwischen den Flächen (x 216–221) und der senkrecht kachelbare Ausschnitt
LEISTE = (216, 40, 222, 190)
BUCH = (170, 6, 211, 34)
GRUEN = (24, 101, 0)
# Breite der Überblendung an den Kachelrändern
UEBERGANG = 24
# Pixelgröße im Godot-Fenster: 1:1 wie im Original (Nutzerentscheidung 06.11.2026)
SKALA = 1


def farben(bild: np.ndarray) -> np.ndarray:
    """Die Farben eines Ausschnitts (n × 3)."""
    return np.unique(bild.reshape(-1, 3), axis=0)


def auf_farben(bild: np.ndarray, palette: np.ndarray) -> np.ndarray:
    """Jedes Pixel auf die nächste Farbe der Palette setzen (Pixel-Look ohne Mischfarben)."""
    flach = bild.reshape(-1, 1, 3).astype(float)
    abstand = ((flach - palette[None, :, :].astype(float)) ** 2).sum(axis=2)
    return palette[abstand.argmin(axis=1)].reshape(bild.shape).astype(np.uint8)


def kachelbar(bild: np.ndarray, rand: int, waagrecht: bool = True) -> np.ndarray:
    """Kachelbar machen: das um die halbe Größe verschobene Bild an den Rändern einblenden. Am Rand steht dann
    die (nahtlose) Mitte des verschobenen Bilds, in der Mitte das Original."""
    h, w = bild.shape[:2]
    gewicht_y = np.clip(np.minimum(np.arange(h), np.arange(h)[::-1]) / rand, 0, 1)
    if waagrecht:
        gewicht_x = np.clip(np.minimum(np.arange(w), np.arange(w)[::-1]) / rand, 0, 1)
        maske = np.minimum(gewicht_y[:, None], gewicht_x[None, :])
        verschoben = np.roll(np.roll(bild, h // 2, axis=0), w // 2, axis=1)
    else:
        maske = np.repeat(gewicht_y[:, None], w, axis=1)
        verschoben = np.roll(bild, h // 2, axis=0)
    maske = maske[:, :, None]
    return bild * maske + verschoben * (1 - maske)


def abdunkeln(bild: np.ndarray, quelle: np.ndarray, ziel: np.ndarray) -> np.ndarray:
    """Die helle Fläche auf die Helligkeit und Farben der dunklen bringen."""
    faktor = ziel.reshape(-1, 3).mean(axis=0) / quelle.reshape(-1, 3).mean(axis=0)
    return auf_farben(np.clip(bild * faktor[None, None, :], 0, 255), farben(ziel))


def groesser(bild: np.ndarray) -> Image.Image:
    """In der Pixelgröße `SKALA`, ohne Glätten."""
    b = Image.fromarray(bild)
    return b.resize((b.width * SKALA, b.height * SKALA), Image.NEAREST)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--quelle", default=QUELLE)
    ap.add_argument("-o", "--ziel", default=ZIEL)
    args = ap.parse_args()
    if not os.path.exists(args.quelle):
        raise SystemExit("%s fehlt – zuerst tools/nlt.py unpack laufen lassen" % args.quelle)
    os.makedirs(args.ziel, exist_ok=True)
    maske = np.array(Image.open(args.quelle).convert("RGB"))

    def ausschnitt(box):
        x0, y0, x1, y1 = box
        return maske[y0:y1, x0:x1]

    hell = ausschnitt(HELL)
    dunkel = ausschnitt(DUNKEL)
    kachel = auf_farben(kachelbar(hell.astype(float), UEBERGANG), farben(hell))
    groesser(kachel).save(os.path.join(args.ziel, "stone_light.png"))
    groesser(abdunkeln(kachel.astype(float), hell, dunkel)).save(os.path.join(args.ziel, "stone_dark.png"))

    leiste = ausschnitt(LEISTE)
    leiste = auf_farben(kachelbar(leiste.astype(float), 20, waagrecht=False), farben(leiste))
    groesser(leiste).save(os.path.join(args.ziel, "divider.png"))

    buch = ausschnitt(BUCH).copy()
    Image.fromarray(buch).save(os.path.join(args.ziel, "book.png"))
    h, w = buch.shape[:2]
    buch[1, 1:w - 1] = GRUEN
    buch[h - 2, 1:w - 1] = GRUEN
    buch[1:h - 1, 1] = GRUEN
    buch[1:h - 1, w - 2] = GRUEN
    Image.fromarray(buch).save(os.path.join(args.ziel, "book_pressed.png"))
    print("%s: stone_light, stone_dark (%d × %d), divider, book, book_pressed"
          % (os.path.relpath(args.ziel, WURZEL), kachel.shape[1], kachel.shape[0]))


if __name__ == "__main__":
    main()
