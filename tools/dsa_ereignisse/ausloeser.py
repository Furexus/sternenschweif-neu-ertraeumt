#!/usr/bin/env python3
"""ausloeser.py - Ausloeser der Stadt- und Dungeonereignisse fuer die Kartenszenen (Fahrplan G5.2).

Die Ausloeser in der 3D-Ansicht stehen in Godot: je Ereignis eine oder mehrere `EventTrigger`-Ebenen
(locations/fields/event_trigger.gd) unter `Events` in der Kartenszene godot/locations/maps/<KARTE>.tscn.
Dieses Skript fuellt sie einmalig aus den Ortsangaben (`where`) der Editor-Dateien vor:

  1. Jedes Ereignis der Stadt- und Dungeondateien wird eingeordnet (`einordnen`):
     - Ebene: Karte, Art (enter = Feldwechsel auf, look = Blick auf, bump = Schritt gegen,
       arrive = Betreten der Karte), Felder bzw. ganze Karte, erlaubte Blickrichtungen, Bezug (Zielfeld
       oder Standfeld). Felder kommen aus dem Text, aus den Objektcodes der Kartenmodelle
       (tools/karten_objekte.py) oder aus den Wasserkacheln der Karte.
     - Code: Zeitgeber, Rueckrufe, Uebernachten, Tueren, Gebaeudefronten ... loest der Port selbst aus;
       die Begruendung steht in godot/data/dsa/code_triggers.json (von Hand fortzuschreiben).
     - Sprung: Ereignisse, die nur ein anderes Ereignis per `jump` startet, brauchen nichts.
     Was der Text nicht hergibt, steht in AUSNAHMEN (aus den Regeldokumenten, vor allem DUNGEONS.md).
  2. Mit --schreiben kommen die Ebenen in die Kartenszenen. Eine Ebene, deren Name schon in der Szene
     steht, bleibt unangetastet (Handarbeit im Editor geht vor).

    python tools/dsa_ereignisse/ausloeser.py              # Einordnung pruefen, Uebersicht ausgeben
    python tools/dsa_ereignisse/ausloeser.py --schreiben  # Ebenen und code_triggers.json schreiben
"""
import argparse
import base64
import glob
import json
import os
import re
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "tools"))

EVENTS = REPO / "godot" / "data" / "dsa" / "events"
SZENEN = REPO / "godot" / "locations" / "maps"
KARTEN = REPO / "godot" / "assets" / "nlt" / "karten"
CODE_JSON = REPO / "godot" / "data" / "dsa" / "code_triggers.json"
SKRIPT = "res://locations/fields/event_trigger.gd"
TILESET = "res://assets/eigen/event_trigger/event_trigger_tileset.tres"

STAEDTE = ["KVIRASIM", "GASHOK", "TJOLMAR", "FINSTER", "LOWANGEN", "TIEFHUS"]
BINGE = ["BINGE2", "BINGE3", "BINGE4", "BINGE5", "BINGE6A", "BINGE6B", "BINGE7"]
DATEI_KARTE = {
    "dungeon_binge2": ["BINGE2"], "dungeon_binge3": ["BINGE3"], "dungeon_binge4": ["BINGE4"],
    "dungeon_binge5": ["BINGE5"], "dungeon_binge6": ["BINGE6A", "BINGE6B"], "dungeon_binge7": ["BINGE7"],
    "dungeon_binge_gemein": BINGE, "dungeon_blutzinnen1": ["BLUT1"], "dungeon_blutzinnen2": ["BLUT2"],
    "dungeon_blutzinnen3": ["BLUT3"], "dungeon_namenloser1": ["FINAL1"], "dungeon_namenloser2": ["FINAL2"],
    "dungeon_namenloser3": ["FINAL3"], "dungeon_phextempel": ["PHEXTEMP"], "dungeon_suempfe": ["NATURE"],
    "stadt_finsterkoppen": ["FINSTER"], "stadt_gashok": ["GASHOK"], "stadt_gemein": STAEDTE,
    "stadt_kvirasim": ["KVIRASIM"], "stadt_lowangen": ["LOWANGEN"], "stadt_strasse": STAEDTE,
    "stadt_tiefhusen": ["TIEFHUS"], "stadt_tjolmar": ["TJOLMAR"],
}
RICHTUNG = {"Norden": 0, "Osten": 1, "Süden": 2, "Westen": 3}

