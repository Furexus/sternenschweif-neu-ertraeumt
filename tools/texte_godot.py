#!/usr/bin/env python3
"""texte_godot.py - alle Spieltexte des Originals für Godot (G1.6, docs/formate/TEXTE_GODOT.md).

Schreibt nach godot/assets/nlt/texts/ (nicht im Repo, Originaldaten):

  <NAME>.json             jede LTX-Datei (120), Liste, Index = Textnummer. Sonderzeichen wie in
                          tools/nltext.py aufgelöst ('<' '>' → „ “, '@' → Zeilenumbruch,
                          rote Schrift als {rot}…{/rot}, ein echtes '{' als '{{')
  tlk/<NAME>.json         jede Gesprächsdatei (TLK), Textnummern wie im Ereigniseditor
                          (tools/tlk_skript.texte), Sonderzeichen wie bei LTX
  tlk_names.json          Partnername (NAME-Zeile) je Gesprächsskript: {"KVIR01": "Peraida Hender"}; die
                          Gespräche nehmen ihn über dsa.tlk (Sprache der eingerichteten Daten, LOKALISIERUNG.md 5c)
  topics.json             die 100 Gesprächsthemen aus TOPICS.TOP: {"id", "name"}, Index = Themennummer
  common_answers.json     allgemeine Antworten je Thema aus XDIALOG.DAT (103 Sätze: 100 Themen und
                          die Sonderlisten 100-102): {"question", "true", "false"} als Textlisten aus
                          TALKS_nn.LTX (Themen 7-41 und 57) bzw. STDTALKS.LTX

Falsche Angaben des Originals (z. B. Himmelsrichtungen) ersetzt die Tabelle tools/daten/textkorrekturen.json
beim Export; jede ersetzte Stelle muss genau einmal vorkommen, sonst bricht der Export ab.

Godot liest das über NltTexts (core/nlt_texts.gd); Ereignisse und Gespräche verweisen nur mit
text_ref {"file": "KVIRASIM.LTX", "index": n} darauf.

  python tools/texte_godot.py
"""

import json
import os
import re
import struct
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(REPO, "tools"))
import nlt  # noqa: E402
import nltext  # noqa: E402
import quellen  # noqa: E402
import textwoerter  # noqa: E402
import tlk_skript  # noqa: E402

ZIEL = os.path.join(REPO, "godot", "assets", "nlt", "texts")
# Themen, deren allgemeine Antworten in einer eigenen TALKS_nn.LTX stehen (in dieser Reihenfolge)
TALKS_THEMEN = list(range(7, 42)) + [57]
XDIALOG_SATZ = 9


def schreibe(name, daten, ziel=None):
    pfad = os.path.join(ziel or ZIEL, name)
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(daten, f, ensure_ascii=False, indent=0)


def korrekturen(sprache):
    """Korrekturen je Datei für die Sprache der Originaldaten: {"tlk/FRP28B": [(index, alt, neu)]}"""
    pfad = os.path.join(REPO, "tools", "daten", "textkorrekturen.json")
    with open(pfad, encoding="utf-8") as f:
        tabelle = json.load(f)
    out = {}
    for k in tabelle.get(sprache, []):
        out.setdefault(k["datei"], []).append((k["index"], k["alt"], k["neu"]))
    return out


def korrigiere(name, liste, tabelle, sprache):
    for index, alt, neu in tabelle.pop(name, []):
        if liste[index].count(alt) != 1:
            sys.exit("Textkorrektur %s#%d: \"%s\" kommt nicht genau einmal vor" % (name, index, alt))
        liste[index] = liste[index].replace(alt, neu)
    # Wortersetzungen ("woerter" der Tabelle) an jeder Stelle
    return textwoerter.ersetze_liste(liste, sprache)


def ltx(blob):
    return [nltext.decode(t) for t in nltext.split_strings(blob)[0]]


def tlk(blob):
    # tlk_skript liefert CP437-Text mit aufgelösten Zeilenenden; die Sonderzeichen sind dieselben wie in LTX
    return [nltext.decode(t.encode("cp437")) for t in tlk_skript.texte(blob)]


def partnername(blob):
    """NAME eines Gesprächsskripts (Dialogbäume und leere Dateien: None)"""
    if not tlk_skript.ist_skript(blob):
        return None
    name = tlk_skript.parse_skript(blob.rstrip(b"\x00\x1a").decode("cp437"))["name"]
    return nltext.decode(name.encode("cp437")) if name else None


