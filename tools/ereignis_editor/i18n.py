#!/usr/bin/env python3
"""Sprachdateien der Editor-Oberfläche (G17.6, web/js/i18n.js).

Schlüssel ist der deutsche Text. Gesammelt werden alle $t('…')-Aufrufe in web/js/*.js (das erste Argument muss ein
Textliteral sein) und die festen Texte von web/index.html (Textknoten, title, placeholder). Jede Sprache hat eine Datei
web/i18n/<code>.json {"deutscher Text": "Übersetzung"}; fehlende Einträge kommen leer dazu (die Oberfläche zeigt dann
den deutschen Text), nicht mehr benutzte fallen weg.

    python tools/ereignis_editor/i18n.py            # en.json anpassen, Stand ausgeben
    python tools/ereignis_editor/i18n.py --pruefen  # Exitcode 1 bei fehlenden Übersetzungen oder anderen Platzhaltern
    python tools/ereignis_editor/i18n.py --sprache fr
"""
import argparse
import glob
import html
import json
import os
import re
import sys
from html.parser import HTMLParser

HIER = os.path.dirname(os.path.abspath(__file__))
WEB = os.path.join(HIER, "web")
ORDNER = os.path.join(WEB, "i18n")
AUFRUF = re.compile(r"""\$t\(\s*('(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")""")
# verglichen: {0}, %s/%d, der Anfang von Textplatzhaltern ({hero:, {value: …; der Rest darf erklärend übersetzt sein) und
# HTML-Tags
PLATZHALTER = re.compile(r"\{\d+\}|%[sd]|\{[a-z_]+:|</?[a-zA-Z][^<>]*>")


def js_text(literal):
    innen = literal[1:-1]
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), innen)


class SeitenTexte(HTMLParser):
    def __init__(self):
        super().__init__()
        self.texte = []
        self._aus = 0

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style"):
            self._aus += 1
        for name, wert in attrs:
            if name in ("title", "placeholder") and wert and re.search(r"[A-Za-zÄÖÜäöüß]{2}", wert):
                self.texte.append(wert)

    def handle_endtag(self, tag):
        if tag in ("script", "style"):
            self._aus -= 1

    def handle_data(self, data):
        s = data.strip()
        if not self._aus and s and re.search(r"[A-Za-zÄÖÜäöüß]{2}", s):
            self.texte.append(s)


def sammeln():
    texte = {}
    for pfad in sorted(glob.glob(os.path.join(WEB, "js", "*.js"))):
        name = os.path.basename(pfad)
        for m in AUFRUF.finditer(open(pfad, encoding="utf-8").read()):
            texte.setdefault(js_text(m.group(1)), name)
    seite = SeitenTexte()
    seite.feed(open(os.path.join(WEB, "index.html"), encoding="utf-8").read())
    for t in seite.texte:
        texte.setdefault(html.unescape(t), "index.html")
    return texte


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--sprache", default="en")
    ap.add_argument("--pruefen", action="store_true")
    a = ap.parse_args()
    texte = sammeln()
    pfad = os.path.join(ORDNER, a.sprache + ".json")
    alt = json.load(open(pfad, encoding="utf-8")) if os.path.exists(pfad) else {}
    neu = {k: alt.get(k, "") for k in sorted(texte, key=str.casefold)}
    fehlend = [k for k, v in neu.items() if not v]
    falsch = [k for k, v in neu.items() if v and sorted(PLATZHALTER.findall(k)) != sorted(PLATZHALTER.findall(v))]
    if not a.pruefen:
        os.makedirs(ORDNER, exist_ok=True)
        with open(pfad, "w", encoding="utf-8", newline="\n") as f:
            json.dump(neu, f, ensure_ascii=False, indent=1)
            f.write("\n")
        print("geschrieben: %s" % os.path.relpath(pfad, os.path.dirname(os.path.dirname(HIER))))
    print("%s: %d Texte, %d ohne Übersetzung, %d mit anderen Platzhaltern, %d weggefallen"
          % (a.sprache, len(neu), len(fehlend), len(falsch), len(set(alt) - set(neu))))
    for k in falsch:
        print("  Platzhalter: %r -> %r" % (k, neu[k]))
    if a.pruefen and (fehlend or falsch):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
