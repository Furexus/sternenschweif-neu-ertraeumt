#!/usr/bin/env python3
"""karten_godot.py - jede Karte als bemalbare Godot-Szene (GODOT_FAHRPLAN.md G3.1, docs/formate/KARTENSZENEN.md).

Liest die Karten-JSON (`nltmap.py export`) und die Automap-Atlanten (`nltmap.py automap`) und
schreibt die Kartenszenen nach godot/locations/maps/ (im Repo: Raster und Beschriftungen gelten als
Code, Nutzerentscheidung 30.10.2026), TileSets und Bilder nach godot/assets/nlt/maps/ (nicht im Repo):

  <KARTE>.tscn            Layout der Karte: MapLayout (Node2D, locations/map_layout.gd) mit den
                          Ebenen Grid (Kacheln) und Start (Startpfeil, leer), Beschriftungen je Feld
                          als Export und Feldobjekte unter Fields (Tueren, Gebaeudeeingaenge)
  <KARTE>_tileset.tres    TileSet der Karte: Automap-Atlas als Quelle 0, je Kachel Custom-Data
                          (model, rotation, walkable, has_floor, walls)
  <NVF>_walls.png         eigene Kacheln fuer Palisaden an der Feldkante (Quelle 1), aus den
                          Pixeln der Original-Palisadenkacheln abgeleitet

Tueren: Die Dungeons bekommen je Tuer ein Feldobjekt `Door` (locations/fields/door.gd) unter
`Fields`, mit Schlosstyp, Schluessel, Falle und Zustand aus DOOR.DAT und der offenen Kachel aus der
Tuertabelle des Dungeons (tools/daten/dungeons.json, DUNGEONS.md §3 und je Ebene). Kacheln mit
geschlossener Tuer (*DOOR*-Modell, CYB-Byte 2 = 0) sind nicht begehbar; offene (Byte 2 = 1) sind
begehbar und zeigen das Modell im letzten Keyframe (<NAME>_OPEN, `nltmap.py export`).

Gebaeude: Jedes Feld mit Ortscode (MAD-Zweitbyte, lokal 1, 2, ...) bekommt ein Feldobjekt
`BuildingEntrance` (locations/fields/building_entrance.gd): Ortscode + Basis der Stadt -> SUBLOCS.DAT
(tools/daten/sublocs.json) -> Gebaeudetyp und Datensatz (godot/assets/nlt/data/buildings/
<art>/NNN - Name.tres, tools/referenz_godot.py vorher; Lagerhaus und Sondergebaeude: Nummer als
building_number), Eingangsseite = Kachelrichtung. Markt (Typ 11) und Wohnhaeuser
bekommen keinen Knoten; die Marktstaende kommen aus HANDEL.md (MARKTSTAENDE).

Ortsszenen: Zu jeder Karte schreibt das Skript ausserdem godot/content/dsa/locations/<KARTE>.tscn
(im Repo, ohne Originaldaten): ein MapLoader (locations/map_loader.gd) mit dem Kartennamen, der die
Karte in 3D baut - auch im Editor, neu nach jedem Speichern der Kartenszene -, und darunter `Props`
fuer eigene 3D-Objekte, mit den Werten des Originals je Ort (`ORTSWERTE`: Ortsart, Palette, Musik,
Startplatz, Dungeonnummer, Licht, Wasserereignis; im Inspector aenderbar). Eine vorhandene Ortsszene wird nie
ueberschrieben (auch nicht mit --neu).

Jede Kartenszene hat eine feste UID (die vorhandene bleibt, sonst aus dem Kartennamen), damit
abgeleitete Szenen wie die Testkarte auch nach --neu auf sie zeigen.
Vorhandene Szenen bleiben erhalten (Handarbeit im Editor: Kacheln, Ausloeser-Ebenen), ausser mit
--neu; dann listet das Skript die betroffenen Szenen und fragt nach (ohne Rueckfrage nur mit --ja).
TileSets und Bilder werden immer neu geschrieben.

    python tools/karten_godot.py [--neu [--ja]] [--nur KVIRASIM,GASHOK]

Palisaden: Das Original setzt fuer alle sechs Formen (─ │ ┌ ┐ ┘ └, CITYPART-Kacheln 222-227)
denselben Kasten mit vier Waenden (PALISADE.3D). Hier wird daraus je Feld eine Wand an einer
Feldkante: das Feld ist von der anderen Seite betretbar, gesperrt ist nur das Ueberqueren der
Kante (Custom-Data `walls`, Bits N=1 O=2 S=4 W=8). Feste Regel: ─ an der Nordkante, │ an der
Westkante, die Ecken so, dass die Linie geschlossen bleibt (┌ = Nord+West, ┐ = West, └ = Nord,
┘ = nur ein Pfosten in der Nordwestecke).
"""
import argparse
import base64
import hashlib
import json
import os
import re
import struct
import sys
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parent.parent
NLT = REPO / "godot" / "assets" / "nlt"
KARTEN = NLT / "karten"
AUTOMAP = NLT / "automap"
ZIEL = NLT / "maps"
SZENEN = REPO / "godot" / "locations" / "maps"
ORTE = REPO / "godot" / "content" / "dsa" / "locations"

