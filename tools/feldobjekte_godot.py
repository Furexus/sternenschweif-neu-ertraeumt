#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""feldobjekte_godot.py - Treppen, Behälter, Fallen, Teleporter und Hebel als Feldobjekte in die Kartenszenen (G5.3).

Schreibt die Feldobjekte des Originals als Knoten unter `Fields` in godot/locations/maps/<KARTE>.tscn; danach steht
alles im Inspector (docs/formate/KARTENSZENEN.md „Feldobjekte“):

  Stairs      Treppe, Luke, Ausgang: Ziel (Karte, Feld, Blick) bzw. Ausgang zur Reise, Text, Ja/Nein-Frage
  Stash       Behälter mit Beutesatz (Regal, Schrank, Leiche …): Vorrat und Inhalt (Gegenstand-Ressourcen + Anzahl)
  Trap        Falle: verdeckte Probe, Texte, Schaden, einmalig
  Teleporter  Wirbel bzw. Umkehrfeld: Ziele, Drehung
  Lever       Hebel: Merker, Kacheln je Stellung
  Figure      Modell, das nur bei bestimmten Merkerwerten steht (Poltergeist im Phex-Tempel)

Die Werte stammen aus den früheren Ereignissen bzw. SPOIL.DAT (gelesen 30.10.2026); die Ereignisse, die nur das taten,
lässt der Erzeuger weg (tools/dsa_ereignisse/bau.py, ALS_FELDOBJEKT). Behälter mit Ereignislogik (Fragen, Proben)
stehen auf „nur per Auslöser“: ihr Ereignis nimmt den Inhalt über den Knoten `loot` von hier. Ein vorhandener
Knoten gleichen Namens bleibt unangetastet (Handarbeit im Editor geht vor); nach `karten_godot.py --neu` erneut
aufrufen. Braucht die Gegenstand-Ressourcen (tools/items.py).

    python tools/feldobjekte_godot.py
