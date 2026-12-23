#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""chr.py - Heldendateien (*.CHR) und Spielstaende (*.GAM) lesen.

Die Nordlandtrilogie legt jeden Helden als feste Byte-Struktur ab. In
Sternenschweif ist eine `.CHR`-Datei 1754 Byte gross und deckungsgleich
mit der aus Teil 1 bekannten Struktur; ein Spielstand `.GAM` enthaelt
dieselbe Struktur (ohne Portraet, dafuer mit mehr Kampf-/Inventarfeldern)
in seinen `CHAR`-Bloecken. Details und Nachweis: `docs/formate/CHR_GAM.md`.

Befehle
-------
    python tools/chr.py info gamedata/GAMES/ARBOSH.CHR
    python tools/chr.py info gamedata/GAMES/START.GAM
    python tools/chr.py json gamedata/GAMES/*.CHR -o extracted/chr
    python tools/chr.py export "gamedata/GAMES/*.CHR" gamedata/GAMES/START.GAM \\
           -o godot/assets/nlt/characters/pre-made/heroes \\
           --star gamedata/DATA/STAR.DAT \\
           --portraits tools/daten/vorgefertigte_portraits.json \\
           --items godot/assets/nlt/items

`export` schreibt je Held eine Godot-Ressource (`*.tres`, Klasse `Held`
aus `godot/characters/hero.gd`) mit drei Portraets: normal,
verwundet (krank/vergiftet/stark angeschlagen) und tot.

Zu den Portraets: `.CHR` traegt bei 0x2DA zwar ein eigenes 1024-Byte-
Portraet, aber dessen Palette laesst
sich nirgends in den Spieldateien wiederfinden - vermutlich ein eigener
Palettenbank-Wechsel nur fuer den Charakterbogen. Sie steckte hier
frueher als Wiki-Abschrift im Tool, aber diese Abschrift stimmt nicht
ueberall (siehe Commit-Historie). Seit dieser Version benutzt `export`
stattdessen `CHEADS.NVF`/`CHEADS2.NVF` aus `STAR.DAT`: dieselben Motive
in eigener, in sich korrekter Palette. Welches Bildnummer zu welchem
vorgefertigten Helden gehoert, steht nicht in den Heldendaten (kein
Feld dafuer gefunden) und ist deshalb von Hand/durch Bildvergleich in
`--portraits` hinterlegt (siehe `docs/formate/CHR_GAM.md` Abschnitt
„Portraits").
"""

import argparse
import glob
import json
import os
import struct
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
DATEN = os.path.join(os.path.dirname(HIER), "tools", "daten")

CHR_GROESSE = 1754        # vollstaendige .CHR-Datei
START_HEROES_FILE = "start_heroes.json"
GAM_STRUKT = 1513         # Heldenstruktur im CHAR-Block eines Spielstands
BILD_OFFSET = 0x2DA
BILD_KANTE = 32

EIGENSCHAFTEN = ["MU", "KL", "CH", "FF", "GE", "IN", "KK"]
SCHLECHTE = ["AG", "HA", "RA", "GG", "TA", "NG", "JZ"]

# Nummerierung der Engine; 0 kommt bei echten Helden nicht vor.
KLASSEN = ["Keine", "Gaukler", "Jaeger", "Krieger", "Streuner", "Thorwaler",
           "Zwerg", "Hexe", "Druide", "Magier", "Auelf", "Firnelf", "Waldelf"]

# Nur die sieben Nahkampfgattungen fuehren eigene Attacke-/Paradewerte
# (0x068/0x06F, je 7 Byte). Reihenfolge = Kampf-Kategorie in talente.json;
# entspricht Held.WAFFENGATTUNG_NAMEN in hero.gd.
NAHKAMPF = ["Waffenlos", "Hiebwaffen", "Stichwaffen", "Schwerter", "Aexte",
            "Speere", "Zweihaender"]

# Bitpositionen im Statusbyte bei 0xAA.
STATUS_BITS = {"tot": 0, "schlaeft": 1, "versteinert": 2,
               "chamaelioni": 4, "verflucht": 5, "bewusstlos": 6}

# ---------------------------------------------------------------------------
# Inventar (siehe docs/formate/CHR_GAM.md, Abschnitt "Inventar")
# ---------------------------------------------------------------------------
#
# Ab Struct-Offset 0x196 (bei .CHR wie bei .GAM identisch belegt) folgen 36
# Slots a 27 Byte, beginnend bei relativem Offset 135 (also absolut
# 0x196+135 = 0x219): Byte 0-1 = item_id (signed short, Index in
# ITEMS.DAT), Byte 2-3 = Anzahl (signed short). Empirisch an den sechs
# START.GAM-Helden entschluesselt, siehe dortiger Abschnitt.
#
# Die sechs mitgelieferten .CHR-Dateien (Arbosch usw.) haben in diesem
# Bereich durchgehend Nullbytes - fuer sie liefert dieselbe Auswertung also
# ein leeres Inventar, was der Wirklichkeit der Originaldatei entspricht.
#
# Das Inventar sind 31 Plaetze zu 27 Byte ab Dateiversatz 0x196: Plaetze 0-14 am Koerper,
# 15-30 im Rucksack (KAMPF.md 15, GEGENSTAENDE.md „Engine-Slot-Reihenfolge").
# Korrektur 08.10.2026: Frueher stand hier eine von Hand zusammengesuchte
# Teilzuordnung mit einer um 5 Plaetze verschobenen Basis (0x196 + 135). Die
# rechte Hand (Platz 3) wurde dabei nie gelesen, und das Messer aus Melinas
# Rucksack (Platz 18) landete in ihrer rechten Hand statt des Langbogens.
# Große Portraits (eigene Grafiken, 64 x 64), Dateiname = Bildnummer in CHEADS.NVF
PORTRAITS_GROSS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                               "godot", "assets", "eigen", "portraits", "neutral")
# ... und angeschlagen (gleiche Bildnummer, wie in CHEADS2.NVF)
PORTRAITS_GROSS_VERWUNDET = os.path.join(os.path.dirname(PORTRAITS_GROSS), "wounded")

INVENTAR_BASIS = 0x196
INVENTAR_SLOT_GROESSE = 27
INVENTAR_PLAETZE = 31

# Engine-Platz 0-14 -> Godot-Slot (Held.BODY_SLOTS). Die Godot-Slots heissen
# nach dem Handbuchbild und haben eine andere Reihenfolge. Die Zuordnung folgt
# der Bedeutung des Platzes (GEGENSTAENDE.md); bei 1/6 (Greaves) und 7/9
# (Guertel, Robe) ist die Wahl des Godot-Slots eine Vermutung.
KOERPER_PLAETZE = [
    "00_HeadSlot",        # 0 Kopf
    "01_UpperarmsSlot",   # 1 Greaves (Arme)
    "02_WristRSlot",      # 2 Handgelenk rechts
    "03_HandRSlot",       # 3 Hand rechts (Waffe)
    "04_FingerRSlot",     # 4 Finger rechts
    "05_LegsSlot",        # 5 Beine
    "06_ThighSlot",       # 6 Greaves (Beine)
    "14_BellySlot",       # 7 Guertel
    "07_NeckSlot",        # 8 Hals
    "08_ShoulderSlot",    # 9 Robe/Umhang
    "09_TorsoSlot",       # 10 Rumpf
    "10_WristLSlot",      # 11 Handgelenk links
    "11_HandLSlot",       # 12 Hand links (Schild, Munition, benutzte Gegenstaende)
    "12_FingerLSlot",     # 13 Finger links
    "13_FootSlot",        # 14 Fuesse
]


def inventar_lesen(b):
    """-> (koerper, koerper_anzahl, rucksack, rucksack_anzahl), je ein
    Dict Slotname -> Wert (item_id bzw. Anzahl). Nur belegte Plaetze."""
    koerper, koerper_anzahl = {}, {}
    rucksack, rucksack_anzahl = {}, {}
    for platz in range(INVENTAR_PLAETZE):
        o = INVENTAR_BASIS + platz * INVENTAR_SLOT_GROESSE
        if o + 4 > len(b):
            continue
        item_id, anzahl = struct.unpack_from("<hh", b, o)
        if item_id <= 0 or item_id > 352:   # 0 = "Bloße Hand"; 352 = groesster ITEMS.DAT-Index
            continue
        if platz < len(KOERPER_PLAETZE):
            koerper[KOERPER_PLAETZE[platz]] = item_id
            koerper_anzahl[KOERPER_PLAETZE[platz]] = max(anzahl, 1)
        else:
            slot = "InventorySlot_%d" % (platz - len(KOERPER_PLAETZE))
            rucksack[slot] = item_id
            rucksack_anzahl[slot] = max(anzahl, 1)
    return koerper, koerper_anzahl, rucksack, rucksack_anzahl


# ---------------------------------------------------------------------------
# Namenslisten aus den Doku-JSONs
# ---------------------------------------------------------------------------

def _lade_namen():
    """-> (52 Talentnamen, 85 Zaubernamen) in Engine-Reihenfolge."""
    with open(os.path.join(DATEN, "talente.json"), encoding="utf-8") as f:
        talente = json.load(f)["talente"]
    with open(os.path.join(DATEN, "zauber.json"), encoding="utf-8") as f:
        zauber = json.load(f)["zauber"]
    talente = sorted(talente, key=lambda t: t["engine_index"])
    zauber = sorted(zauber, key=lambda z: z["index"])
    tn = [t["name"] for t in talente]
    zn = [z["name"] for z in zauber]
    if len(set(tn)) != len(tn):
        raise SystemExit("Talentnamen sind nicht eindeutig.")
    if len(set(zn)) != len(zn):        # Kurznamen kollidieren -> Vollname
        zn = [z.get("vollname") or z["name"] for z in zauber]
    if len(tn) != 52 or len(zn) != 85:
        raise SystemExit("Erwartet 52 Talente und 85 Zauber, gefunden %d/%d."
                         % (len(tn), len(zn)))
    if tn[:7] != NAHKAMPF:
        raise SystemExit("Erwarte die sieben Nahkampftalente zuerst: %s" % tn[:7])
    return tn, zn


# ---------------------------------------------------------------------------
# Basiswerte (Pen & Paper, siehe character.gd)
# ---------------------------------------------------------------------------

def _teilen_und_runden(summe):
    return summe // 5 + (1 if summe % 5 >= 3 else 0)


def angriff_basis_berechnen(eig):
    return _teilen_und_runden(eig["MU"] + eig["GE"] + eig["KK"])


def parade_basis_berechnen(eig):
    return _teilen_und_runden(eig["IN"] + eig["GE"] + eig["KK"])


# ---------------------------------------------------------------------------
# Struktur lesen
# ---------------------------------------------------------------------------

def _s8(b, o):
    return struct.unpack_from("<b", b, o)[0]


def _text(b, o, n):
    roh = b[o:o + n].split(b"\x00")[0]
    return roh.decode("cp437", "replace")


def parse_held(b, mit_bild=True):
    """Eine Heldenstruktur (ab Byte 0 des Namens) auswerten."""
    talentnamen, zaubernamen = _lade_namen()

    eig = [b[52 + 3 * i] for i in range(7)]
    eig_jetzt = [b[53 + 3 * i] for i in range(7)]
    eig_bonus = [_s8(b, 54 + 3 * i) for i in range(7)]
    neg = [b[73 + 3 * i] for i in range(7)]
    neg_jetzt = [b[74 + 3 * i] for i in range(7)]
    neg_bonus = [_s8(b, 75 + 3 * i) for i in range(7)]

    # Reihenfolge: erst Maximum, dann aktueller Wert (je LE und AE).
    le_max, le, ae_max, ae = struct.unpack_from("<hhhh", b, 94)
    status = b[0xAA]

    eigenschaften = dict(zip(EIGENSCHAFTEN, eig))
    talente = dict(zip(talentnamen, struct.unpack_from("<52b", b, 0x108)))

    # Das Original benutzt fuer Attacke UND Parade denselben Grundwert
    # (der Original-Bug aus Schicksalsklinge, siehe TALENTE.md) - hier
    # roh_basis genannt. Wir setzen stattdessen zwei getrennte, nach der
    # richtigen Pen-&-Paper-Formel berechnete Grundwerte ein und
    # verschieben die gespeicherten Attackewerte um dieselbe Differenz,
    # damit die urspruengliche Verteilung (wie viele Punkte auf Attacke
    # vs. Parade) erhalten bleibt. Fuer Parade aendert sich dadurch
    # nichts, da die Parade-Formel schon immer korrekt war.
    roh_basis = b[103]
    angriff_basis = angriff_basis_berechnen(eigenschaften)
    parade_basis = parade_basis_berechnen(eigenschaften)
    attacke_roh = list(b[104:111])
    parade_roh = list(b[111:118])
    attacke = {name: attacke_roh[i] - roh_basis + angriff_basis
               for i, name in enumerate(NAHKAMPF)}
    parade = {name: parade_roh[i] - roh_basis + parade_basis
              for i, name in enumerate(NAHKAMPF)}

    held = {
        "name": _text(b, 0, 16),
        "name2": _text(b, 16, 16),
        "belegte_slots": b[32],
        "typus": b[33],
        "klasse": KLASSEN[b[33]] if b[33] < len(KLASSEN) else "?%d" % b[33],
        "geschlecht": b[34],
        "groesse_cm": b[35],
        "gewicht_unzen": struct.unpack_from("<H", b, 36)[0],
        "gottheit": b[38],
        "stufe": b[39],
        "abenteuerpunkte": struct.unpack_from("<I", b, 40)[0],
        "geld_heller": struct.unpack_from("<I", b, 44)[0],
        "ruestungsschutz": b[48] + b[49],
        "behinderung": _s8(b, 50),
        "eigenschaften": eigenschaften,
        "eigenschaften_momentan": dict(zip(EIGENSCHAFTEN, eig_jetzt)),
        "eigenschaften_bonus": dict(zip(EIGENSCHAFTEN, eig_bonus)),
        "schlechte_eigenschaften": dict(zip(SCHLECHTE, neg)),
        "schlechte_momentan": dict(zip(SCHLECHTE, neg_jetzt)),
        "schlechte_bonus": dict(zip(SCHLECHTE, neg_bonus)),
        "lebensenergie": le,
        "lebensenergie_max": le_max,
        "astralenergie": ae,
        "astralenergie_max": ae_max,
        "magieresistenz": _s8(b, 102),
        "_roh_basis": roh_basis,          # nur intern, nicht exportiert
        "angriff_basis": angriff_basis,
        "parade_basis": parade_basis,
        "attacke": attacke,
        "parade": parade,
        "lebensenergie_verlust": _s8(b, 0x7A),
        "startausruestung_erhalten": bool(b[0x7C]),
        "hunger": b[0x7F],
        "durst": b[0x80],
        "gruppe": b[0x87],
        "npc_id": _s8(b, 0x89),
        # Anteil eines NPC an jeder Einnahme der Gruppe in Prozent
        "einkommensanteil": _s8(b, 0x88),
        "gruppen_position": b[0x8A],
        "status": {k: bool(status >> v & 1) for k, v in STATUS_BITS.items()},
        "talente": talente,
        "steigerungen_talente": _s8(b, 0x13C),
        "zauber_slot0": b[0x13D],
        "zauber": dict(zip(zaubernamen, struct.unpack_from("<85b", b, 0x13E))),
        "steigerungen_zauber": _s8(b, 0x193),
        "magieschule": b[0x194],
        "stabzauber": b[0x195],
    }
    # Inventar nur fuer .GAM-Helden (mit_bild=False) auswerten: der Bereich
    # ab 0x196 ist in .CHR (mit_bild=True) fuer die sechs mitgelieferten
    # Helden komplett leer, und die dortigen Slots 7+ (relativer Offset
    # >= 324) liegen ausserhalb des 322 Byte grossen, als leer bestaetigten
    # .CHR-Bereichs - sie wuerden stattdessen ins Portraet ab 0x2DA lesen
    # und Bildbytes als Item-IDs fehldeuten. Siehe CHR_GAM.md "Inventar".
    if mit_bild:
        koerper, koerper_anzahl, rucksack, rucksack_anzahl = {}, {}, {}, {}
    else:
        koerper, koerper_anzahl, rucksack, rucksack_anzahl = inventar_lesen(b)
    held["koerper"] = koerper
    held["koerper_anzahl"] = koerper_anzahl
    held["rucksack"] = rucksack
    held["rucksack_anzahl"] = rucksack_anzahl

    if mit_bild and len(b) >= BILD_OFFSET + BILD_KANTE * BILD_KANTE:
        held["_bild"] = bytes(b[BILD_OFFSET:BILD_OFFSET + BILD_KANTE * BILD_KANTE])
        held["last"] = struct.unpack_from("<H", b, 0x2D8)[0]
    return held


def lese_chr(pfad):
    with open(pfad, "rb") as f:
        blob = f.read()
    if len(blob) != CHR_GROESSE:
        print("Warnung: %s ist %d Byte gross, erwartet %d."
              % (pfad, len(blob), CHR_GROESSE), file=sys.stderr)
    held = parse_held(blob)
    held["_quelle"] = os.path.basename(pfad)
    return [held]


def gam_chunks(blob):
    """Chunk-Kette eines Spielstands: (Tag, Nutzdaten).

    Aufbau je Block: 4 Byte Kennung, 2 Byte Laenge. Steht dort 0xFFFF,
    folgen stattdessen 4 Byte Laenge - so passt auch der 110 KB grosse
    TEMP-Block hinein.
    """
    o = 0x114                       # hinter Kopf (16 B) und DESC-Bereich
    while o + 6 <= len(blob):
        tag = blob[o:o + 4].decode("latin1")
        groesse = struct.unpack_from("<H", blob, o + 4)[0]
        kopf = 6
        if groesse == 0xFFFF:
            groesse = struct.unpack_from("<I", blob, o + 6)[0]
            kopf = 10
        yield o, tag, blob[o + kopf:o + kopf + groesse]
        o += kopf + groesse


def lese_gam(pfad):
    with open(pfad, "rb") as f:
        blob = f.read()
    if blob[:11] != b"DSA VERSION":
        raise SystemExit("%s hat keinen DSA-Spielstandkopf." % pfad)
    raus = []
    for _, tag, daten in gam_chunks(blob):
        if tag != "CHAR":
            continue
        # 6 Byte Vorspann, danach beginnt die Heldenstruktur mit dem Namen.
        held = parse_held(daten[6:], mit_bild=False)
        if not held["name"]:
            continue                # leerer Gast-Slot
        held["_quelle"] = "%s:CHAR%d" % (os.path.basename(pfad), len(raus))
        held["_vorspann"] = daten[:6].hex()
        raus.append(held)
    return raus


NPC_KOPF = 18             # "DSA VERSION\0" (12) + Versionsstempel (4) + Portraitnummer (2)
NPC_GROESSE = 1519        # .NPC-Datei: Kopf + Heldenstruktur ohne die letzten 12 Byte (alle 0)


def lese_npc(pfad):
    """Eine .NPC-Datei (Begleiter, STAR.DAT `NPC/`): Kopf wie der CHAR-Block eines Spielstands,
    danach die Heldenstruktur, um 12 Nullbytes am Ende gekuerzt (docs/formate/CHR_GAM.md Abschnitt 6)."""
    with open(pfad, "rb") as f:
        blob = f.read()
    if len(blob) != NPC_GROESSE or blob[:11] != b"DSA VERSION":
        raise SystemExit("%s ist keine .NPC-Datei (%d Byte)." % (pfad, len(blob)))
    struktur = blob[NPC_KOPF:] + bytes(GAM_STRUKT - (len(blob) - NPC_KOPF))
    held = parse_held(struktur, mit_bild=False)
    held["_quelle"] = os.path.basename(pfad)
    held["_vorspann"] = blob[12:NPC_KOPF].hex()
    return [held]


def lese(pfad):
    if pfad.lower().endswith(".gam"):
        return lese_gam(pfad)
    if pfad.lower().endswith(".npc"):
        return lese_npc(pfad)
    return lese_chr(pfad)


# ---------------------------------------------------------------------------
# Portraets aus CHEADS.NVF / CHEADS2.NVF
# ---------------------------------------------------------------------------

# Bildnummer des Totenschaedels in CHEADS.NVF, bei allen Figuren gleich.
TOD_INDEX = 123
# Verwandlungsbilder am Ende von CHEADS2.NVF, fuer alle Helden gleich: Kindgestalt
# durch Harmlos als Junge (Anzahl - 3) bzw. Maedchen (Anzahl - 2), Hundegestalt
# durch Adler, Wolf (Anzahl - 1). Ziel: Hero.TRANSFORMATION_PORTRAITS.
VERWANDLUNGEN = {"child_male.png": -3, "child_female.png": -2, "dog.png": -1}
VERWANDLUNG_ORDNER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                                  "godot", "assets", "nlt", "characters", "portraits")


def lade_portraitquelle(star_pfad):
    """-> {'normal': [(w,h,px,palette), ...], 'verwundet': [...]}

    Liest CHEADS.NVF (Normalzustand) und CHEADS2.NVF (krank/vergiftet/
    stark angeschlagen) aus STAR.DAT. Jedes Bild bringt seine eigene,
    in sich stimmige Palette mit - siehe Modulkommentar.
    """
    sys.path.insert(0, HIER)
    import nlt
    recs = {n: b for n, _, b in nlt.read_container(star_pfad)}
    quelle = {}
    for schluessel, dateiname in (("normal", "CHEADS.NVF"), ("verwundet", "CHEADS2.NVF")):
        info = nlt.parse_nvf(recs[dateiname])
        flach = nlt.flat_palette(info["palette"])
        quelle[schluessel] = [(w, h, px, flach) for w, h, px in info["frames"]]
    return quelle


def lade_portrait_zuordnung(pfad):
    """-> {STAMM: Bildnummer}. Siehe docs/formate/CHR_GAM.md, Abschnitt
    'Portraets', fuer die Herleitung je Eintrag."""
    with open(pfad, encoding="utf-8") as f:
        d = json.load(f)
    return d["portraits"]


def schreibe_portrait(pfad, frame):
    from PIL import Image
    w, h, px, flach = frame
    bild = Image.frombytes("P", (w, h), bytes(px))
    bild.putpalette(flach)
    bild.save(pfad)


# ---------------------------------------------------------------------------
# Godot-Ressource schreiben
# ---------------------------------------------------------------------------

HERO_SKRIPT = "res://characters/hero.gd"

# Eigenschaftsnamen der Godot-Klassen Character/Hero (englisch seit G0.1) zu den
# deutschen Feldnamen, mit denen dieses Werkzeug intern arbeitet
GODOT_NAMEN = {
    "charakter_name": "character_name", "bild": "portrait", "bild_verwundet": "portrait_wounded",
    "bild_tot": "portrait_dead", "bild_gross": "portrait_large",
    "bild_verwundet_gross": "portrait_wounded_large", "kampffigur": "figure",
    "eigenschaften": "attributes", "eigenschaften_modifikator": "attribute_mods",
    "lebensenergie": "life", "lebensenergie_max": "max_life", "astralenergie": "astral_energy",
    "astralenergie_max": "max_astral", "lebensenergie_verlust": "life_loss", "stufe": "level",
    "magieresistenz": "magic_resistance", "ruestungsschutz": "armour", "behinderung": "encumbrance",
    "angriff_basis": "attack_base", "parade_basis": "parry_base", "tot": "dead", "schlaeft": "asleep",
    "versteinert": "petrified", "bewusstlos": "unconscious", "verflucht": "cursed", "klasse": "hero_class",
    "geschlecht": "gender", "gottheit": "deity", "groesse_cm": "height_cm",
    "gewicht_unzen": "body_weight_ounces", "abenteuerpunkte": "adventure_points",
    "geld_heller": "money_heller", "steigerungen_talente": "skill_increases",
    "steigerungen_zauber": "spell_increases", "schlechte_eigenschaften": "negative_attributes",
    "schlechte_modifikator": "negative_attribute_mods", "talente": "skills", "zauber": "spells",
    "magieschule": "magic_school", "stabzauber": "staff_spell", "attacke": "attack_values",
    "parade": "parry_values", "hunger": "hunger", "durst": "thirst", "gruppe": "group",
    "gruppen_position": "group_position", "npc_id": "npc_id", "einkommensanteil": "income_share", "koerper": "body",
    "koerper_anzahl": "body_counts", "rucksack": "backpack", "rucksack_anzahl": "backpack_counts",
}


def res_pfad(out_dir, dateiname):
    """Dateisystempfad unter godot/ -> res://-Pfad fuer ein ext_resource.

    Sucht das Segment 'godot/' im gegebenen Pfad und schneidet alles
    davor ab. Frueher stand hier ein fest verdrahteter Pfad, der nur so
    lange stimmte, wie --out zufaellig dem damaligen Exportordner
    entsprach - beim Umzug in einen neuen Ordner brach das lautlos
    (die .tres-Datei zeigte weiter auf den alten Ordner). Jetzt wird der
    Pfad aus --out abgeleitet, egal wohin exportiert wird.
    """
    normiert = out_dir.replace("\\", "/").rstrip("/")
    marke = "godot/"
    i = normiert.rfind(marke)
    rel = normiert[i + len(marke):] if i != -1 else normiert.lstrip("/")
    return "res://%s/%s" % (rel, dateiname)


def _gd_string(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def _gd_dict(d) -> str:
    if not d:
        return "{}"
    return "{%s}" % ", ".join(
        "%s: %d" % (_gd_string(k), v) for k, v in d.items())


def _finde_item_datei(items_dir, index):
    """Item-Index -> Dateiname in items_dir ("049 - Hose.tres") oder None.
    Sucht statt fest zusammenzusetzen, weil `tools/items.py` Namen ueber
    `dateiname()` saeubert (siehe dort) - der genaue Dateiname laesst sich
    ohne diese Transliteration nicht zuverlaessig vorhersagen."""
    treffer = sorted(glob.glob(os.path.join(items_dir, "%03d - *.tres" % index)))
    return os.path.basename(treffer[0]) if treffer else None


def _gd_item_dict(d, item_ext_ids) -> str:
    """d: Slotname -> Item-Index. item_ext_ids: Item-Index -> ext_resource-
    Id (siehe schreibe_tres). Slots ohne aufloesbares Item werden
    ausgelassen (mit Warnung an der Aufrufstelle)."""
    paare = ["%s: ExtResource(\"%s\")" % (_gd_string(slot), item_ext_ids[index])
             for slot, index in d.items() if index in item_ext_ids]
    return "{%s}" % ", ".join(paare) if paare else "{}"


# Kampffigur je Klasse (Index = typus, KLASSEN): Ordner unter iso_chars/ ohne m_/w_
# (tools/kampf_godot.py, KLASSEN); alle drei Elfenarten teilen sich die Elfenfigur.
KAMPFFIGUR = [None, "jester", "hunter", "warrior", "rogue", "thorwaler", "dwarf", "witch", "druid",
              "mage", "elf", "elf", "elf"]
ISO_CHARS = "res://assets/nlt/fight/iso_chars/"


def kampffigur(held):
    """res://-Pfad der IsoFigure eines Helden (nur abhaengig von Klasse und Geschlecht)."""
    if not 0 < held["typus"] < len(KAMPFFIGUR):
        return None
    name = ("w_" if held["geschlecht"] else "m_") + KAMPFFIGUR[held["typus"]]
    return "%s%s/%s.tres" % (ISO_CHARS, name, name)


def schreibe_tres(pfad, held, bilder_res, items_dir=None):
    """bilder_res: dict mit optionalen Schluesseln 'bild', 'bild_verwundet',
    'bild_tot' -> res://-Pfad. Fehlt ein Schluessel, bleibt das Feld leer.
    items_dir: Ordner mit den `tools/items.py`-Item-.tres (fuer
    koerper/rucksack) - ohne ihn bleibt die Ausruestung leer, auch wenn
    der Held laut Rohdaten welche haette."""
    ext = []  # (id, res://-Pfad, Ressourcentyp)
    zuordnung = {}
    for feld in ("bild", "bild_verwundet", "bild_tot", "bild_gross", "bild_verwundet_gross"):
        if bilder_res.get(feld):
            eid = "%d_%s" % (len(ext) + 2, feld)
            ext.append((eid, bilder_res[feld], "Texture2D"))
            zuordnung[feld] = eid
    figur = kampffigur(held)
    if figur:
        eid = "%d_kampffigur" % (len(ext) + 2)
        ext.append((eid, figur, "SpriteFrames"))
        zuordnung["kampffigur"] = eid

    item_ext_ids = {}
    if items_dir:
        alle_indizes = sorted(set(held["koerper"].values()) | set(held["rucksack"].values()))
        for index in alle_indizes:
            item_datei = _finde_item_datei(items_dir, index)
            if item_datei is None:
                print("Warnung: kein Item mit Index %d in %s gefunden (Held %s)."
                      % (index, items_dir, held["name"]), file=sys.stderr)
                continue
            eid = "%d_item%d" % (len(ext) + 2, index)
            ext.append((eid, res_pfad(items_dir, item_datei), "Resource"))
            item_ext_ids[index] = eid
    elif held["koerper"] or held["rucksack"]:
        print("Warnung: '%s' hat Inventardaten, aber --items wurde nicht "
              "angegeben - Ausruestung wird nicht geschrieben." % held["name"],
              file=sys.stderr)

    zeilen = ['[gd_resource type="Resource" script_class="Hero" '
              'load_steps=%d format=3]' % (len(ext) + 2), ""]
    zeilen.append('[ext_resource type="Script" path="%s" id="1_held"]'
                  % HERO_SKRIPT)
    for eid, resp, typ in ext:
        zeilen.append('[ext_resource type="%s" path="%s" id="%s"]'
                      % (typ, resp, eid))
    zeilen += ["", "[resource]", 'script = ExtResource("1_held")']

    def p(name, wert):
        zeilen.append("%s = %s" % (GODOT_NAMEN[name], wert))

    p("charakter_name", _gd_string(held["name"]))
    for feld, eid in zuordnung.items():
        p(feld, 'ExtResource("%s")' % eid)
    p("eigenschaften", _gd_dict(held["eigenschaften"]))
    p("eigenschaften_modifikator", _gd_dict(held["eigenschaften_bonus"]))
    p("lebensenergie", held["lebensenergie"])
    p("lebensenergie_max", held["lebensenergie_max"])
    p("astralenergie", held["astralenergie"])
    p("astralenergie_max", held["astralenergie_max"])
    p("lebensenergie_verlust", held["lebensenergie_verlust"])
    p("stufe", held["stufe"])
    p("magieresistenz", held["magieresistenz"])
    p("ruestungsschutz", held["ruestungsschutz"])
    p("behinderung", held["behinderung"])
    p("angriff_basis", held["angriff_basis"])
    p("parade_basis", held["parade_basis"])
    for zustand in ("tot", "schlaeft", "versteinert", "bewusstlos", "verflucht"):
        p(zustand, "true" if held["status"][zustand] else "false")

    p("klasse", held["typus"])
    p("geschlecht", held["geschlecht"])
    p("gottheit", held["gottheit"])
    p("groesse_cm", held["groesse_cm"])
    p("gewicht_unzen", held["gewicht_unzen"])
    p("abenteuerpunkte", held["abenteuerpunkte"])
    p("geld_heller", held["geld_heller"])
    p("steigerungen_talente", held["steigerungen_talente"])
    p("steigerungen_zauber", held["steigerungen_zauber"])
    p("schlechte_eigenschaften", _gd_dict(held["schlechte_eigenschaften"]))
    p("schlechte_modifikator", _gd_dict(held["schlechte_bonus"]))
    p("talente", _gd_dict(held["talente"]))
    p("zauber", _gd_dict(held["zauber"]))
    p("magieschule", held["magieschule"])
    p("stabzauber", held["stabzauber"])
    p("attacke", _gd_dict(held["attacke"]))
    p("parade", _gd_dict(held["parade"]))
    p("hunger", held["hunger"])
    p("durst", held["durst"])
    p("gruppe", held["gruppe"])
    p("gruppen_position", held["gruppen_position"])
    p("npc_id", held["npc_id"])
    if held["npc_id"]:
        p("einkommensanteil", held["einkommensanteil"])
    p("koerper", _gd_item_dict(held["koerper"], item_ext_ids))
    p("koerper_anzahl", _gd_dict(held["koerper_anzahl"]))
    p("rucksack", _gd_item_dict(held["rucksack"], item_ext_ids))
    p("rucksack_anzahl", _gd_dict(held["rucksack_anzahl"]))

    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen) + "\n")


# ---------------------------------------------------------------------------
# Ausgabe
# ---------------------------------------------------------------------------

def zeige(held):
    print("=" * 62)
    print("%-16s  %s, Stufe %d, %s" % (
        held["name"], held["klasse"], held["stufe"],
        "weiblich" if held["geschlecht"] else "maennlich"))
    print("  Quelle          %s" % held["_quelle"])
    print("  Eigenschaften   %s" % "  ".join(
        "%s %2d" % (e, held["eigenschaften"][e]) for e in EIGENSCHAFTEN))
    print("  negative        %s" % "  ".join(
        "%s %2d" % (e, held["schlechte_eigenschaften"][e]) for e in SCHLECHTE))
    print("  LE %3d/%-3d      AE %3d/%-3d   MR %2d   RS %d/BE %d"
          % (held["lebensenergie"], held["lebensenergie_max"],
             held["astralenergie"], held["astralenergie_max"],
             held["magieresistenz"], held["ruestungsschutz"],
             held["behinderung"]))
    at = [held["attacke"][n] for n in NAHKAMPF]
    pa = [held["parade"][n] for n in NAHKAMPF]
    print("  Angriff-Basis %2d  Parade-Basis %2d  AT %s"
          % (held["angriff_basis"], held["parade_basis"], at))
    print("                                      PA %s" % pa)
    verteilt = [(a - held["angriff_basis"]) + (p - held["parade_basis"])
                for a, p in zip(at, pa)]
    kampf = [held["talente"][n] for n in NAHKAMPF]
    passt = "ok" if verteilt == kampf else "ABWEICHUNG"
    print("  verteilt        %s  vs. Waffentalente %s  -> %s"
          % (verteilt, kampf, passt))
    print("  AP %d, Geld %d Heller, Hunger %d%%, Durst %d%%"
          % (held["abenteuerpunkte"], held["geld_heller"],
             held["hunger"], held["durst"]))
    print("  Gruppe %d, Platz %d, NPC-ID %d"
          % (held["gruppe"], held["gruppen_position"], held["npc_id"]))
    if held["koerper"] or held["rucksack"]:
        print("  Koerper         %s" % held["koerper"])
        print("  Rucksack        %s" % held["rucksack"])
    aktive = {k: v for k, v in held["zauber"].items() if v != 0}
    print("  Talente != 0    %d von 52" % sum(
        1 for v in held["talente"].values() if v != 0))
    print("  Zauber  != 0    %d von 85%s" % (
        len(aktive), ("  z. B. " + ", ".join(list(aktive)[:4])) if aktive else ""))


def _ohne_bild(held):
    return {k: v for k, v in held.items()
            if not k.startswith("_bild") and not k.startswith("_roh")}


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    unter = ap.add_subparsers(dest="befehl", required=True)

    for name in ("info", "json", "export"):
        p = unter.add_parser(name)
        p.add_argument("dateien", nargs="+")
        if name != "info":
            p.add_argument("-o", "--out", required=True)
        if name == "export":
            p.add_argument("--star", default=None,
                           help="STAR.DAT, fuer Portraets aus CHEADS.NVF/CHEADS2.NVF")
            p.add_argument("--portraits", default=None,
                           help="JSON: Heldenname -> Bildnummer in CHEADS.NVF "
                                "(tools/daten/vorgefertigte_portraits.json)")
            p.add_argument("--items", default=None,
                           help="Ordner mit den Item-.tres von 'tools/items.py "
                                "export' (godot/assets/nlt/items) - ohne ihn "
                                "bleibt die Ausruestung leer")

    args = ap.parse_args()

    pfade = []
    for muster in args.dateien:
        treffer = sorted(glob.glob(muster))
        if not treffer and glob.has_magic(muster):
            # ein Muster ohne Treffer ist kein Fehler: die englische Fassung hat keine CHR-Helden (LOKALISIERUNG.md 5g)
            print("keine Dateien zu %s" % muster)
            continue
        pfade += treffer if treffer else [muster]

    helden = []
    for pfad in pfade:
        helden += lese(pfad)

    if args.befehl == "info":
        for held in helden:
            zeige(held)
        print("=" * 62)
        print("%d Charaktere aus %d Datei(en)." % (len(helden), len(pfade)))
        return

    os.makedirs(args.out, exist_ok=True)

    if args.befehl == "json":
        for held in helden:
            ziel = os.path.join(args.out, held["name"].upper() + ".json")
            with open(ziel, "w", encoding="utf-8") as f:
                json.dump(_ohne_bild(held), f, ensure_ascii=False, indent=1)
            print("geschrieben:", ziel)
        return

    quelle = None
    zuordnung = {}
    if args.star and args.portraits:
        quelle = lade_portraitquelle(args.star)
        zuordnung = lade_portrait_zuordnung(args.portraits)
        os.makedirs(VERWANDLUNG_ORDNER, exist_ok=True)
        for datei, index in VERWANDLUNGEN.items():
            schreibe_portrait(os.path.join(VERWANDLUNG_ORDNER, datei), quelle["verwundet"][index])
    elif args.star or args.portraits:
        raise SystemExit("--star und --portraits muessen zusammen angegeben werden.")
    else:
        print("Hinweis: ohne --star/--portraits werden keine Portraets "
              "geschrieben.", file=sys.stderr)

    tod_res = None
    # Startgruppe = die Helden der Spielstände (START.GAM) in ihrer Reihenfolge; deutsch Yazinda …, englisch Gorm …
    # (GameState.fill_demo_group über GameContent.start_heroes_file)
    start = [h["name"].upper().replace(" ", "_") for h in helden if ".GAM:" in h.get("_quelle", "").upper()]
    if start:
        with open(os.path.join(args.out, START_HEROES_FILE), "w", encoding="utf-8") as f:
            json.dump(start, f)
        print("geschrieben:", os.path.join(args.out, START_HEROES_FILE))
    for held in helden:
        stamm = held["name"].upper().replace(" ", "_")
        bilder_res = {}
        if quelle is not None:
            # NPCs (Byte 0x89 = NPC-Nummer 1-8): das Original nimmt nicht die Bildnummer 0x10 aus dem Dateikopf,
            # sondern CHEADS-Bild Anzahl + NPC-Nummer - 12 = 123 + NPC-Nummer; 123 selbst ist der Totenschaedel
            index = TOD_INDEX + held["npc_id"] if held.get("npc_id", 0) > 0 else zuordnung.get(stamm)
            if index is None and ".GAM:" in held.get("_quelle", "").upper():
                # Helden eines Spielstands tragen die Bildnummer selbst (CHAR-Vorspann Byte 4, CHR_GAM.md; für die
                # sechs deutschen START.GAM-Helden gleich der Zuordnung) - so auch die englischen (Gorm, Viraya …)
                index = bytes.fromhex(held["_vorspann"])[4]
            if index is None:
                print("Warnung: kein Portraet-Eintrag fuer '%s' in %s."
                      % (stamm, args.portraits), file=sys.stderr)
            else:
                png = os.path.join(args.out, stamm + ".png")
                schreibe_portrait(png, quelle["normal"][index])
                bilder_res["bild"] = res_pfad(args.out, stamm + ".png")
                print("geschrieben:", png)

                png_v = os.path.join(args.out, stamm + "_verwundet.png")
                schreibe_portrait(png_v, quelle["verwundet"][index])
                bilder_res["bild_verwundet"] = res_pfad(args.out, stamm + "_verwundet.png")
                print("geschrieben:", png_v)

                if tod_res is None:
                    png_t = os.path.join(args.out, "TOD.png")
                    schreibe_portrait(png_t, quelle["normal"][TOD_INDEX])
                    tod_res = res_pfad(args.out, "TOD.png")
                    print("geschrieben:", png_t)
                bilder_res["bild_tot"] = tod_res
                # Großes Portrait (eigene Grafik, gleiche Bildnummer), falls vorhanden
                gross = os.path.join(PORTRAITS_GROSS, "%03d.png" % index)
                if os.path.exists(gross):
                    bilder_res["bild_gross"] = res_pfad(PORTRAITS_GROSS, "%03d.png" % index)
                gross_v = os.path.join(PORTRAITS_GROSS_VERWUNDET, "%03d.png" % index)
                if os.path.exists(gross_v):
                    bilder_res["bild_verwundet_gross"] = res_pfad(PORTRAITS_GROSS_VERWUNDET, "%03d.png" % index)
        tres = os.path.join(args.out, stamm + ".tres")
        schreibe_tres(tres, held, bilder_res, items_dir=args.items)
        print("geschrieben:", tres)


if __name__ == "__main__":
    main()
