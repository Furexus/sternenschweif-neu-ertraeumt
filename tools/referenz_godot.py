#!/usr/bin/env python3
"""referenz_godot.py - Referenzdaten als Godot-Ressourcen (GODOT_FAHRPLAN.md G1.1).

  Talente        tools/daten/talente.json  -> godot/rules/dsa2/talents/NN_Name.tres
  Heldenklassen  tools/daten/klassen.json (+ klassen_verbote.json, Stufenaufstieg aus
                 tools/daten/steigerung_tabellen.json) -> godot/rules/dsa2/hero_classes/NN_name.tres
  Magierschulen  tools/daten/magieschulen.json (+ steigerung_tabellen.json)
                 -> godot/rules/dsa2/magic_schools/N_name.tres
  Gebaeude       tools/daten/{shop,inn,tavern,healer,smith,temple,brothel}.json
                 -> godot/assets/nlt/data/buildings/<art>/NNN - Name (Stadt).tres; Name aus der
                 LTX der Art (SUBLOCS.DAT verweist darauf, tools/daten/sublocs.json), Stadt
                 aus dem SUBLOCS-Bereich; Tempel nach tools/daten/orte.json (z. B. Peraine-Tempel);
                 der Gott eines Tempels aus der Tabelle tempel_goetter der Programmdatei

Talente und Klassen sind Regeldaten und liegen im Repo (GODOT_FAHRPLAN.md 2.5); die Gebaeude
stammen aus den DAT-Tabellen des Originals und landen bei den uebrigen erzeugten Assets.
Laeden verweisen auf ihre Zusatzgegenstaende als Ressourcen (godot/assets/nlt/items/), dafuer
muss tools/items.py export vorher gelaufen sein.

    python tools/referenz_godot.py
    python tools/referenz_godot.py --dateinamen-schreiben   # Tabelle der Gebaeude-Dateinamen (deutsche Daten)
"""
import json
import os
import re
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nlt  # noqa: E402
import nltext  # noqa: E402
import quellen  # noqa: E402

REPO = Path(__file__).resolve().parents[1]
GODOT = REPO / "godot"
TALENTS = GODOT / "rules" / "dsa2" / "talents"
CLASSES = GODOT / "rules" / "dsa2" / "hero_classes"
SCHOOLS = GODOT / "rules" / "dsa2" / "magic_schools"
BUILDINGS = GODOT / "assets" / "nlt" / "data" / "buildings"
ITEMS = GODOT / "assets" / "nlt" / "items"

KATEGORIEN = ["Kampf", "Koerper", "Gesellschaft", "Natur", "Wissen", "Handwerk", "Intuition"]
# Hero.HeroClass in Engine-Reihenfolge: Schluessel in klassen.json, weiblicher Name
KLASSEN = [("", "keine Klasse", "keine Klasse"), ("gaukler", None, "Gauklerin"),
           ("jaeger", None, "Jaegerin"), ("krieger", None, "Kriegerin"),
           ("streuner", None, "Streunerin"), ("thorwaler", None, "Thorwalerin"),
           ("zwerg", None, "Zwergin"), ("hexe", None, "Hexe"), ("druide", None, "Druidin"),
           ("magier", None, "Magierin"), ("auelf", None, "Auelfe"), ("firnelf", None, "Firnelfe"),
           ("waldelf", None, "Waldelfe")]
LADENARTEN = {0: 0, "Waffen": 1, "Kraeuter": 2, "Gemischt": 3}
# Gebaeudeart -> (Typ in SUBLOCS.DAT, LTX mit den Namen); Tempel haben keinen Namen
GEBAEUDE_NAMEN = {"shop": (4, "SHOP.LTX"), "inn": (3, "INN.LTX"), "tavern": (2, "TAVERN.LTX"),
                  "healer": (6, "HEALER.LTX"), "smith": (5, "SMITH.LTX"), "temple": (1, None),
                  "brothel": (12, "BROTHEL.LTX")}
# Tempel je Gott (15 Zeiger zu 4 Byte auf mit 0xFF beendete Listen der TEMPLE.DAT-Nummern);
# ein Tempel ohne Eintrag gehoert Praios (Startwert 1)
## (Schlüssel "tempel_goetter" in tools/programm_tabellen.json)
GOETTER = 14
# Erster SUBLOCS-Eintrag je Stadt (ORTE_UND_EREIGNISSE.md)
STAEDTE = [(0, "Kvirasim"), (9, "Gashok"), (31, "Finsterkoppen"), (42, "Lowangen"), (115, "Tiefhusen"),
           (143, "Tjolmar"), (164, None)]


def gd(value):
    """Python-Wert als Godot-Textressourcen-Literal"""
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    raise TypeError(value)


