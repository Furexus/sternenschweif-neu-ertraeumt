#!/usr/bin/env python3
"""ltx_argumente.py - Argumente der LTX-Texte, deren Platzhalter in einer anderen Sprache anders sind (LOKALISIERUNG.md 5d)

Die Ereignisse und Gespräche füllen die `%s`/`%d` eines Originaltexts mit `text_args` in der Reihenfolge des deutschen
Texts (`{hero:knoten}`, Pronomen `{hero:knoten:er}` …). Die englische Fassung hat bei 89 LTX-Texten andere Platzhalter:
meist Pronomen mehr („pulls %s hand back“), manchmal weniger („Even a closer examination …“) oder eine andere
Reihenfolge. Die englische Fassung füllt dort andere Argumente ein; das bildet diese Tabelle nach.

Je Text eine Vorlage für die englischen Argumente, bezogen auf die deutschen (Position n, 1-basiert):

  "$n"        der Held hinter dem deutschen Argument n, als Name (`{hero:knoten}`, `{unfit_hero}`)
  "$n:form"   derselbe Held als Pronomen (`he`, `He`, `him`, `his`, `His` …; weiblich über
              EventPlaceholders.FEMININE)
  "=n"        das deutsche Argument n unverändert (z. B. `{text:BINGE3.LTX#22}`)
  sonst       wörtlich (nur, wo der deutsche Text kein Argument hat, das Englische aber eines braucht)

Abgeglichen mit der englischen Fassung (27.11.2026; Pronomen: he/she, his/her, him/her). Bewusste Abweichungen:
Großschreibung am Satzanfang (das Original setzt nur Kleinschreibung ein) und grammatische Fehler des Originals (BINGE7#8 „holding on to
him legs“, PHEXTEMP#32 „he eyes“) – dort steht die richtige Form. Genitiv als Form `'s`. BINGE#32: in der Gruppe Helfer und
Brennender (deutsch wie englisch, BA-3), allein der Held selbst (dort fehlt englisch ein Argument). 
Texte, die der GDScript-Code füllt (SPELLS, USE …), stehen in CODE_VORLAGEN; die Aufrufstellen nehmen
NltTexts.fill mit dem Helden je Argument.

    python tools/ltx_argumente.py --schreiben   # tools/daten/ltx_argumente_en.json (mit deutscher Anzahl)
    python tools/ltx_argumente.py --pruefen     # gegen beide STAR.DAT und alle Verwendungen in Ereignissen/Gesprächen
"""
import argparse
import glob
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "tools"))

ZIEL = REPO / "tools" / "daten" / "ltx_argumente_en.json"
FORMAT = re.compile(r"%(-?)(0?)(\d*)l?([sdiuxXc%])")

