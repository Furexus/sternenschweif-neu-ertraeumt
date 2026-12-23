#!/usr/bin/env python3
"""programm_tabellen.py - feste Tabellenpositionen der Pipeline im deutschen Programm und ihre Gegenstücke im
englischen (LOKALISIERUNG.md 5b)

Einige Pipeline-Schritte lesen Tabellen an festen Positionen im Datenbereich des Programms. Dieses Werkzeug sucht
jede Tabelle als Bytemuster im Datenbereich einer anderen Fassung (englisch: STAR.EXE) und meldet die Fundstellen mit
dem Versatz gegen die deutsche Position. Die Zeigertabelle `tempel_goetter` vergleicht es über die Listen, auf die
sie zeigt; die Modelltabellen der Karten (`nltmap.find_tables`) zählt es.

    python tools/programm_tabellen.py [--de gamedata/SCHWEIF.EXE] [--en gamedata_eng/STAR.EXE]
                                      [--en-dat gamedata_eng/DATA/STAR.DAT] [--schreiben | --pruefen]

Mit --schreiben entsteht die Zuordnungstabelle tools/programm_tabellen.json, aus der die Pipeline liest
(`quellen.tabelle`, `quellen.modelltabellen_plaetze`); --pruefen vergleicht sie mit einer neuen Suche.
Exitcode 0, wenn jede Tabelle genau einmal gefunden wird (und die Tabelle stimmt).
"""
import argparse
import json
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "tools"))
import quellen  # noqa: E402

## (Schlüssel, Name, Position deutsch im Datenbereich, Länge in Byte, Werkzeug) - alle Stellen, an denen ein
## Pipeline-Schritt das Programm liest
TABELLEN = [
    ("monstersprueche", "Monstersprüche", 0x22D6, 15 * 10, "spells_godot.py"),
    ("zauberklassen", "Zauberklassen der Gegner", 0x236C, 12 * 5, "spells_godot.py"),
    ("lagergruppen", "Lagerkampfgruppen", 0x5884, 30 * 8, "lager_godot.py"),
    ("fightobj_versatz", "FIGHTOBJ-Versatz", 0x631C, 96 * 4, "kampf.py (kampf_godot.py)"),
    ("hinterteil", "Hinterteil je Blick", 0x650C, 4 * 4, "kampf_dynamisch_godot.py"),
    ("zweifeld", "Zweifeld-Gegner", 0x65B4, 13, "kampf_dynamisch_godot.py"),
    ("zeile_erste", "erste Feldnummer je Zeile", 0x6646, 9, "kampf_dynamisch_godot.py"),
    ("zeile_letzte", "letzte Feldnummer je Zeile", 0x664F, 9, "kampf_dynamisch_godot.py"),
    ("nachbarn", "Nachbarn", 0x6658, 4 * 4, "kampf_dynamisch_godot.py"),
    ("abstandsbaender", "Abstandsbänder", 0x684B, 6, "kampf_dynamisch_godot.py"),
    ("ankerpunkte", "Ankerpunkte", 0x6851, 10, "kampf_dynamisch_godot.py"),
    ("randplaetze", "Randplätze eines Blocks", 0x685B, 24, "kampf_dynamisch_godot.py"),
]
## Zeigertabelle: 15 Far-Zeiger (Index 1-14 benutzt) auf mit 0xFF beendete Listen
TEMPEL_GOETTER = ("tempel_goetter", "Tempel je Gott", 0x49EA, 15, "referenz_godot.py")
ZUORDNUNG = quellen.ZUORDNUNG
## Umgebung, mit der kurze Tabellen eindeutig werden (Byte davor/danach)
UMGEBUNG = 8


def finde(muster, daten):
    treffer, p = [], daten.find(muster)
    while p >= 0:
        treffer.append(p)
        p = daten.find(muster, p + 1)
    return treffer