# Gruende fuer Code-Ausloeser (Schluesselwort im Text -> Begruendung)
CODE_REGELN = [
    ("Zeitgeber", "Zeitgeber"),
    ("Rückruf", "Rückruf aus einem Gespräch"),
    ("Übernacht", "Übernachten in einer Herberge"),
    ("mieten", "Zimmer mieten in einer Herberge"),
    ("Herberge mit", "Betreten einer Herberge"),
    ("Aufenthalt in der Taverne", "Aufenthalt in einer Taverne"),
    ("Mit jemandem reden", "Gespräch in einer Taverne"),
    ("Uhrsignal", "Uhrsignal der Stadt"),
    ("wie LW3", "Uhrsignal der Stadt"),
    ("laufend (jedes Bild)", "laufend (jedes Bild)"),
    ("Bildaufbau", "Bildaufbau der 3D-Ansicht"),
    ("jedes Bild", "Bildaufbau der 3D-Ansicht"),
    ("Tageswechsel", "Tageswechsel"),
    ("um 8:00", "Uhrzeit"),
    ("Öffnen der Tür", "Öffnen einer Tür (DoorLock)"),
    ("Überlandreise", "Überlandreise (Reisemodus)"),
    ("Straßenwurf", "Straßenwurf des Verteilers (strasse.Verteiler)"),
    ("Hensger führt", "Ortswechsel aus einem Ereignis (Tiefhusen TH11)"),
    ("Gebäudefront", "Gebäudefront: BuildingEntrance bzw. DwellingVisit"),
    ("Hausfront (Objektcode 1)", "Gebäudefront: BuildingEntrance bzw. DwellingVisit"),
    ("Marktzelt (K4", "Marktstand (BuildingEntrance, Markt)"),
    ("Blick auf eine Tür (Objektcode 1)", "Tür: Door/DoorLock übergibt die Türnummer"),
    ("Für eigene Karten erhalten", "unerreichbar: kein Modell der Karte trägt den Objektcode"),
    ("kein Modell der Ebene trägt", "unerreichbar: kein Modell der Karte trägt den Objektcode"),
    ("Objektcode 0x65 auf einem anderen Feld", "unerreichbar: kein Modell der Karte trägt den Objektcode"),
]

# Ereignisse, die nur auslösen, solange ihr Modell auf dem Feld steht (Objektcode des Modells; danach ist das Feld
# geräumt): Spinnennetze BZ2-17, Geröll und verschüttete Gänge B4-13, Steintür B7-11 (beide Seiten, Präfix), Grube B4-10
NUR_MODELLE = {"blut2.BZ2-17-": ["Z2WEB1.3D"], "binge4.B4-13-Geröll": ["K4RUBBLE.3D"], "binge4.B4-13-Gang": ["K4WALL2.3D"],
               # Steintür Binge 7: nur, solange sie steht (nach der Fackel Boden, nach dem Schließen wieder K7DOOR3)
               "binge7.B7-11": ["K7DOOR3.3D"],
               # Grube Binge 4: nach dem Abdecken mit dem Hebel (Kachel 3) keine Sprungfrage mehr
               "binge4.B4-10-Grube": ["K4PIT.3D"]}

# Sonderfaelle: Ereignis -> Liste von Ebenen (dict) oder {"code": Grund}. Ebenen: map, kinds, cells
# (Liste [x, y]) bzw. whole_map, facings (Liste 0-3), origin ("target"/"standing").
def _bereich(x0, x1, y0, y1, ohne=()):
    return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if (x, y) not in ohne]


