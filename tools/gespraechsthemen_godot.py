#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""gespraechsthemen_godot.py - Gesprächsthemen je Ort als bearbeitbare Listen (Nutzerwunsch 20.11.2026).

Das Original bestimmt bei jedem Gesprächsbeginn die Themen 7–20 und 42–71 neu: je Ort
(Ortsnummer: 1–6 Städte, 7–19 Dörfer, sonst Dungeons und Reise) Themen fest oder nach Merkern, dazu „Ort bekannt“-
Merker; danach für alle Orte Thema 43 und 45. Das steht als Befehlsliste in
godot/rules/dsa2/dialog_topics.json. Dieses Werkzeug macht daraus Listen von Regeln (`DialogTopicRule`: Thema anbieten
oder verbieten bzw. Merker setzen, je mit „nur wenn Merker gesetzt / nicht gesetzt“), die der Reihe nach gelten:

  godot/content/dsa/topics/<ORT>.tres   je Stadt und Dorf (`DialogTopicList`)
  godot/content/dsa/topics/default.tres Dungeons, Reise, alle Orte ohne eigene Liste
  godot/content/dsa/topics/common.tres  gilt überall zuletzt (Thema 43, 45)

Die sechs Ortsszenen der Städte (godot/content/dsa/locations/*.tscn) bekommen `topics`, GameContent die übrigen Listen.
Vor dem Schreiben prüft das Werkzeug mit Zufallsbelegungen aller Merker, dass die Listen genau dasselbe ergeben wie die
Befehlsliste (Exitcode 1 sonst). Vorhandene Listen bleiben (Handarbeit im Editor geht vor); --neu überschreibt sie.

    python tools/gespraechsthemen_godot.py [--neu]
"""
import itertools
import json
import random
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DATEN = REPO / "godot" / "rules" / "dsa2" / "dialog_topics.json"
THEMEN = REPO / "godot" / "assets" / "nlt" / "texts" / "topics.json"
ZIEL = REPO / "godot" / "content" / "dsa" / "topics"
ORTE = REPO / "godot" / "content" / "dsa" / "locations"
GAME_CONTENT = REPO / "godot" / "content" / "dsa" / "game_content.tres"
RES_ZIEL = "res://content/dsa/topics/"
LIST_SCRIPT = "res://events/dialog_topic_list.gd"
RULE_SCRIPT = "res://events/dialog_topic_rule.gd"

# Ortsnummer (GLOBLTXT 355 + n): 1–6 Städte mit Ortsszene, 7–19 Dörfer (Namen wie `TravelPlace.display_name`)
STAEDTE = {1: "KVIRASIM", 2: "GASHOK", 3: "FINSTER", 4: "LOWANGEN", 5: "TIEFHUS", 6: "TJOLMAR"}
DOERFER = {7: "Ansvell", 8: "Aumond", 9: "Hillhaus", 10: "Neulowangen", 11: "Reichsend", 12: "Nordhag", 13: "Yrramis",
           14: "Arsingen", 15: "Svellmia", 16: "Sibra", 17: "Hilvalla", 18: "Norhus", 19: "Hiltorp"}
SCHLUSS = 202   # gemeinsames Ende (Thema 43, 45)


# --- Befehlsliste → Regeln -------------------------------------------------------------------------------------------

def zustaende(code, start, ende):
    """Vorwärts in Befehlsreihenfolge (alle Sprünge gehen nach vorn): je Befehl die Zustände, in denen er erreicht
    wird, als {gesetzte Merker: [Bedingungen]} (Bedingung = frozenset von (Merker, gesetzt)); an jeder Zusammenführung
    gleich vereinfacht, damit unabhängige Abfragen nicht zu Tausenden von Wegen werden."""
    an = {start: {frozenset(): [frozenset()]}}
    for pc in range(start, len(code)):
        if pc not in an or pc == ende:
            continue
        an[pc] = {g: vereinfachen(b) for g, b in an[pc].items()}
        op = code[pc]

        def weiter(ziel, gesetzt, bed):
            an.setdefault(ziel, {}).setdefault(gesetzt, []).append(bed)

        for gesetzt, beds in an[pc].items():
            for bed in beds:
                if op[0] in ("topic", "flag"):
                    weiter(pc + 1, gesetzt | ({op[1]} if op[0] == "flag" else set()), bed)
                elif op[0] == "jump":
                    weiter(op[1], gesetzt, bed)
                elif op[0] in ("if_zero", "if_set"):
                    name, ziel, sprungwert = op[1], op[2], op[0] == "if_set"
                    if name in gesetzt:
                        weiter(ziel if sprungwert else pc + 1, gesetzt, bed)
                    elif (name, sprungwert) in bed:
                        weiter(ziel, gesetzt, bed)
                    elif (name, not sprungwert) in bed:
                        weiter(pc + 1, gesetzt, bed)
                    else:
                        weiter(ziel, gesetzt, bed | {(name, sprungwert)})
                        weiter(pc + 1, gesetzt, bed | {(name, not sprungwert)})
    return an


def vereinfachen(bedingungen):
    """Disjunktion von Konjunktionen kürzen: Obermengen weg, Paare, die sich nur im Vorzeichen eines Merkers
    unterscheiden, zusammenlegen"""
    menge = set(bedingungen)
    while True:
        neu = set(menge)
        for a, b in itertools.combinations(menge, 2):
            if len(a) == len(b):
                diff = a ^ b
                if len(diff) == 2 and len({m for m, _ in diff}) == 1:
                    neu.discard(a); neu.discard(b); neu.add(a & b)
        neu = {a for a in neu if not any(b < a for b in neu)}
        if neu == menge:
            return sorted(menge, key=lambda c: (len(c), sorted(c)))
        menge = neu


def regeln(code, start, ende):
    """Regeln [(pc, art, wert, bedingung)] in Befehlsreihenfolge"""
    out = []
    for pc, je_gesetzt in sorted(zustaende(code, start, ende).items()):
        if pc >= len(code) or pc == ende or code[pc][0] not in ("topic", "flag"):
            continue
        beds = [b for liste in je_gesetzt.values() for b in liste]
        for bed in vereinfachen(beds):
            out.append((pc, code[pc][0], code[pc][1], bed))
    return out


# --- Gegenprobe ----------------------------------------------------------------------------------------------------

def original(code, start, merker):
    merker = dict(merker)
    themen = set()
    pc = start
    for _ in range(1000):
        if pc >= len(code):
            break
        op = code[pc]
        pc += 1
        if op[0] == "topic":
            themen.add(op[1])
        elif op[0] == "flag":
            merker[op[1]] = 1
        elif op[0] == "if_zero" and not merker.get(op[1]):
            pc = op[2]
        elif op[0] == "if_set" and merker.get(op[1]):
            pc = op[2]
        elif op[0] == "jump":
            pc = op[1]
        elif op[0] == "end":
            break
    return themen, merker


def nach_regeln(listen, merker):
    merker = dict(merker)
    themen = set()
    for liste in listen:
        for _, art, wert, bed in liste:
            if all(bool(merker.get(m)) == gesetzt for m, gesetzt in bed):
                if art == "topic":
                    themen.add(wert)
                else:
                    merker[wert] = 1
    return themen, merker


def gegenprobe(code, starts, listen_je_start, schluss):
    namen = sorted({op[1] for op in code if op[0] in ("flag", "if_zero", "if_set")})
    rng = random.Random(1)
    fehler = 0
    for start, listen in zip(starts, listen_je_start):
        for _ in range(3000):
            merker = {n: rng.randint(0, 1) for n in namen}
            a = original(code, start, merker)
            b = nach_regeln(listen + [schluss], merker)
            if a != b:
                fehler += 1
                if fehler <= 5:
                    print("Abweichung ab Befehl %d: %s / %s" % (start, sorted(a[0] ^ b[0]),
                          {k for k in a[1] if a[1][k] != b[1].get(k)}))
    return fehler


# --- Ausgabe -------------------------------------------------------------------------------------------------------

def themen_namen():
    try:
        return {i: e["name"] for i, e in enumerate(json.loads(THEMEN.read_text(encoding="utf-8")))}
    except FileNotFoundError:
        return {}


def tres(liste, namen, ersetzt, hinweis):
    zeilen = ['[gd_resource type="Resource" script_class="DialogTopicList" load_steps=%d format=3]' % (len(liste) + 3), "",
              '[ext_resource type="Script" path="%s" id="1_list"]' % LIST_SCRIPT,
              '[ext_resource type="Script" path="%s" id="2_rule"]' % RULE_SCRIPT, ""]
    ids = []
    for n, (_, art, wert, bed) in enumerate(liste, 1):
        rid = "Rule_%d" % n
        ids.append(rid)
        zeilen += ['[sub_resource type="Resource" id="%s"]' % rid, 'script = ExtResource("2_rule")']
        if art == "topic":
            zeilen += ["topic = %d" % wert, 'label = "%s"' % namen.get(wert, "")]
        else:
            zeilen += ['set_flag = &"%s"' % wert]
        an = [m for m, g in sorted(bed) if g]
        aus = [m for m, g in sorted(bed) if not g]
        if an:
            zeilen.append("when_set = Array[StringName]([%s])" % ", ".join('&"%s"' % m for m in an))
        if aus:
            zeilen.append("when_clear = Array[StringName]([%s])" % ", ".join('&"%s"' % m for m in aus))
        zeilen.append("")
    zeilen += ["[resource]", 'script = ExtResource("1_list")', 'note = "%s"' % hinweis,
               "replaces_default = %s" % ("true" if ersetzt else "false"),
               'rules = Array[ExtResource("2_rule")]([%s])' % ", ".join('SubResource("%s")' % i for i in ids), ""]
    return "\n".join(zeilen)


def schreiben(pfad, text, neu):
    if pfad.exists() and not neu:
        return False
    pfad.write_text(text, encoding="utf-8", newline="\n")
    return True


def ortsszene(stadt):
    """`topics = ExtResource(...)` in die Ortsszene der Stadt (einmal)"""
    pfad = ORTE / ("%s.tscn" % stadt)
    t = pfad.read_text(encoding="utf-8")
    if re.search(r"^topics = ", t, re.M):
        return False
    res = RES_ZIEL + "%s.tres" % stadt
    t = re.sub(r"load_steps=(\d+)", lambda m: "load_steps=%d" % (int(m.group(1)) + 1), t, count=1)
    erste = t.index("\n\n[ext_resource")
    t = t[:erste] + '\n\n[ext_resource type="Resource" path="%s" id="topics"]' % res + t[erste:].replace("\n\n", "\n", 1)
    wurzel = t.index("[node name=")
    zeilenende = t.index("\n\n", wurzel)
    t = t[:zeilenende] + '\ntopics = ExtResource("topics")' + t[zeilenende:]
    pfad.write_text(t, encoding="utf-8", newline="\n")
    return True


def game_content():
    """`default_topics`, `common_topics` und `village_topics` in game_content.tres (einmal)"""
    t = GAME_CONTENT.read_text(encoding="utf-8")
    if "default_topics = " in t:
        return False
    eintraege = [("t_default", "default"), ("t_common", "common")] + [("t_%d" % n, d) for n, d in DOERFER.items()]
    ext = "".join('\n[ext_resource type="Resource" path="%s%s.tres" id="%s"]' % (RES_ZIEL, name, rid)
                  for rid, name in eintraege)
    t = re.sub(r"load_steps=(\d+)", lambda m: "load_steps=%d" % (int(m.group(1)) + len(eintraege)), t, count=1)
    letzte = t.rindex("[ext_resource")
    zeilenende = t.index("\n", letzte)
    t = t[:zeilenende] + ext + t[zeilenende:]
    doerfer = ", ".join('"%s": ExtResource("t_%d")' % (d, n) for n, d in DOERFER.items())
    t = t.rstrip("\n") + ('\ndefault_topics = ExtResource("t_default")\ncommon_topics = ExtResource("t_common")\n'
                          'village_topics = Dictionary[String, Resource]({%s})\n' % doerfer)
    GAME_CONTENT.write_text(t, encoding="utf-8", newline="\n")
    return True


def main():
    neu = "--neu" in sys.argv
    d = json.loads(DATEN.read_text(encoding="utf-8"))
    code = d["code"]
    starts = d["cases"] + [d["default"]]
    listen = [regeln(code, s, SCHLUSS) for s in starts]
    schluss = regeln(code, SCHLUSS, len(code))
    fehler = gegenprobe(code, starts, [[l] for l in listen], schluss)
    print("Gegenprobe: %d Abweichungen in %d Belegungen" % (fehler, 3000 * len(starts)))
    if fehler:
        sys.exit(1)
    namen = themen_namen()
    ZIEL.mkdir(parents=True, exist_ok=True)
    geschrieben = 0
    for nummer, liste in enumerate(listen[:-1], 1):
        name = STAEDTE.get(nummer) or DOERFER[nummer]
        geschrieben += schreiben(ZIEL / ("%s.tres" % name), tres(liste, namen, True,
            "Themen zu Gesprächsbeginn in %s (Original: Ort %d)" % (name, nummer)), neu)
    geschrieben += schreiben(ZIEL / "default.tres", tres(listen[-1], namen, True,
        "Dungeons, Reise und Orte ohne eigene Liste (Original: Standardzweig)"), neu)
    geschrieben += schreiben(ZIEL / "common.tres", tres(schluss, namen, False,
        "Gilt überall zuletzt (Original: gemeinsames Ende)"), neu)
    szenen = sum(ortsszene(s) for s in STAEDTE.values())
    gc = game_content()
    print("%d Listen geschrieben nach %s, %d Ortsszenen, GameContent %s" % (geschrieben, ZIEL, szenen,
          "ergänzt" if gc else "unverändert"))
    print("Regeln: %s" % ", ".join("%s %d" % (STAEDTE.get(n) or DOERFER.get(n, "Standard"), len(l))
                                    for n, l in enumerate(listen, 1)))


if __name__ == "__main__":
    main()