def liste_ab(daten, pos):
    ende = daten.index(0xFF, pos)
    return bytes(daten[pos:ende])


def tabellen_suchen(de, basis_de, en, basis_en, groesse_en):
    bereich_en = en[basis_en:basis_en + groesse_en]
    out = []
    for schluessel, name, position, laenge, werkzeug in TABELLEN:
        muster = de[basis_de + position:basis_de + position + laenge]
        treffer = finde(muster, bereich_en)
        art = "genau"
        if len(treffer) > 1:   # mit Umgebung eindeutig machen
            for rand in range(1, UMGEBUNG + 1):
                breiter = de[basis_de + position - rand:basis_de + position + laenge + rand]
                t = [p + rand for p in finde(breiter, bereich_en)]
                if len(t) == 1:
                    treffer, art = t, "mit %d Byte Umgebung" % rand
                    break
                if not t:
                    break
        out.append({"schluessel": schluessel, "name": name, "de": position, "laenge": laenge, "werkzeug": werkzeug,
                    "en": treffer, "art": art})
    # Tempel je Gott: Position suchen, an der alle 14 Zeiger auf dieselben Listen zeigen
    schluessel, name, position, anzahl, werkzeug = TEMPEL_GOETTER
    listen = [liste_ab(de, basis_de + struct.unpack_from("<H", de, basis_de + position + 4 * g)[0])
              for g in range(1, anzahl)]
    seg_de = struct.unpack_from("<H", de, basis_de + position + 6)[0]
    treffer = []
    for p in range(0, groesse_en - 4 * anzahl, 2):
        try:
            if all(liste_ab(en, basis_en + struct.unpack_from("<H", en, basis_en + p + 4 * g)[0]) == listen[g - 1]
                   for g in range(1, anzahl)):
                treffer.append(p)
        except (ValueError, IndexError, struct.error):
            continue
    out.append({"schluessel": schluessel, "name": name, "de": position, "laenge": 4 * anzahl, "werkzeug": werkzeug,
                "en": treffer, "art": "Zeiger auf gleiche Listen (Segmentwort deutsch %04X)" % seg_de})
    return out


def zuordnungstabelle(ergebnis, reihenfolge_en, programme_de, programme_en):
    """Inhalt von tools/programm_tabellen.json (gelesen von quellen.tabelle / quellen.modelltabellen_plaetze)"""
    import hashlib
    summen = lambda pfade: sorted({hashlib.sha256(Path(p).read_bytes()).hexdigest() for p in pfade})  # noqa: E731
    return {
        "hinweis": "Feste Tabellenpositionen der Pipeline im Datenbereich des Programms je Fassung (LOKALISIERUNG.md "
                   "5b). Erzeugt von tools/programm_tabellen.py --schreiben; Positionen hexadezimal, Modelltabellen: "
                   "Platz der gefundenen Tabelle (nltmap.find_tables) je Karte in der Reihenfolge nltmap.KARTEN.",
        "fassungen": {"de": {"programm": "SCHWEIF.EXE", "sha256": summen(programme_de)},
                      "en": {"programm": "STAR.EXE", "sha256": summen(programme_en)}},
        "tabellen": {e["schluessel"]: {"de": "%04X" % e["de"], "en": "%04X" % e["en"][0], "bytes": e["laenge"]}
                     for e in ergebnis},
        "modelltabellen": {"de": list(range(len(reihenfolge_en))), "en": reihenfolge_en},
    }


