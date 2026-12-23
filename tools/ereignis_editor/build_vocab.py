#!/usr/bin/env python3
"""Erzeugt die DSA-Wortlisten (vocab/dsa/*.json) für den Ereignis-Editor.

Quelle sind die DSA-Referenzdaten in docs/charaktere/daten,
tools/daten/items.json und tools/daten/krankheiten.json.
Die Mireth-Wortlisten erzeugt build_vocab_mireth.py. Die erzeugten Dateien sind danach die
Arbeitsgrundlage und dürfen von Hand angepasst werden – deshalb
überschreibt das Skript vorhandene Dateien nur mit --force.

  python tools/ereignis_editor/build_vocab.py [--force]
"""

import argparse
import json
import re
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parents[2]
ZIEL = Path(__file__).resolve().parent / "vocab" / "dsa"

# Die Quelldaten sind ohne Umlaute transkribiert; für die Anzeige zurückwandeln.
UMLAUTE = {
    "Aexte": "Äxte", "Zweihaender": "Zweihänder", "Koerperbeherrschung": "Körperbeherrschung",
    "Betoeren": "Betören", "Luegen": "Lügen", "Schaetzen": "Schätzen", "Faehrtensuchen": "Fährtensuchen",
    "Goetter/Kulte": "Götter/Kulte", "Schloesser knacken": "Schlösser knacken", "Sinnesschaerfe": "Sinnesschärfe",
    "Boeser Blick": "Böser Blick", "Grosse Gier": "Große Gier", "Grosse Verwirrung": "Große Verwirrung",
    "Kraehenruf": "Krähenruf", "Ueber Eis": "Über Eis", "Ruhe Koerper": "Ruhe Körper",
    "Analues": "Analüs", "Paralue": "Paralü", "Sturmgebruell": "Sturmgebrüll",
    "Daemonologie": "Dämonologie", "Verstaendigung": "Verständigung", "Veraenderung": "Veränderung",
    "Koerper": "Körper",
}

SKILL_CATEGORIES = {"Kampf": ("combat", "Kampf"), "Koerper": ("body", "Körper"), "Gesellschaft": ("social", "Gesellschaft"),
                    "Natur": ("nature", "Natur"), "Wissen": ("knowledge", "Wissen"), "Handwerk": ("craft", "Handwerk"),
                    "Intuition": ("intuition", "Intuition")}

NEGATIVE_IDS = {"AG": "superstition", "HA": "acrophobia", "RA": "claustrophobia", "GG": "avarice",
                "TA": "necrophobia", "NG": "curiosity", "JZ": "temper"}
UMLAUTE_NEG = {"Hoehenangst": "Höhenangst", "Jaehzorn": "Jähzorn", "Dumpfschaedel": "Dumpfschädel",
               "Frostschaeden": "Frostschäden"}

ATTRIBUTE_IDS = {"MU": "courage", "KL": "cleverness", "CH": "charisma", "FF": "dexterity",
                 "GE": "agility", "IN": "intuition", "KK": "strength"}

ARMOR_SUBTYPES = {0: ("head", "Kopf"), 1: ("limbs", "Arm-/Beinschutz"), 5: ("legs", "Beine"),
                  9: ("shield", "Schild"), 10: ("body", "Körper"), 14: ("feet", "Füße")}

WEAPON_SUBTYPES = {"Schwerter": ("swords", "Schwerter"), "Hiebwaffen": ("blunt", "Hiebwaffen"),
                   "Stichwaffen": ("daggers", "Stichwaffen"), "Speere": ("spears", "Speere/Stäbe"),
                   "Aexte": ("axes", "Äxte"), "Zweihaender": ("two_handed", "Zweihänder"),
                   "Schusswaffen": ("bows", "Schusswaffen"), "Wurfwaffen": ("thrown", "Wurfwaffen"),
                   "keines": ("ammunition", "Munition")}

