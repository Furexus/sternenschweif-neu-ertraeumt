# -*- coding: utf-8 -*-
"""reiseleiste_godot.py - Grafiken der Reiseleiste und der Kompassrose nach Godot (G10.3).

Aus STAR.DAT (docs/regeln/REISE.md 6): MMASK.NVF (Rahmen der rechten Leiste, 80 x 200),
ROSE.NVF (Kompassrose 51 x 51 und die Spitzen je Richtung), WEATHER.NVF / LANDS.NVF /
STREETS.NVF (Landschaftsbild 72 x 77 in drei Ebenen), HORSE0..4.NVF und HORSEBAK.NVF
(Pferdeanzeige 72 x 33). Ebenen, die vor anderen liegen, bekommen Index 0 als durchsichtig.
Dazu CIRCLE.NVF, der Kreis um die stehende Gruppe auf der Weltkarte (Bilder 12-16, nur Index 253;
Farben aus der Palette der Karte ORKLAND.AIF).

Ausgabe (Originaldaten, nicht committen): godot/assets/nlt/ui/travel/<datei>/NNN.png

Aufruf: python tools/reiseleiste_godot.py [--star CD/1/DATA/STAR.DAT] [-o godot/assets/nlt/ui/travel]
"""
import argparse
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
sys.path.insert(0, HIER)
from quellen import STAR_DAT  # noqa: E402
import icons  # noqa: E402
import nlt  # noqa: E402

# NVF-Eintrag -> Bilder mit Index 0 durchsichtig (Ebenen vor anderen): True = alle, sonst die Nummern.
# HORSEBAK: Bild 0 ist der Himmel, 1 und 2 die Bergstreifen davor (mit Maske gezeichnet)
DATEIEN = {
    "MMASK.NVF": (), "ROSE.NVF": True, "WEATHER.NVF": (), "LANDS.NVF": True,
    "STREETS.NVF": True, "HORSEBAK.NVF": (1, 2), "HORSE0.NVF": True, "HORSE1.NVF": True,
    "HORSE2.NVF": True, "HORSE3.NVF": True, "HORSE4.NVF": True, "CIRCLE.NVF": True,
}
# NVF ohne eigene Farben -> Bild, dessen Palette sie benutzen
PALETTE_VON = {"CIRCLE.NVF": "ORKLAND.AIF"}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--star", default=str(STAR_DAT))
    ap.add_argument("-o", "--ziel", default=os.path.join(REPO, "godot", "assets", "nlt", "ui", "travel"))
    args = ap.parse_args()
    recs = {n: b for n, _, b in nlt.read_container(args.star)}
    for datei, durchsichtig in DATEIEN.items():
        palette = nlt.parse_aif(recs[PALETTE_VON[datei]])["palette"] if datei in PALETTE_VON else None
        icons.export(args.star, datei, os.path.join(args.ziel, datei[:-4].lower()),
                     transparent=() if durchsichtig is True else durchsichtig,
                     alle_transparent=durchsichtig is True, recs=recs, palette=palette)


if __name__ == "__main__":
    main()
