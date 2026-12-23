#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""items.py - Gegenstaende aus STAR.DAT als Godot-Ressourcen exportieren.

Liest ITEMS.DAT (Werte), ITEMS.LTX (Namen) und ITEMS.NVF (Icons) aus
STAR.DAT und schreibt fuer jeden Gegenstand eine .tres passend zu
godot/items/{item,armour,weapon,food,consumable}.gd, plus die
Icons benannt statt nummeriert (analog zu icons.py/chr.py).

ITEMS.DAT: 353 Eintraege a 14 Byte, siehe docs/formate/STAR_DAT_TABELLEN.md
Abschnitt 3. Byte 0-1 = Textur-Index in ITEMS.NVF, Byte 2 = Art-Bitfeld
(Ruestung/Waffe/benutzbar/Nahrung/stapelbar/Gift-Kraut-Trank/persoenlich/
kein "use Object"), Byte 3 = erweitertes Ausruestungssystem (Bitfeld),
Byte 4-5 je nach Art unterschiedlich belegt (siehe _ITEM_KLASSE), Byte 6-7
Gewicht, Byte 8-9 Preis, Byte 10 Preismodifikator/Anzeigeeinheit, Byte 11
Sortiment-ID, Byte 12 magisch, Byte 13 Genus.

ITEMS.LTX: 356 C-Strings. Index 0..352 = Gegenstaende 0..352 in exakt der
Reihenfolge von ITEMS.DAT (durch Vergleich mit den vom Nutzer identifizierten
Bildern 000.png=Schwert, 003.png=Messer, 007.png=Kriegsbeil verifiziert).
Index 353..355 sind zusaetzliche Sammelkauf-Texte ("200 Pfeile" usw.) ohne
eigenen ITEMS.DAT-Eintrag. Jeder Text kodiert Singular/Plural komprimiert;
der Singular ist immer teil[0]+teil[1] nach Split an ".", siehe
docs/formate/NLT_FORMATE_ERGAENZUNG.md Abschnitt 1.

Eintrag 0 ("Bloße Hand") ist der Platzhalter fuer einen leeren Inventarslot
(alle Felder 0) - bekommt eine Item-Ressource ohne Icon. Eintrag 352
("Dukaten", die Waehrung) ist reine 0xFF-Fuelldaten (jedes Feld auf dem
Maximalwert, siehe _lade_records) - bekommt ebenfalls nur eine schlichte
Item-Ressource, mit auf Standardwerte zurueckgesetzten Feldern statt der
bedeutungslosen Rohbytes.

Mehrere Gegenstaende koennen dieselbe Textur benutzen (z. B. alle Gifte
einer Kategorie ein Fläschchen-Icon). Die Icon-Datei wird nach dem ersten
(kleinsten Index) Gegenstand benannt, der die Textur benutzt; jede
Gegenstands-.tres verweist trotzdem auf die fuer ihre eigene Textur
richtige Datei.

Wo vorhanden, wird zusaetzlich der Benutzungstext aus USE.LTX eingetragen
(use_text_indices/use_texts) - siehe docs/formate/USE_LTX.md fuer die
Recherche und tools/daten/use_ltx_zuordnung.json fuer die
Zuordnung selbst (bewusst nur ein Teil der 353 Gegenstaende, mit
Konfidenzangabe je Eintrag - keine Vermutung wird stillschweigend als
sicher hingeschrieben).

Befehle
-------
    python tools/items.py export gamedata/DATA/STAR.DAT \\
           -o godot/assets/nlt/items
    python tools/items.py export gamedata/DATA/STAR.DAT \\
           -o godot/assets/nlt/items --nur 0 1 4 8