DUNGEONS = REPO / "tools" / "daten" / "dungeons.json"
ITEMS = NLT / "items"
DOOR_SKRIPT = "res://locations/fields/door.gd"
EINGANG_SKRIPT = "res://locations/fields/building_entrance.gd"
SUBLOCS = REPO / "tools" / "daten" / "sublocs.json"
ORTE_JSON = REPO / "tools" / "daten" / "orte.json"
# Kartenname -> Schluessel in orte.json (Gebaeudekoordinaten des Originals)
ORTE_STAEDTE = {"KVIRASIM": "Kvirasim", "GASHOK": "Gashok", "FINSTER": "Finsterkoppen", "LOWANGEN": "Lowangen",
                "TIEFHUS": "Tiefhusen", "TJOLMAR": "Tjolmar"}
GEBAEUDE = NLT / "data" / "buildings"
# Erster SUBLOCS-Eintrag je Stadt (Ortscode 0x80 + n -> SUBLOCS Basis + n - 1, ORTE_UND_EREIGNISSE.md)
STADT_BASIS = {"KVIRASIM": 0, "GASHOK": 9, "FINSTER": 31, "LOWANGEN": 42, "TIEFHUS": 115, "TJOLMAR": 143}
# Gebaeudetyp -> (Knotenname, Datensatzart); Markt (11) und Wohnhaus (14) ohne Knoten
GEBAEUDE_ARTEN = {1: ("Temple", "temple"), 2: ("Tavern", "tavern"), 3: ("Inn", "inn"), 4: ("Shop", "shop"),
                  5: ("Smith", "smith"), 6: ("Healer", "healer"), 7: ("Depot", None), 12: ("Brothel", "brothel"),
                  15: ("Signpost", None), 17: ("Special", None)}
LADEN = 4
# Marktstaende (HANDEL.md): Stadt -> (Markt, Wochentag, Felder der Staende 1 Waffen,
# 2 Kraeuter, 3 Gemischtes)
MARKTSTAENDE = {"KVIRASIM": (1, 1, [(12, 7), (14, 7), (13, 9)]),
                "GASHOK": (2, 6, [(11, 12), (13, 12), (13, 14)])}
ITEM_SKRIPT = "res://items/item.gd"
KACHEL = 16              # Kantenlaenge einer Automap-Kachel in Pixeln
ATLAS_SPALTEN = 16       # Frame-Index -> Atlaskoordinate (idx % 16, idx // 16), wie nltmap.py
# Fallen der Türen, die ein Ereignis entschärfen kann: (Karte, Falle) -> Merker
FALLEN_MERKER = {("BLUT3", 0): "blut3_door_trap_0_disarmed"}
LAYOUT_SKRIPT = "res://locations/map_layout.gd"
PFEILE_TILESET = "res://assets/eigen/automap/pfeile_tileset.tres"

# Wandbits je Feldkante (Reihenfolge der Blickrichtung 0=N 1=O 2=S 3=W, wie player.gd)
N, O, S, W = 1, 2, 4, 8
PALISADE = "PALISADE.3D"
# Eigene Palisadenkacheln (Quelle 1): Atlaskoordinate -> Wandbits; None = Pfosten (nur Bild)
WAND_KACHELN = {
    (0, 0): N, (1, 0): O, (2, 0): S, (3, 0): W,
    (0, 1): N | W, (1, 1): N | O, (2, 1): O | S, (3, 1): S | W,
    (0, 2): None, (1, 2): None, (2, 2): None, (3, 2): None,
}
PFOSTEN = {(0, 2): "NW", (1, 2): "NO", (2, 2): "SO", (3, 2): "SW"}
# Original-Palisadenkacheln je Automap-Kachelsatz: Kachel -> Wandbits (feste Regel, siehe oben)
# und Ersatz in Quelle 1 beim Erzeugen der Layouts; waagrecht/senkrecht liefern die Pixel
PALISADEN = {
    "CITYPART.NVF": {
        "waagrecht": 222, "senkrecht": 223,
        "kacheln": {222: (N, (0, 0)), 223: (W, (3, 0)), 224: (N | W, (0, 1)),
                    225: (W, (3, 0)), 226: (0, (0, 2)), 227: (N, (0, 0))},
    },
}


# Phex-Tempel: Tueren stehen nur im Ereignis PT14 (Feld -> Tuer, offene Kachel), nicht in der Tabelle
PHEXTEMPEL_TUEREN = [{"feld": "(3,30)", "tuer": 13, "kachel_offen": "0x2d"},
                     {"feld": "(14,28)", "tuer": 12, "kachel_offen": "0x2c"},
                     {"feld": "(7,3)", "tuer": 17, "kachel_offen": "0x2f"},
                     {"feld": "(18,12)", "tuer": 16, "kachel_offen": "0x2f"},
                     {"feld": "(20,13)", "tuer": 15, "kachel_offen": "0x2e"}]


