#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""truhen_godot.py - Truhen (CHEST.DAT) als Feldobjekte `Chest` in die Kartenszenen (G5.3, docs/regeln/DUNGEONS.md §2).

CHEST.DAT: 49 Saetze zu 52 Byte, Satz n = Truhe n: Geld in Silberstuecken, Schluessel-Gegenstand, Sonderoeffnung,
Falle, verschlossen, Schlosstyp, Meldung beim Oeffnen, 10 Plaetze (Gegenstand, Anzahl). Das Skript schreibt jede
Truhe, deren Lage bekannt ist (LAGE), als Knoten `Chest_<x>_<y>` unter `Fields` in godot/locations/maps/<KARTE>.tscn:
Inhalt als ItemStack (Gegenstand-Ressource aus godot/assets/nlt/items/ + Anzahl), Schluessel als Item-Ressource.
Danach steht alles im Inspector; Godot liest CHEST.DAT nicht mehr. Ein vorhandener Knoten gleichen Namens bleibt
unangetastet (Handarbeit im Editor geht vor), also auch nach `karten_godot.py --neu` einfach erneut aufrufen.

Die Lage stammt aus den Truhenereignissen des Originals (Engine-Funktion chest(n) und ihr Ausloeserfeld, gelesen
30.10.2026). Truhe 0 (FN2-6 „eine andere Truhe“, kein Modell traegt den Code) und 14, 17, 21 (in keinem Ereignis)
liegen auf keinem Feld. Die Truhen 8 (PT15) und 48 (PT16) oeffnet ihr Ereignis: „nur per Ausloeser“.

    python tools/truhen_godot.py [--dat extracted/STAR/DAT/CHEST.DAT]
