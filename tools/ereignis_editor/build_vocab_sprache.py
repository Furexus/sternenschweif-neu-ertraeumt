#!/usr/bin/env python3
"""Namen der DSA-Wortlisten in einer anderen Sprache der Originaldaten (G17.6) -> vocab/dsa/<sprache>/original.json.

Jeder deutsche Name der Wortlisten (vocab/dsa/*.json, Feld „name“) wird in den Texten der deutschen STAR.DAT gesucht
(alle LTX-Dateien und TOPICS.TOP); steht er dort, kommt der Text an derselben Stelle der anderen Fassung hinein
(z. B. ITEMS.LTX 1 „Schwert“ -> „sword“). Was sich so nicht finden lässt, sind eigene Beschriftungen des Editors; sie
stehen von Hand in vocab/dsa/<sprache>/eigen.json. Der Server legt beide über die deutschen Wortlisten (eigen.json
gewinnt). Unterschiedliche Schreibweisen (ß/ss, Umlaute, Groß-/Kleinschreibung) werden beim Suchen gleich behandelt.

    python tools/ereignis_editor/build_vocab_sprache.py --de CD/1/DATA/STAR.DAT --andere gamedata_eng/DATA/STAR.DAT
"""
import argparse
import json
import re
import sys
from pathlib import Path

HIER = Path(__file__).resolve().parent
WURZEL = HIER.parents[1]
sys.path.insert(0, str(WURZEL / "tools"))
import nlt  # noqa: E402
import quellen  # noqa: E402

VOCAB = HIER / "vocab" / "dsa"


def texte(star):
    """{Datei: [Texte]} aller LTX-Dateien und TOPICS.TOP (eine Zeile je Thema)"""
    out = {}
    for name, da, blob in nlt.read_container(str(star)):
        if not da:
            continue
        if name.endswith(".LTX"):
            teile = blob.split(b"\x00")
            out[name] = [t.decode("cp437").replace("\r", " ").strip() for t in teile]
        elif name == "TOPICS.TOP":
            out[name] = [z.strip() for z in blob.decode("cp437").replace("\r", "").split("\n")]
    return out


def schluessel(text):
    t = text.lower().replace("ß", "ss").replace("ä", "ae").replace("ö", "oe").replace("ü", "ue")
    return re.sub(r"[\x00-\x1f±≡@<>?]", "", text).strip()


def namen(daten, pfad=""):
    """(Pfad der Liste, Kennung, Name) aller Einträge mit id und name, auch verschachtelt (Untertypen)"""
    if isinstance(daten, dict):
        if "id" in daten and isinstance(daten.get("name"), str):
            yield pfad, daten["id"], daten["name"]
        for k, v in daten.items():
            if not k.startswith("_") and isinstance(v, (list, dict)):
                yield from namen(v, k if isinstance(v, list) else pfad)
    elif isinstance(daten, list):
        for v in daten:
            yield from namen(v, pfad)


# Listen mit fester Stelle im Original (Nummer bzw. Reihenfolge wie im Port: character_screen.gd, hero_class_data.gd,
# skill_list_page.gd, GameContent.god_names_first); die übrigen sucht das Werkzeug über den deutschen Wortlaut
GLOBL = {"skills": 75, "spells": 133, "classes": 50, "gods": 4}
ATTRIBUTE = {"MU": 308, "KL": 309, "CH": 310, "FF": 311, "GE": 312, "IN": 313, "KK": 314,
             "AG": 315, "HA": 316, "RA": 317, "GG": 318, "TA": 319, "NG": 320, "JZ": 321}
NUR_FEST = {"items", "skills", "spells", "classes", "gods", "topics", "attributes", "negative", "spell_categories",
            "skill_categories"}
OHNE = {"companions", "custom_items", "custom_topics"}   # Eigennamen bzw. eigene Einträge bleiben
_codes = {}