"""

import argparse
import json
import os
import shutil
import struct
import sys
from collections import defaultdict

HIER = os.path.dirname(os.path.abspath(__file__))
DATEN = os.path.join(os.path.dirname(HIER), "tools", "daten")
sys.path.insert(0, HIER)
import nlt
import nltext

ITEMS_REC_FMT = "<HBBBBHHBBBB"
ITEMS_REC_SIZE = struct.calcsize(ITEMS_REC_FMT)
ITEMS_REC_FELDER = ("textur_index", "art_bitfeld", "erweitertes_equipment",
                     "subtype", "table_index", "gewicht_unzen", "preis",
                     "preismodifikator", "sortiment_id", "magisch", "genus")

KEIN_ITEM_INDEX = 0     # "Bloße Hand" - Platzhalter fuer einen leeren Slot
DUKATEN_INDEX = 352     # Waehrung - ITEMS.DAT-Eintrag ist reine 0xFF-Fuelldaten
KEINE_TEXTUR = 0xFFFF

# Bitpositionen in art_bitfeld (ITEMS.DAT Byte 2).
BIT_RUESTUNG = 0x01
BIT_WAFFE = 0x02
BIT_BENUTZBAR = 0x04
BIT_NAHRUNG = 0x08
BIT_STAPELBAR = 0x10
BIT_GIFT = 0x20
BIT_PERSOENLICH = 0x40
BIT_KEIN_USE = 0x80

UNGUELTIGE_ZEICHEN = '<>:"/\\|?*'

# Klassenname -> Skriptpfad (godot/items/*.gd, siehe dort fuer die
# Feldbedeutung).
SKRIPT_PFAD = {
    "Item": "res://items/item.gd",
    "Armour": "res://items/armour.gd",
    "Weapon": "res://items/weapon.gd",
    "Food": "res://items/food.gd",
    "Consumable": "res://items/consumable.gd",
}


# ---------------------------------------------------------------------------
# ITEMS.DAT / ITEMS.LTX lesen
# ---------------------------------------------------------------------------

def lade_records(blob):
    """ITEMS.DAT -> Liste von Dicts, ein Eintrag je Gegenstand (Rohfelder,
    Index = Position)."""
    n = len(blob) // ITEMS_REC_SIZE
    out = []
    for i in range(n):
        werte = struct.unpack_from(ITEMS_REC_FMT, blob, i * ITEMS_REC_SIZE)
        out.append(dict(zip(ITEMS_REC_FELDER, werte)))
    return out


def singular(text):
    """Ein ITEMS.LTX-Text -> Grundform (Singular).

    Format: teil[0] + "." + teil[1] + "." + teil[-1] (bei zusammengesetzten
    Woertern/Faellen auch mit weiteren Punkten dazwischen) - der Singular
    ist unabhaengig davon immer teil[0] + teil[1].
    """
    teile = text.split(".")
    if len(teile) >= 2:
        return teile[0] + teile[1]
    return teile[0]


def plural(text):
    """Ein ITEMS.LTX-Text -> Pluralform: teil[0] + teil[2] ("Streit.axt.äxte" -> "Streitäxte",
    "Pfeil..e" -> "Pfeile"); ohne Pluralteil wie der Singular."""
    teile = text.split(".")
    if len(teile) >= 3:
        return teile[0] + teile[2]
    return singular(text)


def lade_namen(blob_ltx, anzahl, form=None):
    """Namen aller Gegenstaende (Singular); `form=plural` liefert die Pluralformen."""
    form = form or singular
    parts, _ = nltext.split_strings(blob_ltx)
    texte = [nltext.decode(p) for p in parts]
    if len(texte) < anzahl:
        raise ValueError("ITEMS.LTX hat weniger Texte (%d) als ITEMS.DAT "
                          "Eintraege (%d)" % (len(texte), anzahl))
    return [form(t) for t in texte[:anzahl]]


def lade_use_texte(blob_use_ltx):
    """USE.LTX -> Liste der 127 Rohtexte (mit %s/%d-Platzhaltern), Index =
    laufende Nummer wie in docs/formate/USE_LTX.md."""
    parts, _ = nltext.split_strings(blob_use_ltx)
    return [nltext.decode(p) for p in parts]


# Dokumente mit eigenem Text bzw. Bild (docs/regeln/USE_BEDINGUNGEN.md, Art 3): Seiten = USE.LTX-Nummern
# (jede Seite ein Meldungsfenster); Bilder sind ganze Bildschirme (AIF mit eingebautem Text), die das
# Original unveraendert zeigt (Magistratsdokument, Sumpfrantzen-Schriftrolle)
DOKUMENT_SEITEN = {297: [69], 314: [115, 116, 117, 118], 318: [72], 329: [94], 331: [96], 332: [97],
                   336: [98], 346: [121]}
DOKUMENT_BILDER = {319: "SCROLL2", 333: "SCROLL1"}
EXTRAKT_AIF = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                           "extracted", "STAR", "AIF")


# Eigene Gegenstaende des Ports (keine Originaldaten, Nummern ab 400) erzeugt dieses Werkzeug nicht: Sie liegen als
# Ressourcen im Repo unter godot/items/own/ (docs/regeln/GEGENSTAENDE.md, „Eigene Gegenstände“).


def lade_use_zuordnung():
    """Item-Index -> {'use_ltx': [Textindizes], ...}, siehe
    tools/daten/use_ltx_zuordnung.json und docs/formate/USE_LTX.md.
    Datei fehlt/leer -> leere Zuordnung, kein harter Fehler (die Recherche
    ist bewusst unvollstaendig, siehe dortige Konfidenzangaben)."""
    pfad = os.path.join(DATEN, "use_ltx_zuordnung.json")
    if not os.path.isfile(pfad):
        return {}
    with open(pfad, encoding="utf-8") as f:
        d = json.load(f)
    return {int(k): v for k, v in d.get("gegenstaende", {}).items()}


def dateiname(name):
    s = "".join("_" if c in UNGUELTIGE_ZEICHEN or ord(c) < 0x20 else c
                for c in name)
    return s.strip(" .")


def textur_zu_name(records, namen):
    """Textur-Index -> Name des ersten (kleinsten Index) Gegenstands, der
    diese Textur benutzt. Index 0 (Platzhalter) und Textur 0xFFFF (kein
    Icon) sind ausgeschlossen."""
    tex2items = defaultdict(list)
    for i, rec in enumerate(records):
        if i == KEIN_ITEM_INDEX or rec["textur_index"] == KEINE_TEXTUR:
            continue
        tex2items[rec["textur_index"]].append(i)
    return {tex: namen[min(idxs)] for tex, idxs in tex2items.items()}


# ---------------------------------------------------------------------------
# ITEMS.DAT-Felder -> Klasse + typisierte Werte
# ---------------------------------------------------------------------------

def klassifizieren(index, art_bitfeld):
    """Item-Index + art_bitfeld -> Klassenname (Item/Armour/Weapon/Food/
    Consumable). Die vier Bits fuer Ruestung/Waffe/Nahrung/Gift-Kraut-Trank
    schliessen sich in den echten Daten gegenseitig aus (an allen 353
    Eintraegen geprueft); "benutzbar", "stapelbar", "persoenlich" und
    "kein 'use Object'" sind dagegen reine Verhaltens-Flags auf jeder
    Klasse (siehe item.gd), keine eigenen Klassen."""
    if index == DUKATEN_INDEX:
        return "Item"      # 0xFF-Fuelldaten, siehe Modulkommentar
    if art_bitfeld & BIT_RUESTUNG:
        return "Armour"
    if art_bitfeld & BIT_WAFFE:
        return "Weapon"
    if art_bitfeld & BIT_NAHRUNG:
        return "Food"
    if art_bitfeld & BIT_GIFT:
        return "Consumable"
    return "Item"


def item_daten(index, rec, name, use_texte=None, use_zuordnung=None):
    """Ein ITEMS.DAT-Rohrecord -> Dict mit allen Feldern, wie sie die
    .tres am Ende braucht (schon inklusive der klassenspezifischen).

    use_texte/use_zuordnung: siehe lade_use_texte()/lade_use_zuordnung() -
    optional, ohne sie bleiben use_text_indices/use_texts leer."""
    klasse = klassifizieren(index, rec["art_bitfeld"])
    use_eintrag = (use_zuordnung or {}).get(index)
    if use_eintrag and use_texte:
        use_indizes = use_eintrag["use_ltx"]
        use_text_liste = [use_texte[i] for i in use_indizes]
    else:
        use_indizes, use_text_liste = [], []

    if index == DUKATEN_INDEX:
        # Reine 0xFF-Fuelldaten - kein Feld daraus ist sinnvoll, deshalb
        # alles auf Standardwerte statt aus den Rohbytes zu uebernehmen.
        d = {
            "kind": klasse, "index": index, "name": name,
            "gender": 2, "gewicht_unzen": 0, "preis": 0,
            "preismodifikator": 1, "sortiment_id": 0, "magisch": False,
            "usable": False, "stackable": False, "personal": False,
            "no_use_object": False, "use_effect_index": 0,
            "erweitertes_equipment": 0,
            "use_text_indices": [], "use_texts": [], "document_pages": [], "document_image": "",
            "note": ("Zahlungsmittel - der ITEMS.DAT-Eintrag besteht nur "
                     "aus 0xFF-Fuellbytes, alle Felder deshalb auf "
                     "Standardwerte gesetzt statt aus den Rohdaten "
                     "uebernommen."),
        }
        return d

    art = rec["art_bitfeld"]
    d = {
        "kind": klasse, "index": index, "name": name,
        "gender": rec["genus"],
        "gewicht_unzen": rec["gewicht_unzen"],
        "preis": rec["preis"],
        "preismodifikator": rec["preismodifikator"] or 1,
        "sortiment_id": rec["sortiment_id"],
        "magisch": bool(rec["magisch"]),
        "usable": bool(art & BIT_BENUTZBAR),
        "stackable": bool(art & BIT_STAPELBAR),
        "personal": bool(art & BIT_PERSOENLICH),
        "no_use_object": bool(art & BIT_KEIN_USE),
        "use_effect_index": rec["table_index"] if art & BIT_BENUTZBAR else 0,
        "erweitertes_equipment": rec["erweitertes_equipment"],
        "use_text_indices": use_indizes,
        "use_texts": use_text_liste,
        "document_pages": [use_texte[i].replace("^", "\u00a0").replace("\r", " ") for i in DOKUMENT_SEITEN.get(index, [])]
                          if use_texte else [],
        "document_image": DOKUMENT_BILDER.get(index, ""),
        "note": "",
    }
    if index == KEIN_ITEM_INDEX:
        d["note"] = "Platzhalter fuer einen leeren Inventar-/Ausruestungsslot."

    if klasse == "Armour":
        d["armour_type"] = rec["subtype"]
        d["armour_table_index"] = rec["table_index"]
        t = _RUEST_TAB.get(rec["table_index"], {})
        d["protection"] = t.get("protection", 0)
        d["encumbrance"] = t.get("encumbrance", 0)
    elif klasse == "Weapon":
        d["weapon_skill"] = rec["subtype"]
        d["weapon_table_index"] = rec["table_index"]
        t = _WAFFEN_TAB.get(rec["table_index"], {})
        d["damage_dice_w6"] = t.get("damage_dice_w6", 0)
        d["damage_bonus"] = t.get("damage_bonus", 0)
        d["kk_threshold"] = t.get("kk_threshold", 0)
        d["break_factor"] = t.get("break_factor", 0)
        d["attack_mod"] = t.get("attack_mod", 0)
        d["parry_mod"] = t.get("parry_mod", 0)
        d["weapon_category"] = t.get("category", 0)
        fern = _FERNKAMPF.get(index)
        d["range_bonus"] = fern["schaden_je_stufe"] if fern else []
        d["range_test_base"] = fern["probenbasis"] if fern else 0
    elif klasse == "Food":
        d["satiates"] = rec["subtype"]
        d["effectiveness_percent"] = rec["table_index"]
    elif klasse == "Consumable":
        d["consumable_kind"] = rec["subtype"]
    return d


# ---------------------------------------------------------------------------
# Godot-Ressourcen schreiben
# ---------------------------------------------------------------------------

def res_pfad(out_dir, name):
    """Dateisystempfad unter godot/ -> res://-Pfad fuer ein ext_resource."""
    normiert = out_dir.replace("\\", "/").rstrip("/")
    marke = "godot/"
    i = normiert.rfind(marke)
    rel = normiert[i + len(marke):] if i != -1 else normiert.lstrip("/")
    return "res://%s/%s" % (rel, name)


