# -*- coding: utf-8 -*-
"""kampf_aufzeichnung.py - Aufzeichnungen der Kampfprüfungen erzeugen und vergleichen (G18.5/G18.6).

Vor dem Herauslösen der Kampfregeln (docs/regeln/KAMPF_REGELWERK_ENTWURF.md) wird jede Gruppe von
tests/CheckFightScreen.tscn mit festem Seed einmal aufgezeichnet: jeder Wurf der Regelwürfel und der Endzustand aller
Figuren (tests/fight_record.gd). Nach jeder Scheibe des Umbaus erneut; beide Aufzeichnungen müssen gleich sein.

    python tools/kampf_aufzeichnung.py aufzeichnen vorher             # alle Gruppen (echtes Rendering, einige Minuten)
    python tools/kampf_aufzeichnung.py aufzeichnen nachher --gruppen melee,damage
    python tools/kampf_aufzeichnung.py vergleiche vorher nachher      # Exitcode 0 = gleich

Die Aufzeichnungen liegen unter %APPDATA%/Sternenschweif/fight_records/<Name>/ (user://fight_records).
"""
import argparse
import json
import os
import subprocess
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
GODOT = os.environ.get("GODOT", r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe")
ORDNER = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "Sternenschweif", "fight_records")
# Gruppen wie GROUPS in tests/check_fight_screen.gd
GRUPPEN = ["move", "melee", "ranged", "fumbles", "spells", "damage", "flight", "victory", "rules", "ai", "ai_heroes",
           "ai_kinds", "ai_improved", "calculate", "eclipse", "menu", "items", "popups", "use", "equipment"]


def aufzeichnen(name, gruppen):
    fehler = []
    for gruppe in gruppen:
        befehl = [GODOT, "--path", os.path.join(REPO, "godot"), "res://tests/CheckFightScreen.tscn", "--",
                  "--check=" + gruppe, "--record=" + name]
        lauf = subprocess.run(befehl, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
        ausgabe = lauf.stdout + lauf.stderr
        ok = "Prüfung beendet, 0 Fehler" in ausgabe
        print("%-12s %s" % (gruppe, "ok" if ok else "FEHLER (Prüfung)"), flush=True)
        if not ok:
            fehler.append(gruppe)
    return fehler


def lade(name, datei):
    with open(os.path.join(ORDNER, name, datei), encoding="utf-8") as f:
        return json.load(f)


def vergleiche(a, b):
    dateien = sorted(set(os.listdir(os.path.join(ORDNER, a))) | set(os.listdir(os.path.join(ORDNER, b))))
    abweichungen = 0
    for datei in dateien:
        try:
            alt, neu = lade(a, datei), lade(b, datei)
        except FileNotFoundError:
            print("%-28s fehlt in einer der Aufzeichnungen" % datei)
            abweichungen += 1
            continue
        if alt["rolls"] != neu["rolls"]:
            n = next((i for i, (x, y) in enumerate(zip(alt["rolls"], neu["rolls"])) if x != y),
                     min(len(alt["rolls"]), len(neu["rolls"])))
            print("%-28s Würfe weichen ab ab Nr. %d (%s statt %s; %d/%d Würfe)" % (
                datei, n, neu["rolls"][n] if n < len(neu["rolls"]) else "–",
                alt["rolls"][n] if n < len(alt["rolls"]) else "–", len(neu["rolls"]), len(alt["rolls"])))
            abweichungen += 1
        elif alt["state"] != neu["state"]:
            print("%-28s Würfe gleich, Endzustand weicht ab" % datei)
            for x, y in zip(alt["state"]["figures"], neu["state"]["figures"]):
                if x != y:
                    print("    %s: %s" % (x.get("hero", x["name"]),
                                          {k: (x.get(k), y.get(k)) for k in set(x) | set(y) if x.get(k) != y.get(k)}))
            abweichungen += 1
        else:
            print("%-28s gleich (%d Würfe)" % (datei, len(alt["rolls"])))
    print("\n%d Abweichungen" % abweichungen)
    return abweichungen


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    unter = ap.add_subparsers(dest="befehl", required=True)
    a = unter.add_parser("aufzeichnen")
    a.add_argument("name")
    a.add_argument("--gruppen", default=",".join(GRUPPEN))
    v = unter.add_parser("vergleiche")
    v.add_argument("vorher")
    v.add_argument("nachher")
    args = ap.parse_args()
    if args.befehl == "aufzeichnen":
        fehler = aufzeichnen(args.name, args.gruppen.split(","))
        sys.exit(1 if fehler else 0)
    sys.exit(1 if vergleiche(args.vorher, args.nachher) else 0)


if __name__ == "__main__":
    main()
