#!/usr/bin/env python3
"""gebaeude_godot.py - Gebäudebilder für Godot (GODOT_FAHRPLAN.md G7.1).

  BOB-Animationen  extracted/STAR/BOB/*.BOB -> godot/assets/nlt/bob/<NAME>/
                   base.png (Hauptbild), part_N.png (Einzelbilder einer Teilanimation
                   nebeneinander) und bob.json (Lage, Größe, Abspielliste je Teilanimation);
                   Godot spielt sie mit BobPlayer (godot/locations/buildings/bob_player.gd)

Welches Gebäude wo steht, schreibt tools/karten_godot.py als BuildingEntrance in die Kartenszenen.

Die BOB-Dateien stammen aus dem Entpacken (tools/nlt.py unpack, Schritt "entpacken"). Aufbau:
docs/formate/NLT_FORMATE_ERGAENZUNG.md Abschnitt 9; BOB kennt keine Transparenz, die Bilder sind
deshalb voll deckend.

    python tools/gebaeude_godot.py
"""
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nlt  # noqa: E402

REPO = Path(__file__).resolve().parents[1]
BOB_IN = REPO / "extracted" / "STAR" / "BOB"
BOB_OUT = REPO / "godot" / "assets" / "nlt" / "bob"


def bild(w, h, pixel, palette):
    im = Image.new("P", (w, h))
    im.putdata(list(pixel[:w * h]))
    flach = []
    for r, g, b in palette[:256]:
        flach += [r, g, b]
    im.putpalette(flach)
    return im.convert("RGB")


def schritte(liste):
    # Bildnummern 1-basiert, im oberen Byte steht in einigen Dateien noch etwas
    return [[(nummer & 0xFF) - 1, max(1, dauer)] for nummer, dauer in liste]


def bob_export(datei):
    bob = nlt.parse_bob(datei.read_bytes())
    if bob is None:
        return False
    ziel = BOB_OUT / datei.stem
    ziel.mkdir(parents=True, exist_ok=True)
    w, h, grund = bob["haupt"]
    bild(w, h, grund, bob["palette"]).save(ziel / "base.png")
    teile = []
    for n, s in enumerate(bob["sequenzen"]):
        if not s["bilder"] or not s["schritte"]:
            continue
        streifen = Image.new("RGB", (s["w"] * len(s["bilder"]), s["h"]))
        for i, px in enumerate(s["bilder"]):
            streifen.paste(bild(s["w"], s["h"], px, bob["palette"]), (i * s["w"], 0))
        streifen.save(ziel / ("part_%d.png" % n))
        teile.append({
            "name": s["name"], "texture": "part_%d.png" % n, "x": s["x"], "y": s["y"],
            "w": s["w"], "h": s["h"], "frames": len(s["bilder"]),
            "steps": schritte(s["schritte"]),
        })
        if len(s["listen"]) > 1:
            # weitere Abspiellisten (nur SMAGIER.BOB, die Schwarzmagier-Szene waehlt eine davon)
            teile[-1]["scripts"] = [schritte(liste) for liste in s["listen"]]
    (ziel / "bob.json").write_text(json.dumps({
        "name": datei.stem, "w": w, "h": h, "tick_ms": nlt.BOB_TICK_MS, "parts": teile},
        indent=1), encoding="utf-8")
    return True


def main():
    if not BOB_IN.is_dir():
        sys.exit("%s fehlt - erst tools/nlt.py unpack laufen lassen" % BOB_IN)
    anzahl = sum(1 for datei in sorted(BOB_IN.glob("*.BOB")) if bob_export(datei))
    print("BOB-Animationen: %d" % anzahl)


if __name__ == "__main__":
    main()
