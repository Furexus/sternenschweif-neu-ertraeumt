#!/usr/bin/env python3
"""spells_godot.py - Zaubersprüche für Godot (docs/regeln/KAMPF.md 14, KAMPFGRAFIK.md 6.1).

Schreibt nach godot/assets/nlt/spells/ (nicht im Repo, Originaldaten):

  hero/NN - Name.tres      85 Heldensprüche (Spell), aus tools/daten/zauber.json
                           (Trio, AE, Rohbytes der Spruchtabelle)
  monster/NN - Name.tres   14 Monstersprüche (Spell, monster = true), Tabelle monstersprueche der Programmdatei
  monster_classes.json     Sprüche je Zauberklasse der Gegner (Tabelle zauberklassen, 12 Klassen à 5 Byte, −1 = Ende)

  python tools/spells_godot.py
"""

import json
import os
import struct
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ZIEL = os.path.join(REPO, "godot", "assets", "nlt", "spells")
SKRIPT = "res://combat/magic/spell.gd"
EIGENSCHAFTEN = ["MU", "KL", "CH", "FF", "GE", "IN", "KK"]
# Sprüche, die selbst oder gar nicht würfeln (KAMPF.md 14.1)
EIGENE_PROBE = {3, 8, 18, 21, 24, 25, 26, 30, 33, 34, 37, 49, 50, 53, 62, 74, 75, 78, 79}
# Namen der Monstersprüche (Wirkung laut KAMPF.md 14.5; die Tabelle trägt keine Namen)
MONSTER_NAMEN = ["", "Verwandlung beenden", "Bannbaladin", "Boeser Blick", "Horriphobus", "Axxeleratus",
                 "Balsam", "Blitz", "Eisenrost", "Fulminictus", "Ignifaxius", "Plumbumbarum", "Saft Kraft",
                 "Armatrutz", "Paralue"]
# Zielart Helden (Byte 7): 0 keins, 1 Gegner, 2 Helden, 3 beide, 4 Feld → Spell.Target
ZIEL_HELD = {0: 0, 1: 1, 2: 2, 3: 3, 4: 4}
# Zielart Monster (Byte 1): 0 selbst, 1 eigene Seite, 2 nur Helden, 3 Gegenseite → Spell.Target
ZIEL_MONSTER = {0: 0, 1: 2, 2: 1, 3: 1}
EINSATZ = {0: 0, 1: 1, -1: 2}
# Herkunft (Byte 0: 0 Druide, 1 Magier, 2 Hexe, 3 Auelf, 4 Firnelf, 5 Waldelf) → Hero.HeroClass
HERKUNFT = {0: 8, 1: 9, 2: 7, 3: 10, 4: 11, 5: 12}


def s8(b):
    return b - 256 if b > 127 else b


# Zauberfelder (zauber.json „feld“) mit Umlauten für die Anzeige im Zaubermenü
FELDER = {"Daemonologie": "Dämonologie", "Verstaendigung": "Verständigung",
          "Veraenderung": "Veränderung"}


def gd_str(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def schreibe(pfad, felder):
    zeilen = ['[gd_resource type="Resource" script_class="Spell" load_steps=2 format=3]', "",
              f'[ext_resource type="Script" path="{SKRIPT}" id="1_spell"]', "", "[resource]",
              'script = ExtResource("1_spell")']
    for k, v in felder.items():
        zeilen.append(f"{k} = {v}")
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen) + "\n")


def trio(namen):
    return "PackedStringArray(" + ", ".join(gd_str(n) for n in namen) + ")"


def helden():
    with open(os.path.join(REPO, "tools", "daten", "zauber.json"), encoding="utf-8") as f:
        for z in json.load(f)["zauber"]:
            b = z["rohbytes"]
            schreibe(os.path.join(ZIEL, "hero", f"{z['index']:02d} - {z['name']}.tres"), {
                "number": z["index"], "spell_name": gd_str(z["name"]), "trio": trio(z["probe"]),
                "school": gd_str(FELDER.get(z["feld"], z["feld"])), "origin": HERKUNFT[b[0]],
                "ae_cost": z["ae_kosten"] if z["ae_kosten"] is not None else -1,
                "usage": EINSATZ.get(s8(b[5]), 0), "target": ZIEL_HELD.get(b[7], 0),
                "ranged": "true" if b[8] > 0 else "false", "uses_mr": "true" if b[9] else "false",
                "display": b[6], "sound": b[10] | b[11] << 8,
                "own_test": "true" if z["index"] in EIGENE_PROBE else "false"})


def monster():
    sys.path.insert(0, os.path.join(REPO, "tools"))
    import quellen
    daten, bereich = quellen.datenbereich()
    sprueche, klassen_ab = quellen.tabelle("monstersprueche"), quellen.tabelle("zauberklassen")
    for n in range(1, 15):
        b = daten[bereich + sprueche + 10 * n: bereich + sprueche + 10 * n + 10]
        schreibe(os.path.join(ZIEL, "monster", f"{n:02d} - {MONSTER_NAMEN[n]}.tres"), {
            "number": n, "spell_name": gd_str(MONSTER_NAMEN[n]), "monster": "true",
            "trio": trio([EIGENSCHAFTEN[i] for i in b[3:6]]), "ae_cost": s8(b[0]), "usage": 1,
            "target": ZIEL_MONSTER[b[1]], "ranged": "true" if b[2] else "false",
            "uses_mr": "true" if b[6] else "false", "display": b[7], "sound": b[8] | b[9] << 8,
            "own_test": "false"})
    klassen = []
    for k in range(12):
        roh = daten[bereich + klassen_ab + 5 * k: bereich + klassen_ab + 5 * k + 5]
        klassen.append(list(roh[:roh.index(255)]) if 255 in roh else list(roh))
    with open(os.path.join(ZIEL, "monster_classes.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_hinweis": "Sprüche je Zauberklasse der Gegner, Index = Enemy.spell_type",
                   "classes": klassen}, f, indent=1)
    return klassen


def main():
    helden()
    klassen = monster()
    print(f"geschrieben: {os.path.relpath(ZIEL, REPO)} – 85 Helden-, 14 Monstersprüche, Klassen {klassen}")


if __name__ == "__main__":
    main()