AUSNAHMEN = {
    # Wasserrinnen x 2-8 auf y 8, x 10 auf y 9-17 (DUNGEONS.md B5-5)
    "binge5.B5-5": [{"map": "BINGE5", "kinds": ["enter"], "cells": _bereich(2, 8, 8, 8) + _bereich(10, 10, 9, 17)}],
    # Zeitgeber, solange die Gruppe auf x >= 6 und y <= 5 steht
    "binge5.B5-7": {"code": "Zeitgeber"},
    # Patrouille: Feldwechsel auf drei Feldern; ob der Zeitgeber abgelaufen ist, prüft das Ereignis
    "blut2.BZ2-W-3-14": [{"map": "BLUT2", "kinds": ["enter"], "cells": [[3, 14], [3, 16], [3, 23]]}],
    # 14-Uhr-Signal: jeder Feldwechsel auf der Straße Lowangens
    # A97: vor der Markthalle (12,13)
    "lowangen.Spieldose": [{"map": "LOWANGEN", "kinds": ["enter"], "cells": [[10, 13], [11, 13]]}],
    # A97: Wohnhaus (22,27) in Tiefhusen, die Gruppe steht auf (22,26)
    "tiefhusen.Alma": [{"map": "TIEFHUS", "kinds": ["bump"], "cells": [[22, 26]], "origin": "standing"}],
    "lowangen.LW-Schritt": [{"map": "LOWANGEN", "kinds": ["enter"], "whole_map": True}],
    "strasse.Nahrungshaendler": [{"map": "LOWANGEN", "kinds": ["enter"], "whole_map": True}],
    # Becken BINGE6B: jeder Feldwechsel ausser auf den Randfeldern x = 1/7, y = 1/18
    "binge6.B6-3": [{"map": "BINGE6B", "kinds": ["enter"], "cells": _bereich(2, 6, 2, 17)}],
    # Feld (12-14, 11-14)
    # Steintür (11,10): gleiches Modell K7DOOR3, Objektcode je Seite – Vorderseite 0x6b mit Blick nach Westen (von (12,10)),
    # Rückseite 0x70 aus der Halle mit Blick nach Osten (gefunden vom Bot, G18.12)
    "binge7.B7-11": [{"map": "BINGE7", "kinds": ["look"], "cells": [[11, 10]], "facings": [3]}],
    "binge7.B7-11-Rückseite": [{"map": "BINGE7", "kinds": ["look"], "cells": [[11, 10]], "facings": [1]}],
    # Portal der Finsterkoppen (20,11): ein Feld, zwei Seiten – die Wachen draußen (FK1) nur mit Blick nach Süden (von
    # (20,10)), drinnen (FK5) nur mit Blick nach Norden (von (20,12)); sonst ließ FK1 die Gruppe beim Hinausgehen erst
    # noch einmal ein (gefunden vom Bot, G18.12)
    "finster.FK1": [{"map": "FINSTER", "kinds": ["look"], "cells": [[20, 11]], "facings": [2]}],
    "finster.FK5": [{"map": "FINSTER", "kinds": ["look"], "cells": [[20, 11]], "facings": [0]}],
    "binge7.B7-4": [{"map": "BINGE7", "kinds": ["enter"], "cells": _bereich(12, 14, 11, 14)}],
    "binge7.B7-12": [{"map": "BINGE7", "kinds": ["enter"], "cells": [[8, 16], [9, 16], [8, 17], [9, 17]]},
                     {"map": "BINGE7", "kinds": ["look"], "cells": [[7, 13]]}],
    "binge7.B7-2-Ankunft": [{"map": "BINGE7", "kinds": ["arrive"], "whole_map": True}],
    # Kamin (1,1) und Rattenloecher: die Ebenen rufen BA-1/BA-2 mit ihrer Nummer (eigene Ereignisse je Ebene)
    "binge.BA-1": {"code": "von den Ebenen-Ereignissen „Blick auf den Kamin (1,1)“ gerufen"},
    "binge.BA-2": {"code": "von den Ebenen-Ereignissen „Blick auf das Rattenloch“ gerufen"},
    # Strohlager: alle Felder mit Code 0x64 (34 in BLUT1)
    "blut2.BZ2-1": [{"map": "BLUT2", "kinds": ["arrive"], "whole_map": True}],
    "final1.FN1-1": [{"map": "FINAL1", "kinds": ["arrive"], "whole_map": True}],
    "final1.FN1-5-Weiter": [{"map": "FINAL1", "kinds": ["enter"], "cells": [[16, 2], [17, 1], [17, 2], [17, 3]]}],
    "final1.FN1-8-Wand": [{"map": "FINAL1", "kinds": ["look"], "code": 0x69, "area": [26, 31, 0, 4]}],
    "final1.FN1-10": [{"map": "FINAL1", "kinds": ["look"], "cells": [[5, 13]], "facings": [0, 2]}],
    "final1.FN1-11": [{"map": "FINAL1", "kinds": ["look"], "cells": [[1, 12], [1, 13]]},
                      {"map": "FINAL1", "kinds": ["enter"], "cells": _bereich(1, 3, 12, 14)}],
    "final1.FN1-13-Zu": [{"map": "FINAL1", "kinds": ["enter"],
                          "cells": [[26, 15], [27, 14], [27, 16], [29, 14], [26, 17]]}],
    "final2.FN2-2": [{"map": "FINAL2", "kinds": ["enter"], "cells": _bereich(4, 8, 23, 23)}],
    "final3.FN3-1": [{"map": "FINAL3", "kinds": ["arrive"], "whole_map": True}],
    # Feuerstelle der Ebene 3 (F53): an der zweiten Kochstelle, die sonst nichts auslöst
    "blut3.BZ3-13-Feuerstelle": [{"map": "BLUT3", "kinds": ["look"], "cells": [[12, 25]]}],
    # Schmiede der Ebene 3 (F53): Figuren aus feldobjekte_godot.py
    "blut3.BZ3-13-Esse": [{"map": "BLUT3", "kinds": ["look"], "cells": [[12, 0]]}],
    "blut3.BZ3-13-Fass": [{"map": "BLUT3", "kinds": ["look"], "cells": [[15, 1], [12, 4]]}],
    "blut3.BZ3-15": [{"map": "BLUT3", "kinds": ["look"], "cells": [[17, 2]]}],
    # Alarmauswertung der Blutzinnen (A40, eigener Inhalt): nach jedem Feldwechsel
    "blut1.BZ1-Alarm": [{"map": "BLUT1", "kinds": ["enter"], "whole_map": True}],
    # A97 (Z-05): Irrlichter über dem Moor, jeder Feldwechsel mit 2 % (das Ereignis würfelt)
    "suempfe.SU-Irrlichter": [{"map": "NATURE", "kinds": ["enter"], "whole_map": True}],
    # A97 (AS-2): die Stele der Echsen am Knüppeldamm südlich von Ansvell
    "suempfe.SU-Stele": [{"map": "NATURE", "kinds": ["enter"], "cells": [[15, 18]]}],
    # A121: Morfus auf der Lichtung im Westen des Sumpfs, der Spinnendämon in der südlichen Halle
    "suempfe.SU-Morfu": [{"map": "NATURE", "kinds": ["enter"], "cells": _bereich(11, 11, 7, 10)}],
    # der Schrein der Achaz im Bau des Untiers
    "suempfe.SU-Schrein": [{"map": "NATURE", "kinds": ["enter"], "cells": _bereich(24, 24, 15, 17)}],
    "final2.FN2-Spinnendaemon": [{"map": "FINAL2", "kinds": ["enter"], "cells": _bereich(11, 17, 25, 25)}],
    # A97 (GK-2): das Zeichen der Zwölf beim ersten Betreten der dritten Ebene
    "final3.FN3-Zwoelf": [{"map": "FINAL3", "kinds": ["arrive"], "whole_map": True}],
    "lowangen.LW-Gaesteblatt": {"code": "erstes Zimmer in einer Herberge von Lowangen (InnService, A97)"},
    # A97 (Z-05): Geister rufen (MagicDSA2.GHOSTS) und die Nachricht im Ingerimm-Tempel (TempleService.TEMPLE_EVENTS)
    "suempfe.SU-Geist": {"code": "Geister rufen im Sumpf (MagicDSA2.GHOSTS, A97); sonst Sprung aus SU-Irrlichter"},
    "final1.FN1-13-Bann": {"code": "Illusionen zerstören auf Ebene 1 (MagicDSA2.ILLUSION_EVENTS, A97)"},
    "blut2.BZ2-Praiodan-Zauber": {"code": "Illusionen zerstören mit Praiodan in der Gruppe (MagicDSA2.PRAIODAN_UNMASKED, A97)"},
    "gashok.G-Geist": {"code": "Geister rufen in Gashok (MagicDSA2.GHOSTS, A97); sonst Sprung aus G2"},
    "blut3.BZ3-Geist": {"code": "Geister rufen in den Blutzinnen (MagicDSA2.GHOSTS, A97); sonst Sprung aus BZ3-9"},
    "finster.FK-Brogar": {"code": "Betreten des Ingerimm-Tempels der Halle (TempleService.TEMPLE_EVENTS, A97)"},
    "blut2.BZ2-Alarm": [{"map": "BLUT2", "kinds": ["enter"], "whole_map": True}],
    # Die Schreibtische F3TABLE tragen Code 0x67, das Ereignis erwartet 0x68 (im Original unerreichbar, F45); hier die Tische selbst
    "final3.FN3-10": [{"map": "FINAL3", "kinds": ["look"], "cells": [[1, 11], [1, 1], [1, 3], [1, 5], [3, 9], [3, 12], [5, 1], [6, 1], [7, 8], [9, 10]]}],
    "final3.FN3-2": [{"map": "FINAL3", "kinds": ["arrive"], "whole_map": True}],
    "suempfe.SU-0": [{"map": "NATURE", "kinds": ["arrive"], "whole_map": True}],
    "suempfe.SU-10": [{"map": "NATURE", "kinds": ["enter"], "cells": [[43, 27]]},
                      {"map": "NATURE", "kinds": ["look"], "cells": [[43, 28]]}],
    # Sarkophag (28-31, 9-15): die 11 begehbaren Felder davor bestimmt die Karte (siehe unten, begehbar)
    "blut3.BZ3-W-Mumie": [{"map": "BLUT3", "kinds": ["enter"], "area": [28, 31, 9, 15], "walkable": True}],
    "blut1.BZ1-20": [{"map": "BLUT1", "kinds": ["enter"], "cells": [[7, 16]], "facings": [2]}],
    "blut1.BZ1-21": [{"map": "BLUT1", "kinds": ["enter"], "cells": [[8, 20]], "facings": [3]}],
    "blut3.BZ3-14": [{"map": "BLUT3", "kinds": ["enter"], "cells": [[14, 21]], "facings": [1]}],
    "blut3.BZ3-16-Latrine": [{"map": "BLUT3", "kinds": ["enter"], "cells": [[24, 28]], "facings": [2]},
                             {"map": "BLUT3", "kinds": ["enter"], "cells": [[9, 24]], "facings": [1]}],
    "phextempel.PT7": [{"map": "PHEXTEMP", "kinds": ["enter"], "cells": [[22, 11]], "facings": [3]}],
    "phextempel.PT9": [{"map": "PHEXTEMP", "kinds": ["enter"], "cells": [[21, 28]], "facings": [1, 2, 3]}],
    "phextempel.PT15": [{"map": "PHEXTEMP", "kinds": ["look"], "cells": [[8, 25]]}],
    "phextempel.PT15-Statue": [{"map": "PHEXTEMP", "kinds": ["enter"], "cells": [[7, 25], [8, 25], [9, 25]]}],
    "phextempel.PT25": [{"map": "PHEXTEMP", "kinds": ["look"], "code": 0x78}],
    "binge4.B4-10-Grube": [{"map": "BINGE4", "kinds": ["look"], "cells": [[11, 14]]}],
    "binge4.B4-13-Gang": [{"map": "BINGE4", "kinds": ["look"], "code": 0x65, "ohne": [[3, 4], [3, 6]]}],
    "lowangen.LW1": [{"map": "LOWANGEN", "kinds": ["enter"],
                      "cells": [[6, 5], [5, 6], [5, 5], [6, 6], [7, 6], [6, 7], [12, 42], [11, 42], [10, 42],
                                [9, 42], [28, 4], [29, 5], [30, 4]]}],
    "lowangen.LW3": {"code": "Uhrsignal der Stadt"},
    "lowangen.LW23": [{"map": "LOWANGEN", "kinds": ["enter"], "cells": [[12, 29]]}],
    "lowangen.LW23-Brueckenfeld": [{"map": "LOWANGEN", "kinds": ["enter"], "cells": [[12, 27], [12, 28], [12, 30], [12, 31]]}],
    "lowangen.LW22": [{"map": "LOWANGEN", "kinds": ["enter"], "cells": [[19, 9]]},
                      {"map": "LOWANGEN", "kinds": ["look"], "cells": [[20, 9]]}],
    "tiefhusen.TH5": [{"map": "TIEFHUS", "kinds": ["look"], "code": 100}],
    "tiefhusen.TH9": [{"map": "TIEFHUS", "kinds": ["look"], "code": 0x78}],
    "tiefhusen.TH10": [{"map": "TIEFHUS", "kinds": ["look"], "code": 0x78}],
    "tiefhusen.TH11": [{"map": "TIEFHUS", "kinds": ["look"], "code": 0x78}],
    "tjolmar.TJ1": [{"map": "TJOLMAR", "kinds": ["look"], "cells": [[5, 13], [5, 10]]}],
    # Wasser löst Godot über die Wasserkachel aus (MapLoader.water_event), der Inhalt steht im Editor;
    # Wegweiser und Marktstände sind keine Ereignisse mehr (Nutzerentscheidung 30.10.2026)
    "stadt.W1": {"code": "Code: Wasserkachel in den Städten (MapLoader.water_event an der Feldgrenze); Inhalt Schwimmprobe hier im Editor"},
    "suempfe.SU-15": {"code": "Code: Wasserkachel im Sumpf (MapLoader.water_event an der Feldgrenze); Inhalt hier im Editor"},
    "finster.FK3": {"code": "Gebäudefront: BuildingEntrance bzw. DwellingVisit"},
    "finster.FK7": [{"map": "FINSTER", "kinds": ["look"], "cells": [[20, 17]]}],
    "lowangen.LW24-Verfolgung": {"code": "Bildaufbau der 3D-Ansicht"},
}


