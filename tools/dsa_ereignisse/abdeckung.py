"""Vollständigkeitsprüfung der DSA-Ereignisse und -Gespräche (Fahrplan ED10).

Vergleicht die Textkürzel, die in den Regeldokumenten genannt werden
(REISE_EREIGNISSE.md, ORTE_UND_EREIGNISSE.md, DUNGEONS.md), mit den
Textverweisen der erzeugten .devt- und .dtlk-Dateien und listet, was fehlt.
Dazu: jeder Text jeder Gesprächsdatei (TLK, Skripte und Dialogbäume) muss
in einem Gespräch vorkommen.
Kürzel ohne feste Datei (z. B. „E12“ = Text des gerade gelesenen
Abschnitt-Blocks) werden nicht geprüft.

Aufruf:  python tools/dsa_ereignisse/abdeckung.py [--alle]
         --alle  zeigt auch die erwartbaren Lücken (unerreichbare/ungenutzte Texte)
"""

import argparse
import re
import sys

from bau import DUNGEON, GESPRAECHE, ORTE, REISE, WURZEL, ZIEL

DOKUS = (("docs/regeln/REISE_EREIGNISSE.md", REISE), ("docs/regeln/ORTE_UND_EREIGNISSE.md", ORTE), ("docs/regeln/DUNGEONS.md", DUNGEON))

# Ganze Textdateien, die zu Systemen der Engine gehören (Truhen, Türen, Beute, Zauber).
SYSTEMDATEIEN = {"CHEST.LTX", "DOOR.LTX", "SPOIL.LTX", "SPELLS.LTX"}

# Einzelne Texte, die im Original nicht erreichbar oder ungenutzt sind, die das Spiel selbst auswählt
# oder die durch gleichwertige Platzhalter ersetzt sind (jeweils in der Notiz des Ereignisses bzw. im
# Regeldokument begründet).
ERWARTET = {
    "ALL_SECT.LTX": {1, 2, 4, 5},                       # „Ja“/„Nein“ und Pluralendung → eigene Antworttexte bzw. {plural:…}
    "GLOBLTXT.LTX": {248, 249, 411, 412, 413, 414, 415, 446, 447},   # NPC-Beitritt (Party-Knoten), Festnahme (Engine), „Ja“/„Nein“
    "GASHOK.LTX": {62},                                 # toter Text
    "GETOFF.LTX": set(range(16)),                       # Wohnhaus-Abfuhr: DwellingVisit wählt den Text
    "INN.LTX": {54, 55, 24, 48, 49, 50, 51, 52, 56, 74},              # „der Wirt“/„die Wirtin“ → {innkeeper_title};
                                                                      # LW25 (belagerte Herbergen) zeigt die Herbergsregel
    "TAVERN.LTX": {125, 126, 129, 130},
    "BINGE6.LTX": {18, 19}, "BINGE7.LTX": {76, 77},     # „seinem/ihrem“ → Pronomen-Platzhalter
    "BLUT1.LTX": {10, 47, 50}, "BLUT2.LTX": {2, 23, 24, 41, 42, 43},
    "BLUT3.LTX": {1, 2, 3, 4, 27, 51, 54, 57, 59},
    "XDS.LTX": {0, 1, 2, 42, 43},                       # XD0–2: über „XD(Knoten − 1)“ der Legende gewählt; XD42/43 nicht zugeordnet (Vermutung: andere Städte)
    "LOW47CD.TLK": {12},                                # „Höret, höret …“ wird nirgends gezeigt
    # Untertitel der Zwischensequenzen (CutscenePlayer, tools/zwischensequenzen_godot.py): Lynchmob G17, Traum W4
    "SEQUENCE.LTX": set(range(20, 30)), "ADEPT.LTX": set(range(18)),
}

# Gesprächstexte, die im Original nicht erreichbar sind (Gruppen, die der Rückruf nie wählt; Zustände, auf die nichts führt)
TLK_ERWARTET = {
    "LOW35.TLK": "unerreichbare Gruppe", "LOW42.TLK": "unerreichbare Gruppe", "LOW62.TLK": "unerreichbare Gruppe",
    "LOW48.TLK": "Partner 3 Z7/Z8", "LOW59.TLK": "Partner 2 Z3",
}