"""

import sys
from pathlib import Path

import kartenszene_text

WURZEL = Path(__file__).resolve().parents[1]
SZENEN = WURZEL / "godot" / "locations" / "maps"
ITEMS = WURZEL / "godot" / "assets" / "nlt" / "items"
KACHEL = 16
SKRIPTE = {"Stairs": "stairs", "Stash": "stash", "Trap": "trap", "Teleporter": "teleporter", "Lever": "lever", "Figure": "figure"}

# Treppen und Ausgänge: Feld, Ziel (Karte, Feld, Blick) bzw. Ausgang, Text vorher, Ja/Nein-Frage
TREPPEN = [
    {"map": "BINGE2", "cell": (9, 0), "target": ("FINSTER", (2, 1), 0)},
    {"map": "BINGE2", "cell": (0, 14), "target": ("BINGE3", (1, 14), 3)},
    {"map": "BINGE3", "cell": (0, 14), "target": ("BINGE2", (1, 14), 3)},
    {"map": "BINGE3", "cell": (12, 12), "target": ("BINGE4", (12, 11), 2)},
    {"map": "BINGE4", "cell": (12, 12), "target": ("BINGE3", (11, 12), 1)},
    {"map": "BINGE4", "cell": (0, 18), "target": ("BINGE5", (1, 18), 3)},
    {"map": "BINGE5", "cell": (0, 18), "target": ("BINGE4", (1, 18), 3)},
    {"map": "BINGE6A", "cell": (0, 18), "target": ("BINGE5", (10, 18), 1)},
    {"map": "BINGE6B", "cell": (0, 18), "target": ("BINGE5", (10, 18), 1)},
    {"map": "BINGE7", "cell": (0, 3), "exit": "binge7"},
    {"map": "BLUT1", "cell": (1, 1), "target": ("BLUT2", (20, 2), 0), "text": ("BLUT1", 5)},
    {"map": "BLUT1", "cell": (9, 18), "target": ("BLUT2", (29, 18), 3), "text": ("BLUT1", 5)},
    {"map": "BLUT2", "cell": (20, 1), "target": ("BLUT1", (1, 2), 0), "text": ("BLUT2", 109)},
    {"map": "BLUT2", "cell": (28, 18), "target": ("BLUT1", (8, 18), 1), "text": ("BLUT2", 109)},
    {"map": "BLUT2", "cell": (27, 6), "target": ("BLUT3", (25, 2), 2), "text": ("BLUT2", 108)},
    {"map": "BLUT2", "cell": (28, 16), "target": ("BLUT3", (22, 13), 1), "text": ("BLUT2", 108)},
    {"map": "BLUT3", "cell": (26, 2), "target": ("BLUT2", (26, 6), 1), "text": ("BLUT3", 87)},
    {"map": "BLUT3", "cell": (22, 14), "target": ("BLUT2", (29, 16), 1), "text": ("BLUT3", 87)},
    {"map": "FINAL1", "cell": (30, 10), "target": ("FINAL2", (29, 11), 1)},
    {"map": "FINAL1", "cell": (23, 17), "target": ("FINAL2", (29, 11), 1)},
    {"map": "FINAL2", "cell": (30, 11), "target": ("FINAL1", (29, 10), 1)},
    {"map": "FINAL3", "cell": (19, 27), "target": ("FINAL2", (19, 28), 2)},
    {"map": "NATURE", "cell": (41, 31), "exit": "44", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (0, 6), "exit": "45", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (47, 6), "exit": "97", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (35, 0), "exit": "119", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (24, 31), "exit": "132", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (3, 31), "exit": "133", "text": ("NATURE", 21), "ask": True},
    {"map": "NATURE", "cell": (0, 16), "exit": "134", "text": ("NATURE", 21), "ask": True},
]

# Behälter je Vorrat (Inhalt aus SPOIL.DAT bzw. dem Ereignisknoten; die Ablagesätze 51–53 füllt erst die
# Gefangennahme in den Blutzinnen)
BEHAELTER = [
    {"stock": "spoil_36", "map": "BINGE2", "cell": (3, 12), "items": [(93, 1), (65, 3), (85, 1), (35, 1)]},
    {"stock": "spoil_37", "map": "BINGE2", "cell": (7, 12), "items": [(344, 1), (121, 1), (27, 1), (73, 2), (26, 1)]},
    {"stock": "spoil_38", "map": "BINGE2", "cell": (1, 7), "items": [(315, 1)]},
    {"stock": "spoil_39", "map": "BINGE3", "cell": (14, 1), "items": [(201, 1)]},
    {"stock": "spoil_40", "map": "BINGE4", "cell": (1, 7), "items": [(221, 1), (209, 1), (224, 1)]},
    {"stock": "spoil_41", "map": "BINGE5", "cell": (6, 3), "items": [(316, 1), (135, 5), (18, 1)]},
    {"stock": "spoil_56", "map": "BINGE7", "cell": (6, 3), "items": [(179, 1), (192, 1)]},
    {"stock": "spoil_57", "map": "BINGE7", "cell": (18, 9), "items": [(311, 7), (312, 7), (313, 7)]},
    {"stock": "spoil_58", "map": "BINGE7", "cell": (18, 16), "items": [(288, 1), (287, 1), (247, 1), (250, 5), (74, 10)]},
    {"stock": "spoil_59", "map": "BINGE7", "cell": (18, 18), "items": [(279, 1)]},
    {"stock": "spoil_62", "map": "BINGE7", "cell": (18, 18), "items": [(235, 1)]},
    {"stock": "spoil_5", "map": "BLUT1", "cell": (6, 26), "items": [(45, 80)]},
    {"stock": "spoil_6", "map": "BLUT1", "cell": (6, 27), "items": [(45, 80)]},
    {"stock": "spoil_7", "map": "BLUT1", "cell": (6, 28), "items": [(45, 80)]},
    {"stock": "spoil_8", "map": "BLUT1", "cell": (2, 26), "items": [(23, 120)]},
    {"stock": "spoil_9", "map": "BLUT1", "cell": (2, 27), "items": [(23, 120)]},
    {"stock": "spoil_10", "map": "BLUT1", "cell": (2, 28), "items": [(23, 120)]},
    {"stock": "spoil_11", "map": "BLUT1", "cell": (3, 29), "items": [(91, 30), (92, 12)]},
    {"stock": "spoil_12", "map": "BLUT1", "cell": (4, 29), "items": [(91, 30), (92, 12)]},
    {"stock": "spoil_13", "map": "BLUT1", "cell": (5, 29), "items": [(91, 30), (92, 12)]},
    {"stock": "spoil_16", "map": "BLUT1", "cell": (12, 13), "items": [(7, 20), (15, 5), (78, 15), (77, 2), (43, 2), (84, 3)]},
    {"stock": "spoil_17", "map": "BLUT1", "cell": (13, 13),
     "items": [(3, 12), (274, 10), (6, 8), (110, 2), (1, 2), (277, 1), (134, 2), (20, 1)]},
    {"stock": "spoil_18", "map": "BLUT1", "cell": (14, 13), "items": [(5, 30), (44, 2), (102, 1)]},
    {"stock": "spoil_19", "map": "BLUT1", "cell": (15, 13), "items": [(9, 12), (19, 3), (12, 1), (10, 193), (13, 27)]},
    {"stock": "spoil_4", "map": "BLUT1", "cell": (29, 2), "items": [(3, 1), (5, 2), (9, 1), (14, 1), (10, 20), (274, 2)]},
    {"stock": "spoil_14", "map": "BLUT1", "cell": (26, 12), "items": [(93, 1), (3, 1)]},
    {"stock": "spoil_15", "map": "BLUT1", "cell": (16, 18),
     "items": [(5, 9), (3, 5), (274, 2), (277, 2), (134, 1), (1, 1), (136, 1)]},
    {"stock": "spoil_52", "map": "BLUT2", "cell": (27, 2), "items": [], "trigger_only": False},
    {"stock": "spoil_53", "map": "BLUT2", "cell": (10, 18), "items": [], "trigger_only": False},
    {"stock": "spoil_20", "map": "BLUT2", "cell": (22, 2), "items": [(121, 10), (72, 8), (40, 10), (32, 1), (24, 1)]},
    {"stock": "spoil_21", "map": "BLUT2", "cell": (24, 1), "items": [(65, 30), (25, 2), (41, 5)]},
    {"stock": "spoil_22", "map": "BLUT2", "cell": (26, 3), "items": [(26, 1), (93, 2), (27, 2), (16, 2), (73, 2)]},
    {"stock": "spoil_24", "map": "BLUT2", "cell": (15, 21), "items": [(5, 18), (5, 1), (44, 1)]},
    {"stock": "spoil_25", "map": "BLUT2", "cell": (10, 17), "items": [(121, 3), (72, 3), (30, 4), (85, 5)]},
    {"stock": "spoil_26", "map": "BLUT2", "cell": (10, 19), "items": [(93, 18), (96, 2), (16, 1), (41, 5), (89, 5), (42, 1)]},
    {"stock": "spoil_27", "map": "BLUT2", "cell": (9, 23), "items": [(45, 25)]},
    {"stock": "spoil_28", "map": "BLUT2", "cell": (9, 24), "items": [(45, 15)]},
    {"stock": "spoil_29", "map": "BLUT2", "cell": (9, 25), "items": [(23, 25), (91, 3), (92, 5)]},
    {"stock": "spoil_23", "map": "BLUT2", "cell": (13, 1), "items": [(110, 3), (5, 3), (7, 1), (20, 1)]},
    {"stock": "spoil_51", "map": "BLUT3", "cell": (3, 29), "items": [], "trigger_only": False},
    {"stock": "spoil_42", "map": "BLUT3", "cell": (2, 24), "items": [(45, 60)]},
    {"stock": "spoil_43", "map": "BLUT3", "cell": (3, 23), "items": [(91, 25), (92, 12)]},
    {"stock": "spoil_44", "map": "BLUT3", "cell": (3, 25), "items": [(23, 50)]},
    {"stock": "spoil_45", "map": "BLUT3", "cell": (4, 30), "items": [(283, 30), (285, 20)]},
    {"stock": "spoil_46", "map": "BLUT3", "cell": (5, 30), "items": [(3, 18), (134, 11), (6, 8), (110, 2)]},
    {"stock": "spoil_47", "map": "BLUT3", "cell": (7, 30), "items": [(7, 30), (15, 2)]},
    {"stock": "spoil_48", "map": "BLUT3", "cell": (3, 27), "items": [(9, 18), (19, 2), (12, 1), (10, 100), (13, 40)]},
    {"stock": "spoil_49", "map": "BLUT3", "cell": (4, 27), "items": [(78, 33), (77, 2), (43, 1), (277, 3), (116, 1), (106, 1)]},
    {"stock": "spoil_30", "map": "BLUT3", "cell": (28, 1), "items": [(121, 10), (72, 10)]},
    {"stock": "spoil_31", "map": "BLUT3", "cell": (31, 1), "items": [(40, 10), (32, 1), (24, 1)]},
    {"stock": "spoil_32", "map": "BLUT3", "cell": (31, 4), "items": [(26, 2), (93, 2), (27, 2)]},
    {"stock": "spoil_33", "map": "BLUT3", "cell": (31, 5), "items": [(276, 2), (73, 2)]},
    {"stock": "spoil_34", "map": "BLUT3", "cell": (29, 7), "items": [(52, 30), (96, 15), (72, 10)]},
    {"stock": "spoil_60", "map": "FINAL1", "cell": (6, 2), "items": [(65, 5), (26, 2), (93, 4), (73, 7), (77, 1), (121, 3)]},
    {"stock": "spoil_61", "map": "FINAL1", "cell": (6, 3), "items": [(36, 1), (34, 1), (95, 1), (97, 1), (148, 1)]},
    {"stock": "spoil_50", "map": "FINAL2", "cell": (30, 3), "items": [(8, 2), (26, 1), (16, 2), (102, 1)]},
    {"stock": "suempfe_turm", "map": "NATURE", "cell": (41, 7), "items": [(337, 1), (336, 1)]},
    {"stock": "spoil_3", "map": "NATURE", "cell": (1, 29),
     "items": [(130, 1), (157, 1), (126, 1), (61, 1), (122, 1), (128, 1), (123, 1), (63, 1), (62, 1), (124, 1)]},
    {"stock": "spoil_2", "map": "NATURE", "cell": (11, 30), "items": [(45, 10), (30, 3), (10, 20), (9, 1), (19, 1), (352, 15)]},
    {"stock": "spoil_55", "map": "LOWANGEN", "cell": (25, 11),
     "items": [(21, 4), (54, 2), (80, 2), (81, 2), (82, 3), (83, 3), (111, 1), (136, 4), (213, 1), (234, 1), (12, 2),
               (13, 80), (15, 4), (43, 6), (18, 3), (103, 1), (146, 3), (45, 50), (279, 1)]},
    {"stock": "spoil_1", "map": "LOWANGEN", "cell": (24, 41),
     "items": [(250, 1), (65, 10), (91, 5), (45, 40), (30, 3), (72, 2), (121, 3), (146, 3), (251, 1), (252, 1)]},
    {"stock": "spoil_0", "map": "LOWANGEN", "cell": (24, 41),
     "items": [(250, 1), (65, 10), (91, 5), (45, 40), (30, 3), (72, 2), (121, 3), (146, 3), (251, 1)]},
]

# Fallen: PT4 Fallgrube (einmalig). Die Grubenfallen BZ2-9 sind ein Ereignis, weil sie bei Alarm scharf werden (A40)
FALLEN = [
    {"map": "PHEXTEMP", "cell": (2, 20), "check": ("skill", "51", 7), "damage": "1W6", "once": True, "pit": True,
     "avoided": ("PHEXTEMP", 3, ["{hero}", "{hero}"]),
     "hit": ("PHEXTEMP", 4, ["{hero}", "{hero:sein}", "{hero:ihm}", "{hero:ihm}"])},
]

# Teleporter: PT8 Umkehrfelder (umdrehen), FN3-6 Wirbel (Geräusch 0x95, Drehung, je 50 % zu einem der beiden
# anderen mit fester Blickrichtung; Feld → [(Ziel, Blick)], erstes Ziel bei W100 ≤ 50)
WIRBEL = {(30, 25): [((11, 19), 2), ((18, 22), 1)], (11, 19): [((18, 22), 0), ((30, 25), 2)],
          (18, 22): [((30, 25), 2), ((11, 19), 2)]}
TELEPORTER = [{"map": "PHEXTEMP", "cell": feld, "turn": 2} for feld in ((31, 29), (33, 29), (35, 26))] \
    + [{"map": "FINAL3", "cell": feld, "targets": [z for z, _ in ziele], "facings": [b for _, b in ziele], "spin": True}
       for feld, ziele in WIRBEL.items()]

# Figuren: der Poltergeist im Phex-Tempel (PT16/PT24: Objekt PH_GHOST auf (26,17), solange `phextempel_poltergeist_state` = 1 bzw. 3)
FIGUREN = [{"map": "PHEXTEMP", "cell": (26, 17), "model": "PH_GHOST.3D", "flag": "phextempel_poltergeist_state", "values": [1, 3]},
           # Blutzinnen 3: Schmiede im leeren Raum (12–16, 1–4) mit Modellen aus Ebene 1 – das Original hat Texte und Wirkungen
           # für Esse (0x6c), Wasserfass (0x6e, Abschreckfass auf (15,1)) und Gravesh-Schrein (0x82), aber kein Feld trägt die
           # Codes (G15.4 F53, Nutzerentscheidung 21.11.2026)
           # Esse und Schrein sind in Ebene 1 Wandreliefs (Platte an einer Feldkante): hier an der Nord- bzw. Ostwand des Raums,
           # das Feld davor bleibt begehbar; die Fässer stehen wie in Ebene 1 frei und versperren ihr Feld
           {"map": "BLUT3", "cell": (12, 1), "model": "Z1HEARTH.3D"},
           {"map": "BLUT3", "cell": (15, 1), "model": "Z1CASK1.3D", "blocks": True},
           {"map": "BLUT3", "cell": (12, 4), "model": "Z1CASK2.3D", "blocks": True},
           {"map": "BLUT3", "cell": (16, 2), "model": "Z1STATUE.3D", "turn": 1}]

# Hebel: B3-3 (6,13), schaltet `binge3_lever_6_13_state` (Bolzenfalle 2) und dreht K3LEVER: aus 0, an 3
# (Byte 3 der Objektschicht = Drehung + 1; Modell 5 = K3LEVER bleibt)
HEBEL = [{"map": "BINGE3", "cell": (6, 13), "flag": "binge3_lever_6_13_state", "rotation_on": 3, "rotation_off": 0}]


def gegenstaende():
    # eigene Gegenstände des Ports (Nummern ab 400) liegen im Repo unter godot/items/own/
    return {**{int(f.name[:3]): "res://assets/nlt/items/" + f.name for f in ITEMS.glob("*.tres")},
            **{int(f.name[:3]): "res://items/own/" + f.name for f in (WURZEL / "godot" / "items" / "own").glob("*.tres")}}


def kopf(art, name, feld):
    return ['[node name="%s" type="Node2D" parent="Fields"]' % name,
            "position = Vector2(%d, %d)" % (feld[0] * KACHEL, feld[1] * KACHEL),
            'script = ExtResource("fo_%s")' % SKRIPTE[art],
            "cell = Vector2i(%d, %d)" % tuple(feld)]


def objekte(item_pfade):
    """Kartenname -> [(Knotenname, Knotenzeilen, Unterressourcen, gebrauchte Gegenstände)]"""
    je_karte = {}

    def neu(karte, name, zeilen, unter=(), items=()):
        je_karte.setdefault(karte, []).append((name, zeilen, list(unter), set(items)))

    for t in TREPPEN:
        name = "Stairs_%d_%d" % t["cell"]
        z = kopf("Stairs", name, t["cell"])
        if "target" in t:
            karte, feld, blick = t["target"]
            z += ['target_map = "%s"' % karte, "target_cell = Vector2i(%d, %d)" % feld, "target_facing = %d" % blick]
        if "exit" in t:
            z.append('exit_name = "%s"' % t["exit"])
        if "text" in t:
            z += ['text_file = "%s"' % t["text"][0], "text_index = %d" % t["text"][1]]
        if t.get("ask"):
            z.append("ask = true")
        neu(t["map"], name, z)
    for b in BEHAELTER:
        name = "Stash_%s" % b["stock"]
        stapel, unter, items = [], [], set()
        for k, (nummer, anzahl) in enumerate(b["items"]):
            if nummer not in item_pfade:
                print("  %s: Gegenstand %d fehlt in %s" % (b["stock"], nummer, ITEMS))
                continue
            sid = "ItemStack_%s_%d" % (b["stock"], k)
            stapel.append('SubResource("%s")' % sid)
            unter.append('[sub_resource type="Resource" id="%s"]\nscript = ExtResource("fo_stack")\n'
                         'item = ExtResource("fo_item_%d")\ncount = %d\n' % (sid, nummer, anzahl))
            items.add(nummer)
        z = kopf("Stash", name, b["cell"]) + ['stock = "%s"' % b["stock"]]
        if stapel:
            z.append('contents = Array[ExtResource("fo_stack")]([%s])' % ", ".join(stapel))
        if not b.get("trigger_only", True):
            z.append("trigger_only = false")
        neu(b["map"], name, z, unter, items)
    for f in FALLEN:
        name = "Trap_%d_%d" % f["cell"]
        art, kennung, zuschlag = f["check"]
        z = kopf("Trap", name, f["cell"]) + ["check_kind = %d" % {"attribute": 1, "skill": 2}[art],
                                              'check_id = "%s"' % kennung, "check_modifier = %d" % zuschlag]
        if f.get("damage"):
            z.append('damage = "%s"' % f["damage"])
        if f.get("once"):
            z.append("once = true")
        if f.get("pit"):
            z.append("pit = true")
        for rolle in ("avoided", "hit"):
            if rolle in f:
                datei, nummer, platzhalter = f[rolle]
                z += ['%s_text_file = "%s"' % (rolle, datei), "%s_text_index = %d" % (rolle, nummer)]
                if platzhalter:
                    z.append("%s_text_args = PackedStringArray(%s)" % (rolle, ", ".join('"%s"' % p for p in platzhalter)))
        neu(f["map"], name, z)
    for t in TELEPORTER:
        name = "Teleporter_%d_%d" % t["cell"]
        z = kopf("Teleporter", name, t["cell"])
        if t.get("targets"):
            z.append("targets = Array[Vector2i]([%s])" % ", ".join("Vector2i(%d, %d)" % w for w in t["targets"]))
        if t.get("facings"):
            z.append("target_facings = Array[int]([%s])" % ", ".join(str(f) for f in t["facings"]))
        if t.get("spin"):
            z.append("spin = true")
        if t.get("turn"):
            z.append("turn = %d" % t["turn"])
        neu(t["map"], name, z)
    for f in FIGUREN:
        name = "Figure_%d_%d" % f["cell"]
        z = kopf("Figure", name, f["cell"]) + ['model = "%s"' % f["model"]]
        if f.get("flag"):
            z += ['flag = &"%s"' % f["flag"], "values = Array[int]([%s])" % ", ".join(str(v) for v in f["values"])]
        if f.get("turn"):
            z.append("turn = %d" % f["turn"])
        if f.get("blocks"):
            z.append("blocks = true")
        neu(f["map"], name, z)
    for h in HEBEL:
        name = "Lever_%d_%d" % h["cell"]
        neu(h["map"], name, kopf("Lever", name, h["cell"]) + ['flag = &"%s"' % h["flag"],
                                                              "rotation_on = %d" % h["rotation_on"],
                                                              "rotation_off = %d" % h["rotation_off"]])
    return je_karte


def schreibe(karte, liste, item_pfade):
    pfad = SZENEN / (karte + ".tscn")
    if not pfad.exists():
        print("%s: Kartenszene fehlt, übersprungen" % karte)
        return 0
    text = pfad.read_text(encoding="utf-8")
    neu = [o for o in liste if '[node name="%s"' % o[0] not in text]
    if not neu:
        return 0
    extern = ['[ext_resource type="Script" path="res://locations/fields/%s.gd" id="fo_%s"]' % (s, s)
              for s in sorted(set(SKRIPTE.values()))]
    extern.append('[ext_resource type="Script" path="res://items/item_stack.gd" id="fo_stack"]')
    for nummer in sorted(set().union(*[o[3] for o in neu])):
        extern.append('[ext_resource type="Resource" path="%s" id="fo_item_%d"]' % (item_pfade[nummer], nummer))
    text = kartenszene_text.einfuegen(text, extern, [u for o in neu for u in o[2]], ["\n".join(o[1]) for o in neu])
    pfad.write_text(text, encoding="utf-8", newline="\n")
    return len(neu)


def main():
    item_pfade = gegenstaende()
    gesamt = 0
    for karte, liste in sorted(objekte(item_pfade).items()):
        n = schreibe(karte, liste, item_pfade)
        print("%-9s %3d Feldobjekte neu, %3d vorhanden" % (karte, n, len(liste) - n))
        gesamt += n
    print("%d Feldobjekte geschrieben -> %s" % (gesamt, SZENEN.relative_to(WURZEL)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
