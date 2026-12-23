"""Gegenstände, die das Spiel später verlangt (Forum B-35, Nutzerentscheidung 12.12.2026).

Liest die Editor-Dateien (`godot/data/dsa/events/*.devt`, `godot/data/dsa/dialogs/*.dtlk`) und die Kartenszenen
(`godot/locations/maps/*.tscn`) und schreibt `godot/data/dsa/quest_items.json`: je Gegenstand die Dateien, die ihn
verlangen – als Bedingung („trägt die Gruppe …“), als Auslöser („Gegenstand benutzen“), bei der Heldenwahl, bei
Übergabe und Abfrage, als Schlüssel einer Tür oder Truhe. Was nur gegeben oder genommen wird, zählt nicht.

Im Spiel (`LeftItems`) gilt ein Gegenstand als questrelevant, wenn er hier steht und kein Laden ihn führt
(`Item.shop_category` = 0): Hat bei vollem Gepäck niemand Platz für ihn, bleibt er an Ort und Stelle liegen und lässt
sich dort später noch aufnehmen.

    python tools/dsa_ereignisse/questgegenstaende.py [--pruefen]
"""

import argparse
import json
import re
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parents[2]
GODOT = WURZEL / "godot"
ZIEL = GODOT / "data" / "dsa" / "quest_items.json"
# Knotenarten, deren Gegenstand verlangt wird
VERLANGT = {"if", "start", "has_item", "item_handover", "select_hero", "each_hero"}


def _zahlen(wert):
    if isinstance(wert, bool):
        return []
    if isinstance(wert, int):
        return [wert]
    if isinstance(wert, list):
        return [z for z in wert if isinstance(z, int) and not isinstance(z, bool)]
    return []


def _durchlaufen(x, art, quelle, gefunden):
    if isinstance(x, dict):
        art = x["type"] if isinstance(x.get("type"), str) else art
        for schluessel, wert in x.items():
            if schluessel in ("item", "items") and art in VERLANGT:
                for nr in _zahlen(wert):
                    gefunden.setdefault(nr, set()).add(quelle)
            _durchlaufen(wert, art, quelle, gefunden)
    elif isinstance(x, list):
        for wert in x:
            _durchlaufen(wert, art, quelle, gefunden)


def sammeln():
    gefunden = {}
    for datei in sorted(list((GODOT / "data" / "dsa" / "events").glob("*.devt"))
                        + list((GODOT / "data" / "dsa" / "dialogs").glob("*.dtlk"))):
        _durchlaufen(json.loads(datei.read_text(encoding="utf-8")), "", datei.name, gefunden)
    for karte in sorted((GODOT / "locations" / "maps").glob("*.tscn")):
        text = karte.read_text(encoding="utf-8")
        pfade = {m.group(2): m.group(1) for m in
                 re.finditer(r'\[ext_resource [^\]]*path="([^"]*/items/[^"]*)"[^\]]*id="([^"]*)"', text)}
        for m in re.finditer(r'keys = Array\[[^\]]*\]\(\[([^\]]*)\]\)', text):
            for rid in re.findall(r'ExtResource\("([^"]*)"\)', m.group(1)):
                nr = re.search(r'/(\d+)[^/]*\.tres$', pfade.get(rid, ""))
                if nr:
                    gefunden.setdefault(int(nr.group(1)), set()).add(karte.name)
    return {str(nr): sorted(quellen) for nr, quellen in sorted(gefunden.items())}


def inhalt():
    daten = {"_": "Erzeugt von tools/dsa_ereignisse/questgegenstaende.py: Gegenstand -> Dateien, die ihn verlangen",
             "items": sammeln()}
    return json.dumps(daten, ensure_ascii=False, indent=1) + "\n"


def main_schreiben():
    """Datei neu schreiben, wenn sie sich ändert (aus erzeuge.py)."""
    neu = inhalt()
    if not ZIEL.exists() or ZIEL.read_text(encoding="utf-8") != neu:
        ZIEL.write_text(neu, encoding="utf-8", newline="\n")
        print("geschrieben:", ZIEL.relative_to(WURZEL))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pruefen", action="store_true", help="nur prüfen, ob die Datei aktuell ist (Exitcode 1 sonst)")
    a = ap.parse_args()
    neu = inhalt()
    alt = ZIEL.read_text(encoding="utf-8") if ZIEL.exists() else ""
    if a.pruefen:
        print("quest_items.json ist aktuell" if neu == alt else "quest_items.json ist veraltet")
        return 0 if neu == alt else 1
    main_schreiben()
    return 0


if __name__ == "__main__":
    sys.exit(main())