def _gd_string(s):
    """GDScript-Zeichenkette; Zeilenenden als Escape, sonst macht Godot beim Lesen aus CR LF."""
    s = s.replace('\\', '\\\\').replace('"', '\\"')
    s = s.replace('\r', '\\r').replace('\n', '\\n')
    return '"%s"' % s


def _gd_int_array(werte):
    return "PackedInt32Array(%s)" % ", ".join(str(w) for w in werte)


def _gd_string_array(werte):
    return "PackedStringArray(%s)" % ", ".join(_gd_string(w) for w in werte)


def schreibe_item_tres(pfad, d, icon_res, dokument_res=None):
    skript = SKRIPT_PFAD[d["kind"]]
    lade_schritte = 2
    zeilen_ext = ['[ext_resource type="Script" path="%s" id="1_skript"]' % skript]
    icon_id = None
    if icon_res:
        icon_id = "2_icon"
        zeilen_ext.append('[ext_resource type="Texture2D" path="%s" id="%s"]'
                           % (icon_res, icon_id))
        lade_schritte += 1
    if dokument_res:
        zeilen_ext.append('[ext_resource type="Texture2D" path="%s" id="3_dokument"]' % dokument_res)
        lade_schritte += 1

    zeilen = ['[gd_resource type="Resource" script_class="%s" load_steps=%d '
              'format=3]' % (d["kind"], lade_schritte), ""]
    zeilen += zeilen_ext
    zeilen += ["", "[resource]", 'script = ExtResource("1_skript")']

    def p(feld, wert):
        zeilen.append("%s = %s" % (feld, wert))

    p("item_index", d["index"])
    p("item_name", _gd_string(d["name"]))
    p("item_name_plural", _gd_string(d["plural"]))
    if icon_id:
        p("icon", 'ExtResource("%s")' % icon_id)
    p("gender", d["gender"])
    p("weight_ounces", d["gewicht_unzen"])
    p("price", d["preis"])
    p("price_unit", d["preismodifikator"])
    p("shop_category", d["sortiment_id"])
    p("magic", "true" if d["magisch"] else "false")
    p("usable", "true" if d["usable"] else "false")
    p("stackable", "true" if d["stackable"] else "false")
    p("personal", "true" if d["personal"] else "false")
    p("no_use_object", "true" if d["no_use_object"] else "false")
    p("use_effect_index", d["use_effect_index"])
    p("extended_slots", d["erweitertes_equipment"])
    if d["use_text_indices"]:
        p("use_text_indices", _gd_int_array(d["use_text_indices"]))
        p("use_texts", _gd_string_array(d["use_texts"]))
    if d.get("document_pages"):
        p("document_pages", _gd_string_array(d["document_pages"]))
    if dokument_res:
        p("document_image", 'ExtResource("3_dokument")')
    if d["note"]:
        p("note", _gd_string(d["note"]))

    if d["kind"] == "Armour":
        p("armour_type", d["armour_type"])
        p("armour_table_index", d["armour_table_index"])
        p("protection", d["protection"])
        p("encumbrance", d["encumbrance"])
    elif d["kind"] == "Weapon":
        p("weapon_skill", d["weapon_skill"])
        p("weapon_table_index", d["weapon_table_index"])
        p("damage_dice_w6", d["damage_dice_w6"])
        p("damage_bonus", d["damage_bonus"])
        p("kk_threshold", d["kk_threshold"])
        p("break_factor", d["break_factor"])
        p("break_counter", d["break_factor"])
        p("attack_mod", d["attack_mod"])
        p("parry_mod", d["parry_mod"])
        p("weapon_category", d["weapon_category"])
        if d["range_bonus"]:
            p("range_bonus", _gd_int_array(d["range_bonus"]))
            p("range_test_base", d["range_test_base"])
    elif d["kind"] == "Food":
        p("satiates", d["satiates"])
        p("effectiveness_percent", d["effectiveness_percent"])
    elif d["kind"] == "Consumable":
        p("kind", d["consumable_kind"])

    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen) + "\n")