## Datei#Nummer -> englische Argumente (siehe oben)
VORLAGEN = {
    "BINGE#12": ["$1", "$1:he", "$1", "$1:his"],
    "BINGE#26": ["$1", "$1:He", "$1:his"],
    "BINGE#32": ["$1", "$2:'s", "$2:he"],
    "BINGE#40": ["$1"],
    "BINGE2#35": ["$1", "$1:his"],
    "BINGE2#43": ["$1", "$1:his", "$1:he", "$1:he"],
    "BINGE2#52": ["$1", "$1:he"],
    "BINGE2#57": ["$1", "$1"],
    "BINGE2#62": ["$1", "$1:his", "$1:he"],
    "BINGE2#63": ["$1", "$1:his", "$1:his"],
    "BINGE2#78": ["$1"],
    "BINGE2#90": ["$1", "$1:his", "$1:his"],
    "BINGE3#5": ["$1", "$1:him", "$1:he", "$1:him"],
    "BINGE3#21": ["$1", "=3", "$4"],
    "BINGE3#58": ["$1", "$1:he", "$1:his"],
    "BINGE4#4": ["$1", "$2"],
    "BINGE4#19": ["$1", "$1:he", "$1:he", "$1:'s"],
    "BINGE4#42": ["$1", "$1:his", "$1:he"],
    "BINGE4#45": ["$1"],
    "BINGE4#57": ["$1", "$1:he"],
    "BINGE5#11": ["$1", "$1:he"],
    "BINGE5#15": ["$1:his", "$1"],
    "BINGE5#20": ["$1", "$1:he", "$1:him"],
    "BINGE5#23": ["$1", "$1:his"],
    "BINGE5#29": ["$1", "$1:his", "$1:his"],
    "BINGE6#2": ["$1"],
    "BINGE6#3": ["$1", "$1:he"],
    "BINGE6#4": ["$1", "$1:he", "$1:his"],
    "BINGE6#6": ["$1", "$1:him", "$1", "$1:He", "$1:he", "$1:he"],
    "BINGE6#15": ["$1", "$1:his", "$1:his"],
    "BINGE6#16": ["$1", "$1:him"],
    "BINGE7#8": ["$1", "$1:him", "$2", "$1:his"],
    "BINGE7#9": ["$1", "$1:him", "$2", "$1:his", "$1:he", "$1:his", "$1:he", "$1:his"],
    "BINGE7#30": ["$1", "$1:his", "$1:his"],
    "BINGE7#37": ["$1", "$1:he"],
    "BLUT1#41": ["$1", "$1:he", "$1:his"],
    "BLUT1#42": ["$1", "$2:him", "$2"],
    "BLUT1#43": ["$1", "$2", "$1:him", "$1", "$2:him"],
    "BLUT1#65": ["$1", "$1:his"],
    "BLUT1#97": ["$1", "$1:he", "$1:he", "$1:his"],
    "BLUT1#98": ["$1"],
    "BLUT1#112": ["$1", "$1:his"],
    "BLUT2#4": ["$1", "$1:He", "$1:him", "$1:him", "$1:his", "$1:his", "$1:he"],
    "BLUT2#36": ["$1", "$1:his"],
    "BLUT3#81": ["$1", "$1:him", "$1:his", "$1:he"],
    "FINAL#11": ["$1"],
    "FINAL#17": ["$1"],
    "FINAL#38": ["$1", "$1:he", "$1:his", "$1:he"],
    # Antworten zu FINAL#38 (nur final3.FN3-5): deutsch ohne Argument, englisch mit dem Helden aus FINAL#38
    "FINAL#39": ["{hero:select_hero_3}", "{hero:select_hero_3:him}"],
    "FINAL#40": ["{hero:select_hero_3}"],
    "FINAL#41": ["{hero:select_hero_3}"],
    "FINAL#42": ["{hero:select_hero_3}"],
    "FINAL#63": ["$1", "$1:he"],
    "FINAL#77": [],
    "FINAL#91": ["$1", "$1:he", "$1:his"],
    "FINAL#113": ["$1", "$1:he", "$1:His", "$1", "$1:he", "$1:his"],
    "FINAL#126": ["$1", "$2", "$2:his"],
    "NATURE#19": ["$1", "$1:he"],
    "PHEXTEMP#32": ["$1", "$1:his", "$1:His", "$1:he", "$1:he", "$1:him"],
    "POINT1#19": ["$1"],
    "SECTION0#20": ["$1"],
    "SECTION0#24": [],
    "SECTION0#25": [],
    "SECTION0#31": [],
    "SECTION0#35": [],
    "SECTION0#37": [],
    "SECTION1#50": ["$1", "$1:his"],
    "SECTION1#63": ["$1", "$1:he"],
    "SECTION3#23": ["$1", "$1:his"],
    "SECTION6#39": ["$1", "$1:his"],
    "STREET#133": ["$1", "$1:he", "$1:he", "$1:his"],
}
## Vom GDScript-Code gefüllt (NltTexts.fill mit Held je deutschem Argument), Argumente wie die englische Fassung
CODE_VORLAGEN = {
    "SPELLS#20": ["$1", "$1:hims"],        # englisch: Pronomen „him“ vor „elf“ („himelf“, Fehler des Originals) -> himself
    "SPELLS#106": ["$1"],
    "SPELLS#194": ["=2", "$1"],
    "SPELLS#209": ["=2", "$1"],
    "SPELLS#254": ["$1:'s", "$2", "$3:him", "=4"],
    "USE#44": ["=2", "=3", "$1"],
    "USE#76": ["$1"],
    "USE#113": ["$1", "$1:him", "$2", "$1:him"],
    "GLOBLTXT#441": ["$1", "$2", "$3:him", "$3:him"],
    "DOOR#16": ["$1", "$1:his"],
}
## Ohne Vorlage: FEATURE#50 setzt travel.gd selbst zusammen (englisch „%s“ = „the face(s)“, dann die Namen), PRINTER#17
## unterscheidet sich nur in der Feldbreite; im Port nicht verwendet (LOKALISIERUNG.md 5d)
CODE_OHNE = ["FEATURE#50", "PRINTER#17"]
UNBENUTZT = ["BINGE4#2", "FEATURE#40", "GLOBLTXT#39", "SECTION0#57", "SPELLS#116", "TEMPLE#32"]
CODE = list(CODE_VORLAGEN) + CODE_OHNE + UNBENUTZT


