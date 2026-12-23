#!/usr/bin/env python3
"""Erzeugt die DSA-Ereignisdateien (.devt) nach godot/data/dsa/events/ und die
Gesprächsdateien (.dtlk) nach godot/data/dsa/dialogs/ aus den Beschreibungen in
diesem Ordner. Einmaliger Import: vorhandene Dateien werden
nur mit --force überschrieben (sie dürfen danach im Editor bearbeitet werden).

  python tools/dsa_ereignisse/erzeuge.py [--force] [--nur NAME]
"""
import argparse
import subprocess
import sys
from pathlib import Path

import reise_abschnitte
import reise_punkte
import reise_zufall
import reise_lager
import reise_eigene
import orte_strasse
import orte_staedte
import dungeons
import gespraeche
import gemeinsame_ereignisse

MODULE = [reise_abschnitte, reise_punkte, reise_zufall, reise_lager, reise_eigene, orte_strasse, orte_staedte, dungeons, gespraeche, gemeinsame_ereignisse]


def engine_liste():
    """Liste der Engine-Funktionen und -Prüfungen (mit Dateien) in tools/ereignis_editor/README.md nachziehen."""
    import json
    import re
    wurzel = Path(__file__).resolve().parents[2]
    wirkung, pruefung = {}, {}
    for p in [*sorted((wurzel / "godot/data/dsa/events").glob("*.devt")), *sorted((wurzel / "godot/data/dsa/dialogs").glob("*.dtlk"))]:
        daten = json.loads(p.read_text(encoding="utf-8"))
        name = p.stem if p.suffix == ".devt" else p.name
        for ev in daten.get("events") or daten.get("dialogs") or []:
            for n in ev["nodes"].values():
                if n.get("type") == "effect" and n.get("stat") == "engine":
                    wirkung.setdefault(n["name"], set()).add(name)
                listen = [*(n.get("options") or []), *(n.get("entries") or [])]
                bed = [*(n.get("conditions") or []), *[c for o in listen for c in (o.get("requires") or {}).get("conditions", [])]]
                for c in bed:
                    if c.get("kind") == "engine":
                        pruefung.setdefault(c["name"], set()).add(name)
    def zeilen(d):
        return "\n".join(f"- `{k}` – {', '.join(sorted(v))}" for k, v in sorted(d.items()))
    block = f"Auswirkungen (Stand: alle erzeugten Ereignisse und Gespräche):\n{zeilen(wirkung)}\n\nBedingungen:\n{zeilen(pruefung)}\n"
    readme = wurzel / "tools/ereignis_editor/README.md"
    text = readme.read_text(encoding="utf-8")
    neu = re.sub(r"Auswirkungen \(Stand: [^)]*\):\n.*?\nBedingungen:\n(?:- .*\n)+", lambda m: block, text, count=1, flags=re.S)
    if neu != text:
        with open(readme, "w", encoding="utf-8", newline="\n") as f:
            f.write(neu)
        print("README: Engine-Funktionen nachgezogen")


def item_klassen():
    """Typ, Untertyp und Gruppen der Gegenstände aus dem Vokabular des Editors (vocab/dsa/items.json, kuratiert) für die
    Item-Abfrage in Godot nach godot/data/dsa/item_classes.json – nur Nummern, keine Namen."""
    import json
    wurzel = Path(__file__).resolve().parents[2]
    vocab = json.loads((wurzel / "tools/ereignis_editor/vocab/dsa/items.json").read_text(encoding="utf-8"))
    klassen = {str(it["id"]): {k: it[k] for k in ("type", "subtype", "groups") if k in it} for it in vocab["items"]}
    ziel = wurzel / "godot/data/dsa/item_classes.json"
    text = json.dumps({"_source": "tools/dsa_ereignisse/erzeuge.py aus tools/ereignis_editor/vocab/dsa/items.json", "items": klassen},
                      ensure_ascii=False, indent=0) + "\n"
    if not ziel.exists() or ziel.read_text(encoding="utf-8") != text:
        with open(ziel, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("geschrieben:", ziel.relative_to(wurzel))


def abschnitt_startwerte():
    """Startwerte von SECTION Byte 8 (Auslöser der Abschnittsereignisse, reise_a<n>_event_state) nach
    godot/data/dsa/travel_section_states.json – WorldState setzt sie zu Spielbeginn."""
    import json
    wurzel = Path(__file__).resolve().parents[2]
    ziel = wurzel / "godot/data/dsa/travel_section_states.json"
    text = json.dumps({"_source": "tools/dsa_ereignisse/erzeuge.py aus tools/daten/reise.json (SECTION Byte 8) und "
                                  "reise_abschnitte.START_ERREICHBAR", "states": reise_abschnitte.startwerte()},
                      ensure_ascii=False, indent=0) + "\n"
    if not ziel.exists() or ziel.read_text(encoding="utf-8") != text:
        with open(ziel, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("geschrieben:", ziel.relative_to(wurzel))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--nur", help="nur dieses Modul (Name)")
    ap.add_argument("--pruefen", action="store_true", help="danach mit check_cli.mjs prüfen")
    a = ap.parse_args()
    pfade = []
    for m in MODULE:
        if a.nur and m.__name__ != a.nur:
            continue
        for erzeuger in getattr(m, "DATEIEN", None) or [m.datei]:
            pfade.append(erzeuger().schreibe(force=a.force))
    # Merkerverzeichnis des Editors (godot/data/dsa/events/flags.json) nachziehen
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ereignis_editor"))
    import server
    abschnitt_startwerte()
    server.build_flag_index("dsa")
    item_klassen()
    if not a.nur:
        engine_liste()
    # Gegenstände, die das Spiel später verlangt (Forum B-35): godot/data/dsa/quest_items.json
    import questgegenstaende
    questgegenstaende.main_schreiben()
    if a.pruefen:
        return subprocess.call(["node", "tools/ereignis_editor/check_cli.mjs", *map(str, pfade)], cwd=str(pfade[0].parents[4]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