def argumente(sprache, ziel_ordner=None):
    """Argumente der Texte mit anderen Platzhaltern als deutsch (tools/daten/ltx_argumente_<sprache>.json,
    tools/ltx_argumente.py) als arguments.json; deutsch keine"""
    ziel = os.path.join(ziel_ordner or ZIEL, "arguments.json")
    quelle = os.path.join(REPO, "tools", "daten", "ltx_argumente_%s.json" % sprache)
    if os.path.exists(ziel):
        os.remove(ziel)
    if sprache != "de" and os.path.exists(quelle):
        with open(quelle, encoding="utf-8") as f:
            schreibe("arguments.json", json.load(f), ziel_ordner)


def themen(blob):
    return [{"id": m.group(1).lower(), "name": m.group(2)}
            for m in re.finditer(r'(\S+)\s+"([^"]*)"', blob.decode("cp437"))]


def allgemeine_antworten(blob, texte):
    """XDIALOG.DAT: je Thema drei Startnummern (Frage, zutreffend, falsch) und drei Zufallsspannen"""
    ergebnis = []
    for nr in range(len(blob) // XDIALOG_SATZ):
        start = struct.unpack_from("<3H3B", blob, nr * XDIALOG_SATZ)
        datei = "TALKS_%02d" % TALKS_THEMEN.index(nr) if nr in TALKS_THEMEN else "STDTALKS"
        quelle = texte[datei]
        ergebnis.append({art: quelle[start[i]:start[i] + start[i + 3]]
                         for i, art in enumerate(("question", "true", "false"))})
    return ergebnis


def main():
    exportiere(quellen.STAR_DAT, quellen.SPRACHE, ZIEL)
    # weitere Fassung (beide Sprachen beim Spieler): dieselben Dateien nach texts/<sprache>/, NltTexts nimmt sie zur
    # Sprache der Oberfläche (LOKALISIERUNG.md 5j); ohne weitere Fassung keine Unterordner
    vorhanden = {q.sprache for q in quellen.weitere_fassungen()}
    for q in quellen.weitere_fassungen():
        exportiere(q.datei("STAR.DAT"), q.sprache, os.path.join(ZIEL, q.sprache))
    for alt in ("de", "en"):
        if alt not in vorhanden and os.path.isdir(os.path.join(ZIEL, alt)):
            import shutil
            shutil.rmtree(os.path.join(ZIEL, alt))


def kartenbeschriftungen(dateien):
    """Beschriftungen der Automap je Karte aus den INF-Dateien ({Karte: {"x,y": Text}}, Aufbau wie
    nltmap.read_inf): in den Kartenszenen stehen die der Hauptdaten, das Spiel nimmt diese Tabelle für eine
    andere Textsprache (MapLoader.label_at, LOKALISIERUNG.md 5j)"""
    out = {}
    for name in sorted(n for n in dateien if n.endswith(".INF")):
        d = dateien[name]
        felder = {}
        for i in range(len(d) // 256):
            x, y = struct.unpack_from("<hh", d, i * 256)
            if x == -1 and y == -1:
                continue
            felder["%d,%d" % (x, y)] = nltext.decode(d[i * 256 + 4:(i + 1) * 256].split(b"\0")[0])
        out[name[:-4]] = felder
    return out


def exportiere(star_dat, sprache, ziel):
    dateien = {name: blob for name, da, blob in nlt.read_container(str(star_dat)) if da}
    texte = {}
    zahl_tlk = 0
    namen = {}
    tabelle = korrekturen(sprache)
    for name in sorted(dateien):
        basis, _, endung = name.rpartition(".")
        if endung == "LTX":
            texte[basis] = korrigiere(basis, ltx(dateien[name]), tabelle, sprache)
            schreibe(basis + ".json", texte[basis], ziel)
        elif endung == "TLK":
            schreibe("tlk/%s.json" % basis, korrigiere("tlk/" + basis, tlk(dateien[name]), tabelle, sprache), ziel)
            zahl_tlk += 1
            if partnername(dateien[name]):
                namen[basis] = partnername(dateien[name])
    if tabelle:
        sys.exit("Textkorrekturen für unbekannte Dateien: %s" % ", ".join(sorted(tabelle)))
    schreibe("tlk_names.json", namen, ziel)
    schreibe("map_labels.json", kartenbeschriftungen(dateien), ziel)
    argumente(sprache, ziel)
    schreibe("topics.json", themen(dateien["TOPICS.TOP"]), ziel)
    schreibe("common_answers.json", allgemeine_antworten(dateien["XDIALOG.DAT"], texte), ziel)
    print("geschrieben: %s/ (%s: %d LTX, %d TLK, tlk_names.json, topics.json, common_answers.json)"
          % (os.path.relpath(ziel, REPO), sprache, len(texte), zahl_tlk))


if __name__ == "__main__":
    main()
