#!/usr/bin/env python3
"""
orte_abgleich.py - G12: Ist jedes Ereignis der Doku im Spiel auslösbar? Abgleich je Ort.

Liest alle Ereignisse der Regeldokumente (Tabellenzeilen „| **ID · Titel**“ in ORTE_UND_EREIGNISSE.md, DUNGEONS.md,
REISE_EREIGNISSE.md) und sucht für jedes ein Gegenstück im Spiel:

- ein Ereignis der Editor-Dateien (`godot/data/dsa/events/*.devt`) mit dieser Kennung (oder Teilereignisse „ID-…“);
  dass jedes davon einen Auslöser hat, prüft `tests/CheckEventTriggers.tscn`,
- ein Feldobjekt der Kartenszene (G5.3: Treppen, Truhen, Fallen, Hebel, Umkehrfelder, Ablagen), geprüft am Knoten,
- einen Gebäudeeingang der Kartenszene (Wegweiser, Gebäude), Wasserfelder (W1), Märkte,
- ein System des Ports (Wohnhäuser, belagerte Herbergen) oder Gespräche (`.dtlk`, deren Texte prüft `abdeckung.py`).

Ausgabe je Ort mit den G12-Nummern des Fahrplans; Exitcode 0, wenn nichts fehlt.

    python tools/dsa_ereignisse/orte_abgleich.py            # Übersicht je Ort
    python tools/dsa_ereignisse/orte_abgleich.py --alle     # dazu jede Zuordnung
"""
import argparse
import json
import re
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parents[2]
EREIGNISSE = WURZEL / "godot" / "data" / "dsa" / "events"
GESPRAECHE = WURZEL / "godot" / "data" / "dsa" / "dialogs"
KARTEN = WURZEL / "godot" / "locations" / "maps"
DOKUS = ["docs/regeln/ORTE_UND_EREIGNISSE.md", "docs/regeln/DUNGEONS.md", "docs/regeln/REISE_EREIGNISSE.md"]
ZEILE = re.compile(r"^\| \*\*([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*) · ")

# Abschnitt der Doku (Anfang der Überschrift) → Fahrplan-Nummer und Ort
ORTE = [
    ("ORTE_UND_EREIGNISSE.md", "3.", "G12.1–6", "Städteübergreifend"),
    ("ORTE_UND_EREIGNISSE.md", "4.", "G12.1–6", "Straßenereignisse"),
    ("ORTE_UND_EREIGNISSE.md", "5.", "G12.1", "Kvirasim"),
    ("ORTE_UND_EREIGNISSE.md", "6.", "G12.2", "Gashok"),
    ("ORTE_UND_EREIGNISSE.md", "7.", "G12.6", "Finsterkoppen"),
    ("ORTE_UND_EREIGNISSE.md", "8.", "G12.4", "Lowangen"),
    ("ORTE_UND_EREIGNISSE.md", "9.", "G12.3", "Tiefhusen"),
    ("ORTE_UND_EREIGNISSE.md", "10.", "G12.5", "Tjolmar"),
    ("DUNGEONS.md", "5.", "G12.7", "Phex-Tempel"),
    ("DUNGEONS.md", "6.", "G12.9", "Sümpfe, Zaubererturm"),
    ("DUNGEONS.md", "7.", "G12.8", "Finsterkoppen-Binge"),
    ("DUNGEONS.md", "8.", "G12.10", "Blutzinnen"),
    ("DUNGEONS.md", "9.", "G12.11", "Tempel des Namenlosen"),
    ("REISE_EREIGNISSE.md", "", "G12.12", "Überland"),
]