def feste_stelle(liste, kennung, name, de):
    """(Datei, Nummer) im Original für Listen mit fester Stelle, sonst None"""
    if liste == "items":
        return ("ITEMS.LTX", int(kennung))
    if liste in GLOBL:
        return ("GLOBLTXT.LTX", GLOBL[liste] + int(kennung))
    if liste in ("attributes", "negative"):
        code = _codes.get((liste, kennung))
        return ("GLOBLTXT.LTX", ATTRIBUTE[code]) if code in ATTRIBUTE else None
    if liste == "topics":
        return ("TOPICS.TOP", _codes.get((liste, kennung)))
    if liste in ("spell_categories", "skill_categories"):
        bereich = range(219, 231) if liste == "spell_categories" else range(127, 134)
        treffer = [i for i in bereich if schluessel(de["GLOBLTXT.LTX"][i]) == schluessel(name)]
        return ("GLOBLTXT.LTX", treffer[0]) if treffer else None
    return None


def bereinigt(text, datei):
    """Steuer- und Farbzeichen weg, bei ITEMS.LTX die Grundform (Pluralmarken wie „sword..s“)"""
    if datei == "ITEMS.LTX":
        sys.path.insert(0, str(WURZEL / "tools"))
        import items
        text = items.singular(text)
    if datei == "TOPICS.TOP":
        m = re.search(r'"([^"]*)"', text)
        text = m.group(1) if m else text
    return re.sub(r"[\x00-\x1f±≡@<>?]", "", text).strip()


def merke_codes():
    for f in ("attributes.json", "negative.json", "topics.json"):
        for liste, eintraege in json.loads((VOCAB / f).read_text(encoding="utf-8")).items():
            if isinstance(eintraege, list):
                for e in eintraege:
                    _codes[(liste, e["id"])] = e.get("code", e.get("nr"))


def main():
    merke_codes()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--de", default=str(WURZEL / "CD" / "1" / "DATA" / "STAR.DAT"))
    ap.add_argument("--andere", default=str(WURZEL / "gamedata_eng" / "DATA" / "STAR.DAT"))
    a = ap.parse_args()
    sprache = quellen.fassung_der_texte(a.andere)
    if quellen.fassung_der_texte(a.de) != "de" or not sprache or sprache == "de":
        sys.exit("--de muss die deutsche, --andere eine andere Fassung sein")
    de, an = texte(a.de), texte(a.andere)
    fund = {}
    for datei, liste in de.items():
        for i, t in enumerate(liste):
            if t and datei in an and i < len(an[datei]) and an[datei][i]:
                fund.setdefault(schluessel(t), (datei, i))
    out, offen = {}, []
    for f in sorted(VOCAB.glob("*.json")):
        for liste, kennung, name in namen(json.loads(f.read_text(encoding="utf-8"))):
            if liste in OHNE:
                continue
            stelle = feste_stelle(liste, kennung, name, de)
            if stelle is None and liste not in NUR_FEST:
                stelle = fund.get(schluessel(name))
            if stelle and stelle[0] in an and stelle[1] < len(an[stelle[0]]) and an[stelle[0]][stelle[1]]:
                out.setdefault(liste, {})[str(kennung)] = bereinigt(an[stelle[0]][stelle[1]], stelle[0])
            else:
                offen.append((f.name, liste, kennung, name))
    ziel = VOCAB / sprache / "original.json"
    ziel.parent.mkdir(exist_ok=True)
    kopf = {"_source": "Erzeugt von build_vocab_sprache.py: Namen an derselben Stelle der Originaltexte (%s)." % sprache}
    ziel.write_text(json.dumps({**kopf, **out}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("geschrieben: %s (%d Namen), ohne Fundstelle %d:" % (ziel.relative_to(WURZEL), sum(map(len, out.values())),
                                                              len(offen)))
    for f, liste, kennung, name in offen:
        print("  %s %s %s %s" % (f, liste, kennung, name))


if __name__ == "__main__":
    main()