def modelltabellen(exe, dat):
    import nlt
    import nltmap
    names = [r[0] for r in nlt.read_container(str(dat))]
    return nltmap.find_tables(exe, names)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--de", default=str(REPO / "gamedata" / "SCHWEIF.EXE"))
    ap.add_argument("--de-dat", default=None, help="STAR.DAT der deutschen Fassung (Standard: tools/quellen.py)")
    ap.add_argument("--en", default=str(REPO / "gamedata_eng" / "STAR.EXE"))
    ap.add_argument("--en-dat", default=str(REPO / "gamedata_eng" / "DATA" / "STAR.DAT"))
    ap.add_argument("--en-auch", nargs="*", default=[str(REPO / "gamedata_eng" / "NEV_001" / "STAR.EXE")],
                    help="weitere englische Programme mit denselben Positionen (Prüfsumme kommt in die Tabelle)")
    ap.add_argument("--schreiben", action="store_true", help="Zuordnungstabelle %s schreiben" % ZUORDNUNG.name)
    ap.add_argument("--pruefen", action="store_true", help="Zuordnungstabelle gegen die Suche prüfen")
    a = ap.parse_args()
    de, en = Path(a.de).read_bytes(), Path(a.en).read_bytes()
    basis_de, _ = quellen.datenbereich_lage(de)
    basis_en, groesse_en = quellen.datenbereich_lage(en)
    print("Datenbereich: deutsch Dateioffset 0x%X, englisch 0x%X" % (basis_de, basis_en))
    ergebnis = tabellen_suchen(de, basis_de, en, basis_en, groesse_en)
    ok = True
    print("%-28s %-8s %5s  %-30s %s" % ("Tabelle", "deutsch", "Byte", "englisch (Versatz)", "Werkzeug"))
    for e in ergebnis:
        if len(e["en"]) == 1:
            ziel = "%04X (%+d) %s" % (e["en"][0], e["en"][0] - e["de"], e["art"])
        else:
            ok = False
            ziel = "%d Treffer %s" % (len(e["en"]), " ".join("%04X" % t for t in e["en"][:6]))
        print("%-28s %04X     %5d  %-30s %s" % (e["name"], e["de"], e["laenge"], ziel, e["werkzeug"]))
    import nltmap
    tab_de = modelltabellen(de, a.de_dat or quellen.datei("STAR.DAT"))
    tab_en = modelltabellen(en, a.en_dat)
    # Zuordnung über den Inhalt: Karte (nach der deutschen Reihenfolge nltmap.KARTEN) -> Platz im englischen Programm
    zuordnung = {}
    for karte, (_, t) in zip(nltmap.KARTEN, tab_de):
        plaetze = [i for i, (_, u) in enumerate(tab_en) if u == t]
        zuordnung[karte] = plaetze
    eindeutig = all(len(p) == 1 for p in zuordnung.values())
    reihenfolge = [zuordnung[k][0] if len(zuordnung[k]) == 1 else None for k in nltmap.KARTEN]
    print("Modelltabellen der Karten (nltmap, Mustersuche): deutsch %d, englisch %d, Inhalt %s"
          % (len(tab_de), len(tab_en), "je Karte eindeutig gleich" if eindeutig else "NICHT eindeutig"))
    if reihenfolge != list(range(len(reihenfolge))):
        print("  andere Reihenfolge, englische Plätze je Karte: %s"
              % ", ".join("%s %s" % (k, "/".join(map(str, zuordnung[k])) or "-") for k in nltmap.KARTEN))
    ok = ok and len(tab_de) == len(tab_en) and eindeutig
    if not ok:
        print("FEHLER: nicht alles eindeutig gefunden, keine Zuordnungstabelle")
        return 1
    tabelle = zuordnungstabelle(ergebnis, reihenfolge, [a.de], [a.en] + [p for p in a.en_auch if Path(p).exists()])
    if a.schreiben:
        ZUORDNUNG.write_text(json.dumps(tabelle, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("-> %s" % ZUORDNUNG.relative_to(REPO))
    if a.pruefen:
        vorhanden = json.loads(ZUORDNUNG.read_text(encoding="utf-8"))
        if vorhanden != tabelle:
            print("FEHLER: %s weicht von der Suche ab (neu schreiben mit --schreiben)" % ZUORDNUNG.relative_to(REPO))
            return 1
        print("%s stimmt" % ZUORDNUNG.relative_to(REPO))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