"""

import argparse
import struct
import sys
from pathlib import Path

import kartenszene_text

WURZEL = Path(__file__).resolve().parents[1]
SZENEN = WURZEL / "godot" / "locations" / "maps"
ITEMS = WURZEL / "godot" / "assets" / "nlt" / "items"
SATZ = 52
KEINE = 0xFF
KACHEL = 16
SCHLUESSEL_TYPEN = (11, 13)

# Truhe -> (Karte, Feld)
LAGE = {
    1: ("FINAL2", (5, 30)), 2: ("FINAL2", (11, 14)), 3: ("FINAL2", (11, 17)), 4: ("FINAL2", (11, 26)),
    5: ("FINAL2", (17, 20)), 6: ("FINAL2", (17, 23)), 7: ("NATURE", (43, 28)), 8: ("PHEXTEMP", (8, 25)),
    9: ("BLUT1", (5, 2)), 10: ("BLUT1", (9, 4)), 11: ("BLUT1", (27, 14)), 12: ("BLUT1", (5, 23)),
    13: ("BLUT1", (10, 13)), 15: ("BLUT2", (17, 11)), 16: ("BLUT2", (19, 16)), 18: ("BLUT2", (5, 3)),
    19: ("BLUT3", (21, 17)), 20: ("BLUT3", (24, 17)), 22: ("BLUT3", (17, 29)), 23: ("BLUT3", (13, 19)),
    24: ("BLUT3", (18, 20)), 25: ("BLUT3", (17, 17)), 26: ("BLUT3", (15, 10)), 27: ("BLUT3", (2, 28)),
    28: ("BLUT3", (18, 1)), 29: ("BLUT3", (29, 3)), 30: ("BLUT3", (28, 6)), 31: ("BLUT3", (27, 9)),
    32: ("BLUT3", (9, 1)), 33: ("BINGE2", (1, 3)), 34: ("BINGE2", (1, 4)), 35: ("BINGE2", (1, 6)),
    36: ("BINGE3", (3, 10)), 37: ("BINGE3", (1, 5)), 38: ("BINGE3", (3, 5)), 39: ("BINGE3", (14, 6)),
    40: ("BINGE4", (14, 18)), 41: ("BINGE4", (12, 16)), 42: ("BINGE4", (12, 18)), 43: ("BINGE7", (17, 3)),
    44: ("BINGE7", (11, 4)), 45: ("BINGE7", (10, 5)), 46: ("FINAL1", (2, 8)), 47: ("FINAL1", (17, 20)),
    48: ("PHEXTEMP", (26, 19)),
}
# Truhen, die nur ihr Ereignis oeffnet (PT15 Kampf an der Statue, PT16 Phexenhelm)
NUR_AUSLOESER = {8, 48}
# Eigener Inhalt des Ports (keine Originaldaten): Truhe -> [(Gegenstand, Anzahl)], auch in schon vorhandene Truhen
# eingetragen (einmal, Kennung ItemStack_chest_<n>_port_<Gegenstand>). 7: Notizbuch eines Beschwoerers (eigener Gegenstand 402
# in godot/items/own/, G20.3, Forum C-12)
EIGENER_INHALT = {7: [(402, 1)]}


def truhen(daten):
    out = []
    for n in range(len(daten) // SATZ):
        r = daten[n * SATZ:(n + 1) * SATZ]
        geld, schluessel = struct.unpack_from("<HH", r, 2)
        inhalt = []
        for k in range(10):
            gegenstand, anzahl = struct.unpack_from("<hH", r, 12 + 4 * k)
            if gegenstand != -1:
                inhalt.append((gegenstand, anzahl))
        out.append({"number": n, "money_silver": geld, "key_item": schluessel,
                    "special": -1 if r[6] == KEINE else r[6], "trap": -1 if r[7] == KEINE else r[7],
                    "locked": r[9] == 1, "lock_type": r[10], "message": r[11] == 1, "items": inhalt})
    return out


def knoten(truhe, feld, item_id, stapel_ids):
    """Text des Chest-Knotens"""
    zeilen = ['[node name="Chest_%d_%d" type="Node2D" parent="Fields"]' % feld,
              "position = Vector2(%d, %d)" % (feld[0] * KACHEL, feld[1] * KACHEL),
              'script = ExtResource("ch_script")',
              "cell = Vector2i(%d, %d)" % feld,
              "chest_number = %d" % truhe["number"]]
    if stapel_ids:
        zeilen.append('contents = Array[ExtResource("ch_stack")]([%s])'
                      % ", ".join('SubResource("%s")' % s for s in stapel_ids))
    if truhe["money_silver"]:
        zeilen.append("money_silver = %d" % truhe["money_silver"])
    if not truhe["locked"]:
        zeilen.append("locked = false")
    if truhe["lock_type"]:
        zeilen.append("lock_type = %d" % truhe["lock_type"])
    if truhe["lock_type"] in SCHLUESSEL_TYPEN and truhe["key_item"] in item_id:
        zeilen.append('keys = Array[ExtResource("ch_item")]([ExtResource("%s")])' % item_id[truhe["key_item"]])
    if truhe["special"] >= 0:
        zeilen.append("special = %d" % truhe["special"])
    if truhe["trap"] >= 0:
        zeilen.append("trap = %d" % truhe["trap"])
    if truhe["message"]:
        zeilen.append("message = true")
    if truhe["number"] in NUR_AUSLOESER:
        zeilen.append("trigger_only = true")
    return "\n".join(zeilen) + "\n"


def schreibe(karte, liste, item_pfade):
    pfad = SZENEN / (karte + ".tscn")
    if not pfad.exists():
        print("%s: Kartenszene fehlt, übersprungen" % karte)
        return 0
    text = pfad.read_text(encoding="utf-8")
    neu = [(t, f) for t, f in liste if '[node name="Chest_%d_%d"' % f not in text]
    if not neu:
        return 0
    extern = ['[ext_resource type="Script" path="res://locations/fields/chest.gd" id="ch_script"]',
              '[ext_resource type="Script" path="res://items/item_stack.gd" id="ch_stack"]',
              '[ext_resource type="Script" path="res://items/item.gd" id="ch_item"]']
    item_id = {}
    for truhe, _ in neu:
        for nummer in [g for g, _ in truhe["items"]] + [truhe["key_item"]]:
            if nummer in item_pfade and nummer not in item_id and 'id="ch_item_%d"' % nummer not in text:
                item_id[nummer] = "ch_item_%d" % nummer
                extern.append('[ext_resource type="Resource" path="%s" id="%s"]' % (item_pfade[nummer], item_id[nummer]))
            elif nummer in item_pfade:
                item_id[nummer] = "ch_item_%d" % nummer
    unter, knoten_text = [], []
    for truhe, feld in neu:
        stapel_ids = []
        for k, (nummer, anzahl) in enumerate(truhe["items"]):
            if nummer not in item_id:
                print("  Truhe %d: Gegenstand %d fehlt in %s" % (truhe["number"], nummer, ITEMS))
                continue
            sid = "ItemStack_chest_%d_%d" % (truhe["number"], k)
            stapel_ids.append(sid)
            unter.append('[sub_resource type="Resource" id="%s"]\nscript = ExtResource("ch_stack")\n'
                         'item = ExtResource("%s")\ncount = %d\n' % (sid, item_id[nummer], anzahl))
        knoten_text.append(knoten(truhe, feld, item_id, stapel_ids))
    pfad.write_text(kartenszene_text.einfuegen(text, extern, unter, knoten_text), encoding="utf-8", newline="\n")
    return len(neu)


def ergaenze(karte, liste, item_pfade):
    """Eigenen Inhalt (EIGENER_INHALT) in die Truhen der Karte eintragen, die ihn noch nicht haben; Anzahl Eintraege"""
    pfad = SZENEN / (karte + ".tscn")
    if not pfad.exists():
        return 0
    text = pfad.read_text(encoding="utf-8")
    extern, unter, n = [], [], 0
    for truhe, feld in liste:
        kopf = '[node name="Chest_%d_%d"' % feld
        if truhe["number"] not in EIGENER_INHALT or kopf not in text:
            continue
        for nummer, anzahl in EIGENER_INHALT[truhe["number"]]:
            sid = "ItemStack_chest_%d_port_%d" % (truhe["number"], nummer)
            if 'id="%s"' % sid in text or nummer not in item_pfade:
                if nummer not in item_pfade:
                    print("  Truhe %d: Gegenstand %d fehlt in %s" % (truhe["number"], nummer, ITEMS))
                continue
            extern.append('[ext_resource type="Resource" path="%s" id="ch_item_%d"]' % (item_pfade[nummer], nummer))
            unter.append('[sub_resource type="Resource" id="%s"]\nscript = ExtResource("ch_stack")\n'
                         'item = ExtResource("ch_item_%d")\ncount = %d\n' % (sid, nummer, anzahl))
            anfang = text.index(kopf)
            ende = text.find("\n[", anfang + 1)
            ende = len(text) if ende < 0 else ende
            block = text[anfang:ende]
            zeilen = block.split("\n")
            for k, zeile in enumerate(zeilen):
                if zeile.startswith("contents = "):
                    zeilen[k] = zeile[:-2] + ', SubResource("%s")])' % sid
                    break
            else:
                zeilen.insert(next(k for k, z in enumerate(zeilen) if z.startswith("chest_number")) + 1,
                              'contents = Array[ExtResource("ch_stack")]([SubResource("%s")])' % sid)
            text = text[:anfang] + "\n".join(zeilen) + text[ende:]
            n += 1
    if n:
        pfad.write_text(kartenszene_text.einfuegen(text, extern, unter, []), encoding="utf-8", newline="\n")
    return n


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dat", default=str(WURZEL / "extracted/STAR/DAT/CHEST.DAT"))
    a = ap.parse_args()
    liste = truhen(Path(a.dat).read_bytes())
    # eigene Gegenstände des Ports (Nummern ab 400) liegen im Repo unter godot/items/own/
    item_pfade = {**{int(f.name[:3]): "res://assets/nlt/items/" + f.name for f in ITEMS.glob("*.tres")},
            **{int(f.name[:3]): "res://items/own/" + f.name for f in (WURZEL / "godot" / "items" / "own").glob("*.tres")}}
    je_karte = {}
    for nummer, (karte, feld) in sorted(LAGE.items()):
        je_karte.setdefault(karte, []).append((liste[nummer], feld))
    gesamt = 0
    for karte, truhen_der_karte in sorted(je_karte.items()):
        n = schreibe(karte, truhen_der_karte, item_pfade)
        print("%-9s %2d Truhen neu, %2d vorhanden" % (karte, n, len(truhen_der_karte) - n))
        zusatz = ergaenze(karte, truhen_der_karte, item_pfade)
        if zusatz:
            print("%-9s %2d eigene Gegenstände ergänzt" % (karte, zusatz))
        gesamt += n
    print("%d Truhen geschrieben -> %s" % (gesamt, SZENEN.relative_to(WURZEL)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