def platzhalter(text):
    return [m for m in FORMAT.finditer(text) if m.group(4) != "%"]


def ltx(star_dat):
    import nlt
    import nltext
    return {n[:-4]: [nltext.decode(t) for t in nltext.split_strings(b)[0]]
            for n, da, b in nlt.read_container(str(star_dat)) if da and n.endswith(".LTX")}


def tabelle(de):
    texte = {}
    for schluessel, vorlage in list(VORLAGEN.items()) + list(CODE_VORLAGEN.items()):
        datei, nummer = schluessel.split("#")
        texte["%s.LTX#%s" % (datei, nummer)] = {"de": len(platzhalter(de[datei][int(nummer)])), "en": vorlage}
    return {"hinweis": "Englische Argumente der LTX-Texte, deren Platzhalter anders sind als deutsch; "
                       "de = Zahl der deutschen Platzhalter. Erzeugt von tools/ltx_argumente.py (LOKALISIERUNG.md 5d).",
            "texte": texte}


def umsetzen(vorlage, args):
    """Wie NltTexts._localized_args: englische Argumente aus den deutschen (nur zur Prüfung)"""
    out = []
    for teil in vorlage:
        m = re.match(r"^([$=])(\d+)(?::(.+))?$", teil)
        if not m:
            out.append(teil)
            continue
        arg = args[int(m.group(2)) - 1] if int(m.group(2)) <= len(args) else ""
        if m.group(1) == "=":
            out.append(arg)
            continue
        h = re.match(r"^\{(hero:[^:{}]+|[a-z_]+)(?::[^{}]*)?\}$", str(arg))
        out.append(("{%s%s}" % (h.group(1), ":" + m.group(3) if m.group(3) else "")) if h else arg)
    return out


