#!/usr/bin/env python3
"""tlk_skript.py - Gesprächsdateien (*.TLK) der Nordlandtrilogie lesen.

Zwei Arten mit derselben Endung (docs/formate/NLT_FORMATE_ERGAENZUNG.md 8,
docs/formate/TLK_SKRIPTE.md):

  Klartext-Skript   PIC, TOLERANCE, NAME, TOPIC-Blöcke mit Zeilen
                    "Bedingung Aktion Inhalt", END (Stichwort-Gespräche)
  Dialogbaum        binär: Partner, Zustände mit drei Antworten, Textblock

Textnummern (für text_ref {"file": "LOW02.TLK", "index": n} der Editor-Dateien):
  Skript     n = n-te Antwortzeichenkette der Datei (0-basiert, in Dateireihenfolge;
             mehrzeilige Zeichenketten sind mit einem Leerzeichen verbunden)
  Dialogbaum n = n-ter Text im Textblock (absolut, nicht relativ zum Partner)

Texte kommen in CP437 wie in der Datei (< > sind Anführungszeichen); der
Editor zeigt sie nur an, die Editor-Dateien enthalten sie nie (Arbeitsregel 2).

  python tools/tlk_skript.py extracted/STAR/TLK/LOW02.TLK
"""

import re
import struct
import sys


def ist_skript(daten):
    """Klartext-Skript (Stichwort-Gespräch) statt binärem Dialogbaum."""
    roh = daten.rstrip(b"\x00\x1a")
    return bool(roh) and b"\x00" not in roh and b"TOPIC" in roh


def _ohne_kommentar(zeile):
    """Kommentar ab '#' außerhalb von Anführungszeichen entfernen."""
    code = ""
    for teil in re.split(r'("[^"]*")', zeile):
        if teil.startswith('"'):
            code += teil
        elif "#" in teil:
            code += teil.split("#")[0]
            break
        else:
            code += teil
    return code.strip()


def parse_skript(text):
    """Klartext-Skript -> {pic, toleranz, name, kommentar[], themen: [(name, [zeile])]}.

    Zeile: {bed, akt, text (bool), inhalt (Text oder Schlüsselwort), index (Textnummer oder None)}.
    """
    d = {"pic": None, "toleranz": None, "name": None, "kommentar": [], "themen": []}
    aktuell, letzte, nr = None, None, 0
    for zeile in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        roh = zeile.strip()
        if not roh:
            continue
        if roh.startswith("#"):
            if aktuell is None and len(roh) > 1:
                d["kommentar"].append(re.sub(r"\s+", " ", roh[1:]).strip())
            continue
        code = _ohne_kommentar(roh)
        if not code:
            continue
        m = re.match(r"(PIC|TOLERANCE|NAME|TOPIC|END)\b\s*(.*)", code)
        if m:
            k, v = m.group(1), m.group(2).strip()
            if k == "PIC":
                d["pic"] = int(v.split()[0])
            elif k == "TOLERANCE":
                d["toleranz"] = int(v.split()[0])
            elif k == "NAME":
                d["name"] = v.strip('"')
            elif k == "TOPIC":
                aktuell = [v.split()[0], []]
                d["themen"].append(aktuell)
            letzte = None
            continue
        m = re.match(r"(-?\d+)\s+(-?\d+)\s+(.*)", code)
        if m and aktuell is not None:
            inhalt = m.group(3).strip()
            ist_text = inhalt.startswith('"')
            letzte = {"bed": int(m.group(1)), "akt": int(m.group(2)), "text": ist_text,
                      "inhalt": inhalt.strip('"') if ist_text else inhalt, "index": nr if ist_text else None}
            if ist_text:
                nr += 1
            aktuell[1].append(letzte)
            continue
        if code.startswith('"') and letzte is not None and letzte["text"]:
            letzte["inhalt"] += " " + code.strip('"')
    return d


def lade_baum(daten):
    """Binärer Dialogbaum -> (partner[], texte[]); Aufbau siehe docs/formate/TLK_SKRIPTE.md 5."""
    n = struct.unpack_from("<H", daten, 0)[0]
    pos = 2
    partner = []
    for _ in range(n):
        w = struct.unpack_from("<6H", daten, pos)
        pos += 12
        partner.append({"a": w[0], "b": w[1], "text0": w[2], "name": w[3], "bild": w[4], "f": w[5], "zustaende": []})
    for p in partner:
        anz = struct.unpack_from("<H", daten, pos)[0]
        pos += 2
        for _ in range(anz):
            tt = struct.unpack_from("<H", daten, pos)[0]
            p["zustaende"].append({"tt": tt, "antworten": list(daten[pos + 2:pos + 5]), "ziele": list(daten[pos + 5:pos + 8])})
            pos += 8
    groesse, anz = struct.unpack_from("<HH", daten, pos)
    pos += 4
    roh = daten[pos:pos + groesse].split(b"\x00")
    return partner, [t.decode("cp437").replace("\r\n", "\n").replace("\r", "\n") for t in roh[:anz - 1]]


def texte(daten):
    """Alle adressierbaren Texte einer TLK-Datei (Skript oder Dialogbaum) in Textnummer-Reihenfolge."""
    roh = daten.rstrip(b"\x00\x1a")
    if not roh or (roh.startswith(b"#") and b"\x00" not in roh and not ist_skript(daten)):
        return []                                       # leer bzw. nur Kommentar (FRP25B3.TLK)
    if ist_skript(daten):
        d = parse_skript(daten.rstrip(b"\x00\x1a").decode("cp437"))
        return [z["inhalt"] for _, zeilen in d["themen"] for z in zeilen if z["text"]]
    return lade_baum(daten)[1]


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    for pfad in sys.argv[1:]:
        with open(pfad, "rb") as f:
            for i, t in enumerate(texte(f.read())):
                print(f"{i:3d} {t[:100]}")


if __name__ == "__main__":
    main()
