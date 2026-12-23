# -*- coding: utf-8 -*-
"""bilder_sprachen.py - Bilder mit Text in der Sprache einer weiteren Fassung (G17, docs/LOKALISIERUNG.md 5k).

Hat der Spieler beide Fassungen (quellen.weitere_fassungen), erzeugt dieser Schritt die Bilder des Ports ein zweites
Mal aus der anderen Fassung, mit denselben Werkzeugen bzw. derselben Umwandlung, in einen Zwischenordner. Jedes Bild,
das sich dabei Pixel für Pixel vom vorhandenen unterscheidet (Text im Bild: Spielende, Dokumente, Kompassrose,
Stadtplan von Lowangen …), landet als Variante unter

    godot/assets/nlt/lang/<sprache>/<gleicher Pfad wie unter assets/nlt>

Das Spiel setzt die Varianten zur Sprache der Oberfläche ein (`LocalizedTextures`). Gleiche Bilder werden nicht
abgelegt; Varianten von Sprachen ohne Fassung beim Spieler werden entfernt.

Abgedeckt (alle Bilder des Ports aus den 43 Einträgen von STAR.DAT, die sich zwischen den Fassungen unterscheiden):
  ereignisbilder_godot.py   Bilder der Ereignis- und Gesprächsfenster (u. a. LOWANGEN.AIF)  -> events/
  reiseleiste_godot.py      Reiseleiste und Kompassrose (MMASK, ROSE)                       -> ui/travel/
  EINZELBILDER              Spielende, Credits, Outro-Standbilder, Dokumentbilder (AIF)     -> wie spielende_godot.py
                                                                                               bzw. items.py
Aufruf: python tools/bilder_sprachen.py
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HIER = Path(__file__).resolve().parent
REPO = HIER.parent
NLT = REPO / "godot" / "assets" / "nlt"
LANG = NLT / "lang"
sys.path.insert(0, str(HIER))
import nlt  # noqa: E402
import quellen  # noqa: E402

## Einzelbilder (AIF mit eigener Palette) -> Pfad unter assets/nlt, wie spielende_godot.py und items.py sie ablegen
EINZELBILDER = {"DEATH.AIF": "ui/game_over/death.png", "TIME_OUT.AIF": "ui/game_over/time_out.png",
                "CREDITS.AIF": "ui/credits/credits.png",
                "SCROLL1.AIF": "items/documents/SCROLL1.png", "SCROLL2.AIF": "items/documents/SCROLL2.png"}
EINZELBILDER.update({"OUTRO%d.AIF" % i: "video/stills/OUTRO%02d.png" % i for i in range(1, 10)})

## Werkzeuge mit --star und Zielordner: (Skript, Option des Ziels, Unterordner unter assets/nlt)
WERKZEUGE = [("ereignisbilder_godot.py", "-o", "events"), ("reiseleiste_godot.py", "-o", "ui/travel")]


def einzelbilder(star, ziel):
    from PIL import Image
    eintraege = {n.upper(): b for n, da, b in nlt.read_container(str(star)) if da}
    for name, pfad in EINZELBILDER.items():
        if name not in eintraege:
            continue
        info = nlt.parse_aif(eintraege[name])
        if not info["frames"]:
            continue
        w, h, px = info["frames"][0]
        bild = Image.frombytes("P", (w, h), bytes(px))
        bild.putpalette(nlt.flat_palette(info["palette"]))
        (ziel / pfad).parent.mkdir(parents=True, exist_ok=True)
        bild.save(ziel / pfad)


def gleich(a, b):
    from PIL import Image, ImageChops
    with Image.open(a) as x, Image.open(b) as y:
        x, y = x.convert("RGBA"), y.convert("RGBA")
        return x.size == y.size and ImageChops.difference(x, y).getbbox(alpha_only=False) is None


def fassung(q):
    """Bilder der Fassung q erzeugen, vergleichen und die abweichenden nach lang/<sprache>/ legen"""
    tmp = Path(tempfile.mkdtemp(prefix="bilder_%s_" % q.sprache))
    try:
        star = q.datei("STAR.DAT")
        einzelbilder(star, tmp)
        for skript, option, unter in WERKZEUGE:
            r = subprocess.run([sys.executable, str(HIER / skript), "--star", str(star), option, str(tmp / unter)],
                               capture_output=True, text=True, encoding="utf-8", errors="replace")
            if r.returncode not in (0, 1):   # ereignisbilder meldet fehlende Nummern mit 1
                sys.exit("%s: %s" % (skript, r.stderr or r.stdout))
        ziel = LANG / q.sprache
        if ziel.is_dir():
            shutil.rmtree(ziel)
        anders = 0
        for neu in sorted(tmp.rglob("*.png")):
            rel = neu.relative_to(tmp)
            vorhanden = NLT / rel
            if vorhanden.exists() and not gleich(neu, vorhanden):
                (ziel / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(neu, ziel / rel)
                anders += 1
        print("%s: %d Bilder anders -> %s" % (q.sprache, anders, ziel.relative_to(REPO)))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    fassungen = quellen.weitere_fassungen()
    if LANG.is_dir():
        for alt in LANG.iterdir():
            if alt.is_dir() and alt.name not in {q.sprache for q in fassungen}:
                shutil.rmtree(alt)
    if not fassungen:
        print("keine weitere Fassung: keine Bilder je Sprache")
    for q in fassungen:
        fassung(q)
    return 0


if __name__ == "__main__":
    sys.exit(main())
