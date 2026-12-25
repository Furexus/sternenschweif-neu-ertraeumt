#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""ereignisbilder_godot.py - Bilder der Ereignis- und Gesprächsfenster nach Godot (G6.1).

Exportiert jede NVF-Datei, die ein Textknoten der Editor-Dateien (godot/data/dsa/events/*.devt,
godot/data/dsa/dialogs/*.dtlk, Feld "image": {"file", "index"}) nennt, dazu die übrigen Bilddateien der
Ereignisfenster (BILDDATEIEN), mit allen Bildern als PNG:

    godot/assets/nlt/events/<DATEI>/<nnn>.png      (z. B. F_STREET.NVF/018.png)

Godot (`EventImage`) und die Vorschau im Ereigniseditor lesen dieselben PNGs. Animationen (.BOB) liegen
schon unter godot/assets/nlt/bob/ (Schritt "gebaeude"). Lage im Fenster: docs/formate/EREIGNISFENSTER.md.

    python tools/ereignisbilder_godot.py [--star CD/1/DATA/STAR.DAT] [-o godot/assets/nlt/events]
"""

import argparse
import json
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(WURZEL / "tools"))
from quellen import STAR_DAT  # noqa: E402

import nlt  # noqa: E402

EDITOR_DATEIEN = ["godot/data/dsa/events/*.devt", "godot/data/dsa/dialogs/*.dtlk"]
## Bilddateien der Ereignisfenster, auch wenn (noch) kein Knoten sie nennt: Auswahl im Editor
BILDDATEIEN = ["F_STREET.NVF", "FEATS64.NVF", "FEATR64.NVF", "FEAT80.NVF", "DIALOG.NVF", "HEADS.NVF",
               "CHEADS.NVF", "MONPICS.NVF", "BINGEACT.NVF",
               "CELL.AIF",   # Kerker von Lowangen (LocationEvents)
               "RIDDLE.NVF"]   # Aufdeckspiel PT23 (Godot-Szene locations/minigames/MemoryGame.tscn): 0 Brett, 1 Rückseite, 2–14 Motive


def benutzte_bilder():
    """{Datei: {Nummern}} aller Bildverweise der Editor-Dateien"""
    erg = {}

    def lauf(o):
        if isinstance(o, dict):
            bild = o.get("image")
            if isinstance(bild, dict) and bild.get("file"):
                erg.setdefault(bild["file"].upper(), set()).add(int(bild.get("index", 0)))
            # Medien-Knoten „Bild“ nennen die Datei am Knoten selbst (EventPlaceNodes)
            if o.get("type") == "media" and o.get("kind") == "image" and o.get("file"):
                erg.setdefault(str(o["file"]).upper(), set()).add(int(o.get("index", 0)))
            for v in o.values():
                lauf(v)
        elif isinstance(o, list):
            for v in o:
                lauf(v)
    for muster in EDITOR_DATEIEN:
        for pfad in sorted(WURZEL.glob(muster)):
            with open(pfad, encoding="utf-8") as f:
                lauf(json.load(f))
    return erg


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--star", default=str(STAR_DAT))
    ap.add_argument("-o", "--out", default=str(WURZEL / "godot/assets/nlt/events"))
    a = ap.parse_args()
    from PIL import Image

    benutzt = benutzte_bilder()
    eintraege = {n.upper(): b for n, _, b in nlt.read_container(a.star)}
    dateien = sorted(set(BILDDATEIEN) | {d for d in benutzt if d.endswith((".NVF", ".AIF"))})
    fehler = 0
    for datei in dateien:
        if datei not in eintraege:
            print("fehlt in STAR.DAT: %s" % datei)
            fehler += 1
            continue
        # Einzelbilder (.AIF, z. B. LOWANGEN.AIF im Gespräch mit dem Kartenzeichner) wie ein NVF mit einem Bild
        info = nlt.parse_aif(eintraege[datei]) if datei.endswith(".AIF") else nlt.parse_nvf(eintraege[datei])
        flach = nlt.flat_palette(info["palette"])
        ziel = Path(a.out) / datei
        ziel.mkdir(parents=True, exist_ok=True)
        for i, (w, h, px) in enumerate(info["frames"]):
            bild = Image.frombytes("P", (w, h), bytes(px))
            bild.putpalette(flach)
            bild.convert("RGB").save(ziel / ("%03d.png" % i))
        zu_gross = sorted(n for n in benutzt.get(datei, ()) if n >= len(info["frames"]))
        if zu_gross:
            print("%s: Nummern ohne Bild %s" % (datei, zu_gross))
            fehler += 1
        print("%-13s %3d Bilder" % (datei, len(info["frames"])))
    for datei in sorted(d for d in benutzt if not d.endswith((".NVF", ".AIF"))):
        print("%-13s Animation, siehe godot/assets/nlt/bob/" % datei)
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