# ---------------------------------------------------------------------------
# Befehl
# ---------------------------------------------------------------------------

def _lade_kampftabellen():
    """Waffen-/Ruestungstabelle des Originals (tools/daten/*.json).
    Fehlt die Datei, bleiben die aufgeloesten Kampfwerte 0."""
    import json, os
    basis = os.path.join(os.path.dirname(__file__), "..", "tools", "daten")
    def lade(name):
        pfad = os.path.join(basis, name)
        if not os.path.exists(pfad):
            return {}
        eintr = json.load(open(pfad, encoding="utf-8"))["eintraege"]
        return {e["index"]: e for e in eintr}
    return lade("waffentabelle.json"), lade("ruestungstabelle.json")


_WAFFEN_TAB, _RUEST_TAB = _lade_kampftabellen()


def _lade_fernkampf():
    """Gegenstandsindex -> Fernkampfzeile (Schaden je Entfernungsstufe, Probenbasis) aus
    tools/daten/item_kampf.json (KAMPF.md 15.2)."""
    import json, os
    pfad = os.path.join(os.path.dirname(__file__), "..", "tools", "daten", "item_kampf.json")
    if not os.path.exists(pfad):
        return {}
    out = {}
    for g in json.load(open(pfad, encoding="utf-8"))["gegenstaende"]:
        fern = (g.get("waffe") or {}).get("fernkampf")
        if fern:
            out[g["index"]] = fern
    return out