def dictionary(d):
    return "{%s}" % ", ".join("%s: %s" % (gd(k), gd(v)) for k, v in d.items())


def string_array(values):
    return "PackedStringArray(%s)" % ", ".join(gd(v) for v in values)


def int_array(values):
    return "PackedInt32Array(%s)" % ", ".join(str(v) for v in values)


def schreibe(pfad, skript, klasse, felder, ext=()):
    """Eine .tres mit Skript `skript` (res://-Pfad) und den Eigenschaften `felder` schreiben.
    `ext`: weitere ext_resources als (typ, res-Pfad); in `felder` als ExtResource("N") nutzbar."""
    zeilen = ['[gd_resource type="Resource" script_class="%s" load_steps=%d format=3]' % (klasse, 2 + len(ext)),
              "", '[ext_resource type="Script" path="%s" id="1"]' % skript]
    for i, (typ, res) in enumerate(ext, 2):
        zeilen.append('[ext_resource type="%s" path="%s" id="%d"]' % (typ, res, i))
    zeilen += ["", "[resource]", 'script = ExtResource("1")']
    zeilen += ["%s = %s" % (k, v) for k, v in felder.items()]
    pfad.parent.mkdir(parents=True, exist_ok=True)
    pfad.write_text("\n".join(zeilen) + "\n", encoding="utf-8", newline="\n")


def lade(rel):
    with open(REPO / rel, encoding="utf-8") as f:
        return json.load(f)


def talente():
    daten = lade("tools/daten/talente.json")
    for t in daten["talente"]:
        kategorie = KATEGORIEN.index(t["kategorie"])
        felder = {"talent_name": gd(t["name"]), "engine_index": t["engine_index"], "category": kategorie,
                  "trio": string_array(t["probe"] or []),
                  "max_increase_per_level": t["steigerung_max_pro_stufe"], "melee": gd(bool(t.get("nahkampf")))}
        schreibe(TALENTS / ("%02d_%s.tres" % (t["engine_index"], t["name"].replace("/", "-"))),
                 "res://characters/talent.gd", "Talent", felder)
    return len(daten["talente"])


def klassen():
    daten = lade("tools/daten/klassen.json")["klassen"]
    verbote = lade("tools/daten/klassen_verbote.json")["klassen"]
    aufstieg = lade("tools/daten/steigerung_tabellen.json")["klassen"]
    erschaffung = lade("tools/daten/erschaffung_tabellen.json")["klassen"]
    talentstart = lade("tools/daten/talentwerte_start.json")
    zauberstart = lade("tools/daten/zauberwerte_start.json")
    gbspell = lade("tools/daten/gbspell.json")["klassen"]
    talentnamen = {t["engine_index"]: t["name"] for t in lade("tools/daten/talente.json")["talente"]}
    for nr, (schluessel, maennlich, weiblich) in enumerate(KLASSEN):
        k = daten.get(schluessel, {})
        a = aufstieg.get(schluessel, {})
        e = erschaffung.get(schluessel, {})
        computer = a.get("talente_computer", [])
        felder = {"hero_class": nr, "male_name": gd(maennlich or k["name"]), "female_name": gd(weiblich),
                  "spellcaster": gd(bool(k.get("magisch", False))),
                  "min_attributes": dictionary(k.get("mindestwerte_positiv", {})),
                  "max_negative_attributes": dictionary(k.get("mindestwerte_negativ", {})),
                  "skill_increases": k.get("steigerungsversuche_talente", 0),
                  "spell_increases": k.get("steigerungsversuche_zauber", 0),
                  "forbidden_items": int_array(verbote.get(schluessel, [])),
                  "start_skills": "Dictionary[String, int](%s)" % dictionary(talentstart.get(schluessel, {})),
                  "start_spells": "Dictionary[String, int](%s)" % dictionary(
                      {n: w for n, w in zauberstart.get(schluessel, {}).items() if isinstance(w, int)}),
                  "start_life": e.get("le", 0), "start_astral": e.get("ae", 0),
                  "height_range": "Vector2i(%d, %d)" % tuple(e.get("groesse", [0, 0])),
                  "weight_offset": e.get("gewicht_abzug", 0),
                  "start_money": "Array[Vector3i]([%s])" % ", ".join(
                      "Vector3i(%d, %d, %d)" % tuple(z) for z in e.get("startgeld", [])),
                  "creation_spells": int_array(z["index"] for z in gbspell.get(schluessel, [])
                                               if schluessel != "magier"),
                  "attribute_preference": string_array(a.get("vorzug_gut", [])),
                  "negative_preference": string_array(a.get("vorzug_schlecht", [])),
                  "mr_bonus": a.get("mr_zuschlag", 0),
                  "transferable_increases": a.get("umwandelbar", 0),
                  "auto_skills": string_array(talentnamen[t] for t, _ in computer),
                  "auto_skill_targets": int_array(ziel for _, ziel in computer),
                  "auto_spells": int_array(a.get("zauber_computer", []))}
        schreibe(CLASSES / ("%02d_%s.tres" % (nr, schluessel or "none")),
                 "res://characters/hero_class_data.gd", "HeroClassData", felder)
    return len(KLASSEN)