def pruefen(de, en):
    fehler = 0
    gefunden = set()
    for schluessel, eintrag in tabelle(de)["texte"].items():
        datei, nummer = schluessel.split(".LTX#")[0], int(schluessel.split("#")[1])
        n_en = len(platzhalter(en[datei][nummer]))
        if len(eintrag["en"]) != n_en:
            print("FEHLER %s: Vorlage %d Argumente, englisch %d Platzhalter" % (schluessel, len(eintrag["en"]), n_en))
            fehler += 1
        for teil in eintrag["en"]:
            m = re.match(r"^[$=](\d+)", teil)
            if m and int(m.group(1)) > eintrag["de"]:
                print("FEHLER %s: %s, deutsch nur %d Argumente" % (schluessel, teil, eintrag["de"]))
                fehler += 1
    # alle Texte mit anderen Platzhaltern erfasst?
    for datei in de:
        for i in range(min(len(de[datei]), len(en[datei]))):
            a = [m.group(0) for m in platzhalter(de[datei][i])]
            b = [m.group(0) for m in platzhalter(en[datei][i])]
            k = "%s#%d" % (datei, i)
            if a != b and k not in VORLAGEN and k not in CODE:
                print("FEHLER %s: andere Platzhalter, weder in VORLAGEN noch in CODE" % k)
                fehler += 1
    # jede Verwendung in Ereignissen und Gesprächen: ergibt die Umsetzung so viele Argumente, wie englisch nötig?
    eintraege = tabelle(de)["texte"]
    verwendungen = 0

    def knoten(o):
        nonlocal fehler, verwendungen
        if isinstance(o, dict):
            refs = o.get("text_ref")
            if isinstance(refs, dict):
                refs = [refs]
            if isinstance(refs, list) and refs:
                args, pos, neu, n_soll = o.get("text_args", []), 0, [], 0
                betroffen = False
                for r in refs:
                    f = r["file"].upper()
                    texte_de = de.get(f[:-4]) if f.endswith(".LTX") else None
                    if texte_de is None:
                        break
                    k = "%s#%d" % (f, r["index"])
                    e = eintraege.get(k)
                    n_de = e["de"] if e else len(platzhalter(texte_de[r["index"]]))
                    teil = args[pos:pos + n_de]
                    pos += n_de
                    neu += umsetzen(e["en"], teil) if e else teil
                    n_soll += len(platzhalter(en[f[:-4]][r["index"]])) if r["index"] < len(en[f[:-4]]) else 0
                    if e:
                        betroffen = True
                        gefunden.add(k)
                else:
                    if betroffen:
                        verwendungen += 1
                        if len(neu) + len(args[pos:]) != n_soll:
                            print("FEHLER Verwendung %s mit %s: %d Argumente statt %d"
                                  % ([r["file"] + "#" + str(r["index"]) for r in refs], args, len(neu), n_soll))
                            fehler += 1
            for v in o.values():
                knoten(v)
        elif isinstance(o, list):
            for v in o:
                knoten(v)
    for pfad in sorted(glob.glob(str(REPO / "godot" / "data" / "dsa" / "events" / "*.devt"))
                       + glob.glob(str(REPO / "godot" / "data" / "dsa" / "dialogs" / "*.dtlk"))):
        knoten(json.load(open(pfad, encoding="utf-8")))
    unbenutzt = sorted(set(eintraege) - gefunden - {"%s.LTX#%s" % tuple(k.split("#")) for k in CODE_VORLAGEN})
    print("%d Vorlagen Ereignisse/Gespräche, %d Verwendungen geprüft, %d Vorlagen Code, %d Code-Texte ohne Vorlage%s; "
          "%d Fehler" % (len(VORLAGEN), verwendungen, len(CODE_VORLAGEN), len(CODE_OHNE) + len(UNBENUTZT),
                         (", unbenutzt: %s" % unbenutzt) if unbenutzt else "", fehler))
    return fehler


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--schreiben", action="store_true")
    ap.add_argument("--pruefen", action="store_true")
    ap.add_argument("--de", default=None, help="deutsche STAR.DAT (Standard: CD/1/DATA/STAR.DAT)")
    ap.add_argument("--en", default=str(REPO / "gamedata_eng" / "DATA" / "STAR.DAT"))
    a = ap.parse_args()
    de = ltx(a.de or REPO / "CD" / "1" / "DATA" / "STAR.DAT")
    if a.schreiben:
        ZIEL.write_text(json.dumps(tabelle(de), ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("-> %s" % ZIEL.relative_to(REPO))
    if a.pruefen:
        return 1 if pruefen(de, ltx(a.en)) else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