def genannte(pfad, kuerzel):
    text = (WURZEL / pfad).read_text(encoding="utf-8")
    praefixe = sorted((p for p, f in kuerzel.items() if f), key=len, reverse=True)
    muster = re.compile(r"\b(" + "|".join(praefixe) + r")(\d+) „")       # nur Textzitate („Kürzel „Anfang …““), keine Ereigniskennungen
    return {(kuerzel[m.group(1)], int(m.group(2))) for m in muster.finditer(text)}


def benutzte():
    out = set()
    for f in [*ZIEL.glob("*.devt"), *GESPRAECHE.glob("*.dtlk")]:
        s = f.read_text(encoding="utf-8")
        out |= {(m.group(1), int(m.group(2))) for m in re.finditer(r'"file": "([A-Z0-9_]+\.(?:LTX|TLK))",\s*"index": (\d+)', s)}
        out |= {(m.group(1), int(m.group(2))) for m in re.finditer(r"([A-Z0-9_]+\.(?:LTX|TLK))#(\d+)", s)}      # {text:…}, {sex:…|…}
    # Feldobjekte der Kartenszenen (G5.3: Treppen und Ausgänge `text_file`, Fallen `avoided_text_file`/`hit_text_file`);
    # die Nummer fehlt in der Szene, wenn sie 0 ist
    for f in (WURZEL / "godot" / "locations" / "maps").glob("*.tscn"):
        for block in f.read_text(encoding="utf-8").split("\n\n"):
            for m in re.finditer(r'^(\w*)text_file = "([A-Z0-9_]+)"$', block, re.M):
                nummer = re.search(r"^" + m.group(1) + r"text_index = (\d+)$", block, re.M)
                out.add((m.group(2) + ".LTX", int(nummer.group(1)) if nummer else 0))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--alle", action="store_true")
    a = ap.parse_args()
    da = benutzte()
    fehler = 0
    for pfad, kuerzel in DOKUS:
        soll = genannte(pfad, kuerzel)
        fehlt = sorted(soll - da)
        unerwartet = [(f, i) for f, i in fehlt if f not in SYSTEMDATEIEN and i not in ERWARTET.get(f, ())]
        fehler += len(unerwartet)
        print(f"{pfad}: {len(soll)} genannte Texte, {len(soll) - len(fehlt)} verwendet, {len(unerwartet)} fehlen"
              + (f" (+ {len(fehlt) - len(unerwartet)} erwartete Lücken)" if len(fehlt) > len(unerwartet) else ""))
        for f, i in (fehlt if a.alle else unerwartet):
            print(f"  {f} #{i}" + ("  (erwartet)" if (f, i) not in unerwartet else ""))
    # Gesprächstexte: jeder Text jeder TLK-Datei
    sys.path.insert(0, str(WURZEL / "tools"))
    import tlk_skript
    tlk_fehlt, tlk_alle, tlk_erw = [], 0, 0
    for p in sorted((WURZEL / "extracted" / "STAR" / "TLK").glob("*.TLK")):
        texte = tlk_skript.texte(p.read_bytes())
        if p.name in ("LOW47.TLK",) or not texte:       # LOW47 = Diskettenfassung von LOW47CD (gleicher Inhalt)
            continue
        offen = [i for i, t in enumerate(texte) if t.strip() and (p.name, i) not in da and i not in ERWARTET.get(p.name, ())]
        tlk_alle += len(texte)
        if offen and p.name in TLK_ERWARTET:
            tlk_erw += len(offen)
            if a.alle:
                print(f"  {p.name}: {offen}  (erwartet: {TLK_ERWARTET[p.name]})")
        elif offen:
            tlk_fehlt.append((p.name, offen))
    print(f"Gesprächsdateien (TLK): {tlk_alle} Texte, {sum(len(o) for _, o in tlk_fehlt)} fehlen" + (f" (+ {tlk_erw} erwartete Lücken)" if tlk_erw else ""))
    for n, o in tlk_fehlt:
        print(f"  {n}: {o}")
    fehler += sum(len(o) for _, o in tlk_fehlt)
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