_FERNKAMPF = _lade_fernkampf()


def _lade(star_pfad):
    recs = {n: b for n, _, b in nlt.read_container(star_pfad)}
    for datei in ("ITEMS.DAT", "ITEMS.LTX"):
        if datei not in recs:
            raise SystemExit("'%s' nicht in %s gefunden." % (datei, star_pfad))
    records = lade_records(recs["ITEMS.DAT"])
    namen = lade_namen(recs["ITEMS.LTX"], len(records))
    use_texte = lade_use_texte(recs["USE.LTX"]) if "USE.LTX" in recs else None
    return recs, records, namen, use_texte


## Dateinamen der Gegenstände und Icons („NNN - Name“), einmal aus den deutschen Daten geschrieben (Befehl
## dateinamen): Kartenszenen (Truhen, Behälter), Ereignisse und Werkzeuge verweisen auf diese Pfade, sie müssen also
## für jede Fassung der Originaldaten gleich heißen (englisch hieße „Stiefel“ sonst „shoes“, LOKALISIERUNG.md 5g).
## Der angezeigte Name in der Ressource kommt weiter aus den Daten
DATEINAMEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "item_dateinamen.json")


def lade_dateinamen():
    with open(DATEINAMEN, encoding="utf-8") as f:
        d = json.load(f)
    return ({int(k): v for k, v in d["gegenstaende"].items()}, {int(k): v for k, v in d["icons"].items()})


