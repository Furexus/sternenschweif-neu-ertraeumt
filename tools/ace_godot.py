#!/usr/bin/env python3
"""
ace_godot.py - ACE-Animationen der Spielabläufe nach Godot (godot/assets/nlt/ace/<NAME>/)

Je Animation die Einzelbilder als RGBA-PNG (Index 0 durchsichtig) plus <NAME>.json mit der Leinwand
(W, H der Gruppe) und je Bild dem Versatz (dx, dy) auf dieser Leinwand. Quelle sind die von
`nlt.py unpack` erzeugten Bilder (extracted/STAR/ACE/<NAME>.ACE/g00/NNN.png) und die Kopfdaten der
ACE aus STAR.DAT. GOD/GODDESS (Götteranimation im Tempel, `docs/regeln/GEBAEUDE.md`) und die Animationen
der Ereignisfenster (Medien-Knoten „Animation“: Reiseereignisse FST*, Basilisk FRP189, Golem-Vision
GOLEM01–04, Mann in Schwarz F3MAGIC; `docs/formate/NLT_FORMATE.md` 5). Byte 7 des Kopfs steht als `header7` in der JSON
(Vermutung: Bildtakt, nicht ausgewertet).

Dazu Standbilder, die mit einer Animation zusammen erscheinen (HINTERGRUENDE): FI_CBACK.NVF, der Hintergrund mit Rahmen
unter FI_CALC (und dem Schlussbild FI_DEAD1/2) beim „Kampf berechnen“ (Datei 0x8A, mittig), als
<ANIMATION>/<NAME>.png mit durchsichtigem Index 0.

    python tools/ace_godot.py            # alle
    python tools/ace_godot.py GOD        # nur eine
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nlt                      # noqa: E402
from quellen import STAR_DAT    # noqa: E402

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(WURZEL, "godot", "assets", "nlt", "ace")
EXTRAKT = os.path.join(WURZEL, "extracted", "STAR", "ACE")
NAMEN = ["GOD", "GODDESS", "FST50", "FST52", "FST67", "FST78A", "FST78B", "FST78E", "FST94A", "FST114A", "FST159",
         "FST178A", "FST178B", "FST182", "FRP189", "GOLEM01", "GOLEM02", "GOLEM03", "GOLEM04", "F3MAGIC",
         "FI_CALC", "FI_DEAD1", "FI_DEAD2", "ENTZAUB"]
# Anlege-Animationen des Charakterbildschirms (docs/formate/CHARACTER_SCREEN.md): je Teil männlich M_
# und weiblich F_, der Gürtel für beide
NAMEN += [g + t for t in ("ARMPAD", "BANGLE", "BOOTS", "CHAIN", "FRONTL", "HELMET", "LEGPAD", "RING") for g in ("M_", "F_")]
NAMEN += ["BELT"]
# Standbild -> Ordner der Animation, unter der es liegt
HINTERGRUENDE = {"FI_CBACK": "FI_CALC"}
NVF = os.path.join(WURZEL, "extracted", "STAR", "NVF")


def exportiere(name):
    eintraege = {r[0]: r[2] for r in nlt.read_container(str(STAR_DAT))}
    if not eintraege.get(name + ".ACE"):
        # Die englische Fassung hat GOLEM01–05 nicht (an ihren Plätzen leere Einträge „DUMMY“, LOKALISIERUNG.md 5g):
        # die Vision am Altar (B2-9) läuft dann ohne Animation, wie im englischen Original
        print("%s: fehlt in dieser Fassung, übersprungen" % name)
        return
    ace = nlt.parse_ace(eintraege[name + ".ACE"])
    ordner = os.path.join(ZIEL, name)
    os.makedirs(ordner, exist_ok=True)
    gruppen = []
    for gi, gruppe in enumerate(ace["groups"]):
        # Einzelgruppe: g00; mehrere: g00_id<ID>, g01_id<ID> … (nlt.py unpack)
        quelle_ordner = "g00" if len(ace["groups"]) == 1 else "g%02d_id%d" % (gi, gruppe["id"])
        ziel_ordner = ordner if gi == 0 else os.path.join(ordner, "g%d" % gi)
        os.makedirs(ziel_ordner, exist_ok=True)
        bilder = []
        for i, bild in enumerate(gruppe["frames"]):
            img = Image.open(os.path.join(EXTRAKT, name + ".ACE", quelle_ordner, "%03d.png" % i))
            rgba = img.convert("RGBA")
            masken = img.point(lambda v: 0 if v == 0 else 255).convert("L")
            rgba.putalpha(masken)
            rgba.save(os.path.join(ziel_ordner, "%03d.png" % i))
            bilder.append({"dx": bild["dx"], "dy": bild["dy"], "w": bild["w"], "h": bild["h"]})
        # Byte 13 des Gruppenkopfs als `mode` (Vermutung: Abspielart, nicht ausgewertet)
        gruppen.append({"width": gruppe["W"], "height": gruppe["H"], "mode": gruppe.get("unk", 0), "frames": bilder})
    with open(os.path.join(ordner, name + ".json"), "w", encoding="utf-8") as f:
        json.dump({"width": gruppen[0]["width"], "height": gruppen[0]["height"], "header7": ace["meta"]["unk7"],
                   "frames": gruppen[0]["frames"], "groups": gruppen}, f, indent=1)
    print("%s: %s Bilder, Leinwand %dx%d" % (name, "+".join(str(len(g["frames"])) for g in gruppen), gruppen[0]["width"],
                                               gruppen[0]["height"]))


def hintergrund(name, animation):
    img = Image.open(os.path.join(NVF, name + ".png"))
    rgba = img.convert("RGBA")
    rgba.putalpha(img.point(lambda v: 0 if v == 0 else 255).convert("L"))
    ordner = os.path.join(ZIEL, animation)
    os.makedirs(ordner, exist_ok=True)
    rgba.save(os.path.join(ordner, name + ".png"))
    print("%s: %dx%d unter %s" % (name, img.width, img.height, animation))


def main():
    for name in (sys.argv[1:] or NAMEN):
        exportiere(name)
        for bild, animation in HINTERGRUENDE.items():
            if animation == name:
                hintergrund(bild, animation)


if __name__ == "__main__":
    main()