def karten_json(karte):
    return json.loads((KARTEN / (karte + ".json")).read_text(encoding="utf-8"))


_OBJEKTE = {}


def objekt_felder(karte, code):
    """Felder der Karte, deren Modell den Objektcode traegt"""
    if karte not in _OBJEKTE:
        import karten_objekte
        _OBJEKTE[karte] = karten_objekte.felder(karte)
    return [[x, y] for x, y, _, _, _, codes, _ in _OBJEKTE[karte] if code in codes]


def wasser_felder(karte):
    k = karten_json(karte)
    return [[i % k["breite"], i // k["breite"]] for i, kachel in enumerate(k["kachel_je_feld"])
            if "WATER" in k["kacheln"][str(kachel)]["modell"].upper()]


def begehbare_felder(karte, felder):
    k = karten_json(karte)
    return [[x, y] for x, y in felder
            if k["kacheln"][str(k["kachel_je_feld"][y * k["breite"] + x])]["begehbar"]]


ZAHL = r"\s*(\d+)\s*"
FELD = re.compile(r"\(" + ZAHL + r"(?:(?:-|\.\.)" + ZAHL + r")?," + ZAHL + r"(?:(?:-|\.\.)" + ZAHL + r")?\)")


def felder_im_text(text):
    """Alle Felder im Text, Bereiche (a-b, c) bzw. (a..b, c) und „(x,y) … (x',y)“ ausgeschrieben"""
    text = text.replace("–", "-").replace("‒", "-")
    out = []
    for m in FELD.finditer(text):
        x0, x1, y0, y1 = m.group(1), m.group(2), m.group(3), m.group(4)
        for y in range(int(y0), int(y1 or y0) + 1):
            for x in range(int(x0), int(x1 or x0) + 1):
                out.append([x, y])
    for a, b in re.findall(r"(\(\d+,\s*\d+\))\s*…\s*(\(\d+,\s*\d+\))", text):
        (xa, ya), (xb, yb) = [list(map(int, re.findall(r"\d+", t))) for t in (a, b)]
        for y in range(min(ya, yb), max(ya, yb) + 1):
            for x in range(min(xa, xb), max(xa, xb) + 1):
                if [x, y] not in out:
                    out.append([x, y])
    return out


def richtung(von, nach):
    """Blickrichtung von `von` nach `nach` (0 N, 1 O, 2 S, 3 W), wenn beide in einer Zeile bzw. Spalte liegen"""
    dx, dy = nach[0] - von[0], nach[1] - von[1]
    if (dx == 0) == (dy == 0):
        return None
    return {(0, -1): 0, (1, 0): 1, (0, 1): 2, (-1, 0): 3}[((dx > 0) - (dx < 0), (dy > 0) - (dy < 0))]


def ebenen_aus_text(where, karten):
    """Ebenen aus dem Ortstext (ohne Objektcode-Felder, die ergaenzt `einordnen`)"""
    text = where.replace("–", "-")
    # Nebensaetze ohne Ausloesefelder abschneiden
    haupt = re.split(r";| - Godot| – Godot|, wenn |\(Godot| \(Prüfung", text)[0]
    stand = None
    m = re.search(r"(?:Gruppe steht auf|Gruppe auf)\s*(\(\d+,\s*\d+\))|von\s*(\(\d+,\s*\d+\))\s*aus", haupt)
    if m:
        stand = felder_im_text(m.group(1) or m.group(2))[0]
        haupt = haupt.replace(m.group(0), "")
    haupt = re.sub(r"Objektcode \S+|Objekt \S+|Code \d+|Ortscode \S+|Tür \d+", "", haupt)
    teile = re.split(r"\s+oder\s+(?=Blick auf|Betreten|Feldwechsel)", haupt)
    ebenen = []
    for teil in teile:
        kinds = []
        if re.search(r"Feldwechsel|Betreten von\s*\(|Betreten von$|betritt", teil):
            kinds.append("enter")
        if re.search(r"Blick auf", teil):
            kinds.append("look")
        if re.search(r"Feldwechsel auf oder Blick auf|Blick auf oder Betreten", teil) and "enter" not in kinds:
            kinds.append("enter")
        ebenen.append({"kinds": kinds, "cells": felder_im_text(teil)})
    # ein Teil ohne Felder uebernimmt die des anderen („Feldwechsel auf oder Blick auf (13,1)“)
    alle = [c for e in ebenen for c in e["cells"]]
    for e in ebenen:
        if not e["cells"]:
            e["cells"] = alle
    ebenen = [e for e in ebenen if e["kinds"]]
    if len(ebenen) > 1 and all(e["cells"] == ebenen[0]["cells"] for e in ebenen):
        ebenen = [{"kinds": sorted({k for e in ebenen for k in e["kinds"]}), "cells": ebenen[0]["cells"]}]
    for e in ebenen:
        if stand and len(e["cells"]) == 1 and richtung(stand, e["cells"][0]) is not None:
            e["facings"] = [richtung(stand, e["cells"][0])]
        m = re.search(r"von (Norden|Osten|Süden|Westen)", text)
        if m:     # die Gruppe kommt von dort, schaut also in die Gegenrichtung
            e["facings"] = [(RICHTUNG[m.group(1)] + 2) % 4]
    return [dict(e, map=k) for k in karten for e in ebenen]


def code_im_text(where):
    m = re.search(r"(?:Objektcode|Objekt mit Code|Objekt|Code)\s+(0x[0-9a-fA-F]+|\d+)", where)
    if not m:
        return None
    return int(m.group(1), 16) if m.group(1).startswith("0x") else int(m.group(1))


def staedte_der_strasse(where):
    m = re.search(r"Städte: ([A-Z, ]+);", where)
    return [s.strip() for s in m.group(1).split(",")] if m else STAEDTE


def einordnen(alle_ereignisse):
    """Ereignis-ID -> {"layers": [...]} | {"code": Grund} | {"jump": [Aufrufer]}"""
    gesprungen = {}
    for e, _ in alle_ereignisse:
        for knoten in e["nodes"].values():
            if knoten.get("type") == "jump" and knoten.get("event"):
                gesprungen.setdefault(knoten["event"], []).append(e["id"])
    ergebnis = {}
    for e, datei in alle_ereignisse:
        eid, start = e["id"], e["nodes"]["start"]
        where = start.get("where", "")
        karten = DATEI_KARTE[datei]
        if datei == "dungeon_binge6":    # 6A (Becken leer) bzw. 6B (voll) steht vorn im Ortstext, B6-1 nennt beide
            karten = [k for k in karten if k in where] or karten
        if datei == "stadt_strasse":
            karten = staedte_der_strasse(where)
        if isinstance(start.get("clock"), dict) and eid not in AUSNAHMEN:
            uhr = start["clock"]
            art = ("Merker " + str(uhr["flag"])) if "flag" in uhr else ("täglich um " + uhr["at"]) if "at" in uhr                 else ("alle %s Minuten" % uhr.get("every_minutes"))
            ergebnis[eid] = {"code": "Zeit-/Merkerauslöser am Startknoten (EventClockSystem): " + art}
            continue
        if eid in AUSNAHMEN:
            spec = AUSNAHMEN[eid]
            if isinstance(spec, list):
                ergebnis[eid] = {"layers": [dict(x) for x in spec]}
            elif spec.get("jump"):
                ergebnis[eid] = {"jump": gesprungen.get(eid, [])}
            else:
                ergebnis[eid] = {"code": spec["code"]}
            continue
        if where.startswith("Schritt in eine nicht belegte Hausfront"):     # Tipp-Haus (W3): das Standfeld
            ergebnis[eid] = {"layers": [{"map": karten[0], "kinds": ["bump"], "cells": felder_im_text(where),
                                         "origin": "standing"}]}
            continue
        grund = next((g for wort, g in CODE_REGELN if wort in where), None)
        if grund:
            ergebnis[eid] = {"code": grund}
            continue
        if eid == "finster.FK2-Zeit":
            ergebnis[eid] = {"layers": [{"map": "FINSTER", "kinds": ["enter"], "cells": finster_aussenort()}]}
            continue
        if eid == "strasse.Verteiler":
            # Finsterkoppen: nur im Außenort (Stadt 3), nicht in der Halle (dort gibt es keinen Straßenwurf)
            ergebnis[eid] = {"layers": [{"map": k, "kinds": ["enter"], "whole_map": True} if k != "FINSTER" else
                                        {"map": k, "kinds": ["enter"], "cells": finster_aussenort()} for k in STAEDTE]}
            continue
        if re.search(r"Wasserfeld", where):
            if datei == "stadt_gemein":
                karten = [k for k in STAEDTE if k != "FINSTER"]
            ergebnis[eid] = {"layers": [{"map": k, "kinds": ["enter"], "water": True} for k in karten]}
            continue
        # „Feldwechsel auf (29,2) (Prüfung nach jedem Feldwechsel)“ nennt seine Felder: keine Ebene für die ganze Karte
        if re.search(r"(jede[rms]?|erster) (neue[ns]? )?Feld(wechsel)?|jedem( 8\.)? Feldwechsel|Jedes neue Feld",
                     where.replace("(Prüfung nach jedem Feldwechsel)", ""), re.IGNORECASE):
            if datei == "stadt_gemein":
                karten = [k for k in STAEDTE if k != "FINSTER"]
            ergebnis[eid] = {"layers": [{"map": k, "kinds": ["enter"], "whole_map": True} for k in karten]}
            continue
        if re.search(r"Betreten (von|des|einer)|Beim Betreten|Gleich nach dem Betreten", where) \
                and not felder_im_text(where):
            ergebnis[eid] = {"layers": [{"map": k, "kinds": ["arrive"], "whole_map": True} for k in karten]}
            continue
        ebenen = ebenen_aus_text(where, karten)
        code = code_im_text(where)
        if any(not e["cells"] for e in ebenen) and code is not None:
            for e in ebenen:
                if not e["cells"]:
                    e["code"] = code
                    if re.search(r"andere|außer", where):
                        e["others"] = True
        if ebenen and all(e["cells"] or "code" in e for e in ebenen):
            ergebnis[eid] = {"layers": ebenen}
        elif eid in gesprungen:
            ergebnis[eid] = {"jump": gesprungen[eid]}
        else:
            ergebnis[eid] = {"offen": where}
    # Objektcode-Felder aufloesen; „andere“ ohne die Felder der Geschwister mit demselben Code
    belegt = {}
    for eid, r in ergebnis.items():
        for e in r.get("layers", []):
            if e.get("cells") and e["kinds"] == ["look"]:
                belegt.setdefault(e["map"], set()).update(map(tuple, e["cells"]))
    for eid, r in ergebnis.items():
        for e in r.get("layers", []):
            if "code" in e:
                felder = objekt_felder(e["map"], e.pop("code"))
                if "area" in e:
                    x0, x1, y0, y1 = e.pop("area")
                    felder = [f for f in felder if x0 <= f[0] <= x1 and y0 <= f[1] <= y1]
                if e.pop("others", False):
                    felder = [f for f in felder if tuple(f) not in belegt.get(e["map"], set())]
                felder = [f for f in felder if f not in e.pop("ohne", [])]
                e["cells"] = felder
            elif "area" in e:
                x0, x1, y0, y1 = e.pop("area")
                felder = _bereich(x0, x1, y0, y1)
                e["cells"] = begehbare_felder(e["map"], felder) if e.pop("walkable", False) else felder
            if e.pop("water", False):
                e["cells"] = wasser_felder(e["map"])
        if "layers" in r and not any(e.get("cells") or e.get("whole_map") for e in r["layers"]):
            r.clear()
            r["code"] = "unerreichbar: kein Feld der Karte trägt den Objektcode"
    return ergebnis


def lade_ereignisse():
    out = []
    for pfad in sorted(EVENTS.glob("*.devt")):
        datei = pfad.stem
        if datei not in DATEI_KARTE:
            continue
        for e in json.loads(pfad.read_text(encoding="utf-8"))["events"]:
            out.append((e, datei))
    return out


# --- Kartenszenen ------------------------------------------------------------------------------------

FARBEN = 32
KNOTEN = re.compile(r'^\[node name="([^"]+)" type="TileMapLayer" parent="Events"\]', re.M)


def finster_aussenort():
    """Felder des Außenorts von Finsterkoppen: alles Begehbare, was vom Portal (20,11) nach Norden (20,10) erreichbar ist;
    die Halle im Berg liegt jenseits des Portals (FINSTER.MAD enthält beide Bereiche, ORTE_UND_EREIGNISSE.md §7)."""
    karte = karten_json("FINSTER")
    breite, hoehe = karte["breite"], karte["hoehe"]

    def begehbar(x, y):
        k = karte["kachel_je_feld"]
        nr = k[y][x] if isinstance(k[0], list) else k[y * breite + x]
        eintrag = karte["kacheln"][nr] if isinstance(karte["kacheln"], list) else karte["kacheln"].get(str(nr))
        return bool((eintrag or {}).get("begehbar"))
    gesehen, offen = {(20, 10)}, [(20, 10)]
    while offen:
        x, y = offen.pop()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if 0 <= n[0] < breite and 0 <= n[1] < hoehe and n not in gesehen and begehbar(*n):
                gesehen.add(n)
                offen.append(n)
    return sorted(gesehen, key=lambda f: (f[1], f[0]))


def zellen_daten(felder):
    """tile_map_data einer Ebene: Format 0, je Feld x, y (int16), Quelle 0, Atlas (0, 0), Alternative 0"""
    daten = struct.pack("<H", 0)
    for x, y in felder:
        daten += struct.pack("<hhHHHH", x, y, 0, 0, 0, 0)
    return base64.b64encode(daten).decode()


def knoten_name(eid, nummer, anzahl):
    name = re.sub(r"[^A-Za-z0-9_\-äöüÄÖÜß]", "_", eid)
    return name if anzahl == 1 else "%s_%d" % (name, nummer + 1)


def ebene_text(name, eid, e, farbe):
    zeilen = ['[node name="%s" type="TileMapLayer" parent="Events"]' % name,
              'tile_map_data = PackedByteArray("%s")' % zellen_daten(e.get("cells", [])),
              'tile_set = ExtResource("et_tiles")',
              'script = ExtResource("et_script")',
              'event_id = "%s"' % eid,
              'kinds = %d' % sum({"enter": 1, "look": 2, "bump": 4, "arrive": 8}[k] for k in e["kinds"]),
              'color_index = %d' % farbe]
    if e.get("whole_map"):
        zeilen.append("whole_map = true")
    if e.get("facings"):
        zeilen.append("facings = %d" % sum(1 << f for f in e["facings"]))
    if e.get("origin") == "standing":
        zeilen.append("origin = 1")
    modelle = next((m for praefix, m in NUR_MODELLE.items() if eid.startswith(praefix)), None)
    if modelle:
        zeilen.append("only_models = PackedStringArray(%s)" % ", ".join('"%s"' % m for m in modelle))
    return "\n".join(zeilen) + "\n"


def schreibe_szenen(ergebnis):
    je_karte = {}
    for eid, r in ergebnis.items():
        for e in r.get("layers", []):
            je_karte.setdefault(e["map"], []).append((eid, e))
    gesamt = 0
    for karte, ebenen in sorted(je_karte.items()):
        pfad = SZENEN / (karte + ".tscn")
        if not pfad.exists():
            print("%s: Kartenszene fehlt, übersprungen" % karte)
            continue
        text = pfad.read_text(encoding="utf-8")
        vorhanden = set(KNOTEN.findall(text))
        if 'id="et_script"' not in text:
            kopf, rest = text.split("\n\n", 1)
            text = (kopf + '\n\n[ext_resource type="Script" path="%s" id="et_script"]\n'
                    '[ext_resource type="TileSet" path="%s" id="et_tiles"]\n' % (SKRIPT, TILESET) + rest)
        if '[node name="Events" type="Node2D" parent="."]' not in text:
            text = text.rstrip("\n") + '\n\n[node name="Events" type="Node2D" parent="."]\n'
        neu = []
        zaehler = len(vorhanden)
        anzahl = {}
        for eid, _ in ebenen:
            anzahl[eid] = anzahl.get(eid, 0) + 1
        nummer = {}
        for eid, e in ebenen:
            n = nummer.get(eid, 0)
            nummer[eid] = n + 1
            name = knoten_name(eid, n, anzahl[eid])
            if name in vorhanden:
                continue
            neu.append(ebene_text(name, eid, e, zaehler % FARBEN))
            zaehler += 1
        if neu:
            text = text.rstrip("\n") + "\n\n" + "\n".join(neu)
            pfad.write_text(text, encoding="utf-8", newline="\n")
        gesamt += len(neu)
        print("%-9s %3d Ebenen neu, %3d vorhanden" % (karte, len(neu), len(vorhanden)))
    print("%d Ebenen geschrieben -> %s" % (gesamt, SZENEN.relative_to(REPO)))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--schreiben", action="store_true", help="Ebenen in die Kartenszenen und code_triggers.json")
    ap.add_argument("--zeige", help="Einordnung eines Ereignisses (ID) ausgeben")
    a = ap.parse_args()
    ergebnis = einordnen(lade_ereignisse())
    if a.zeige:
        print(json.dumps(ergebnis.get(a.zeige), ensure_ascii=False, indent=1))
        return 0
    arten = {"layers": 0, "code": 0, "jump": 0, "offen": 0}
    for r in ergebnis.values():
        arten[next(iter(r))] += 1
    print("Ereignisse: %d - Ebenen %d, Code %d, nur per Sprung %d, offen %d"
          % (len(ergebnis), arten["layers"], arten["code"], arten["jump"], arten["offen"]))
    for eid, r in ergebnis.items():
        if "offen" in r:
            print("  offen: %s | %s" % (eid, r["offen"]))
        for e in r.get("layers", []):
            if not e.get("cells") and not e.get("whole_map"):
                print("  ohne Felder: %s %s" % (eid, e))
    if a.schreiben:
        if arten["offen"]:
            sys.exit("Erst alle Ereignisse einordnen (offen: %d)." % arten["offen"])
        codes = {eid: r["code"] for eid, r in sorted(ergebnis.items()) if "code" in r}
        vorher = json.loads(CODE_JSON.read_text(encoding="utf-8")) if CODE_JSON.exists() else {}
        vorher.update({k: v for k, v in codes.items() if k not in vorher})
        CODE_JSON.write_text(json.dumps(dict(sorted(vorher.items())), ensure_ascii=False, indent=1) + "\n",
                             encoding="utf-8", newline="\n")
        print("%d Code-Auslöser -> %s" % (len(vorher), CODE_JSON.relative_to(REPO)))
        schreibe_szenen(ergebnis)
    return 0


if __name__ == "__main__":
    sys.exit(main())