def cmd_dateinamen(a):
    _recs, records, namen, _use = _lade(a.star)
    tex_name = textur_zu_name(records, namen)
    with open(DATEINAMEN, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"gegenstaende": {str(i): n for i, n in enumerate(namen)},
                   "icons": {str(t): n for t, n in sorted(tex_name.items())}}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("geschrieben: %s (%d Gegenstände, %d Icons)" % (DATEINAMEN, len(namen), len(tex_name)))


def _woerter(namen, plurale, use_texte, sprache):
    """Wortersetzungen der Texttabelle (tools/textwoerter.py) in Namen und Texten, nicht in den Dateinamen"""
    import textwoerter
    return (textwoerter.ersetze_liste(namen, sprache), textwoerter.ersetze_liste(plurale, sprache),
            textwoerter.ersetze_liste(use_texte, sprache) if use_texte is not None else None)


def cmd_export(a):
    import quellen
    recs, records, namen, use_texte = _lade(a.star)
    use_zuordnung = lade_use_zuordnung()
    datei_namen, tex_name = lade_dateinamen()
    plurale = lade_namen(recs["ITEMS.LTX"], len(records), plural)
    namen, plurale, use_texte = _woerter(namen, plurale, use_texte, quellen.SPRACHE)

    if a.datei not in recs:
        raise SystemExit("'%s' nicht in %s gefunden." % (a.datei, a.star))
    info = nlt.parse_nvf(recs[a.datei])

    os.makedirs(a.out, exist_ok=True)
    ziel_indizes = range(len(records)) if a.nur is None else \
        [i for i in a.nur if i < len(records)]

    # Icons: nur die Texturen schreiben, die von den Zielgegenstaenden
    # tatsaechlich gebraucht werden.
    gebrauchte_texturen = {records[i]["textur_index"] for i in ziel_indizes
                            if i != KEIN_ITEM_INDEX
                            and records[i]["textur_index"] != KEINE_TEXTUR}
    icon_datei = {}
    for tex in sorted(gebrauchte_texturen):
        if tex >= len(info["frames"]):
            print("  ! Textur %d liegt ausserhalb von %s (%d Frames) - "
                  "uebersprungen" % (tex, a.datei, len(info["frames"])),
                  file=sys.stderr)
            continue
        fn = "%03d - %s.png" % (tex, dateiname(tex_name[tex]))
        icon_datei[tex] = fn
        w, h, px = info["frames"][tex]
        nlt.save_png(os.path.join(a.out, fn), w, h, px, info["palette"],
                     transparent0=True)
        print("geschrieben:", os.path.join(a.out, fn))

    for i in ziel_indizes:
        rec = records[i]
        d = item_daten(i, rec, namen[i], use_texte, use_zuordnung)
        d["plural"] = plurale[i]
        icon_res = None
        if i != KEIN_ITEM_INDEX and rec["textur_index"] in icon_datei:
            icon_res = res_pfad(a.out, icon_datei[rec["textur_index"]])
        tres_fn = "%03d - %s.tres" % (i, dateiname(datei_namen[i]))
        tres_pfad = os.path.join(a.out, tres_fn)
        dokument_res = None
        if d.get("document_image"):
            quelle = os.path.join(EXTRAKT_AIF, d["document_image"] + ".png")
            if os.path.exists(quelle):
                ziel = os.path.join(a.out, "documents", d["document_image"] + ".png")
                os.makedirs(os.path.dirname(ziel), exist_ok=True)
                shutil.copyfile(quelle, ziel)
                dokument_res = res_pfad(a.out, "documents/" + d["document_image"] + ".png")
            else:
                print("  ! %s fehlt (erst nlt.py unpack)" % quelle, file=sys.stderr)
        schreibe_item_tres(tres_pfad, d, icon_res, dokument_res)
        print("geschrieben:", tres_pfad)
    if a.nur is None:
        schreibe_sprachtexte(a.out)