# Ereignisse der Doku, die im Spiel kein Editor-Ereignis sind; je eine Prüfung:
# ("feld", Karte, [Knotennamen])        Feldobjekte der Kartenszene (G5.3)
# ("eingang", Karte, Typ)               Gebäudeeingang (BuildingEntrance.Type: 15 Wegweiser, sonst Gebäude) vorhanden
# ("markt", Karte)                      Marktstände (BuildingEntrance mit `market`)
# ("ereignis", Kennung)                 ein anderes Editor-Ereignis übernimmt (z. B. W1 für das Wasser)
# ("code", Datei, Text)                 System des Ports: die Datei enthält den Text
# ("gespraech", TLK-Datei)              Gespräch in einer .dtlk
GEBAEUDE = -1
ERSATZ = {
    "W2": [("markt", "KVIRASIM"), ("markt", "GASHOK")],
    "W3": [("code", "godot/locations/dwelling_visit.gd", "class_name DwellingVisit")],
    "K2": [("eingang", "KVIRASIM", 15)], "K3": [("ereignis", "W1")], "K4": [("markt", "KVIRASIM")],
    "K5": [("eingang", "KVIRASIM", GEBAEUDE)],
    "G4": [("eingang", "GASHOK", 15)], "G5": [("ereignis", "W1")], "G6": [("eingang", "GASHOK", GEBAEUDE)],
    "G8": [("markt", "GASHOK")], "G14": [("gespraech", "GASINFO2.TLK")], "G15": [("gespraech", "GASH01.TLK")],
    "FK8": [("gespraech", "FINS01.TLK")],
    "LW25": [("code", "godot/rules/dsa2/inn.gd", "func is_siege_inn")], "LW26": [("gespraech", "LOW01.TLK")],
    "LW27": [("ereignis", "W1")], "LW28": [("eingang", "LOWANGEN", GEBAEUDE)],
    "TH2": [("eingang", "TIEFHUS", 15)], "TH6": [("ereignis", "W1")], "TH7": [("eingang", "TIEFHUS", GEBAEUDE)],
    "TJ2": [("eingang", "TJOLMAR", 15)], "TJ3": [("ereignis", "W1")], "TJ4": [("eingang", "TJOLMAR", GEBAEUDE)],
    "PT4": [("feld", "PHEXTEMP", ["Trap_2_20"])],
    "PT8": [("feld", "PHEXTEMP", ["Teleporter_31_29", "Teleporter_33_29", "Teleporter_35_26"])],
    "SU-1": [("feld", "NATURE", ["Stairs_0_6", "Stairs_0_16", "Stairs_35_0", "Stairs_47_6", "Stairs_3_31",
                                  "Stairs_24_31", "Stairs_41_31"])],
    "SU-10": [("feld", "NATURE", ["Chest_43_28"])],
    "B2-1": [("feld", "BINGE2", ["Stairs_9_0"])], "B2-2": [("feld", "BINGE2", ["Stairs_0_14"])],
    "B2-16": [("feld", "BINGE2", ["Chest_1_3", "Chest_1_4", "Chest_1_6"])],
    "B3-1": [("feld", "BINGE3", ["Stairs_0_14", "Stairs_12_12"])], "B3-3": [("feld", "BINGE3", ["Lever_6_13"])],
    "B3-13": [("feld", "BINGE3", ["Chest_3_10", "Chest_1_5", "Chest_3_5", "Chest_14_6"])],
    "B4-1": [("feld", "BINGE4", ["Stairs_12_12", "Stairs_0_18"])], "B6-1": [("feld", "BINGE6A", ["Stairs_0_18"]), ("feld", "BINGE6B", ["Stairs_0_18"])],
    "B7-14": [("feld", "BINGE7", ["Chest_17_3", "Chest_11_4", "Chest_10_5"])],
    "BZ1-1": [("feld", "BLUT1", ["Stairs_1_1", "Stairs_9_18"])],
    "BZ1-4": [("feld", "BLUT1", ["Chest_5_2", "Chest_9_4", "Chest_27_14", "Chest_5_23", "Chest_10_13"])],
    "BZ2-6": [("feld", "BLUT2", ["Stash_spoil_52", "Stash_spoil_53"])],
    "BZ2-8": [("feld", "BLUT2", ["Stairs_20_1", "Stairs_28_18", "Stairs_27_6", "Stairs_28_16"])],
    "BZ3-3": [("feld", "BLUT3", ["Stash_spoil_51"])], "FN3-9": [("feld", "FINAL3", ["Stairs_19_27"])],
}


def katalog():
    ids = set()
    for f in EREIGNISSE.glob("*.devt"):
        for e in json.loads(f.read_text(encoding="utf-8"))["events"]:
            ids.add(e["id"].split(".", 1)[1])
    return ids


def karte(name, _cache={}):
    if name not in _cache:
        _cache[name] = (KARTEN / f"{name}.tscn").read_text(encoding="utf-8")
    return _cache[name]


