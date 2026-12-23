#!/usr/bin/env python3
"""Daten und Grafiken des Tagebuchs (G6.7, docs/regeln/TAGEBUCH.md) für Godot.

Schreibt (Originaldaten, nicht im Repo):

  godot/assets/nlt/texts/diary_search.json   die Suchbegriffe aus D_SEARCH.DAT (23 Byte je Satz: Nummer, Merker
                                             „bekannt“, Gruppe 0xA4–0xA8, Name; Ende 0xFF) als fünf Listen in der
                                             Reihenfolge Personen, Reisen, Handlung, Götter, Verschiedenes. Die
                                             ersten 20 Personen sind im Original leere Plätze für die Heldennamen;
                                             sie fallen weg (Godot nimmt die Namen der Helden selbst dazu).
  godot/assets/nlt/data/diary_items.json     die Gegenstände, deren erster Erhalt ins Tagebuch kommt (I_ENTRY.DAT,
                                             ein Byte je Gegenstand, 1 = Eintrag; 41 Stück)
  godot/assets/nlt/ui/diary/icon_<n>.png     die sechs Symbole der Leiste aus DIARY.AIF (je 24 × 24, untereinander
                                             ab 289, 14 im Abstand von 31): 0 Federkiel (Schreiben), 1 Rolle
                                             (Drucken, im Port: zum neuesten Eintrag), 2 Fragezeichen (Suchen),
                                             3 Buch zurück, 4 Buch vor, 5 Tempel (zurück zum Spiel)

Quelle der Symbole ist die von `tools/nlt.py unpack` erzeugte extracted/STAR/AIF/DIARY.png. Die eigenen Grafiken
(Buch, rotes Kreuz zum Löschen, Pfeile der Trefferleiste) liegen in godot/assets/eigen/ui/diary/ (im Repo); das
rote Kreuz und die Pfeile erzeugt dieses Skript, falls sie fehlen.

    python tools/tagebuch_godot.py
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nlt  # noqa: E402
import nltext  # noqa: E402
import quellen  # noqa: E402

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NLT = os.path.join(WURZEL, "godot", "assets", "nlt")
EIGEN = os.path.join(WURZEL, "godot", "assets", "eigen", "ui", "diary")
DIARY_AIF = os.path.join(WURZEL, "extracted", "STAR", "AIF", "DIARY.png")

SATZ = 23
GRUPPE_ERSTE = 0xA4
GRUPPEN = 5
HELDENPLAETZE = 20
SYMBOL_X = 289
SYMBOL_Y = 14
SYMBOL_ABSTAND = 31
SYMBOL_GROESSE = 24
SYMBOLE = 6

ROT = (190, 24, 24, 255)
BRAUN = (92, 52, 20, 255)


def suchbegriffe(blob: bytes) -> list:
    gruppen = [[] for _ in range(GRUPPEN)]
    for start in range(0, len(blob) - SATZ + 1, SATZ):
        satz = blob[start:start + SATZ]
        if satz[0] == 0xFF:
            break
        name = nltext.decode(satz[3:].split(b"\0")[0]).strip()
        gruppe = satz[2] - GRUPPE_ERSTE
        if not name or name.startswith("__") or not 0 <= gruppe < GRUPPEN:
            continue
        if name not in gruppen[gruppe]:
            gruppen[gruppe].append(name)
    return gruppen


def tagebuch_gegenstaende(blob: bytes) -> list:
    return [index for index, wert in enumerate(blob) if wert == 1]


def schreibe_json(pfad: str, daten) -> None:
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(daten, f, ensure_ascii=False, indent=0)


def symbole() -> None:
    ziel = os.path.join(NLT, "ui", "diary")
    os.makedirs(ziel, exist_ok=True)
    bild = Image.open(DIARY_AIF).convert("RGBA")
    for i in range(SYMBOLE):
        y = SYMBOL_Y + i * SYMBOL_ABSTAND
        bild.crop((SYMBOL_X, y, SYMBOL_X + SYMBOL_GROESSE, y + SYMBOL_GROESSE)).save(
            os.path.join(ziel, "icon_%d.png" % i))


def pixelbild(zeilen: list, farben: dict) -> Image.Image:
    bild = Image.new("RGBA", (len(zeilen[0]), len(zeilen)), (0, 0, 0, 0))
    for y, zeile in enumerate(zeilen):
        for x, zeichen in enumerate(zeile):
            if zeichen in farben:
                bild.putpixel((x, y), farben[zeichen])
    return bild


def eigene_grafiken() -> None:
    """Kleine Pixelgrafiken (eigene Arbeit): rotes Kreuz zum Löschen eigener Einträge, Pfeile der Trefferleiste."""
    os.makedirs(EIGEN, exist_ok=True)
    kreuz = [
        "#.....#",
        "##...##",
        ".##.##.",
        "..###..",
        ".##.##.",
        "##...##",
        "#.....#",
    ]
    links = [
        "...#",
        "..##",
        ".###",
        "####",
        ".###",
        "..##",
        "...#",
    ]
    bilder = {
        "delete.png": pixelbild(kreuz, {"#": ROT}),
        "hit_previous.png": pixelbild(links, {"#": BRAUN}),
        "hit_next.png": pixelbild([zeile[::-1] for zeile in links], {"#": BRAUN}),
        "hit_close.png": pixelbild(kreuz, {"#": BRAUN}),
    }
    for name, bild in bilder.items():
        pfad = os.path.join(EIGEN, name)
        if not os.path.exists(pfad):
            bild.save(pfad)


def main() -> None:
    dateien = {name: blob for name, da, blob in nlt.read_container(quellen.STAR_DAT) if da}
    gruppen = suchbegriffe(dateien["D_SEARCH.DAT"])
    schreibe_json(os.path.join(NLT, "texts", "diary_search.json"), gruppen)
    # weitere Fassung (beide Sprachen beim Spieler, LOKALISIERUNG.md 5j): Suchbegriffe nach texts/<sprache>/
    for q in quellen.weitere_fassungen():
        andere = {name: blob for name, da, blob in nlt.read_container(str(q.datei("STAR.DAT"))) if da}
        schreibe_json(os.path.join(NLT, "texts", q.sprache, "diary_search.json"), suchbegriffe(andere["D_SEARCH.DAT"]))
    gegenstaende = tagebuch_gegenstaende(dateien["I_ENTRY.DAT"])
    schreibe_json(os.path.join(NLT, "data", "diary_items.json"), gegenstaende)
    symbole()
    eigene_grafiken()
    print("Suchbegriffe je Gruppe %s, %d Tagebuch-Gegenstände, %d Symbole"
          % ([len(g) for g in gruppen], len(gegenstaende), SYMBOLE))


if __name__ == "__main__":
    main()