ITEM_TYPES = [
    ("weapon", "Waffe"), ("armor", "Rüstung"), ("herb", "Kraut"), ("potion", "Trank/Elixier"),
    ("poison", "Gift"), ("alchemy", "Alchemie"), ("food", "Nahrung"), ("drink", "Getränk"),
    ("tool", "Werkzeug/Ausrüstung"), ("light", "Licht"), ("instrument", "Instrument"),
    ("jewelry", "Schmuck/Amulett"), ("key", "Schlüssel"), ("document", "Schrift/Dokument"),
    ("recipe", "Rezept"), ("money", "Geld"), ("misc", "Sonstiges"),
]

TOOLS = {"Wurfhaken", "Brecheisen", "Hammer", "Angelhaken", "Strickleiter", "Dietriche", "Schaufel", "Hacke",
         "Netz", "Seil", "Decke", "Schlafsack", "Kupferkessel", "Alchimieset", "Essbesteck", "Essgeschirr",
         "Glasflasche", "Bronzeflasche", "Trinkhorn", "Messingspiegel", "Wagenschmiere", "Kurbel", "Holzkohle",
         "Kletterhaken", "Zunderkästchen", "Schleifstein", "Schreibzeug"}
JEWELRY_WORDS = ("schmuck", "amulett", "ring", "stirnreif", "armreif", "brosche", "edelstein", "stirnband",
                 "statuette", "kette", "medaillon")
DRINKS = {"Bier", "Wasserschlauch", "Weinflasche", "Schnapsflasche", "Wasserschlauch (magisch)", "Wein"}
ALCHEMY = {"Expurgicum", "Vomicum", "Miasthmaticum", "Hylailer Feuer", "Feuerpulver", "Klare Flüssigkeit", "Phiole"}
POISON_EXTRA = {"Goldleim", "Kukris", "Bannstaub"}


def item_typ(it):
    name, bits = it["name"], it["art_bitfeld"]
    low = name.lower()
    if bits == 255:
        return "money", None
    if bits & 2:
        return "weapon", WEAPON_SUBTYPES.get(it.get("kampftalent", ""), (None,))[0]
    if bits & 1:
        return "armor", ARMOR_SUBTYPES.get(it.get("ruestungsart_id"), (None,))[0]
    if bits & 32:
        if bits & 16:
            return "herb", None
        if ("gift" in low and name != "Gegengift") or name in POISON_EXTRA:
            return "poison", None
        if name in ALCHEMY:
            return "alchemy", None
        return "potion", None
    if bits & 8:
        return ("drink" if name in DRINKS else "food"), None
    if "schlüssel" in low:
        return "key", None
    if low.startswith("rezept"):
        return "recipe", None
    if name in ALCHEMY:
        return "alchemy", None
    if name in ("Fackel", "Laterne", "Öl") or low.startswith("leuchtstab"):
        return "light", None
    if name in ("Harfe", "Flöte", "Laute"):
        return "instrument", None
    if name == "Heidekraut":
        return "herb", None
    if any(w in low for w in ("buch", "dokument", "pergament", "liste", "schein", "lobpreisungen")):
        return "document", None
    if name in TOOLS:
        return "tool", None
    if any(w in low for w in JEWELRY_WORDS):
        return "jewelry", None
    return "misc", None


