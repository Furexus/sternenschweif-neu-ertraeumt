#!/usr/bin/env python3
"""Sammelbilder der eigenen Kampffiguren: alle Bilder aller Animationen einer Figur in EINEM PNG.

Je Figur in godot/assets/eigen/fight/iso_chars/ entsteht <figur>/<figur>_sheet.png; die Lage jedes Bildes steht danach in
<figur>.json (`sheet`, je Bild `region` = [x, y]). Eine Heldenfigur hat rund 670 Einzelbilder; als ein Bild lädt sie um ein
Vielfaches schneller. Die Einzelbilder bleiben als Vorlage im Repo (auch für Handarbeit), das fertige Spiel enthält sie nicht.
Gleiche Bilder liegen nur einmal im Sammelbild. Um jedes Bild bleiben RAND Pixel frei, weil Umriss und Geisterwabern
(figure_hull.gdshader) über den Bildrand hinaus lesen.

  python tools/figuren_bogen.py [figur ...]      ohne Namen alle; danach Godot --import und tools/BuildOwnFigures.tscn
  python tools/figuren_bogen.py --pruefen        jedes Bild im Sammelbild gleich dem Einzelbild? (Exitcode 0 = ja)
Die Grafikwerkzeuge (figur3d.erzeuge) rufen es selbst auf.
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

EIGEN = Path(__file__).resolve().parent.parent / "godot/assets/eigen/fight"
RAND = 4


def eintraege(daten):
    return [f for anim in daten["animations"].values() for blick in anim.values() for f in blick["frames"]]


def packe(masse, breite):
    """Regalweise, hohe Bilder zuerst: [(b, h)] -> ([(x, y)], Höhe)"""
    lage, x, y, zeile = [None] * len(masse), RAND, RAND, 0
    for i in sorted(range(len(masse)), key=lambda i: (-masse[i][1], -masse[i][0], i)):
        b, h = masse[i]
        if x + b + RAND > breite:
            x, y, zeile = RAND, y + zeile + RAND, 0
        lage[i] = (x, y)
        x += b + RAND
        zeile = max(zeile, h)
    return lage, y + zeile + RAND


def bogen(name):
    ordner = EIGEN / "iso_chars" / name
    pfad = ordner / f"{name}.json"
    daten = json.loads(pfad.read_text(encoding="utf-8"))
    bilder, nummer, zu = [], {}, []
    for f in eintraege(daten):
        with Image.open(EIGEN / f["file"]) as datei:
            bild = datei.convert("RGBA")
        schluessel = (bild.size, bild.tobytes())
        if schluessel not in nummer:
            nummer[schluessel] = len(bilder)
            bilder.append(bild)
        zu.append(nummer[schluessel])
    masse = [b.size for b in bilder]
    breitester = max(b for b, _ in masse) + 2 * RAND
    lage, hoehe, breite = min(((*packe(masse, b), b) for b in range(max(256, breitester), 4097, 64)),
                              key=lambda t: (max(t[1], t[2]) > 4096, t[1] * t[2] + 200 * abs(t[1] - t[2])))
    blatt = Image.new("RGBA", (breite, hoehe))
    for bild, ort in zip(bilder, lage):
        blatt.paste(bild, ort)
    blatt.save(ordner / f"{name}_sheet.png", optimize=True)
    daten = {k: v for k, v in daten.items() if k not in ("sheet", "animations")} | {
        "sheet": f"iso_chars/{name}/{name}_sheet.png", "animations": daten["animations"]}
    for f, n in zip(eintraege(daten), zu):
        f["region"] = list(lage[n])
    pfad.write_text(json.dumps(daten, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    return f"{name}: {len(zu)} Bilder, {len(bilder)} verschiedene, {breite} x {hoehe}"


def abweichungen(name):
    daten = json.loads((EIGEN / "iso_chars" / name / f"{name}.json").read_text(encoding="utf-8"))
    if "sheet" not in daten:
        return [f"{name}: kein Sammelbild"]
    blatt = Image.open(EIGEN / daten["sheet"]).convert("RGBA")
    schlecht = []
    for f in eintraege(daten):
        (x, y), (b, h) = f["region"], f["size"]
        with Image.open(EIGEN / f["file"]) as datei:
            if datei.convert("RGBA").tobytes() != blatt.crop((x, y, x + b, y + h)).tobytes():
                schlecht.append(f["file"])
    return schlecht


def main():
    namen = [a for a in sys.argv[1:] if not a.startswith("--")] or sorted(p.parent.name for p in (EIGEN / "iso_chars").glob("*/*.json"))
    pruefen = "--pruefen" in sys.argv
    fehler = 0
    with ProcessPoolExecutor(8) as pool:
        for ergebnis in pool.map(abweichungen if pruefen else bogen, namen):
            if not pruefen:
                print(ergebnis)
            for zeile in ergebnis if pruefen else []:
                print("ANDERS:", zeile)
                fehler += 1
    if pruefen:
        print(f"{len(namen)} Figuren, {fehler} Abweichungen")
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