def pruefe(art, ids):
    """Liefert (ok, Beschreibung) für eine Ersatzprüfung."""
    if art[0] == "feld":
        fehlt = [k for k in art[2] if f'[node name="{k}"' not in karte(art[1])]
        return not fehlt, f"Feldobjekt {art[1]}: {', '.join(art[2])}" + (f" – fehlt {fehlt}" if fehlt else "")
    if art[0] == "eingang":
        typen = [int(t) for t in re.findall(r"^building_type = (\d+)$", karte(art[1]), re.M)]
        ok = (15 in typen) if art[2] == 15 else any(t not in (0, 15) for t in typen)
        return ok, f"{'Wegweiser' if art[2] == 15 else 'Gebäudeeingänge'} in {art[1]} ({len(typen)} Eingänge)"
    if art[0] == "markt":
        n = len(re.findall(r"^market = \d+$", karte(art[1]), re.M))
        return n > 0, f"Marktstände in {art[1]} ({n})"
    if art[0] == "ereignis":
        return art[1] in ids, f"Ereignis {art[1]}"
    if art[0] == "code":
        pfad = WURZEL / art[1]
        return pfad.exists() and art[2] in pfad.read_text(encoding="utf-8"), f"Code {art[1]} ({art[2]})"
    if art[0] == "gespraech":
        ok = any(f'"tlk": "{art[1]}"' in f.read_text(encoding="utf-8") for f in GESPRAECHE.glob("*.dtlk"))
        return ok, f"Gespräch {art[1]}"
    return False, f"unbekannte Prüfung {art}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--alle", action="store_true")
    a = ap.parse_args()
    ids = katalog()
    fehler = 0
    for doku in DOKUS:
        name = Path(doku).name
        abschnitt = ""
        je_ort = {}
        for zeile in (WURZEL / doku).read_text(encoding="utf-8").splitlines():
            if zeile.startswith("## "):
                abschnitt = zeile[3:].strip()
            m = ZEILE.match(zeile)
            if not m:
                continue
            kennung = m.group(1)
            ort = next(((nr, o) for d, a_, nr, o in ORTE if d == name and abschnitt.startswith(a_)), ("?", abschnitt))
            if kennung in ids or any(i.startswith(kennung + "-") for i in ids):
                ergebnis = (True, "Ereignis")
            elif kennung in ERSATZ:
                teile = [pruefe(art, ids) for art in ERSATZ[kennung]]
                ergebnis = (all(ok for ok, _ in teile), "; ".join(t for _, t in teile))
            else:
                ergebnis = (False, "kein Gegenstück im Spiel")
            je_ort.setdefault(ort, []).append((kennung, *ergebnis))
        for (nr, ort), liste in je_ort.items():
            offen = [e for e in liste if not e[1]]
            fehler += len(offen)
            ersatz = sum(1 for e in liste if e[1] and e[2] != "Ereignis")
            print(f"{nr:9s} {ort:24s} {len(liste):3d} Ereignisse, {len(liste) - len(offen):3d} auslösbar"
                  + (f" (davon {ersatz} ohne eigenes Ereignis)" if ersatz else "") + (f", FEHLT: {len(offen)}" if offen else ""))
            for kennung, ok, text in liste:
                if not ok or (a.alle and text != "Ereignis"):
                    print(f"            {'ok    ' if ok else 'FEHLER'} {kennung}: {text}")
    fehler += npcs()
    print(f"Fehler: {fehler}")
    return 1 if fehler else 0


# G12.13: die acht Gast-NPCs (`GameState.NPC_FILES`) mit ihrem Namen im Ereignisknoten „Gruppe“ (`npc`);
# Agdan tritt über den Gegenstand bei (Code), nicht über ein Ereignis
NPCS = {"Thurazz": "thurazz", "Ingramosch": "ingramosch", "Praiodan": "orc_cave_warrior", "Helen": "helen",
        "Agdan": "agdan", "Antharon": "antharon", "Korima": "mercenary", "Vinsalter": "vinsalter"}
NPC_CODE_BEITRITT = {"agdan": ("godot/rules/dsa2/items.gd", '&"join_companion", [AGDAN]')}


def npcs():
    """Jeder Gast-NPC kann beitreten und gehen; liefert die Zahl der Fehler."""
    aktionen = {}

    def lauf(o):
        if isinstance(o, dict):
            if o.get("type") == "party" and "action" in o:
                aktionen.setdefault(o.get("npc", ""), set()).add(o["action"])
            for v in o.values():
                lauf(v)
        elif isinstance(o, list):
            for v in o:
                lauf(v)

    for f in [*EREIGNISSE.glob("*.devt"), *GESPRAECHE.glob("*.dtlk")]:
        lauf(json.loads(f.read_text(encoding="utf-8")))
    offen = []
    for name, schluessel in NPCS.items():
        da = aktionen.get(schluessel, set())
        beitritt = "join" in da
        if not beitritt and schluessel in NPC_CODE_BEITRITT:
            pfad, text = NPC_CODE_BEITRITT[schluessel]
            beitritt = text in (WURZEL / pfad).read_text(encoding="utf-8")
        abschied = "leave" in da or "leave" in aktionen.get("any", set())
        if not (beitritt and abschied):
            offen.append(f"{name} ({'ohne Beitritt' if not beitritt else 'ohne Abschied'})")
    print(f"{'G12.13':9s} {'Gast-NPCs':24s} {len(NPCS):3d} NPCs, {len(NPCS) - len(offen):3d} mit Beitritt und Abschied"
          + (f", FEHLT: {', '.join(offen)}" if offen else ""))
    return len(offen)


if __name__ == "__main__":
    sys.exit(main())