# Waffengruppen (eigene, sprechende Einteilung; unabhängig von den DSA-Kampftalenten)
GROUPS = [
    ("sword", "Schwerter & Säbel"), ("axe", "Äxte & Beile"), ("dagger", "Dolche & Messer"),
    ("blunt", "Keulen, Kolben & Hämmer"), ("polearm", "Speere & Stangenwaffen"), ("staff", "Stäbe"),
    ("whip", "Peitschen"), ("farm_tool", "Bauernwerkzeug"), ("bow", "Bögen"), ("crossbow", "Armbrüste"),
    ("thrown", "Wurfwaffen"), ("ammunition", "Munition"),
    ("edged", "schneidend (hat eine Klinge)"), ("ranged", "Fernkampf"), ("two_handed", "zweihändig"),
]
G = {
    "sword": [1, 199, 340, 235, 255, 6, 160, 3, 172, 67, 68, 117, 112, 118, 119, 274, 113, 158, 18, 178, 349, 111, 114, 348],
    "axe": [8, 135, 11, 103, 134, 136, 159, 276, 16, 33, 258, 137],
    "dagger": [4, 14, 110, 21, 107, 108, 109, 139, 179, 193, 200, 224, 98, 218],
    "blunt": [2, 20, 66, 298, 214, 101, 104, 106, 115, 116, 277, 138],
    "polearm": [5, 216, 44, 102, 103, 105, 284],
    "staff": [69, 133, 140, 105],
    "whip": [71],
    "farm_tool": [99, 161, 100, 104],
    "bow": [9, 19, 256, 317],
    "crossbow": [12, 257],
    "thrown": [16, 17, 33, 258, 98, 218, 137, 284],
    "ammunition": [10, 13],
    "two_handed": [11, 18, 178, 349, 111, 113, 158, 114, 348, 103, 100, 105, 106, 116, 277],
}
EDGED = {"sword", "axe", "dagger", "farm_tool"}
EDGED_EXTRA = {17, 103, 105}      # Wurfstern, Hellebarde, Zweililien
NOT_EDGED = {104}                  # Dreschflegel

# Kampfwerte als eigene Probenart (statt Waffentalenten)
MELEE = [("unarmed", "Waffenlos", 0), ("blunt", "Hiebwaffen", 1), ("daggers", "Stichwaffen", 2), ("swords", "Schwerter", 3),
         ("axes", "Äxte", 4), ("spears", "Speere", 5), ("two_handed", "Zweihänder", 6)]
RANGED = [("bows", "Schusswaffen", 7), ("thrown", "Wurfwaffen", 8)]


def gruppen(item_id):
    gs = [g for g, ids in G.items() if item_id in ids]
    if ((set(gs) & EDGED) or item_id in EDGED_EXTRA) and item_id not in NOT_EDGED:
        gs.append("edged")
    if set(gs) & {"bow", "crossbow", "thrown"}:
        gs.append("ranged")
    return gs


# Krankheiten (Index 1-7, KRANKHEITEN.md) und Gifte (Heldenplätze 1-9) mit sprechenden IDs
KRANK_IDS = {1: "wound_fever", 2: "numbskull", 3: "blue_cough", 4: "paralysis", 5: "battlefield_fever", 6: "frostbite", 7: "rabies"}
GIFTE = [("shurin_poison", "Shurinknollengift"), ("arax_poison", "Araxgift"), ("fear_poison", "Angstgift"),
         ("sleep_poison", "Schlafgift"), ("gold_glue", "Goldleim"), ("toadstool_poison", "Krötenschemelgift"),
         ("lotus_poison", "Lotosgift"), ("kukris", "Kukris"), ("bane_dust", "Bannstaub")]


def lade(pfad):
    with open(WURZEL / pfad, encoding="utf-8") as f:
        return json.load(f)


