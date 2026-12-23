#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""lager_godot.py - Lagerregeln (CampZone) in die Kartenszenen der Städte und Dungeons (G5.7).

Schreibt je Karte unter `Camp` eine Ebene `CampZone` für die ganze Karte in godot/locations/maps/<KARTE>.tscn; danach
steht alles im Inspector (docs/regeln/REISE.md §8 „Lager in Stadt und Dungeon“):

  Städte    Vorfall „Dieb“
  Dungeons  Vorfall „Kampf“ mit der Kampftabelle des Originals: W100 je Dungeon, sonst die allgemeine
            Auswahl (W4); die Gegnergruppen (Monster, Höchstzahl, Erscheinungsrunde) liest das Skript aus der Tabelle
            lagergruppen der Programmdatei. In den Blutzinnen Ebene 2 sind die zweite und dritte Gruppe halbiert.

Vorfallchance 25 % ohne, 15 % mit Wache. Eine vorhandene Ebene `Camp` bleibt unangetastet (Handarbeit im
Editor geht vor); nach `karten_godot.py --neu` erneut aufrufen.

    python tools/lager_godot.py [--exe PROGRAMM]
"""

import argparse
import struct
import sys
from pathlib import Path

import kartenszene_text
import quellen

WURZEL = Path(__file__).resolve().parents[1]
SZENEN = WURZEL / "godot" / "locations" / "maps"
SKRIPT = "res://camp/camp_zone.gd"
SKRIPT_KAMPF = "res://camp/camp_battle.gd"
SKRIPT_GRUPPE = "res://camp/camp_enemy_group.gd"
TILESET = "res://assets/eigen/event_trigger/event_trigger_tileset.tres"
## Tabelle der Kampfgruppen (Schlüssel "lagergruppen" in tools/programm_tabellen.json)
GRUPPEN_ANZAHL = 30
DIEB, KAMPF = 1, 2

STAEDTE = ["KVIRASIM", "GASHOK", "LOWANGEN", "TIEFHUS", "TJOLMAR", "FINSTER"]

# Allgemeine Auswahl (W4): Gruppen mit Chance 50 % (W10 ≤ 5), jede nur, wenn die vorige kam
ALLGEMEIN = [[(5, 100), (6, 50), (29, 50)], [(7, 100), (29, 50)], [(8, 100), (9, 50), (29, 50)], [(10, 100), (29, 50)]]
# Kampftabelle je Karte (nach Dungeonnummer): [(W100 bis, [Gruppen] | "allg")]; [] = kein Kampf
_BLUT = [(20, [1, 3, 26]), (40, [2, 4, 3]), (60, [2, 28, 27]), (80, [2, 3, 23]), (100, "allg")]
_BINGE = [(40, [13, 26]), (60, [12]), (100, [14])]
TABELLEN = {
    "FINAL1": [(50, [17, 19]), (90, [22]), (100, "allg")],
    "FINAL2": [(100, "allg")],
    "FINAL3": [(100, "allg")],
    "NATURE": [(20, [15]), (50, [8, 9]), (70, [10]), (100, [11])],
    "PHEXTEMP": [(30, [18, 19, 20]), (50, [21]), (70, [24]), (100, "allg")],
    "BLUT1": _BLUT, "BLUT2": _BLUT, "BLUT3": _BLUT,
    "BINGE2": _BINGE, "BINGE3": _BINGE, "BINGE5": _BINGE,
    "BINGE4": [(40, [10]), (100, [])],
    "BINGE6A": [(100, [])],
    "BINGE6B": [(100, [])],
    "BINGE7": [(100, [])],
}
HALBIERT = {"BLUT2"}


def gruppen(exe):
    """Tabelle lagergruppen: je Eintrag 8 Byte (Monster, –, Höchstzahl, Abstand, –, Erscheinungsrunde, –)"""
    daten, bereich = quellen.datenbereich(exe)
    basis = bereich + quellen.tabelle("lagergruppen", exe)
    out = {}
    for n in range(1, GRUPPEN_ANZAHL):
        monster, _, hoechst, _, _, runde, _ = struct.unpack_from("<BBhBBBB", daten, basis + n * 8)
        out[n] = (monster, hoechst, runde)
    return out


class Szene:
    """Unterressourcen einer Szene mit fortlaufenden IDs"""

    def __init__(self, karte):
        self.karte = karte
        self.unter = []
        self.zaehler = 0

    def neu(self, typ, zeilen):
        self.zaehler += 1
        rid = "cz_%s_%d" % (typ, self.zaehler)
        self.unter.append('[sub_resource type="Resource" id="%s"]\n%s\n' % (rid, "\n".join(zeilen)))
        return rid

    def gruppe(self, nummer, chance, index, tabelle):
        monster, hoechst, runde = tabelle[nummer]
        zeilen = ['script = ExtResource("cz_group")', "monster = %d" % monster, "max_count = %d" % hoechst]
        if runde:
            zeilen.append("appear_round = %d" % runde)
        if chance != 100:
            zeilen.append("chance = %d" % chance)
        if index > 0 and self.karte in HALBIERT:
            zeilen.append("halved = true")
        return self.neu("g", zeilen)

    def kampf(self, bis, gruppen_ids=(), alternativen=()):
        zeilen = ['script = ExtResource("cz_fight")']
        if bis != 100:
            zeilen.append("up_to = %d" % bis)
        if gruppen_ids:
            zeilen.append('groups = Array[ExtResource("cz_group")]([%s])' % ", ".join('SubResource("%s")' % g for g in gruppen_ids))
        if alternativen:
            zeilen.append('alternatives = Array[ExtResource("cz_fight")]([%s])' % ", ".join('SubResource("%s")' % a for a in alternativen))
        return self.neu("f", zeilen)


def kampftabelle(szene, eintraege, tabelle):
    ids = []
    for bis, auswahl in eintraege:
        if auswahl == "allg":
            alt = [szene.kampf(100, [szene.gruppe(n, c, i, tabelle) for i, (n, c) in enumerate(liste)]) for liste in ALLGEMEIN]
            ids.append(szene.kampf(bis, alternativen=alt))
        else:
            ids.append(szene.kampf(bis, [szene.gruppe(n, 100, i, tabelle) for i, n in enumerate(auswahl)]))
    return ids


def schreibe(karte, tabelle):
    pfad = SZENEN / (karte + ".tscn")
    if not pfad.exists():
        print("%-9s Kartenszene fehlt, übersprungen" % karte)
        return False
    text = pfad.read_text(encoding="utf-8")
    if '[node name="Camp" type="Node2D" parent="."]' in text:
        print("%-9s Camp vorhanden, bleibt" % karte)
        return False
    szene = Szene(karte)
    zeilen = ['[node name="CampZone" type="TileMapLayer" parent="Camp"]', 'tile_set = ExtResource("et_tiles")',
              'script = ExtResource("cz_script")']
    if karte in STAEDTE:
        zeilen.append("incident = %d" % DIEB)
    else:
        zeilen.append("incident = %d" % KAMPF)
        ids = kampftabelle(szene, TABELLEN[karte], tabelle)
        zeilen.append('fights = Array[ExtResource("cz_fight")]([%s])' % ", ".join('SubResource("%s")' % i for i in ids))
    zeilen.append("color_index = 6")
    extern = ['[ext_resource type="Script" path="%s" id="cz_script"]' % SKRIPT,
              '[ext_resource type="Script" path="%s" id="cz_fight"]' % SKRIPT_KAMPF,
              '[ext_resource type="Script" path="%s" id="cz_group"]' % SKRIPT_GRUPPE]
    if 'id="et_tiles"' not in text:
        extern.append('[ext_resource type="TileSet" path="%s" id="et_tiles"]' % TILESET)
    knoten = ['[node name="Camp" type="Node2D" parent="."]', "\n".join(zeilen)]
    text = kartenszene_text.einfuegen(text, extern, szene.unter, knoten)
    pfad.write_text(text, encoding="utf-8", newline="\n")
    print("%-9s %s%s" % (karte, "Dieb" if karte in STAEDTE else "Kampftabelle",
                         " (%d Einträge)" % len(TABELLEN[karte]) if karte not in STAEDTE else ""))
    return True


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--exe", default=str(quellen.EXE))
    a = ap.parse_args()
    tabelle = gruppen(a.exe)
    n = sum(schreibe(karte, tabelle) for karte in STAEDTE + list(TABELLEN))
    print("%d Lagerregeln geschrieben -> %s" % (n, SZENEN.relative_to(WURZEL)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