def tueren_je_karte():
    """Kartenname -> Tuerliste [{feld, tuer, kachel_offen}] und DOOR.DAT-Saetze nach Nummer"""
    daten = json.loads(DUNGEONS.read_text(encoding="utf-8"))
    karten = {"PHEXTEMP": PHEXTEMPEL_TUEREN}
    for ebene in daten["binge"]["ebenen"] + daten["blutzinnen"] + daten["tempel_des_namenlosen"]:
        if ebene.get("tueren"):
            karten[ebene["karte"]] = ebene["tueren"]
    return karten, {t["nr"]: t for t in daten["tueren"]}


# Felder des Türsystems ohne Türmodell, die man im Original ansprechen kann (Trefferfläche mit eigenem Objektcode,
# das Ereignis ruft das Türsystem auf): der Block (13,3) in Binge 7 (Tür 166, Objektcode 0x67, B7-6-Block)
TUER_OBJEKTE = {"K7BLOCK.3D"}


def ist_tuer(eintrag):
    return eintrag is not None and ("DOOR" in eintrag["modell"].upper() or eintrag["modell"].upper() in TUER_OBJEKTE)


def frame(atlas, index):
    x, y = (index % ATLAS_SPALTEN) * KACHEL, (index // ATLAS_SPALTEN) * KACHEL
    return atlas.crop((x, y, x + KACHEL, y + KACHEL))


def wandbild(atlas, info):
    """Atlas der eigenen Palisadenkacheln: Boden aus der waagrechten Kachel (Palisadenzeilen durch
    Bodenzeilen darunter ersetzt), Palisade (2 px) ganz an den Rand, Schatten (1 px) daneben im Feld"""
    quer = frame(atlas, info["waagrecht"])
    hoch = frame(atlas, info["senkrecht"])
    boden = quer.copy()
    boden.paste(quer.crop((0, 10, KACHEL, 13)), (0, 7))
    zeilen = [[quer.getpixel((x, y)) for x in range(KACHEL)] for y in (7, 8)]
    schatten_quer = [quer.getpixel((x, 9)) for x in range(KACHEL)]
    spalten = [[hoch.getpixel((x, y)) for y in range(KACHEL)] for x in (7, 8)]
    schatten_hoch = [hoch.getpixel((9, y)) for y in range(KACHEL)]
    rand = KACHEL - 1

    def kante(bild, bits):
        # erst alle Schatten, dann die Palisaden darueber (Ecken bleiben Palisade)
        for bit, y in ((N, 2), (S, rand - 2)):
            if bits & bit:
                for x in range(KACHEL):
                    bild.putpixel((x, y), schatten_quer[x])
        for bit, x in ((W, 2), (O, rand - 2)):
            if bits & bit:
                for y in range(KACHEL):
                    bild.putpixel((x, y), schatten_hoch[y])
        for bit, y0 in ((N, 0), (S, rand - 1)):
            if bits & bit:
                for dy in range(2):
                    for x in range(KACHEL):
                        bild.putpixel((x, y0 + dy), zeilen[dy][x])
        for bit, x0 in ((W, 0), (O, rand - 1)):
            if bits & bit:
                for dx in range(2):
                    for y in range(KACHEL):
                        bild.putpixel((x0 + dx, y), spalten[dx][y])

    def pfosten(bild, ecke):
        x0 = 0 if "W" in ecke else rand - 1
        y0 = 0 if ecke.startswith("N") else rand - 1
        sx = 2 if "W" in ecke else rand - 2          # Schatten zur Feldmitte hin
        sy = 2 if ecke.startswith("N") else rand - 2
        for d in range(3):
            bild.putpixel((min(x0, sx) + d, sy), schatten_quer[min(x0, sx) + d])
        for d in range(2):
            bild.putpixel((sx, y0 + d), schatten_hoch[y0 + d])
        for dy in range(2):
            for dx in range(2):
                bild.putpixel((x0 + dx, y0 + dy), zeilen[dy][x0 + dx])

    ausgabe = Image.new("RGBA", (4 * KACHEL, 3 * KACHEL), (0, 0, 0, 0))
    for (ax, ay), bits in WAND_KACHELN.items():
        bild = boden.copy()
        if bits is None:
            pfosten(bild, PFOSTEN[(ax, ay)])
        else:
            kante(bild, bits)
        ausgabe.paste(bild, (ax * KACHEL, ay * KACHEL))
    return ausgabe


def tres_wert(wert):
    if isinstance(wert, bool):
        return "true" if wert else "false"
    if isinstance(wert, int):
        return str(wert)
    return json.dumps(wert, ensure_ascii=False)


def tileset(karte, nvf, atlas_res, frames, wand_res):
    """TileSet-Text: Quelle 0 = Automap-Atlas, Quelle 1 = eigene Palisadenkacheln (falls die Karte
    Palisaden hat). Custom-Data: model, rotation, walkable, has_floor, walls."""
    kacheln = karte["kacheln"]
    palisaden = PALISADEN.get(nvf, {}).get("kacheln", {}) if wand_res else {}
    zeilen = ['[gd_resource type="TileSet" load_steps=%d format=3]' % (4 if wand_res else 3), '',
              '[ext_resource type="Texture2D" path="%s" id="1_atlas"]' % atlas_res]
    if wand_res:
        zeilen.append('[ext_resource type="Texture2D" path="%s" id="2_walls"]' % wand_res)
    zeilen += ['', '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_atlas"]',
               'texture = ExtResource("1_atlas")',
               'texture_region_size = Vector2i(%d, %d)' % (KACHEL, KACHEL)]
    for index in frames:
        pos = "%d:%d/0" % (index % ATLAS_SPALTEN, index // ATLAS_SPALTEN)
        zeilen.append("%s = 0" % pos)
        eintrag = kacheln.get(str(index))
        if eintrag is None:
            continue
        werte = daten(eintrag)
        if ist_tuer(eintrag) or (eintrag.get("offen") and "SEC" in eintrag["modell"].upper()):
            # geschlossene Tuer sperrt, offene (Fluegel oben) ist ein Durchgang
            werte["walkable"] = bool(eintrag.get("offen"))
            if eintrag.get("offen"):
                stamm, endung = eintrag["modell"].rsplit(".", 1)
                # nur Modelle mit bewegten Punkten haben ein _OPEN (nltmap.py export); F3SEC2 z. B. nicht
                if (NLT / "modelle" / ("%s_OPEN.obj" % stamm)).exists():
                    werte["model"] = "%s_OPEN.%s" % (stamm, endung)
        if index in palisaden:
            werte.update(walkable=True, walls=palisaden[index][0])
            if palisaden[index][0] == 0:
                werte["model"] = ""
        for n, wert in enumerate(werte.values()):
            if wert not in ("", 0, False):
                zeilen.append("%s/custom_data_%d = %s" % (pos, n, tres_wert(wert)))
    if wand_res:
        zeilen += ['', '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_walls"]',
                   'texture = ExtResource("2_walls")',
                   'texture_region_size = Vector2i(%d, %d)' % (KACHEL, KACHEL)]
        for (ax, ay), bits in WAND_KACHELN.items():
            pos = "%d:%d/0" % (ax, ay)
            zeilen += ["%s = 0" % pos, "%s/custom_data_2 = true" % pos]
            if bits:
                zeilen += ['%s/custom_data_0 = "%s"' % (pos, PALISADE), "%s/custom_data_4 = %d" % (pos, bits)]
    zeilen += ['', '[resource]', 'tile_size = Vector2i(%d, %d)' % (KACHEL, KACHEL)]
    for n, (name, typ) in enumerate((("model", 4), ("rotation", 2), ("walkable", 1), ("has_floor", 1),
                                     ("walls", 2))):
        zeilen += ['custom_data_layer_%d/name = "%s"' % (n, name), "custom_data_layer_%d/type = %d" % (n, typ)]
    zeilen.append('sources/0 = SubResource("TileSetAtlasSource_atlas")')
    if wand_res:
        zeilen.append('sources/1 = SubResource("TileSetAtlasSource_walls")')
    return "\n".join(zeilen) + "\n"


def daten(eintrag):
    """Custom-Data einer Kachel aus dem Eintrag der Karten-JSON (Reihenfolge = Datenebenen)"""
    leer = int(eintrag["modell_id"]) == 0
    return {"model": "" if leer else eintrag["modell"], "rotation": int(eintrag["richtung"]),
            "walkable": bool(eintrag["begehbar"]), "has_floor": bool(eintrag["hat_boden"]), "walls": 0}


def zellen_daten(zellen):
    """TileMapLayer.tile_map_data: Format 0, je Zelle x, y (int16), Quelle, Atlas-x, Atlas-y,
    Alternative (uint16)"""
    roh = struct.pack("<H", 0) + b"".join(struct.pack("<hhHHHH", x, y, q, ax, ay, 0)
                                           for (x, y), (q, (ax, ay)) in sorted(zellen.items()))
    return base64.b64encode(roh).decode("ascii")


def tuer_knoten(karte, tueren, saetze, item_pfade):
    """[(Knotentext, [Schluessel-Pfade])] je Tuer der Karte; Felder ohne Tuermodell (Geheimtueren,
    Bloecke: die oeffnen Ereignisse) bekommen keinen Knoten"""
    knoten = []
    breite = karte["breite"]
    for tuer in tueren:
        x, y = (int(v) for v in tuer["feld"].strip("()").split(","))
        if not (0 <= x < breite and 0 <= y < karte["hoehe"]):
            continue
        kachel = karte["kachel_je_feld"][y * breite + x]
        if not ist_tuer(karte["kacheln"].get(str(kachel))):
            print("  %s: Tuer %d auf (%d,%d) steht auf %s - kein Feldobjekt (Ereignis)"
                  % (karte["name"], tuer["tuer"], x, y, karte["kacheln"].get(str(kachel), {}).get("modell")))
            continue
        satz = saetze.get(tuer["tuer"], {})
        offen = int(str(tuer["kachel_offen"]), 0)
        schluessel = [item_pfade[satz["schluessel"]]] if satz.get("schluessel") in item_pfade else []
        zeilen = ['[node name="Door_%d" type="Node2D" parent="Fields"]' % tuer["tuer"],
                  'script = ExtResource("4_door")',
                  "cell = Vector2i(%d, %d)" % (x, y), "door_number = %d" % tuer["tuer"],
                  "lock_type = %d" % satz.get("schloss_typ", 0),
                  "open_tile = Vector2i(%d, %d)" % (offen % ATLAS_SPALTEN, offen // ATLAS_SPALTEN)]
        if satz.get("zustand"):
            zeilen.append("state = %d" % satz["zustand"])
        if satz.get("falle", 255) != 255:
            zeilen.append("trapped = true")
            if (karte["name"], satz["falle"]) in FALLEN_MERKER:
                zeilen.append('trap_disarmed_flag = &"%s"' % FALLEN_MERKER[(karte["name"], satz["falle"])])
        knoten.append((zeilen, schluessel))
    return knoten


def gebaeude_felder(karte):
    """[(x, y, SUBLOCS-Nummer)] der Gebaeude einer Stadtkarte.

    Quelle sind die Gebaeudekoordinaten des Originals (`tools/daten/orte.json`,
    ORTE_UND_EREIGNISSE.md). Das MAD-Zweitbyte taugt dafuer nicht: bei Lowangen, Tjolmar und
    Finsterkoppen ist es leer, bei Gashok und Tiefhusen teils veraltet (das Original liest es
    nicht, siehe OFFENE_PUNKTE.md F14). Ohne Eintrag in orte.json gilt das Zweitbyte.
    """
    breite = karte["breite"]
    stadt = ORTE_STAEDTE.get(karte["name"])
    if stadt is None:
        return [(i % breite, i // breite, STADT_BASIS[karte["name"]] + lokal - 1)
                for i, lokal in enumerate(karte["subloc_je_feld"]) if lokal]
    liste = json.load(open(ORTE_JSON, encoding="utf-8"))["staedte"][stadt]["gebaeude"]
    return [(g["x"], g["y"], g["sublocs"]) for g in liste
            if isinstance(g["sublocs"], int) and isinstance(g["ortscode"], int)]


def eingang_knoten(karte, sublocs):
    """[(Knotentext, Datensatz-Pfad oder None)] je Gebaeude der Karte"""
    name, breite = karte["name"], karte["breite"]
    knoten = []

    def richtung(x, y):
        return int(karte["kacheln"][str(karte["kachel_je_feld"][y * breite + x])]["richtung"])

    if name in STADT_BASIS:
        for x, y, nummer in gebaeude_felder(karte):
            if nummer >= len(sublocs):
                continue
            eintrag = sublocs[nummer]
            art = GEBAEUDE_ARTEN.get(eintrag["gebaeudetyp_id"])
            if art is None:
                continue
            pfad = None
            zeilen = ['[node name="%s_%d_%d" type="Node2D" parent="Fields"]' % (art[0], x, y),
                      'script = ExtResource("6_entrance")', "cell = Vector2i(%d, %d)" % (x, y),
                      "building_type = %d" % eintrag["gebaeudetyp_id"], "entrance = %d" % richtung(x, y)]
            if art[1] and eintrag.get("subdatei_index") is not None:
                treffer = sorted((GEBAEUDE / art[1]).glob("%03d*.tres" % eintrag["subdatei_index"]))
                if treffer:
                    pfad = "res://assets/nlt/data/buildings/%s/%s" % (art[1], treffer[0].name)
            elif eintrag.get("subdatei_index") is not None:
                zeilen.append("building_number = %d" % eintrag["subdatei_index"])
            knoten.append((zeilen, pfad))
    if name in MARKTSTAENDE:
        markt, tag, felder = MARKTSTAENDE[name]
        for stand, (x, y) in enumerate(felder, 1):
            knoten.append(([
                '[node name="MarketStall_%d" type="Node2D" parent="Fields"]' % stand,
                'script = ExtResource("6_entrance")', "cell = Vector2i(%d, %d)" % (x, y),
                "building_type = %d" % LADEN, "entrance = %d" % richtung(x, y),
                "market = %d" % markt, "stall_kind = %d" % stand, "market_weekday = %d" % tag], None))
    return knoten


def szenen_uid(pfad, name):
    """UID der Kartenszene: die vorhandene, sonst fest aus dem Kartennamen (Godot-Textform
    ResourceUID::id_to_text: Ziffern a-y und 0-8, Basis 34)"""
    if pfad.exists():
        treffer = re.search(r'uid="(uid://[a-z0-9]+)"', pfad.read_text(encoding="utf-8").split("\n", 1)[0])
        if treffer:
            return treffer.group(1)
    zahl = int.from_bytes(hashlib.sha256(("karte:" + name).encode()).digest()[:8], "little") & (2 ** 63 - 1)
    text = ""
    while zahl:
        ziffer = zahl % 34
        text = (chr(ord("a") + ziffer) if ziffer < 25 else chr(ord("0") + ziffer - 25)) + text
        zahl //= 34
    return "uid://" + text


def szene(karte, tileset_res, zellen, tueren=(), eingaenge=(), uid=""):
    name = karte["name"]
    beschriftungen = ", ".join("Vector2i(%d, %d): %s" % (b["x"], b["y"], json.dumps(b["text"], ensure_ascii=False))
                               for b in karte["beschriftungen"])
    extern = ['[ext_resource type="Script" path="%s" id="1_layout"]' % LAYOUT_SKRIPT,
              '[ext_resource type="TileSet" path="%s" id="2_tiles"]' % tileset_res,
              '[ext_resource type="TileSet" path="%s" id="3_arrows"]' % PFEILE_TILESET]
    felder = ['[node name="Fields" type="Node2D" parent="."]', ''] if tueren or eingaenge else []
    if eingaenge:
        extern.append('[ext_resource type="Script" path="%s" id="6_entrance"]' % EINGANG_SKRIPT)
        daten_ids = {}
        for zeilen, pfad in eingaenge:
            if pfad and pfad not in daten_ids:
                daten_ids[pfad] = "%d_data" % (100 + len(daten_ids))
                extern.append('[ext_resource type="Resource" path="%s" id="%s"]' % (pfad, daten_ids[pfad]))
            felder += zeilen + (['data = ExtResource("%s")' % daten_ids[pfad]] if pfad else []) + ['']
    if tueren:
        extern += ['[ext_resource type="Script" path="%s" id="4_door"]' % DOOR_SKRIPT,
                   '[ext_resource type="Script" path="%s" id="5_item"]' % ITEM_SKRIPT]
        schluessel_ids = {}
        for zeilen, schluessel in tueren:
            for pfad in schluessel:
                if pfad not in schluessel_ids:
                    schluessel_ids[pfad] = "%d_key" % (6 + len(schluessel_ids))
                    extern.append('[ext_resource type="Resource" path="%s" id="%s"]' % (pfad, schluessel_ids[pfad]))
            if schluessel:
                zeilen = zeilen + ['keys = Array[ExtResource("5_item")]([%s])' % ", ".join(
                    'ExtResource("%s")' % schluessel_ids[pfad] for pfad in schluessel)]
            felder += zeilen + ['']
    return "\n".join([
        '[gd_scene load_steps=%d format=4 uid="%s"]' % (len(extern) + 1, uid), ''] + extern + ['',
        '[node name="%s" type="Node2D"]' % name,
        'script = ExtResource("1_layout")',
        'labels = Dictionary[Vector2i, String]({%s})' % beschriftungen, '',
        '[node name="Grid" type="TileMapLayer" parent="."]',
        'texture_filter = 1',
        'tile_map_data = PackedByteArray("%s")' % zellen_daten(zellen),
        'tile_set = ExtResource("2_tiles")', '',
        '[node name="Start" type="TileMapLayer" parent="."]',
        'texture_filter = 1',
        'tile_set = ExtResource("3_arrows")', '',
    ] + felder)


## Werte je Ort des Originals fuer die Ortsszene (G18.9, frueher Tabellen in map_loader.gd und magic.gd):
## Ortsart (0 Stadt, 1 Sumpf, 2 Dungeon), Szenenpalette (Feld 4 der Orts- und Dungeontabellen des Originals),
## Musikstueck (Feld 6, Nummer in FX.DAT), Startplatz (Feld, Blick 0 N 1 O 2 S 3 W: Staedte wie die erste Ankunft von
## der Reise, REISE.md 3; Dungeons wie ihr Eingang, DUNGEONS.md, REISE.md 7),
## Dungeonnummer (DUNGEONS.md) und Grundwerte der Lichttabelle (je Dungeonnummer). Wasser: in den Staedten W1
## (Kachelmodell 3), im Sumpf SU-15 (Kacheltyp 10). Finsterkoppen (Aussenort und Halle auf einer Karte) gilt ganz als Stadt.
STADT, SUMPF, DUNGEON = 0, 1, 2
MUSIK = {28: "028_KVIRASIM", 29: "029_GASHOK", 30: "030_FINSTER", 31: "031_LOWANGEN", 32: "032_TIEFHUS",
         33: "033_TJOLMAR", 36: "036_PHEXTEMP", 37: "037_BLUT", 38: "038_BINGE", 41: "041_FINAL", 42: "042_SWAMP"}
WASSER_STADT = ("res://data/dsa/events/stadt_gemein.devt", "stadt.W1")
WASSER_SUMPF = ("res://data/dsa/events/dungeon_suempfe.devt", "suempfe.SU-15")
ORTSWERTE = {
    # Karte: (Ortsart, Palette, Musik, Startfeld, Blick, Dungeon, Licht, Wasser, Ereignisort)
    "KVIRASIM": (STADT, "TOWNPAL", 28, (16, 16), 2, 0, None, WASSER_STADT, ""),
    "GASHOK": (STADT, "TOWNPAL", 29, (13, 2), 0, 0, None, WASSER_STADT, ""),
    "FINSTER": (STADT, "TOWNPAL", 30, (29, 12), 3, 9, (8, 28), WASSER_STADT, ""),
    "LOWANGEN": (STADT, "TOWNPAL", 31, (12, 42), 3, 0, None, WASSER_STADT, ""),
    "TIEFHUS": (STADT, "TOWNPAL", 32, (23, 35), 2, 0, None, WASSER_STADT, ""),
    "TJOLMAR": (STADT, "TOWNPAL", 33, (13, 20), 1, 0, None, WASSER_STADT, ""),
    "NATURE": (SUMPF, "NATPAL", 42, (41, 31), 2, 4, None, WASSER_SUMPF, ""),
    "PHEXTEMP": (DUNGEON, "PHEXTEMP", 36, (16, 27), 2, 5, (16, 26), None, ""),
    "FINAL1": (DUNGEON, "FIN1PAL", 41, (28, 1), 0, 1, (16, 31), None, ""),
    "FINAL2": (DUNGEON, "FIN2PAL", 41, (29, 11), 1, 2, (14, 22), None, ""),
    "FINAL3": (DUNGEON, "FIN3PAL", 41, (19, 29), 0, 3, (12, 22), None, ""),
    "BLUT1": (DUNGEON, "BLUT", 37, (30, 4), 1, 6, (14, 22), None, ""),
    "BLUT2": (DUNGEON, "BLUT", 37, (6, 23), 1, 7, (14, 22), None, ""),
    "BLUT3": (DUNGEON, "BLUT", 37, (2, 16), 1, 8, (14, 22), None, ""),
    "BINGE2": (DUNGEON, "BING2PAL", 38, (9, 1), 0, 10, (12, 28), None, ""),
    "BINGE3": (DUNGEON, "BING2PAL", 38, (1, 14), 3, 11, (12, 28), None, ""),
    "BINGE4": (DUNGEON, "BING2PAL", 38, (12, 11), 2, 12, (12, 28), None, ""),
    "BINGE5": (DUNGEON, "BING2PAL", 38, (1, 18), 3, 13, (12, 28), None, ""),
    # Ebene 6 zweimal wie im Original: 6A Becken leer (Dungeon 14), 6B voll (Dungeon 15); Ereignisort beider BINGE6
    "BINGE6A": (DUNGEON, "BING2PAL", 38, (4, 3), 0, 14, (12, 28), None, "BINGE6"),
    "BINGE6B": (DUNGEON, "BING2PAL", 38, (1, 18), 3, 15, (12, 28), None, "BINGE6"),
    "BINGE7": (DUNGEON, "BING2PAL", 38, (15, 1), 2, 16, (12, 28), None, ""),
    # die bemalte Testkarte, ein abgewandeltes Kvirasim (ohne Startfeld: Startpfeil der Layout-Szene)
    "testmap": (STADT, "TOWNPAL", 28, None, 0, 0, None, WASSER_STADT, "KVIRASIM"),
}


def ortsszene(name):
    """3D-Szene des Orts: MapLoader mit dem Kartennamen und den Werten des Originals (`ORTSWERTE`), darunter Props
    fuer eigene Objekte."""
    werte = ORTSWERTE.get(name)
    ext = ['[ext_resource type="Script" path="res://locations/map_loader.gd" id="1_map"]']
    props = ['script = ExtResource("1_map")']
    if name != "testmap":
        props.append('map = "%s"' % name)
    if werte:
        art, palette, musik, start, blick, dungeon, licht, wasser, ereignisort = werte
        if musik:
            ext.append('[ext_resource type="Resource" path="res://audio/music/dsa/%s.tres" id="2_music"]' % MUSIK[musik])
        props.append("place = %d" % art)
        if ereignisort:
            props.append('event_place = "%s"' % ereignisort)
        if start:
            props += ["start_field = Vector2i(%d, %d)" % start, "start_facing = %d" % blick]
        if dungeon:
            props.append("dungeon_number = %d" % dungeon)
        if licht and licht != (12, 28):
            props.append("dungeon_shade = Vector2i(%d, %d)" % licht)
        props.append('palette = "%s"' % palette)
        if musik:
            props.append('music = ExtResource("2_music")')
        if wasser:
            props += ['water_event_file = "%s"' % wasser[0], 'water_event_id = "%s"' % wasser[1]]
    return ('[gd_scene load_steps=%d format=3]\n\n%s\n\n[node name="%s" type="Node3D"]\n%s\n\n'
            '[node name="Props" type="Node3D" parent="."]\n' % (len(ext) + 1, "\n".join(ext), name, "\n".join(props)))


def zellen_der_karte(karte, nvf, mit_waenden):
    """Feld -> (Quelle, Atlaskoordinate) fuer jedes Feld der Karte. Auch Kachel 0 gehoert dazu: in
    der Automap ein schwarzer Frame, in 3D aber meist begehbarer Boden (FLOOR.3D). Palisaden werden
    durch die eigenen Kantenkacheln ersetzt."""
    ersatz = PALISADEN.get(nvf, {}).get("kacheln", {}) if mit_waenden else {}
    zellen = {}
    breite = karte["breite"]
    for i, kachel in enumerate(karte["kachel_je_feld"]):
        feld = (i % breite, i // breite)
        if kachel in ersatz:
            zellen[feld] = (1, ersatz[kachel][1])
        else:
            zellen[feld] = (0, (kachel % ATLAS_SPALTEN, kachel // ATLAS_SPALTEN))
    return zellen


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--neu", action="store_true", help="auch vorhandene Kartenszenen neu schreiben (fragt nach)")
    ap.add_argument("--ja", action="store_true", help="mit --neu: ohne Rueckfrage ueberschreiben")
    ap.add_argument("--nur", help="nur diese Karten, durch Komma getrennt")
    a = ap.parse_args()
    if not KARTEN.is_dir():
        sys.exit("Keine Karten unter %s - erst 'nltmap.py export' laufen lassen." % KARTEN)
    ZIEL.mkdir(parents=True, exist_ok=True)
    nur = set(a.nur.upper().split(",")) if a.nur else None
    SZENEN.mkdir(parents=True, exist_ok=True)
    if a.neu:
        betroffen = sorted(p.stem for p in SZENEN.glob("*.tscn")
                           if p.stem.isupper() and (not nur or p.stem in nur))
        if betroffen:
            print("WARNUNG: --neu ueberschreibt %d vorhandene Kartenszenen in %s (eigene Aenderungen, "
                  "Ausloeser-Ebenen gehen verloren):\n  %s"
                  % (len(betroffen), SZENEN.relative_to(REPO), ", ".join(betroffen)))
            if not a.ja and input("Wirklich ueberschreiben? (ja/nein) ").strip().lower() != "ja":
                sys.exit("Abgebrochen, nichts geschrieben.")
    tueren, saetze = tueren_je_karte()
    item_pfade = {int(f.name[:3]): "res://assets/nlt/items/" + f.name for f in ITEMS.glob("*.tres")}
    sublocs = json.loads(SUBLOCS.read_text(encoding="utf-8"))["eintraege"]
    neu = behalten = orte = 0
    for pfad in sorted(KARTEN.glob("*.json")):
        karte = json.loads(pfad.read_text(encoding="utf-8"))
        name, nvf = karte["name"], karte.get("automap_nvf") or ""
        if nur and name not in nur:
            continue
        atlas_pfad = AUTOMAP / (Path(nvf).stem + "_atlas.png")
        if not atlas_pfad.exists():
            print("%s: Automap-Atlas %s fehlt - 'nltmap.py automap' laufen lassen." % (name, atlas_pfad.name))
            continue
        atlas = Image.open(atlas_pfad).convert("RGBA")
        # angelegt wird jede Kachel mit Bild oder Bedeutung (Frame 0 ist durchsichtig, aber meist
        # begehbarer Boden)
        frames = sorted({i for i in range((atlas.height // KACHEL) * ATLAS_SPALTEN)
                         if frame(atlas, i).getbbox() is not None}
                        | {int(k) for k in karte["kacheln"]} | set(karte["kachel_je_feld"]))
        mit_waenden = nvf in PALISADEN and any(k["modell"] == PALISADE for k in karte["kacheln"].values())
        wand_res = None
        if mit_waenden:
            wand_pfad = ZIEL / (Path(nvf).stem + "_walls.png")
            wandbild(atlas, PALISADEN[nvf]).save(wand_pfad)
            wand_res = "res://assets/nlt/maps/" + wand_pfad.name
        tileset_res = "res://assets/nlt/maps/%s_tileset.tres" % name
        (ZIEL / (name + "_tileset.tres")).write_text(
            tileset(karte, nvf, "res://assets/nlt/automap/" + atlas_pfad.name, frames, wand_res), encoding="utf-8")
        ORTE.mkdir(parents=True, exist_ok=True)
        ort_pfad = ORTE / (name + ".tscn")
        if not ort_pfad.exists():
            ort_pfad.write_text(ortsszene(name), encoding="utf-8", newline="\n")
            orte += 1
        szene_pfad = SZENEN / (name + ".tscn")
        if szene_pfad.exists() and not a.neu:
            behalten += 1
            continue
        knoten = tuer_knoten(karte, tueren.get(name, []), saetze, item_pfade)
        szene_pfad.write_text(szene(karte, tileset_res, zellen_der_karte(karte, nvf, mit_waenden), knoten,
                                    eingang_knoten(karte, sublocs), szenen_uid(szene_pfad, name)),
                              encoding="utf-8")
        neu += 1
    print("%d Kartenszenen geschrieben, %d vorhandene behalten (--neu ueberschreibt) -> %s"
          % (neu, behalten, SZENEN.relative_to(REPO)))
    print("%d Ortsszenen neu angelegt -> %s" % (orte, ORTE.relative_to(REPO)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