def magierschulen():
    schulen = lade("tools/daten/magieschulen.json")["schulen"]
    tabellen = lade("tools/daten/steigerung_tabellen.json")["magierschulen"]
    feldbereiche = lade("tools/daten/erschaffung_tabellen.json")["feldbereiche"]
    for nr, (name, zauber) in enumerate(schulen.items()):
        t = tabellen[name]
        felder = {"index": nr, "school_name": gd(name), "spell_range": "Vector2i(%d, %d)" % tuple(t["bereich"]),
                  "school_spells": int_array(z["index"] for z in zauber),
                  "school_bonus": int_array(z["bonus"] for z in zauber),
                  "auto_spells": int_array(t["zauber_computer"]),
                  "creation_field_range": "Vector2i(%d, %d)" % tuple(feldbereiche[nr])}
        schreibe(SCHOOLS / ("%d_%s.tres" % (nr, name)), "res://characters/magic_school_data.gd",
                 "MagicSchoolData", felder)
    return len(schulen)


def item_pfade():
    pfade = {}
    for datei in os.listdir(ITEMS):
        if datei.endswith(".tres"):
            pfade[int(datei[:3])] = "res://assets/nlt/items/" + datei
    return pfade


def geschlecht(wert):
    return 1 if wert == "weiblich" else 0


def stadt(subloc):
    name = None
    for basis, stadtname in STAEDTE:
        if subloc >= basis:
            name = stadtname
    return name


## Dateinamen der Gebaeude (Art/Datensatz -> „Name (Stadt)“), einmal aus den deutschen Daten geschrieben
## (--dateinamen-schreiben): Kartenszenen, Ereignisse und bau.py verweisen auf diese Pfade, sie muessen also fuer jede
## Fassung der Originaldaten gleich heissen (englisch hiesse „Liebliche Au“ sonst „Lovely Meadow“, LOKALISIERUNG.md 5g)
DATEINAMEN = Path(__file__).resolve().parent / "gebaeude_dateinamen.json"


def gebaeude_namen():
    """(Art, Datensatz) -> lesbarer Name fuer den Dateinamen, aus der Tabelle DATEINAMEN"""
    tabelle = json.loads(DATEINAMEN.read_text(encoding="utf-8"))
    return {(schluessel.split("/")[0], int(schluessel.split("/")[1])): name for schluessel, name in tabelle.items()}


def gebaeude_namen_aus_daten():
    """(Art, Datensatz) -> lesbarer Name, aus SUBLOCS.DAT und den LTX der Arten (nur mit deutschen Daten sinnvoll)"""
    ltx = {name: [nltext.decode(t) for t in nltext.split_strings(blob)[0]]
           for name, da, blob in nlt.read_container(quellen.STAR_DAT) if da and name.endswith(".LTX")}
    tempel = {}

    def sammle(knoten):
        if isinstance(knoten, dict):
            if "sublocs" in knoten and "name" in knoten and "Tempel" in str(knoten.get("art", "")):
                tempel.setdefault(knoten["sublocs"], knoten["name"].split("→")[0].strip())
            for wert in knoten.values():
                sammle(wert)
        elif isinstance(knoten, list):
            for wert in knoten:
                sammle(wert)

    sammle(lade("tools/daten/orte.json"))
    namen = {}
    for e in lade("tools/daten/sublocs.json")["eintraege"]:
        for art, (typ, datei) in GEBAEUDE_NAMEN.items():
            if e["gebaeudetyp_id"] != typ or e["subdatei_index"] is None or (art, e["subdatei_index"]) in namen:
                continue
            ort = stadt(e["index"])
            texte = ltx.get(datei, []) if datei else []
            if e.get("string_index") is not None and e["string_index"] < len(texte):
                name = texte[e["string_index"]]
                namen[(art, e["subdatei_index"])] = "%s (%s)" % (name, ort) if ort else name
            elif art == "temple" and ort:
                namen[(art, e["subdatei_index"])] = "%s (%s)" % (tempel.get(e["index"], "Tempel"), ort)
    # Satz 24 setzt der Markt fuer jeden Stand neu zusammen (HANDEL.md, Marktstaende)
    namen[("shop", 24)] = "Marktstand"
    return namen


