"""Questketten der DSA-Ereignisse: Welche Merker und Zähler muss ein Ereignis vorfinden, damit es etwas tut
(Torbedingungen), und welche Ereignisse, Gespräche oder Spielabläufe setzen sie (Erzeuger)?

Torbedingung: eine Bedingung eines `if`-Knotens, der vom Startknoten aus vor dem ersten sichtbaren Knoten liegt und
dessen anderer Ausgang ins Leere führt (das Ereignis endet dann still). Erzeuger: `set_flag`- und `counter`-Knoten
aller Ereignisse und Gespräche, dazu Merker, die ein Skript des Spiels per Namen setzt (`world.set_flag("…")` usw.).

Ausgabe: je Ereignis die Torbedingungen mit ihren Erzeugern; am Ende die Bedingungen ohne Erzeuger (unerfüllbare
Ketten) und die Ketten (Ereignis -> Vorgänger) als Liste. Mit --json zusätzlich maschinenlesbar für den Bot.

    python tools/dsa_ereignisse/questketten.py [--json tools/daten/questketten.json] [--nur lowangen.]
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import re
import sys

WURZEL = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT = os.path.join(WURZEL, "godot")
EREIGNISSE = os.path.join(GODOT, "data", "dsa", "events")
GESPRAECHE = os.path.join(GODOT, "data", "dsa", "dialogs")

# Knoten, die nichts zeigen und nichts Sichtbares bewirken: dahinter kann noch eine Torbedingung kommen
STILL = {"start", "if", "counter", "random", "switch", "comment", "jump", "set_flag"}


def lade_ablaeufe() -> dict[str, dict]:
    ablaeufe = {}
    for pfad in sorted(glob.glob(os.path.join(EREIGNISSE, "*.devt"))):
        for e in json.load(open(pfad, encoding="utf-8"))["events"]:
            e["_datei"] = os.path.basename(pfad)
            e["_art"] = "ereignis"
            ablaeufe[e["id"]] = e
    for pfad in sorted(glob.glob(os.path.join(GESPRAECHE, "*.dtlk"))):
        for e in json.load(open(pfad, encoding="utf-8"))["dialogs"]:
            e["_datei"] = os.path.basename(pfad)
            e["_art"] = "gespraech"
            ablaeufe[e["id"]] = e
    return ablaeufe


def bedingung_text(c: dict, wahr: bool) -> str:
    art = c.get("kind")
    if art == "flag":
        soll = bool(c.get("value", True)) == wahr
        return "%s%s" % ("" if soll else "!", c["flag"])
    if art == "counter":
        op = c.get("op", "==")
        if not wahr:
            op = {"==": "!=", "!=": "==", ">": "<=", "<": ">=", ">=": "<", "<=": ">"}.get(op, "not " + op)
        return "%s %s %s" % (c["counter"], op, c.get("value"))
    return ("" if wahr else "nicht ") + art + ":" + json.dumps({k: v for k, v in c.items() if k != "kind"},
                                                                 ensure_ascii=False)


def torbedingungen(ablauf: dict) -> list[tuple[dict, bool, str]]:
    """Bedingungen (Bedingung, geforderter Wahrheitswert, Kombination) vor dem ersten sichtbaren Knoten, deren
    anderer Ausgang ins Leere führt"""
    knoten = ablauf["nodes"]
    tore = []
    gesehen = set()
    offen = ["start"]
    while offen:
        name = offen.pop()
        if name in gesehen or name not in knoten:
            continue
        gesehen.add(name)
        k = knoten[name]
        if k["type"] not in STILL:
            continue
        weiter = k.get("next", {}) or {}
        if k["type"] == "if":
            wahr, falsch = weiter.get("true"), weiter.get("false")
            if wahr and not falsch:
                for c in k.get("conditions", []):
                    tore.append((c, True, k.get("combine", "and")))
            elif falsch and not wahr:
                # Alle Bedingungen zusammen müssen scheitern: bei "and" reicht eine, bei "or" alle
                for c in k.get("conditions", []):
                    tore.append((c, False, "or" if k.get("combine", "and") == "and" else "and"))
        if k["type"] == "start" and ablauf["_art"] == "gespraech":
            continue
        offen.extend(v for v in weiter.values() if isinstance(v, str))
    return tore


def erzeuger(ablaeufe: dict) -> tuple[dict, dict]:
    merker: dict[tuple[str, bool], set[str]] = {}
    zaehler: dict[str, set[str]] = {}
    for aid, a in ablaeufe.items():
        for k in a["nodes"].values():
            if k["type"] == "set_flag":
                merker.setdefault((k["flag"], bool(k.get("value", True))), set()).add(aid)
            elif k["type"] == "counter":
                zaehler.setdefault(k["counter"], set()).add(aid)
    # Spielskripte: Merker per Namen gesetzt
    muster = re.compile(r"""(?:set_flag|add_to_flag)\(\s*&?["']([a-z0-9_]+)["']""")
    for pfad in glob.glob(os.path.join(GODOT, "**", "*.gd"), recursive=True):
        if os.sep + "tests" + os.sep in pfad:
            continue
        text = open(pfad, encoding="utf-8").read()
        # Merker, die ein Skript beim Namen nennt (Konstanten wie `REST_START_FLAG := &"rest_start_hour"`): vermutlich
        # gesetzt; ob wirklich, zeigt erst der Lauf im Spiel
        for name in set(muster.findall(text)) | set(re.findall(r'&"([a-z][a-z0-9_]+)"', text)):
            quelle = "skript:" + os.path.relpath(pfad, GODOT).replace(os.sep, "/")
            merker.setdefault((name, True), set()).add(quelle)
            merker.setdefault((name, False), set()).add(quelle)
            zaehler.setdefault(name, set()).add(quelle)
    return merker, zaehler


def startwerte() -> dict[str, int]:
    text = open(os.path.join(GODOT, "world", "world_state.gd"), encoding="utf-8").read()
    block = re.search(r"const START_COUNTERS := \{(.*?)\n\}", text, re.S)
    werte = {}
    if block:
        for name, wert in re.findall(r'&?"([a-z0-9_]+)"\s*:\s*(-?\d+)', block.group(1)):
            werte[name] = int(wert)
    abschnitte = os.path.join(GODOT, "data", "dsa", "travel_section_states.json")
    if os.path.exists(abschnitte):
        for name, wert in json.load(open(abschnitte, encoding="utf-8")).get("states", {}).items():
            if isinstance(wert, int):
                werte[name] = wert
    return werte


def erfuellt_am_start(c: dict, wahr: bool, start: dict[str, int]) -> bool:
    art = c.get("kind")
    if art == "flag":
        return (bool(c.get("value", True)) is False) == wahr
    if art == "counter":
        wert = start.get(c["counter"], 0)
        try:
            soll = int(c.get("value"))
        except (TypeError, ValueError):
            return True
        op = c.get("op", "==")
        ergebnis = {"==": wert == soll, "!=": wert != soll, ">": wert > soll, "<": wert < soll,
                    ">=": wert >= soll, "<=": wert <= soll}.get(op, True)
        return ergebnis == wahr
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--json", help="Ketten maschinenlesbar schreiben")
    parser.add_argument("--nur", default="", help="nur Abläufe, deren Kennung so beginnt (Komma-Liste)")
    parser.add_argument("--alle", action="store_true", help="auch Ereignisse ohne Torbedingung auf Merker zeigen")
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")

    ablaeufe = lade_ablaeufe()
    merker, zaehler = erzeuger(ablaeufe)
    start = startwerte()
    nur = [t for t in args.nur.split(",") if t]

    ketten = {}
    unerfuellbar = []
    for aid, a in ablaeufe.items():
        if a["_art"] != "ereignis" or (nur and not any(aid.startswith(t) for t in nur)):
            continue
        tore = []
        for c, wahr, kombi in torbedingungen(a):
            if c.get("kind") not in ("flag", "counter"):
                continue
            eintrag = {"bedingung": bedingung_text(c, wahr), "kombination": kombi}
            if c["kind"] == "flag":
                soll = bool(c.get("value", True)) == wahr
                quellen = sorted(merker.get((c["flag"], soll), set()))
                eintrag["merker"] = c["flag"]
            else:
                quellen = sorted(zaehler.get(c["counter"], set()))
                eintrag["zaehler"] = c["counter"]
            eintrag["erzeuger"] = quellen
            eintrag["am_start"] = erfuellt_am_start(c, wahr, start)
            if not quellen and not eintrag["am_start"] and not eintrag["bedingung"].startswith("tmp_"):
                unerfuellbar.append((aid, eintrag["bedingung"]))
            tore.append(eintrag)
        if tore:
            ketten[aid] = {"titel": a.get("title", ""), "datei": a["_datei"], "tore": tore}

    for aid, k in ketten.items():
        if not args.alle and all(t["am_start"] for t in k["tore"]):
            continue
        print("%s  %s" % (aid, k["titel"]))
        for t in k["tore"]:
            if t["am_start"] and not args.alle:
                continue
            quellen = [("selbst" if q == aid else q) for q in t["erzeuger"]]
            print("    %-55s <- %s" % (t["bedingung"], ", ".join(quellen) or "KEIN ERZEUGER"))
    print()
    print("Torbedingungen ohne Erzeuger (am Start nicht erfüllt): %d" % len(unerfuellbar))
    for aid, b in unerfuellbar:
        print("    %s: %s" % (aid, b))
    if args.json:
        with open(args.json, "w", encoding="utf-8", newline="\n") as f:
            json.dump({"_hinweis": "Erzeugt von tools/dsa_ereignisse/questketten.py", "ketten": ketten}, f,
                      ensure_ascii=False, indent=1)
            f.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
