# -*- coding: utf-8 -*-
"""szenen.py - Zwischensequenzen aus Hintergrund-NVF + Vordergrund-ACE als GIF.

Zwei Sequenzarten in STAR.DAT bestehen aus einem Hintergrundbild (NVF) und
einer ACE-Animation, die darueber gelegt wird. Hintergrund und Vordergrund
teilen sich die Palette der ACE-Datei (vollstaendig, 256 Farben); das Bild
wird deshalb auf Indexebene zusammengesetzt. Index 0 ist Maskenfarbe - auch
im Hintergrund: dort sitzt im Spiel die Bedienoberflaeche bzw. der Rahmen
ADFRAME.AIF (bei Gashok gruen, im Traum schwarz eingefaerbt).

  Gashok (GASBACK.NVF + GASHOK*.ACE): Zuordnung ACE -> Hintergrundbild wie
    im Original. Leinwand = Hintergrundgroesse, die
    Frames tragen ihre Position (dx, dy) selbst.

  Traum in der ersten Herbergsnacht (ACEBACK.NVF + AD*_FORE.ACE):
    AD0, AD1, AD3, AD6, AD8, AD9 haben ebenfalls
    eine volle Leinwand (208 x 135) mit Positionen in den Frames. AD2, AD4,
    AD5, AD7 sind kleine Ausschnitte ohne Position; ihre Lage stammt aus
    einem Bildabgleich (das erste Bild deckt sich zu 100 % mit dem
    Hintergrund). Die Hintergrundbilder und Positionen sind die des Originals
    (je Szene ACE, Hintergrundbild, x, y; siehe docs/regeln/ORTE_UND_EREIGNISSE.md W4):
      Bild 1 Mauer             <- AD8 (klettert)
      Bild 2 Fenster           <- AD1 (klettert herein)
      Bild 3 Gesicht           <- AD2 (Mund bei (189,124), Kopf bei (159,44))
      Bild 8 Fenster (Sterne)  <- AD3, AD9
      Bild 4 Betten            <- AD4
      Bild 5 Fenster+Gestalt   <- AD7 (Gesicht, (118,66)), AD6 (Arm), AD5
      Bild 7 Mauer mit Zeichen <- AD0 (Schlussszene, springt herab)
    Ein Let's-play-Screenshot (Nutzer, 04.10.2026) bestaetigt fuer die
    Fensterszene die lila Palette der AD1-Gruppe.

Aufruf: python tools/szenen.py [-o extracted/szenen] [--ms 120]
"""
import argparse
import os
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nlt  # noqa: E402
from quellen import STAR_DAT  # noqa: E402

REPO = Path(__file__).resolve().parents[1]

# Gashok: (ACE, Hintergrundbild in GASBACK.NVF)
GASHOK = [("GASHOK1.ACE", 0), ("GASHOK2A.ACE", 1), ("GASHOK2B.ACE", 1),
          ("GASHOK2C.ACE", 9), ("GASHOK3.ACE", 2), ("GASHOK4.ACE", 3),
          ("GASHOK5.ACE", 4), ("GASHOK6.ACE", 5), ("GASHOK7.ACE", 6),
          ("GASHOK8.ACE", 7), ("GASHOK9.ACE", 8), ("GASHOK10.ACE", 9)]

# ACE -> (Hintergrundbild in ACEBACK.NVF, Positionen je Gruppe oder None
# = Leinwand mit Frame-Positionen)
TRAUM = {
    "AD0_FORE.ACE": (7, None),
    "AD1_FORE.ACE": (2, None),
    "AD2_FORE.ACE": (3, [(133, 103), (103, 23)]),
    "AD3_FORE.ACE": (8, None),
    "AD4_FORE.ACE": (4, [(20, 20)]),
    "AD5_FORE.ACE": (5, [(62, 45)]),
    "AD6_FORE.ACE": (5, None),
    "AD7_FORE.ACE": (5, [(62, 45)]),
    "AD8_FORE.ACE": (1, None),
    "AD9_FORE.ACE": (8, None),
}


def szene(bg_name, bg_idx, ace_name, positionen, recs, ms, ziel):
    bg = nlt.parse_nvf(recs[bg_name])
    w, h, px = bg["frames"][bg_idx]
    ace = nlt.parse_ace(recs[ace_name])
    pal = nlt.flat_palette(ace["palette"])
    gruppen = ace["groups"]
    n = max(len(g["frames"]) for g in gruppen)
    bilder = []
    for i in range(n):
        buf = bytearray(px)
        for gi, g in enumerate(gruppen):
            fr = g["frames"][i % len(g["frames"])]
            ox, oy = positionen[gi] if positionen else (0, 0)
            x0, y0 = ox + fr["dx"], oy + fr["dy"]
            for yy in range(fr["h"]):
                y = y0 + yy
                if not 0 <= y < h:
                    continue
                zeile = fr["px"][yy * fr["w"]:(yy + 1) * fr["w"]]
                for xx, v in enumerate(zeile):
                    x = x0 + xx
                    if v and 0 <= x < w:
                        buf[y * w + x] = v
        im = Image.frombytes("P", (w, h), bytes(buf))
        im.putpalette(pal)
        bilder.append(im)
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    bilder[0].save(ziel, save_all=True, append_images=bilder[1:], duration=ms,
                   loop=0, transparency=0, disposal=2, optimize=False)
    return n


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("-o", default=str(REPO / "extracted" / "szenen"))
    ap.add_argument("--ms", type=int, default=120)
    a = ap.parse_args()
    recs = {n: b for n, _, b in nlt.read_container(str(STAR_DAT)) if b}
    for ace, bi in GASHOK:
        n = szene("GASBACK.NVF", bi, ace, None, recs, a.ms,
                  os.path.join(a.o, "gashok", ace.replace(".ACE", ".gif")))
        print("gashok/%s: %d Bilder auf GASBACK %d" % (ace, n, bi))
    for ace, (bi, pos) in TRAUM.items():
        n = szene("ACEBACK.NVF", bi, ace, pos, recs, a.ms,
                  os.path.join(a.o, "traum", ace.replace(".ACE", ".gif")))
        print("traum/%s: %d Bilder auf ACEBACK %d" % (ace, n, bi))


if __name__ == "__main__":
    main()