## Texte der Gegenstände in jeder weiteren Fassung (beide Sprachen beim Spieler, LOKALISIERUNG.md 5j):
## texts_<sprache>.json {Index: {name, plural, use_texts, document_pages}}; Database legt sie zur Sprache der
## Oberfläche über die Ressourcen. Ohne weitere Fassung werden alte Tabellen entfernt
def schreibe_sprachtexte(out):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import glob
    import quellen
    for alt in glob.glob(os.path.join(out, "texts_*.json")):
        os.remove(alt)
    use_zuordnung = lade_use_zuordnung()
    for q in quellen.weitere_fassungen():
        recs, records, namen, use_texte = _lade(str(q.datei("STAR.DAT")))
        plurale = lade_namen(recs["ITEMS.LTX"], len(records), plural)
        namen, plurale, use_texte = _woerter(namen, plurale, use_texte, q.sprache)
        tabelle = {}
        for i, rec in enumerate(records):
            d = item_daten(i, rec, namen[i], use_texte, use_zuordnung)
            tabelle[str(i)] = {"name": d["name"], "plural": plurale[i], "use_texts": d.get("use_texts", []),
                               "document_pages": d.get("document_pages", [])}
        ziel = os.path.join(out, "texts_%s.json" % q.sprache)
        with open(ziel, "w", encoding="utf-8", newline="\n") as f:
            json.dump(tabelle, f, ensure_ascii=False, indent=0)
        print("geschrieben:", ziel)


def main():
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    unter = ap.add_subparsers(dest="befehl", required=True)

    p = unter.add_parser("export", help="Icons + .tres nach Godot exportieren")
    p.add_argument("star", help="Pfad zu STAR.DAT")
    p.add_argument("-o", "--out", required=True)
    p.add_argument("--datei", default="ITEMS.NVF",
                   help="Eintragsname im Container (Standard: ITEMS.NVF)")
    p.add_argument("--nur", type=int, nargs="*", default=None,
                   help="nur diese Item-Indizes exportieren (sonst alle)")
    p.set_defaults(func=cmd_export)

    p = unter.add_parser("dateinamen", help="Tabelle der Dateinamen tools/item_dateinamen.json aus deutschen Daten")
    p.add_argument("star", help="Pfad zu STAR.DAT (deutsche Fassung)")
    p.set_defaults(func=cmd_dateinamen)

    a = ap.parse_args()
    a.func(a)


if __name__ == "__main__":
    main()