def dateiname(index, name):
    if not name:
        return "%03d.tres" % index
    sauber = re.sub(r'[\\/:*?"<>|^\n\r]', "", name.replace("\n", " ")).strip()
    return "%03d - %s.tres" % (index, sauber)


def tempel_goetter():
    """TEMPLE.DAT-Nummer -> Gott 1-14 aus der Tabelle tempel_goetter (der erste Treffer gilt)"""
    daten, bereich = quellen.datenbereich()
    tabelle = bereich + quellen.tabelle("tempel_goetter")
    goetter = {}
    for gott in range(1, GOETTER + 1):
        liste = bereich + struct.unpack_from("<H", daten, tabelle + 4 * gott)[0]
        while daten[liste] != 0xFF:
            goetter.setdefault(daten[liste], gott)
            liste += 1
    return goetter


def gebaeude():
    items = item_pfade()
    namen = gebaeude_namen()
    goetter = tempel_goetter()
    arten = {
        "shop": ("laeden", "ShopData", lambda d: ({
            "kind": LADENARTEN[d["art"]], "assortment_threshold": d["sortiment_id"],
            "markup_percent": d["aufschlag_normalware_prozent"],
            "food_markup_percent": d["aufschlag_nahrung_prozent"]}, d["zusatz_item_ids"])),
        "inn": ("herbergen", "InnData", lambda d: ({
            "price_percent": d["preismodifikator_prozent"], "quality": d["qualitaet"],
            "room_chance_percent": d["zimmer_wahrscheinlichkeit_prozent"]}, [])),
        "tavern": ("tavernen", "TavernData", lambda d: ({
            "price_percent": d["preismodifikator_prozent"], "quality": d["qualitaet"],
            "travellers_percent": d["unbekannt"]}, [])),
        "healer": ("heiler", "HealerData", lambda d: ({
            "price_percent": d["preismodifikator_prozent"], "failure_percent": d["fehlschlag_prozent"],
            "cures_petrification": gd(d["versteinerung_heilen"])}, [])),
        "smith": ("schmiede", "SmithData", lambda d: ({
            "price_percent": d["preismodifikator_prozent"], "quality": d["qualitaet"]}, [])),
        "temple": ("tempel", "TempleData", lambda d: ({"god": goetter.get(d["index"], 1)}, [])),
        "brothel": ("bordelle", "BrothelData", lambda d: ({
            "regeneration_bonus": d["regenerationsmodifikator"],
            "price_percent": d["preismodifikator_prozent"]}, [])),
    }
    anzahl = 0
    for art, (liste, klasse, umsetzen) in arten.items():
        skript = "res://locations/buildings/%s_data.gd" % art
        for alt in (BUILDINGS / art).glob("*.tres"):
            alt.unlink()
        for d in lade("tools/daten/%s.json" % art)[liste]:
            werte, zusatz = umsetzen(d)
            felder = {"index": d["index"]}
            if "geschlecht" in d:
                felder["owner_gender"] = geschlecht(d["geschlecht"])
            felder.update(werte)
            vorhanden = [items[i] for i in zusatz if i in items]
            ext = []
            if vorhanden:
                # typisiertes Array[Item]: Godot schreibt den Typ als Verweis auf das Item-Skript
                ext = [("Script", "res://items/item.gd")] + [("Resource", p) for p in vorhanden]
                felder["extra_items"] = 'Array[ExtResource("2")]([%s])' % ", ".join(
                    'ExtResource("%d")' % (n + 3) for n in range(len(vorhanden)))
            schreibe(BUILDINGS / art / dateiname(d["index"], namen.get((art, d["index"]))), skript, klasse, felder, ext)
            anzahl += 1
    return anzahl


def main():
    if "--dateinamen-schreiben" in sys.argv:
        if quellen.SPRACHE != "de":
            sys.exit("Die Dateinamen kommen aus den deutschen Originaldaten (Fassung hier: %s)" % quellen.SPRACHE)
        namen = gebaeude_namen_aus_daten()
        DATEINAMEN.write_text(json.dumps({"%s/%d" % k: namen[k] for k in sorted(namen)}, ensure_ascii=False, indent=1)
                              + "\n", encoding="utf-8", newline="\n")
        print("geschrieben: %s (%d Namen)" % (DATEINAMEN.relative_to(Path(__file__).resolve().parents[1]), len(namen)))
        return
    print("Talente: %d, Heldenklassen: %d, Magierschulen: %d, Gebaeude: %d"
          % (talente(), klassen(), magierschulen(), gebaeude()))


if __name__ == "__main__":
    main()
