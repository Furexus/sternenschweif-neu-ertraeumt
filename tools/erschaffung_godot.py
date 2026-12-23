# -*- coding: utf-8 -*-
"""erschaffung_godot.py - Bilder der Charaktererschaffung nach Godot (G13.1).

- Alle Heldenportraits aus CHEADS.NVF (Normalzustand) und CHEADS2.NVF (angeschlagen), je Bildnummer
  heads/NNN.png und heads/NNN_wounded.png (32 x 32, dieselben Bilder wie bei den vorgefertigten
  Helden, `tools/chr.py`). Welche Nummern zu welcher Klasse und welchem Geschlecht gehören, steht in
  `godot/characters/portrait_catalog.gd` (Zuordnung des Originals).
- Die 62 Prüfsummen der Schicksalsklinge-Köpfe (HSUMS.DAT, je ein int32 = Summe der 1024 Bildbytes) als
  hsums.json; damit ordnet der Import aus DSA1 (`godot/characters/dsa1_import.gd`) jedem alten Portrait
  das gleiche Motiv aus CHEADS zu (docs/regeln/IMPORT_DSA1.md).
- Die Ganzkörperbilder der Heldentypen aus DUALPICS.NVF (128 x 184, Bild 0 = noch keine Klasse, Bild k =
  Klasse k) als classes/NN.png; sie kommen aus dem Entpackten (`nlt.py unpack`, Palette aus DUALPALS.DAT).

Ausgabe (Originaldaten, nicht committen): godot/assets/nlt/characters/heads/, .../classes/, .../hsums.json

Aufruf: python tools/erschaffung_godot.py [--star CD/1/DATA/STAR.DAT] [--entpackt extracted/STAR]
"""
import argparse
import json
import os
import shutil
import struct
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
sys.path.insert(0, HIER)
from quellen import STAR_DAT  # noqa: E402
import chr as chr_werkzeug  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--star", default=str(STAR_DAT))
    ap.add_argument("--entpackt", default=os.path.join(REPO, "extracted", "STAR"))
    ap.add_argument("-o", "--ziel", default=os.path.join(REPO, "godot", "assets", "nlt", "characters"))
    args = ap.parse_args()

    kopf_ordner = os.path.join(args.ziel, "heads")
    os.makedirs(kopf_ordner, exist_ok=True)
    quelle = chr_werkzeug.lade_portraitquelle(args.star)
    for nummer, bild in enumerate(quelle["normal"]):
        chr_werkzeug.schreibe_portrait(os.path.join(kopf_ordner, "%03d.png" % nummer), bild)
    for nummer, bild in enumerate(quelle["verwundet"]):
        chr_werkzeug.schreibe_portrait(os.path.join(kopf_ordner, "%03d_wounded.png" % nummer), bild)
    print("Portraits: %d normal, %d angeschlagen -> %s" % (len(quelle["normal"]), len(quelle["verwundet"]),
                                                            kopf_ordner))

    sys.path.insert(0, HIER)
    import nlt
    eintraege = {n: b for n, _, b in nlt.read_container(args.star)}
    summen = eintraege["HSUMS.DAT"]
    werte = list(struct.unpack("<%di" % (len(summen) // 4), summen))
    with open(os.path.join(args.ziel, "hsums.json"), "w", encoding="utf-8", newline=chr(10)) as f:
        json.dump({"quelle": "STAR.DAT HSUMS.DAT", "summen": werte}, f)
        f.write(chr(10))
    print("Pruefsummen der DSA1-Koepfe: %d -> hsums.json" % len(werte))

    dual = os.path.join(args.entpackt, "NVF", "DUALPICS.NVF")
    if not os.path.isdir(dual):
        sys.exit("DUALPICS fehlt: zuerst python tools/nlt.py unpack CD/1/DATA/STAR.DAT -o extracted")
    klassen_ordner = os.path.join(args.ziel, "classes")
    os.makedirs(klassen_ordner, exist_ok=True)
    anzahl = 0
    for nummer in range(13):
        datei = os.path.join(dual, "%03d.png" % nummer)
        if os.path.exists(datei):
            shutil.copyfile(datei, os.path.join(klassen_ordner, "%02d.png" % nummer))
            anzahl += 1
    print("Klassenbilder: %d -> %s" % (anzahl, klassen_ordner))


if __name__ == "__main__":
    main()
