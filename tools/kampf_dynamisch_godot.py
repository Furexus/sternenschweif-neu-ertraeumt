#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""kampf_dynamisch_godot.py - Tabellen der dynamischen Kämpfe (Kampf 171) für Godot.

Das Original baut das Kampfbrett eines Dungeonkampfs beim Kampfbeginn aus der Dungeonkarte rund um die Gruppe
(docs/regeln/KAMPF.md 8.6). Godot macht das genauso (combat/dynamic_fight.gd)
und braucht dafür diese Daten, alle unverändert aus STAR.DAT bzw. der Programmdatei:

  fconv      FCONV.DAT: je Dungeon (1-16) 50 Byte, Modellnummer der Kachel -> Feldart (1 Boden, 2 Wand,
             3 Objekt, 5 Tür, 7 Wasser, 8 Sumpf, 10 großes Objekt; 4, 6, 9 ohne Wirkung beim Stempeln)
  fbtables   FBTABLES.DAT: sechs Tabellen zu 43 Paaren (dx, dy); 1-5 die Lage der abgetasteten Dungeonfelder
             je Ausrichtung, 6 die Ecke ihres 4x4-Blocks auf dem Brett
  fdefmat    FDEFMAT.DAT: leeres Brett, 24 Zeilen zu 25 Byte
  fwalltyp   FWALLTYP.DAT: 16 Wandarten zu 12 FIGHTOBJ-Bildern (die Randplätze eines Blocks)
  fneibour   FNEIBOUR.DAT: 10 x 9 Nachbarschaftsgitter der 43 Felder (-1 = keines)
  maps       je Dungeonkarte die Dungeonnummer (Zeile in FCONV) und je Kachel ihre Modellnummer (Karten-JSON)
  Tabellen der Programmdatei (Positionen in tools/programm_tabellen.json): Ankerpunkte (x, y je Ausrichtung),
             Abstandsbänder, Randplätze eines Blocks, erste/letzte Feldnummer je Zeile,
             Zweifeld-Gegner, Hinterteil je Blick, Nachbarn

Ausgabe: godot/assets/nlt/fight/dynamic.json (nicht im Repo).

    python tools/kampf_dynamisch_godot.py
"""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nlt                      # noqa: E402
import quellen                  # noqa: E402
from quellen import STAR_DAT    # noqa: E402

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KARTEN = os.path.join(WURZEL, "godot", "assets", "nlt", "karten")
ZIEL = os.path.join(WURZEL, "godot", "assets", "nlt", "fight", "dynamic.json")

# Dungeonnummer je Karte: FINAL1-3 = 1-3, Sumpf 4, Phex-Tempel 5, Blutzinnen 6-8, Halle 9,
# Binge Ebene 2-7 = 10-16 (Ebene 6 ist im Original zweigeteilt, 14/15 haben dieselbe FCONV-Zeile)
DUNGEONS = {"FINAL1": 1, "FINAL2": 2, "FINAL3": 3, "NATURE": 4, "PHEXTEMP": 5, "BLUT1": 6, "BLUT2": 7, "BLUT3": 8,
            "BINGE2": 10, "BINGE3": 11, "BINGE4": 12, "BINGE5": 13, "BINGE6A": 14,
            "BINGE6B": 15, "BINGE7": 16}


def tabellenleser():
    """lies(Format, Schlüssel aus tools/programm_tabellen.json, Versatz) -> Werte der Tabelle der erkannten Fassung"""
    inhalt, basis = quellen.datenbereich()
    return lambda fmt, name, versatz=0: list(struct.unpack_from("<" + fmt, inhalt,
                                                                basis + quellen.tabelle(name) + versatz))


def liste_bis_ff(werte):
    return werte[:werte.index(255)] if 255 in werte else werte


def main():
    eintraege = {r[0]: r[2] for r in nlt.read_container(str(STAR_DAT))}
    lies = tabellenleser()

    fconv = list(eintraege["FCONV.DAT"])
    fb = list(struct.unpack("<516b", eintraege["FBTABLES.DAT"]))
    fdef = list(eintraege["FDEFMAT.DAT"])
    fwall = list(eintraege["FWALLTYP.DAT"])
    fnei = list(struct.unpack("<90b", eintraege["FNEIBOUR.DAT"]))

    karten = {}
    for name, nr in DUNGEONS.items():
        pfad = os.path.join(KARTEN, name + ".json")
        if not os.path.exists(pfad):
            print("%s: Karten-JSON fehlt (tools/nltmap.py export), übersprungen" % name)
            continue
        with open(pfad, encoding="utf-8") as f:
            k = json.load(f)
        karten[name] = {"dungeon": nr, "models": {kachel: int(e["modell_id"]) for kachel, e in k["kacheln"].items()},
                        "open": sorted(int(kachel) for kachel, e in k["kacheln"].items() if e.get("offen"))}

    anker = lies("10b", "ankerpunkte")
    baender = lies("6b", "abstandsbaender")
    rand = lies("24b", "randplaetze")
    daten = {
        "_hinweis": "Erzeugt von tools/kampf_dynamisch_godot.py aus STAR.DAT und der Programmdatei (docs/regeln/KAMPF.md 8.6)",
        "fconv": [fconv[i * 50:(i + 1) * 50] for i in range(len(fconv) // 50)],
        "fbtables": [[[fb[t * 86 + 2 * i], fb[t * 86 + 2 * i + 1]] for i in range(43)] for t in range(6)],
        "fdefmat": [fdef[r * 25:(r + 1) * 25] for r in range(24)],
        "fwalltyp": [fwall[i * 12:(i + 1) * 12] for i in range(16)],
        "fneibour": [fnei[r * 9:(r + 1) * 9] for r in range(10)],
        "anchors": [anker[2 * i:2 * i + 2] for i in range(5)],
        "bands": [baender[2 * i:2 * i + 2] for i in range(3)],
        "border": [rand[2 * i:2 * i + 2] for i in range(12)],
        "row_first": liste_bis_ff(lies("9B", "zeile_erste")),
        "row_last": liste_bis_ff(lies("9B", "zeile_letzte")),
        "two_field": liste_bis_ff(lies("13B", "zweifeld")),
        "tail": [lies("2h", "hinterteil", 4 * i) for i in range(4)],
        "neighbours": [lies("2h", "nachbarn", 4 * i) for i in range(4)],
        "maps": karten,
    }
    os.makedirs(os.path.dirname(ZIEL), exist_ok=True)
    with open(ZIEL, "w", encoding="utf-8") as f:
        json.dump(daten, f, ensure_ascii=False)
    print("%s: %d Dungeonkarten, %d FCONV-Zeilen" % (os.path.relpath(ZIEL, WURZEL), len(karten), len(daten["fconv"])))


if __name__ == "__main__":
    main()