def schreibe(name, daten, force):
    pfad = ZIEL / name
    if pfad.exists() and not force:
        print(f"übersprungen (existiert, --force zum Überschreiben): {pfad.name}")
        return
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(daten, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"geschrieben: {pfad.name}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    ZIEL.mkdir(exist_ok=True)
    quelle = "Erzeugt von build_vocab.py aus den DSA-Referenzdaten; danach frei anpassbar."

    eig = lade("tools/daten/eigenschaften.json")
    schreibe("attributes.json", {"_source": quelle, "attributes": [
        {"id": ATTRIBUTE_IDS[e["code"]], "code": e["code"], "name": e["name"]} for e in eig["positiv"]]}, args.force)

    schreibe("negative.json", {"_source": quelle + " Reihenfolge wie in der Engine (Index 7–13).", "negative": [
        {"id": NEGATIVE_IDS[e["code"]], "code": e["code"], "name": UMLAUTE_NEG.get(e["name"], e["name"])} for e in eig["negativ"]]}, args.force)

    tal = lade("tools/daten/talente.json")
    schreibe("skills.json", {"_source": quelle,
        "skill_categories": [{"id": v[0], "name": v[1]} for v in SKILL_CATEGORIES.values()],
        "skills": [{"id": t["engine_index"], "name": UMLAUTE.get(t["name"], t["name"]),
                    "category": SKILL_CATEGORIES[t["kategorie"]][0],
                    "check": [ATTRIBUTE_IDS[c] for c in t["probe"]] if t["probe"] else None}
                   for t in tal["talente"]]}, args.force)

    zau = lade("tools/daten/zauber.json")
    felder = []
    for z in zau["zauber"]:
        if z["feld"] not in felder:
            felder.append(z["feld"])
    schreibe("spells.json", {"_source": quelle,
        "spell_categories": [{"id": f.lower(), "name": UMLAUTE.get(f, f)} for f in felder],
        "spells": [{"id": z["index"], "name": UMLAUTE.get(z["name"], z["name"]), "category": z["feld"].lower(),
                    "check": [ATTRIBUTE_IDS[c] for c in z["probe"]] if z.get("probe") else None}
                   for z in zau["zauber"]]}, args.force)

    items = lade("tools/daten/items.json")["gegenstaende"]
    liste = []
    for it in items:
        if it["index"] == 0:
            continue  # "Bloße Hand" ist kein echtes Item
        typ, sub = item_typ(it)
        eintrag = {"id": it["index"], "name": it["name"], "type": typ}
        if sub:
            eintrag["subtype"] = sub
        if gruppen(it["index"]):
            eintrag["groups"] = gruppen(it["index"])
        liste.append(eintrag)
    schreibe("items.json", {"_source": quelle + " Typen teils per Namensliste zugeordnet – bitte kuratieren.",
        "item_types": [{"id": t, "name": n, "subtypes": (
            [{"id": s[0], "name": s[1]} for s in WEAPON_SUBTYPES.values()] if t == "weapon" else
            [{"id": s[0], "name": s[1]} for s in ARMOR_SUBTYPES.values()] if t == "armor" else [])}
            for t, n in ITEM_TYPES],
        "item_groups": [{"id": a, "name": b} for a, b in GROUPS],
        "items": liste}, args.force)

    # Eigene Gegenstände im DSA-Modus werden im Editor angelegt – nie überschreiben
    schreibe("items_custom.json", {"_source": "Eigene Gegenstände im DSA-Modus (nicht aus dem Original). Werden im Editor angelegt; IDs ab 1000.",
        "custom_items": []}, False)

    combat = [{"id": "at_equipped", "name": "Attacke (ausgerüstete Waffe)", "equipped": True},
              {"id": "pa_equipped", "name": "Parade (ausgerüstete Waffe)", "equipped": True}]
    for key, name, talent in MELEE:
        combat += [{"id": f"at_{key}", "name": f"Attacke: {name}", "talent": talent},
                   {"id": f"pa_{key}", "name": f"Parade: {name}", "talent": talent}]
    for key, name, talent in RANGED:
        combat.append({"id": f"at_{key}", "name": f"Fernkampf: {name}", "talent": talent})
    schreibe("combat.json", {"_source": "Kampfwerte statt Waffentalente als Probe. 'talent' = DSA-Kampftalent (engine_index) zur Umrechnung.",
        "combat": combat}, args.force)

    schreibe("world.json", {"_source": "Kontextwerte des Originals (RAST_UND_ZEIT.md, REISE.md, KRANKHEITEN.md).",
        "time_of_day": [{"id": "night", "name": "Nacht (22–6 Uhr)"}, {"id": "morning", "name": "Morgen (6–10 Uhr)"},
                        {"id": "noon", "name": "Mittag (10–14 Uhr)"}, {"id": "afternoon", "name": "Nachmittag (14–18 Uhr)"},
                        {"id": "evening", "name": "Abend (18–22 Uhr)"}],
        "season": [{"id": "winter", "name": "Winter (Firun, Tsa, Phex)"}, {"id": "spring", "name": "Frühling (Peraine, Ingerimm, Rahja)"},
                   {"id": "summer", "name": "Sommer (Praios, Rondra, Efferd)"}, {"id": "autumn", "name": "Herbst (Travia, Boron, Hesinde)"}],
        "weather": [{"id": "w0", "name": "Wetterstufe 0 (schön)"}, {"id": "w1", "name": "Wetterstufe 1"}, {"id": "w2", "name": "Wetterstufe 2"},
                    {"id": "w3", "name": "Wetterstufe 3 (Regen)"}, {"id": "w4", "name": "Wetterstufe 4 (Unwetter)"}],
        "landscape": [{"id": i, "name": n} for i, n in [
            ("steppe", "Steppe"), ("forest", "Wald"), ("river_meadow", "Flussaue"), ("swamp", "Sumpf"), ("mountains", "Gebirge"),
            ("mountain_valley", "Bergtal"), ("water_boat", "Wasser (Boot)"), ("water_ferry", "Wasser (Fähre)")]],
        "month": [{"id": i + 1, "name": n} for i, n in enumerate(
            ["Praios", "Rondra", "Efferd", "Travia", "Boron", "Hesinde", "Firun", "Tsa", "Phex", "Peraine", "Ingerimm", "Rahja"])],
        "gods": [{"id": i + 1, "name": n} for i, n in enumerate(
            ["Praios", "Rondra", "Efferd", "Travia", "Boron", "Hesinde", "Firun", "Tsa", "Phex", "Peraine", "Ingerimm", "Rahja",
             "Swafnir", "Ifirn"])],
        "locations": [{"id": k, "name": n} for k, n in [
            ("KVIRASIM", "Kvirasim"), ("GASHOK", "Gashok"), ("LOWANGEN", "Lowangen"), ("TIEFHUS", "Tiefhusen"), ("TJOLMAR", "Tjolmar"),
            ("FINSTER", "Finsterkoppen"), ("NATURE", "Sümpfe"), ("PHEXTEMP", "Phex-Tempel"),
            ("BINGE2", "Binge 2"), ("BINGE3", "Binge 3"), ("BINGE4", "Binge 4"), ("BINGE5", "Binge 5"), ("BINGE6", "Binge 6"),
            ("BINGE7", "Binge 7"), ("BLUT1", "Blutzinnen 1"), ("BLUT2", "Blutzinnen 2"), ("BLUT3", "Blutzinnen 3"),
            ("FINAL1", "Tempel des Namenlosen 1"), ("FINAL2", "Tempel des Namenlosen 2"), ("FINAL3", "Tempel des Namenlosen 3"),
            ("OVERLAND", "Überlandkarte")]],
        "classes": [{"id": i + 1, "name": n} for i, n in enumerate(
            ["Gaukler", "Jäger", "Krieger", "Streuner", "Thorwaler", "Zwerg", "Hexe", "Druide", "Magier", "Auelf", "Firnelf", "Waldelf"])],
    }, args.force)

    krank = lade("tools/daten/krankheiten.json")["krankheiten"]
    schreibe("party.json", {"_source": "NPCs des Originals (TAGEBUCH.md) sowie Zustände, Krankheiten und Gifte (CHR_GAM.md, KRANKHEITEN.md).",
        "companions": [{"id": i, "name": n} for i, n in [
            ("thurazz", "Thurazz"), ("ingramosch", "Ingramosch"), ("orc_cave_warrior", "Krieger der Orkhöhle"), ("helen", "Helen"),
            ("agdan", "Agdan Dragenfeld (Sumpfrantze)"), ("antharon", "Antharon"), ("mercenary", "Söldnerin"), ("vinsalter", "Vinsalter")]],
        "statuses": [{"id": i, "name": n, "kind": "state"} for i, n in [
                         ("unconscious", "bewusstlos"), ("asleep", "schläft"), ("petrified", "versteinert"), ("cursed", "verflucht"),
                         ("drunk", "betrunken"), ("blinded", "geblendet"), ("frightened", "verängstigt"), ("sooty", "verrußt (CH −2)"), ("fur", "Pelz an den Händen"), ("spider_ward", "Schutz vor Spinnengift")]]
                    + [{"id": i, "name": n, "kind": "spell_state"} for i, n in [
                         ("water_breathing", "Zauber: In See und Fluss (atmet unter Wasser)"), ("fire_ward", "Zauber: Feuerbann"),
                         ("invisible", "Zauber: unsichtbar (Visibili)"), ("ice_walk", "Zauber: über Eis gehen"), ("light", "Zauber: Licht (Flim Flam)")]]
                    + [{"id": KRANK_IDS[k["index"]], "name": UMLAUTE_NEG.get(k["name"], k["name"]), "kind": "disease", "index": k["index"]}
                       for k in krank]
                    + [{"id": i, "name": n, "kind": "poison", "index": k + 1} for k, (i, n) in enumerate(GIFTE)]}, args.force)
    schreibe("character.json", {"_source": "Werte eines Helden für Bedingungen und Auswirkungen (CHR_GAM.md).",
        "values": [{"id": i, "name": n} for i, n in [
            ("le", "Lebensenergie (LE)"), ("le_max", "LE-Höchstwert"), ("ae", "Astralenergie (AE)"), ("ae_max", "AE-Höchstwert"),
            ("ap", "Abenteuerpunkte"), ("level", "Stufe"), ("mr", "Magieresistenz"), ("at", "Attacke-Basiswert"),
            ("pa", "Parade-Basiswert"), ("hunger", "Hunger"), ("thirst", "Durst"), ("rs", "Rüstungsschutz"), ("be", "Rüstungsbehinderung"), ("ini", "Initiative"), ("height", "Körpergröße (cm)"), ("class", "Heldentyp (Nummer, 1–12)"), ("sex", "Geschlecht (0 männlich, 1 weiblich)"),
            ("weapon_value", "Wert der wertvollsten Waffe (Preis × Einheit)"), ("staff_level", "Stabzauberstufe (Magier)")]]},
        args.force)


    # Gesprächsthemen (Stichwörter) aus TOPICS.TOP (Nummer = Zeile); Anzeigenamen sind kurze Wörter wie in GESPRAECHE.md.
    # menu: base = immer im Fragemenü (0–6), script = wenn das Gespräch das Thema kennt (7–41), unlock = erst nach Freischalten.
    # Nicht aufgenommen: DUMMY2–14 (59–71), GETOFF/INTRO/IGNORANCE (97–99 = Abschied, Begrüßung, „weiß ich nicht“ – Ausgänge des Gesprächs).
    top = WURZEL / "extracted" / "STAR" / "TOP" / "TOPICS.TOP"
    if top.exists():
        themen = []
        for nr, m in enumerate(re.finditer(r'(\S+)\s+"([^"]*)"', top.read_bytes().decode("cp437"))):
            name, anzeige = m.group(1), m.group(2)
            if name.startswith("DUMMY") or nr >= 97:
                continue
            themen.append({"id": name.lower(), "name": anzeige, "nr": nr, "menu": "base" if nr <= 6 else "script" if nr <= 41 else "unlock"})
        schreibe("topics.json", {"_source": "Gesprächsthemen aus TOPICS.TOP (Nummer = Zeile, docs/formate/TLK_SKRIPTE.md 3). menu: base = immer im Fragemenü, "
                                 "script = wenn das Gespräch das Thema enthält, unlock = erst nach „Stichwort lernen“.", "topics": themen}, args.force)
    else:
        print("übersprungen: topics.json (extracted/STAR/TOP/TOPICS.TOP fehlt – erst nlt.py unpack)")


if __name__ == "__main__":
    sys.exit(main())
