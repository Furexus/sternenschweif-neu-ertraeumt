#!/usr/bin/env python3
"""kampf_godot.py - Kampfgrafik und Kampfdaten für Godot (Kampfszenen, docs/formate/KAMPFSZENEN.md).

Schreibt nach godot/assets/nlt/fight/ (nicht im Repo, Originaldaten):

  backgrounds/<name>.png        Kampfhintergründe (DUNGBACK, CITYBACK, LANDBACK, SHIPBACK), Index 0 schwarz, außerhalb des
                                Bretts durchsichtig
  atlas/board.png               Rasterrauten: 124 (blau, Wegmarkierung), 125, Sperrmarke (rot, nur Editor) und die
                                eigenen Rauten aus godot/assets/eigen/fight/ (Raster, begehbar, außer Reichweite,
                                rot: von hier aus angreifbar)
  atlas/floor.png               18×9-Bodenstücke ohne Rand, aus dem Inneren von Rasterfeldern der Hintergründe
  atlas/objects.png             alle FIGHTOBJ-Bilder außer 126/127 (nicht isometrisch)
  iso_chars/<figur>/<animation>/<figur>_<animation>_<blick>_NNN.png   alle Bilder jeder Kampffigur
  iso_chars/<figur>/<figur>.json   Maße und Versätze dieser Figur (für FightFigure)
  portraits/<figur>.png         Gegnerbild im Kampfmenü (MONPICS.NVF)
  special/fire_demon/           Feuerdämon (Sonderkampf 0x495, FG.ACE): Bilder je Animation + animations.json
  special/dragon/               Drache Arkandor (Sonderkampf 0x493): alle Gruppen von DR_PARTS.ACE (<id>/NNN.png),
                                DR_MAGIC.NVF (magic.png) und animations.json
  manifest.json                 Atlanten, Figuren, alle Monster und alle 171 Kämpfe sowie die Sonderkämpfe 0x493/0x495
                                (Nummern 1171/1173, `special`; für godot/tools/build_fight_assets.gd)

Sammelgrafiken (Atlas): ein Raster aus Einheiten von 8 × 8 px; jedes Bild belegt ganze Einheiten
(size_in_atlas) und liegt oben links in seinem Platz. Godot zeichnet die Kachel bei
Zellmitte − Platzgröße/2 − texture_origin; texture_origin = −Platzgröße/2 − top_left.

Lage auf dem Brett (KAMPF.md 8.1): Fußpunkt eines Feldes = Mitte der Feldraute; top_left = linke obere
Ecke relativ zum Fußpunkt:
  Rasterraute 124/125: (−11, −5)     Bodenstück 18×9: (−9, −4)
  FIGHTOBJ n: (−Breite // 2, −Höhe) + Versatz[n] aus der Tabelle fightobj_versatz (nur n < 96)
  Figur: Gruppenanker (dx, dy) + Bildversatz (dx, dy)

Farben der FIGHTOBJ-Bilder: Arbeitspalette = Szenenpalette des Ortes, Plätze 96–127 vom Hintergrund-AIF
(KAMPFSZENEN.md 5). Standard TOWNPAL + CITYBACK; dazu Atlanten je Szenenpalette und Hintergrund (`palette_atlases`
im Manifest, atlas/objects_<palette>_<hintergrund>.png). Die Figuren-ACE belegen ihre Farben selbst; Index 0 und
254 sind durchsichtig.

  python tools/kampf_godot.py
"""

import argparse
import json
import os
import sys

from PIL import Image

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(REPO, "tools"))
import kampf  # noqa: E402

EXT = os.path.join(REPO, "extracted", "STAR")
ZIEL = os.path.join(REPO, "godot", "assets", "nlt", "fight")
EIGEN = os.path.join(REPO, "godot", "assets", "eigen", "fight")
EINHEIT = 8
ATLAS_BREITE = 512
HINTERGRUENDE = ["DUNGBACK", "CITYBACK", "LANDBACK", "SHIPBACK"]   # Szenario-Hintergrund 0–3 (KAMPF.md 8.1)
# Hintergründe der Sonderkämpfe mit Objekten auf dem Brett (KAMPF.md 16.5): nur Farbatlanten, keine Bodenstücke
SONDER_HINTERGRUENDE = ["DRAGON_1"]
NICHT_ISOMETRISCH = {126, 127}
UNSICHTBAR = {87, 88, 89, 90}         # Sperrfelder 0x89–0x8C: nur Index 0, belegen das Brett (KAMPF.md 8.3)
# Objekte, die keine Sichtlinie sperren (KAMPF.md 12.3; Vermutung: niedrige Objekte)
DURCHSICHTIG = {40, 41, 42, 43, 44, 74, 75, 76, 77, 78, 79, 93, 98, 99, 100, 101, 106, 107, 155}

# Kampffiguren: ACE → sprechender Ordnername. Helden nach Klasse und Geschlecht (KAMPFGRAFIK.md 4),
# Gegner nach Sprite-ID (MONSTER.DAT Byte 1; STAR-Index 0xB5 + Sprite).
KLASSEN = {"GAUKLE": "jester", "JAEGER": "hunter", "KRIEGE": "warrior", "STREUN": "rogue", "THORWA": "thorwaler",
           "ZWERG": "dwarf", "HEXE": "witch", "DRUIDE": "druid", "MAGIER": "mage", "ELF": "elf"}
HELDEN = {f"{g}_{k}": f"{g.lower()}_{n}" for g in ("M", "W") for k, n in KLASSEN.items()}
HELDEN["THURAZZ"] = "thurazz"
GEGNER = {20: ("OGER", "ogre"), 21: ("ORK", "orc"), 22: ("GOBLIN", "goblin"), 23: ("DAEMON", "demon_heshthot"),
          24: ("TIGER", "sabretooth_tiger"), 25: ("SKELETT", "skeleton"), 26: ("WSCHRAT", "forest_troll"),
          27: ("MUMIE", "mummy"), 28: ("HARPYIE", "harpy"), 29: ("SPINNE", "spider"), 30: ("SCHROETE", "stag_beetle"),
          31: ("ZOMBIE", "zombie"), 32: ("PIRAT", "pirate"), 33: ("RAEUBER", "robber"), 34: ("SMAGIER", "black_mage"),
          35: ("STEPPENH", "steppe_dog"), 36: ("WALDLOEW", "forest_lion"), 37: ("GRIMWOLF", "grim_wolf"),
          38: ("GOLEM", "golem"), 39: ("TROLL", "troll"), 40: ("GHUL", "ghoul"), 41: ("ZANT", "zant"),
          42: ("SUMPFRAN", "swamp_rat"), 43: ("FEUERGEI", "fire_spirit"), 44: ("WASSERSP", "gargoyle"),
          45: ("RHAUPTM", "robber_captain"), 46: ("KRIEGER", "warrior"), 47: ("STREUNER", "rogue"),
          48: ("JAEGER", "hunter"), 49: ("BUETTEL", "bailiff"), 50: ("KRIEGSOG", "war_ogre"),
          51: ("KMAGIER", "battle_mage"), 52: ("RITTER", "knight"), 53: ("KHUND1", "fighting_dog"),
          54: ("KHUND2", "war_dog"), 55: ("MENSCH", "human"), 56: ("GARDIST", "guard"), 57: ("GHAUPTMA", "guard_captain"),
          58: ("BETTLER", "beggar"), 59: ("KAMPFORK", "orc_veteran"), 60: ("KAUFMANN", "merchant"),
          61: ("ADELIGER", "noble"), 62: ("PRIESTER", "priest"), 63: ("SKRIEGER", "skeleton_warrior"),
          64: ("UZWERG", "dwarf_u"), 65: ("ELF", "elf"), 66: ("SCHLINGE", "strangler"), 67: ("THORWALE", "thorwaler"),
          68: ("ZWERG", "dwarf")}

# Effektfigur FIGHTDIV.ACE (Figur 0x91, KAMPFGRAFIK.md 6.1): Animations-ID → Name; die Geschoss-
# gruppen 204–207 und 241–248 behalten ihre Nummer (Zuordnung zu Waffe und Richtung offen)
EFFEKTE = {216: "glitter", 217: "fly_agaric", 218: "campfire", 231: "cloud_green", 232: "sparks",
           233: "fireball", 234: "cloud_grey", 235: "cloud_white", 236: "flash", 237: "swirl_blue",
           238: "swirl_red", 239: "star_white", 240: "star_blue"}

# Animations-IDs (KAMPFGRAFIK.md 3) → Name; Vierergruppen: ID = Basis + 2 · Blick (0 SO, 1 SW, 2 NW, 3 NO).
# step (14–20) geht ein Feld, double_step (22–28) zwei Felder in einer Richtung.
BLICK4 = ["se", "sw", "nw", "ne"]
BLICK8 = ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
VIERER = {14: "step", 22: "double_step", 30: "magic_hit", 39: "attack_sword", 55: "attack_dagger", 63: "attack_blunt",
          71: "attack", 79: "parry_sword", 95: "parry_dagger", 103: "parry_blunt", 111: "parry", 119: "cast", 127: "cast2",
          135: "throw", 143: "shoot", 151: "throw_spear", 159: "item_effect", 167: "apply_item_target"}


def animation(gid):
    """Animations-ID → (Name, Blick)."""
    if 1 <= gid <= 8:
        return "stand", BLICK8[gid - 1]
    if gid == 9:
        return "corpse", "-"
    if 10 <= gid <= 13:
        return "lying", BLICK4[gid - 10]
    if gid == 38:
        return "die", "-"
    if 175 <= gid <= 178:
        return "fall", BLICK4[gid - 175]
    if 179 <= gid <= 186:
        return "stand_bow", BLICK8[gid - 179]
    if 187 <= gid <= 194:
        return "stand_spear", BLICK8[gid - 187]
    if 195 <= gid <= 198:
        return "petrified", BLICK4[gid - 195]
    for basis, name in VIERER.items():
        if basis <= gid < basis + 8 and (gid - basis) % 2 == 0:
            return name, BLICK4[(gid - basis) // 2]
    return f"id{gid:03d}", "-"


def gerade(im):
    """Rechts/unten auf gerade Breite und Höhe auffüllen (durchsichtig)."""
    w, h = im.size
    if w % 2 == 0 and h % 2 == 0:
        return im
    neu = Image.new("RGBA", (w + w % 2, h + h % 2), (0, 0, 0, 0))
    neu.paste(im, (0, 0))
    return neu


def farbe(hexwert):
    return [int(hexwert[i:i + 2], 16) for i in (0, 2, 4)]


def lade_palette(name):
    with open(os.path.join(EXT, name), encoding="utf-8") as f:
        return json.load(f)["colors"]


def kampfpalette(szene, hintergrund):
    """Arbeitspalette im Kampf (KAMPFSZENEN.md 5): Die Szenenpalette des Ortes (TOWNPAL, NATPAL …); das
    Hintergrund-AIF setzt nur die Plätze 96–127. Fehlt ein Platz, bleibt er Weiß."""
    sz = lade_palette(os.path.join("AIF", szene + "_palette.json"))
    hg = lade_palette(os.path.join("AIF", hintergrund + "_palette.json"))
    pal = []
    for i in range(256):
        pal += farbe((hg[i] if 96 <= i < 128 else sz[i]) or "FFFFFF")
    return pal


def mit_palette(pfad, pal):
    """Indexbild mit fremder Palette, Index 0 durchsichtig."""
    o = Image.open(pfad)
    maske = o.point(lambda v: 255 if v else 0).convert("L")
    o = o.copy()
    o.putpalette(pal)
    rgba = o.convert("RGBA")
    rgba.putalpha(maske)
    return rgba


def figurenbild(pfad):
    """ACE-Bild einer Kampffigur: Index 0 und 254 durchsichtig (254 = weißer Rand um Gegner wie den Oger)."""
    o = Image.open(pfad)
    rgba = o.convert("RGBA")
    rgba.putalpha(o.point(lambda v: 0 if v in (0, 254) else 255).convert("L"))
    return rgba


def rand_durchsichtig(im):
    """Schwarz außerhalb des Bretts durchsichtig (Nutzerwunsch 19.12.2026: dort scheint der Sternenhimmel des
    Kampfbildschirms durch). Das Brett der vier Szenario-Hintergründe ist ein konvexes Parallelogramm: je Zeile ist
    alles Schwarz vor dem ersten und nach dem letzten nicht schwarzen Bildpunkt außerhalb. Schwarz im Brett
    (Rasterlinien, Index 0) bleibt; die Bilder der Sonderkämpfe (Höhle, Feuerdämon) bleiben ganz, wie sie sind."""
    im = im.convert("RGBA")
    px = im.load()
    breite, hoehe = im.size
    for y in range(hoehe):
        farbig = [x for x in range(breite) if px[x, y][:3] != (0, 0, 0)]
        links, rechts = (farbig[0], farbig[-1]) if farbig else (breite, breite - 1)
        for x in list(range(0, links)) + list(range(rechts + 1, breite)):
            px[x, y] = (0, 0, 0, 0)
    return im


def speichere(im, *teile):
    pfad = os.path.join(ZIEL, *teile)
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    im.save(pfad)
    return "/".join(teile)


class Atlas:
    """Regalpacker auf einem Raster von EINHEIT × EINHEIT px."""

    def __init__(self, breite=ATLAS_BREITE):
        self.spalten = breite // EINHEIT
        self.teile = []            # (Bild, Spalte, Zeile)
        self.x = self.y = self.zeilen_hoehe = 0

    def add(self, im):
        """Bild einsetzen; liefert (Platz [Spalte, Zeile], Platzgröße in Einheiten)."""
        b, h = -(-im.width // EINHEIT), -(-im.height // EINHEIT)
        if self.x + b > self.spalten:
            self.x, self.y, self.zeilen_hoehe = 0, self.y + self.zeilen_hoehe, 0
        platz = [self.x, self.y]
        self.teile.append((im, self.x, self.y))
        self.x += b
        self.zeilen_hoehe = max(self.zeilen_hoehe, h)
        return platz, [b, h]

    def speichere(self, name):
        hoehe = (self.y + self.zeilen_hoehe) * EINHEIT
        bild = Image.new("RGBA", (self.spalten * EINHEIT, hoehe), (0, 0, 0, 0))
        for im, x, y in self.teile:
            bild.paste(im, (x * EINHEIT, y * EINHEIT))
        return speichere(bild, "atlas", name + ".png")


def kachel(atlas, im, top_left, **daten):
    platz, groesse = atlas.add(im)
    return {"atlas": platz, "size_in_atlas": groesse, "top_left": list(top_left), **daten}


def sperrmarke(raute):
    """Rote Raute (Form von 124) für unsichtbare Sperrfelder – eigene Editor-Markierung, nicht aus dem Original."""
    rot = Image.new("RGBA", raute.size, (0, 0, 0, 0))
    for y in range(raute.height):
        for x in range(raute.width):
            if raute.getpixel((x, y))[3]:
                rot.putpixel((x, y), (220, 30, 30, 255))
    return rot


_ACE_MARKEN = {}


def ace_marken(ace):
    """Bildmarken (Byte 13 des ACE-Bildkopfs, in der ausgepackten STAR.DAT `unk`) je Gruppe: [[Marke je Bild], …].
    Sie lösen im Original Kampfgeräusche aus (G15.10) und steuern Abläufe."""
    if not _ACE_MARKEN:
        with open(os.path.join(EXT, "manifest.json"), encoding="utf-8") as f:
            for e in json.load(f)["entries"]:
                if e["name"].endswith(".ACE") and "groups" in e:
                    _ACE_MARKEN[e["name"][:-4]] = [[fr["unk"] for fr in g["frames"]] for g in e["groups"]]
    return _ACE_MARKEN.get(ace, [])


def figuren(manifest):
    """Alle Bilder aller Kampffiguren (Helden, Gegner und die Effektfigur FIGHTDIV) in Unterordnern je
    Animation."""
    katalog = json.load(open(os.path.join(REPO, "tools", "daten", "animationen.json"), encoding="utf-8"))["dateien"]
    liste = [(ace, name, "hero", None) for ace, name in HELDEN.items()] + \
            [(ace, name, "enemy", sprite) for sprite, (ace, name) in GEGNER.items()] + \
            [("FIGHTDIV", "effects", "effect", None)]
    for ace, name, art, sprite in liste:
        quelle = os.path.join(EXT, "ACE", ace + ".ACE")
        ordner = {d.split("_id")[0]: d for d in os.listdir(quelle) if d.startswith("g")}
        marken = ace_marken(ace)
        animationen = {}
        for gi, g in enumerate(katalog[ace]):
            gordner = ordner.get(f"g{gi:02d}")
            if not gordner or not g["bilder"]:
                continue
            if art == "effect":
                anim, blick = EFFEKTE.get(g["id"], f"id{g['id']:03d}"), "-"
            else:
                anim, blick = animation(g["id"])
            bilder = []
            for fi, (fw, fh, fdx, fdy) in enumerate(g["bilder"]):
                im = gerade(figurenbild(os.path.join(quelle, gordner, f"{fi:03d}.png")))
                stem = f"{name}_{anim}" + (f"_{blick}" if blick != "-" else "") + f"_{fi + 1:03d}"
                bild = {"file": speichere(im, "iso_chars", name, anim, stem + ".png"), "size": list(im.size),
                        "top_left": [g["dx"] + fdx, g["dy"] + fdy]}
                marke = marken[gi][fi] if gi < len(marken) and fi < len(marken[gi]) else 0
                if marke:
                    bild["marker"] = marke
                bilder.append(bild)
            animationen.setdefault(anim, {})[blick] = {"id": g["id"], "frames": bilder}
        daten = {"ace": ace, "kind": art, "sprite_id": sprite, "animations": animationen}
        with open(os.path.join(ZIEL, "iso_chars", name, name + ".json"), "w", encoding="utf-8", newline="\n") as f:
            json.dump(daten, f, ensure_ascii=False, indent=1)
        manifest["figures"][name] = {"ace": ace, "kind": art, "sprite_id": sprite,
                                     "frames": sum(len(b["frames"]) for a in animationen.values() for b in a.values())}


WUERFEL = {None: 0, "W3": 3, "W4": 4, "W6": 6, "W20": 20, "W100": 100}


def wuerfel(w):
    """MONSTER.DAT-Würfelwert → {count, sides, modifier} (DiceRoll in Godot)."""
    return {"count": w["anzahl_wuerfel"], "sides": WUERFEL[w["wuerfeltyp"]], "modifier": w["modifikator"]}


def gegner(manifest):
    """Alle Einträge aus MONSTER.DAT (tools/daten/monster.json) als Bauplan für Enemy-Ressourcen.
    Name: Singular aus MONNAMES.LTX. Portrait: MONPICS.NVF Bild Sprite-ID − 20 (Vermutung, sichtbar
    stimmig: 0 Oger, 4 Tiger, 5 Skelett …)."""
    import items
    import nlt
    import nltext
    import quellen
    blob = next(b for n, _, b in nlt.read_container(quellen.STAR_DAT) if n == "MONNAMES.LTX")
    namen = [items.singular(nltext.decode(t)) for t in nltext.split_strings(blob)[0]]
    with open(os.path.join(REPO, "tools", "daten", "monster.json"), encoding="utf-8") as f:
        monster = json.load(f)["monster"]
    pics = os.path.join(EXT, "NVF", "MONPICS.NVF")
    for m in monster:
        if m.get("dummy") or m["index"] >= len(namen):
            continue
        sprite = m["sprite_id"]
        figur = GEGNER[sprite][1] if sprite in GEGNER else None
        portrait = None
        bild = os.path.join(pics, f"{sprite - 20:03d}.png")
        if figur and os.path.isfile(bild):
            portrait = speichere(Image.open(bild).convert("RGB"), "portraits", figur + ".png")
        manifest["enemies"].append({
            "index": m["index"], "name": namen[m["index"]], "figure": figur, "portrait": portrait,
            "level": m["stufe"], "size": m["groesse"] if isinstance(m["groesse"], str) else "mittel",
            "is_animal": m["ist_tier"], "armed": m["bewaffnet"], "two_cell": m["index"] in kampf.ZWEIFELD_MONSTER,
            "attributes": {k: wuerfel(m[k]) for k in ("MU", "KL", "CH", "FF", "GE", "IN", "KK")},
            "le": wuerfel(m["LE"]), "ae": wuerfel(m["AE"]), "armour": wuerfel(m["ruestungsschutz"]),
            "magic_resistance": wuerfel(m["magieresistenz"]),
            "attacks_per_round": m["anzahl_attacken"], "at": m["AT"], "pa": m["PA"],
            "damage_1": wuerfel(m["schaden_angriff_1"]), "damage_2": wuerfel(m["schaden_angriff_2"]),
            "bp": m["bewegungspunkte"], "missiles": m["anzahl_geschosse"],
            "missile_damage": wuerfel(m["schaden_schusswaffen"]), "throwing_weapons": m["anzahl_wurfwaffen"],
            "throwing_damage": wuerfel(m["schaden_wurfwaffen"]), "flee_at_le": m["flucht_ab_le"],
            "immune_to_mundane_weapons": m["immun_nichtmagische_waffen"], "spell_type": m["zaubertyp"],
            "immunity_flags": m["immunitaets_flags"], "ap_reward": m["ap_fuers_besiegen"]})


# Sonderkämpfe (KAMPF.md 16.5): Nummer = Kampfnummer des Originals (0x493 = 1171, 0x495 = 1173)
FEUERDAEMON_HELDEN = [(12, 0, 3), (15, 0, 3), (20, 5, 2), (21, 7, 2), (20, 9, 2), (18, 12, 1), (15, 13, 1)]   # Heldenplätze
# FG.ACE (Feuerdämon): Gruppe → (Name, Ursprung auf dem 320×200-Bild, Bilder/s); Ursprünge an den Hintergründen
# FDEMON1/2 gemessen (die Bilder tragen Teile des Hintergrunds mit), Bilderrate geschätzt
FEUERDAEMON = {14: ("summon", (52, 0), 10), 1: ("idle", (132, -3), 6), 71: ("defeat", (52, 0), 14),
               111: ("victory", (0, 0), 10)}


def feuerdaemon_bilder():
    """FG.ACE-Gruppen als Bilder (Index 0 durchsichtig) nach special/fire_demon/<name>/NNN.png und animations.json."""
    katalog = json.load(open(os.path.join(REPO, "tools", "daten", "animationen.json"), encoding="utf-8"))["dateien"]["FG"]
    quelle = os.path.join(EXT, "ACE", "FG.ACE")
    ordner = {d.split("_id")[0]: d for d in os.listdir(quelle) if d.startswith("g")}
    out = {}
    marken = ace_marken("FG")
    for gi, g in enumerate(katalog):
        name, ursprung, fps = FEUERDAEMON[g["id"]]
        bilder = []
        for fi, (fw, fh, fdx, fdy) in enumerate(g["bilder"]):
            o = Image.open(os.path.join(quelle, ordner[f"g{gi:02d}"], f"{fi:03d}.png"))
            rgba = o.convert("RGBA")
            rgba.putalpha(o.point(lambda v: 0 if v == 0 else 255).convert("L"))
            bild = {"file": speichere(rgba, "special", "fire_demon", name, f"{fi:03d}.png"),
                    "offset": [ursprung[0] + g["dx"] + fdx, ursprung[1] + g["dy"] + fdy]}
            marke = marken[gi][fi] if gi < len(marken) and fi < len(marken[gi]) else 0
            if marke:
                bild["marker"] = marke   # Kampfgeräusch (Figur 0x42)
            bilder.append(bild)
        out[name] = {"id": g["id"], "fps": fps, "frames": bilder}
    pfad = os.path.join(ZIEL, "special", "fire_demon", "animations.json")
    with open(pfad, "w", encoding="utf-8", newline=chr(10)) as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    return out


# Drache Arkandor (Sonderkampf 0x493 = 1171, KAMPF.md 16.5): Brett aus FDEFMAT.DAT,
# darauf die Listen 0xCC (gesperrt, sperrt die Sicht), 0xCD (gesperrt, durchsichtig) und 0xFD
# (der Leib des Drachen – gesperrt, durchsichtig, Ziel „Drache“) als (x, y)
DRACHE_CC = [(0, 0), (0, 1), (0, 3), (0, 9), (0, 10), (0, 11), (0, 12), (1, 0), (1, 10), (1, 11), (6, 19), (6, 20),
             (6, 21), (6, 22), (6, 23), (7, 19), (7, 20), (7, 21), (7, 22), (7, 23), (8, 22), (8, 23)]
DRACHE_CD = [(10, 0), (10, 1), (10, 2), (10, 3), (11, 0), (11, 1), (11, 2), (16, 4), (16, 5)]
DRACHE_LEIB = [(5, 14), (5, 13), (4, 13), (3, 13), (3, 14), (3, 15), (4, 15), (5, 15), (6, 15), (6, 14), (6, 13), (6, 12),
               (5, 12), (4, 12), (3, 12), (2, 12), (2, 13), (2, 14), (2, 15), (2, 16), (3, 16), (4, 16), (5, 16), (6, 16),
               (7, 16), (7, 15), (7, 14), (7, 13), (7, 12), (6, 11), (5, 11), (4, 11), (3, 11), (2, 11), (1, 12), (1, 13),
               (1, 14), (1, 15), (1, 16), (1, 17), (2, 17), (3, 17), (4, 17), (5, 17), (8, 15), (8, 14), (8, 13), (8, 11),
               (7, 11), (7, 10), (6, 10), (5, 10), (4, 10), (3, 10), (0, 13), (0, 14), (0, 15), (0, 16), (0, 17), (0, 18),
               (1, 18), (2, 18), (3, 18), (4, 18), (6, 9), (5, 9), (4, 9), (3, 19), (2, 19), (1, 19), (0, 19), (0, 20),
               (0, 21), (0, 22), (0, 23), (1, 20), (1, 21), (1, 22), (1, 23), (2, 20), (2, 21), (2, 22), (2, 23), (3, 20),
               (3, 21), (3, 22), (3, 23), (4, 19), (4, 20), (4, 21), (4, 22), (4, 23), (5, 18), (5, 19), (5, 20), (5, 21),
               (5, 22), (5, 23), (8, 9), (8, 10)]
# Objekte (Brettwert 0x90–0x9B = FIGHTOBJ 94–105, feste Brettstellen) als (FIGHTOBJ, x, y)
DRACHE_OBJEKTE = [(94, 0, 6), (95, 1, 6), (96, 2, 6), (97, 11, 16), (98, 12, 11), (99, 12, 12), (100, 13, 12),
                  (101, 16, 6), (102, 3, 4), (103, 4, 5), (104, 5, 7), (105, 6, 5), (104, 14, 14), (103, 12, 17)]
DRACHE_HELDEN = [(4, 0, 3), (8, 3, 3), (12, 4, 2), (17, 7, 2), (19, 5, 2), (19, 11, 2), (9, 11, 1)]   # Heldenplätze
DRACHE_MONSTER = 51          # Arkandor auf (4, 14), Blick 0, ohne Beute und Geld
DRACHE_MUSIK = 8             # DRAGON


def drachen_bilder():
    """DR_PARTS.ACE: alle Gruppen als Bilder (Index 0 durchsichtig) nach special/dragon/<id>/NNN.png; animations.json
    mit Größe der Gruppe, Lage jedes Bildes in ihr und dem Bildereignis (ACE-Byte, steuert Text, Sprache, Ablauf).
    Die Palette ist die eigene der ACE (Plätze 0–127 wie DRAGON_1.AIF). Dazu DR_MAGIC.NVF (Zauber des Drachen)."""
    with open(os.path.join(EXT, "manifest.json"), encoding="utf-8") as f:
        eintrag = next(e for e in json.load(f)["entries"] if e["name"] == "DR_PARTS.ACE")
    quelle = os.path.join(EXT, eintrag["dir"])
    gruppen = {}
    for g in eintrag["groups"]:
        bilder = []
        for fi, fr in enumerate(g["frames"]):
            o = Image.open(os.path.join(quelle, fr["file"]))
            rgba = o.convert("RGBA")
            # Maske aus den Farbindizes (point() auf einem P-Bild arbeitet nicht zuverlässig auf den Indizes)
            indizes = Image.frombytes("L", o.size, o.tobytes())
            rgba.putalpha(indizes.point(lambda v: 0 if v == 0 else 255))
            bilder.append({"file": speichere(rgba, "special", "dragon", str(g["id"]), f"{fi:03d}.png"),
                           "offset": [fr["dx"], fr["dy"]], "event": fr["unk"]})
        gruppen[str(g["id"])] = {"size": [g["W"], g["H"]], "anchor": [g["dx"], g["dy"]], "frames": bilder}
    o = Image.open(os.path.join(EXT, "NVF", "DR_MAGIC.png"))
    magie = speichere(o.convert("RGB"), "special", "dragon", "magic.png")
    out = {"groups": gruppen, "magic": magie}
    with open(os.path.join(ZIEL, "special", "dragon", "animations.json"), "w", encoding="utf-8", newline=chr(10)) as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    return out


def drachen_kampf():
    """Bauplan des Kampfs 1171 wie im Original: Belegung wie bei jedem Kampfbeginn (KAMPF.md 8.3)."""
    with open(os.path.join(EXT, "DAT", "FDEFMAT.DAT"), "rb") as f:
        roh = f.read()
    brett = [list(roh[y * 25:(y + 1) * 25]) for y in range(24)]
    for liste, wert in ((DRACHE_CC, 0xCC), (DRACHE_CD, 0xCD), (DRACHE_LEIB, 0xFD)):
        for x, y in liste:
            brett[y][x] = wert
    for nr, x, y in DRACHE_OBJEKTE:
        brett[y][x] = nr + 50
    belegt = [[v if v in (0xCC, 0xCD) or v >= 0xFD else 0 for v in zeile] for zeile in brett]
    for nr, x, y in DRACHE_OBJEKTE:
        for dx, dy in [(0, 0)] + list(kampf.GRUNDFLAECHE.get(nr, [])):
            if 0 <= x + dx < 24 and 0 <= y + dy < 24 and belegt[y + dy][x + dx] == 0:
                belegt[y + dy][x + dx] = ("obj", nr)
    for i in range(16):
        if belegt[8 + i][23 - i] == 0:
            belegt[8 + i][23 - i] = 0xFE
    for i in range(8):
        if belegt[i][16 + i] == 0:
            belegt[i][16 + i] = 0xFE
    frei = [[x, y] for y, zeile in enumerate(belegt) for x, v in enumerate(zeile[:24]) if v == 0]
    gesperrt = [[x, y] for y, zeile in enumerate(belegt) for x, v in enumerate(zeile[:24])
                if v in (0xCC, 0xCD, 0xFD) or (v == 0xFE and brett[y][x] != 0xFE)]
    return {"nr": 1171, "name": "DRAGON", "scenario": 0, "scenario_name": "", "background": "dragon_1", "special": "dragon",
            "music": DRACHE_MUSIK, "objects": [list(o) for o in DRACHE_OBJEKTE], "invisible_blockers": [],
            "blocked": gesperrt, "placeable": frei,
            "sight_blockers": [list(f) for f in DRACHE_CC], "body": [list(f) for f in DRACHE_LEIB],
            "enemies": [{"monster": DRACHE_MONSTER, "name": "ARKANDOR", "sprite_id": 69, "figure": None,
                         "x": 4, "y": 14, "facing": 0, "round": 0, "script": "dragon"}],
            "heroes": [{"slot": i + 1, "x": x, "y": y, "facing": f, "round": 0} for i, (x, y, f) in enumerate(DRACHE_HELDEN)],
            "loot": [], "money": 0}


def sonderkaempfe(manifest):
    """Sonderkämpfe als Kampfszenen (Brett leer, Helden an den Plätzen des Originals, Ablauf im Skript `special`)."""
    for name in ("FDEMON1", "FDEMON2"):
        im = Image.open(os.path.join(EXT, "AIF", name + ".png"))
        im.info.pop("transparency", None)
        manifest["backgrounds"][name.lower()] = speichere(im.convert("RGB"), "backgrounds", name.lower() + ".png")
    manifest["special"] = {"fire_demon": feuerdaemon_bilder()}
    # Drache (0x493): ein echter Kampf auf dem Brett, nur Rundenbeginn, Zug des Drachen und Darstellung sind eigen
    for name in ("DRAGON_1", "DRAGON_2"):
        im = Image.open(os.path.join(EXT, "AIF", name + ".png"))
        im.info.pop("transparency", None)
        manifest["backgrounds"][name.lower()] = speichere(im.convert("RGB"), "backgrounds", name.lower() + ".png")
    drachen_bilder()
    manifest["special"]["dragon"] = "special/dragon/animations.json"
    manifest["fights"].append(drachen_kampf())
    manifest["fights"].append({
        "nr": 1173, "name": "FIREGHST", "scenario": 0, "scenario_name": "", "background": "fdemon1", "special": "fire_demon",
        "music": 46, "objects": [], "invisible_blockers": [], "blocked": [], "placeable": [], "enemies": [],
        "heroes": [{"slot": i + 1, "x": x, "y": y, "facing": f, "round": 0} for i, (x, y, f) in enumerate(FEUERDAEMON_HELDEN)]})


def kaempfe(manifest):
    """Alle Kämpfe aus FIGHT.LST/SCENARIO.LST (tools/daten/kampf_daten.json) als Bauplan für die Szenen.
    Koordinaten wie im Original (x = Spalte, y = Zeile); Godot-Zelle = (y, x)."""
    with open(os.path.join(REPO, "tools", "daten", "kampf_daten.json"), encoding="utf-8") as f:
        daten = json.load(f)
    with open(os.path.join(REPO, "tools", "daten", "monster.json"), encoding="utf-8") as f:
        sprite_von = {m["index"]: m.get("sprite_id") for m in json.load(f)["monster"]}
    szenarien = {s["nr"]: s for s in daten["szenarien"]}
    for k in daten["kaempfe"]:
        sz = szenarien[k["szenario"]]
        brett = [list(bytes.fromhex(z)) for z in sz["brett"]]
        belegt = kampf.brett_belegen({"brett": brett})
        objekte, sperren = [], []
        for y, zeile in enumerate(brett):
            for x, v in enumerate(zeile):
                if 50 <= v < 0xF0:
                    (sperren if v - 50 in UNSICHTBAR else objekte).append([v - 50, x, y])
        frei = [[x, y] for y, zeile in enumerate(belegt) for x, v in enumerate(zeile[:24]) if v == 0]
        gesperrt = [[x, y] for y, zeile in enumerate(belegt) for x, v in enumerate(zeile[:24])
                    if v == 0xFE and brett[y][x] != 0xFE]
        gegner = []
        for g in k["gegner"]:
            sprite = sprite_von.get(g["monster"])
            figur = GEGNER[sprite][1] if sprite in GEGNER else None
            gegner.append({"monster": g["monster"], "name": g["name"], "sprite_id": sprite, "figure": figur,
                           "x": g["x"], "y": g["y"], "facing": g["blick"], "round": g["runde"]})
        helden = [{"slot": i + 1, "x": h["x"], "y": h["y"], "facing": h["blick"], "round": h["runde"]}
                  for i, h in enumerate(k["helden"])]
        manifest["fights"].append({"nr": k["nr"], "name": k["name"], "scenario": sz["nr"], "scenario_name": sz["name"],
                                   "background": HINTERGRUENDE[sz["hintergrund"]].lower(), "objects": objekte,
                                   "invisible_blockers": sperren, "blocked": gesperrt, "placeable": frei,
                                   "enemies": gegner, "heroes": helden,
                                   "loot": [b["item"] for b in k.get("beute", [])], "money": geld_heller(k)})


def geld_heller(kampf_satz):
    """Geld eines Kampfes in Hellern (Dukaten·100 + Silber·10 + Heller)."""
    g = kampf_satz.get("geld") or {}
    return g.get("dukaten", 0) * 100 + g.get("silber", 0) * 10 + g.get("heller", 0)


def beute_in_szenen(manifest):
    """Beute und Geld (G11.8) in die schon gebauten Kampfszenen schreiben, ohne sie neu zu bauen (Handarbeit bleibt):
    nur die Zeilen `loot`/`money` am Wurzelknoten werden gesetzt."""
    import glob
    import re
    geaendert = 0
    for k in manifest["fights"]:
        if "loot" not in k:
            continue
        for pfad in glob.glob(os.path.join(REPO, "godot", "combat", "fights", "dsa", "fight_%03d_*.tscn" % k["nr"])):
            with open(pfad, encoding="utf-8") as f:
                text = f.read()
            kopf = re.search(r'^\[node name="[^"]+" type="Node2D"\]\n', text, re.M)
            if kopf is None:
                continue
            ende = text.find("\n\n", kopf.end())
            block = text[kopf.end():ende]
            zeilen = [z for z in block.split("\n") if not z.startswith(("loot = ", "money = "))]
            if k["loot"]:
                zeilen.append("loot = Array[int]([%s])" % ", ".join(str(i) for i in k["loot"]))
            if k["money"]:
                zeilen.append("money = %d" % k["money"])
            neu = text[:kopf.end()] + "\n".join(zeilen) + text[ende:]
            if neu != text:
                with open(pfad, "w", encoding="utf-8", newline="\n") as f:
                    f.write(neu)
                geaendert += 1
    print(f"Beute/Geld in {geaendert} Kampfszenen eingetragen")


SZENENPALETTEN = ["TOWNPAL", "NATPAL", "BIN1PAL", "BING2PAL", "FIN1PAL", "FIN2PAL", "FIN3PAL", "PHEXTEMP", "BLUT"]


def board_atlas(manifest, pal, fobj, name):
    """Brett-Atlas in den Farben `pal`; mit `manifest` auch dessen Einträge, sonst nur die Bilddatei (Pfad)."""
    atlas = Atlas(64)
    raute = gerade(mit_palette(os.path.join(fobj, "124.png"), pal))
    eintraege = {"path": kachel(atlas, raute, (-11, -5)),
                 "highlight": kachel(atlas, gerade(mit_palette(os.path.join(fobj, "125.png"), pal)), (-11, -5)),
                 "blocked": kachel(atlas, sperrmarke(raute), (-11, -5))}
    for n, datei in (("grid", "outline_black"), ("placeable", "outline_placeable"), ("out_of_reach", "outline_grey")):
        im = Image.open(os.path.join(EIGEN, datei + ".png")).convert("RGBA")
        eintraege[n] = kachel(atlas, im, (-11, -5))
    # Hinweis „von hier aus angreifbar“: schwarze Raute rot eingefärbt
    rot = Image.open(os.path.join(EIGEN, "outline_black.png")).convert("RGBA")
    rot.putdata([(220, 30, 30, a) if a else (0, 0, 0, 0) for r, g, b, a in rot.getdata()])
    eintraege["attack_from"] = kachel(atlas, rot, (-11, -5))
    pfad = atlas.speichere(name)
    if manifest is not None:
        manifest["board"].update(eintraege)
        manifest["atlases"]["board"] = pfad
    return pfad


def objects_atlas(manifest, pal, fobj, name):
    """FIGHTOBJ-Atlas in den Farben `pal` (ohne `manifest` nur die Bilddatei)."""
    atlas = Atlas()
    versatz = kampf.versatz_tabelle()
    for datei in sorted(d for d in os.listdir(fobj) if d[:3].isdigit() and d.endswith(".png")):
        nr = int(datei[:3])
        if nr in NICHT_ISOMETRISCH:
            continue
        im = mit_palette(os.path.join(fobj, datei), pal)
        vx, vy = versatz[nr] if nr < len(versatz) else (0, 0)
        eintrag = kachel(atlas, im, (-(im.width // 2) + vx, -im.height + vy),
                         flat=nr in (87, 88, 89, 90, 106, 107), invisible=nr in UNSICHTBAR,
                         footprint=[list(f) for f in kampf.GRUNDFLAECHE.get(nr, [])],
                         see_through=nr in DURCHSICHTIG)
        if manifest is not None:
            manifest["objects"][str(nr)] = eintrag
    pfad = atlas.speichere(name)
    if manifest is not None:
        manifest["atlases"]["objects"] = pfad
    return pfad


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--hintergrund", default="CITYBACK", help="Hintergrund (Plätze 96–127) der Standardfarben der FIGHTOBJ-Bilder")
    ap.add_argument("--szenenpalette", default="TOWNPAL", help="Szenenpalette der Standardfarben der FIGHTOBJ-Bilder")
    ap.add_argument("--ohne-figuren", action="store_true", help="Figurenbilder nicht neu schreiben")
    ap.add_argument("--nur-beute", action="store_true",
                    help="nur Beute und Geld (G11.8) ins vorhandene Manifest und in die gebauten Kampfszenen schreiben")
    a = ap.parse_args()
    if a.nur_beute:
        neu = {"fights": []}
        kaempfe(neu)
        pfad = os.path.join(ZIEL, "manifest.json")
        with open(pfad, encoding="utf-8") as f:
            manifest = json.load(f)
        beute = {k["nr"]: k for k in neu["fights"]}
        for k in manifest["fights"]:
            if k["nr"] in beute:
                k["loot"], k["money"] = beute[k["nr"]]["loot"], beute[k["nr"]]["money"]
        with open(pfad, "w", encoding="utf-8", newline="\n") as f:
            json.dump(manifest, f, ensure_ascii=False, indent=1)
        beute_in_szenen(manifest)
        return
    manifest = {"_hinweis": "Erzeugt von tools/kampf_godot.py. top_left = linke obere Ecke relativ zum Fußpunkt (Mitte der Feldraute); "
                            "atlas/size_in_atlas in Einheiten von unit px.",
                "cell_size": [20, 10], "unit": EINHEIT, "board_origin": list(kampf.URSPRUNG),
                "backgrounds": {}, "atlases": {}, "board": {}, "floor": [], "objects": {}, "figures": {}, "enemies": [], "fights": []}

    for name in HINTERGRUENDE:
        im = Image.open(os.path.join(EXT, "AIF", name + ".png"))
        im.info.pop("transparency", None)           # Index 0 = Rasterlinien, im Spiel schwarz
        manifest["backgrounds"][name.lower()] = speichere(rand_durchsichtig(im), "backgrounds", name.lower() + ".png")

    fobj = os.path.join(EXT, "NVF", "FIGHTOBJ.NVF")
    pal = kampfpalette(a.szenenpalette, a.hintergrund)

    # Brett: Rasterrauten des Originals (124 blau = Wegmarkierung, 125), Sperrmarke und die eigenen
    # Rauten aus godot/assets/eigen/fight/ (Raster schwarz, begehbar, außer Reichweite grau)
    board_atlas(manifest, pal, fobj, "board")

    # Bodenstücke 18×9: Inneres einiger Rasterfelder je Hintergrund
    atlas = Atlas(128)
    innen = Image.new("L", (18, 9), 0)
    for py in range(9):                               # Zeile py der randlosen Raute: 2 + 4·min(py, 8 − py) Pixel
        breite = 2 + 4 * min(py, 8 - py)
        for px in range((18 - breite) // 2, (18 + breite) // 2):
            innen.putpixel((px, py), 255)
    for name in HINTERGRUENDE:
        hg = Image.open(os.path.join(EXT, "AIF", name + ".png"))
        hg.info.pop("transparency", None)
        hg = hg.convert("RGBA")
        for k, (x, y) in enumerate(((6, 6), (12, 10), (16, 14), (8, 16))):
            ax, ay = kampf.anker(x, y)
            stueck = hg.crop((ax - 9, ay - 4, ax + 9, ay + 5))
            stueck.putalpha(innen)
            manifest["floor"].append(kachel(atlas, stueck, (-9, -4), background=name.lower(), name=f"{name.lower()}_floor_{k:02d}"))
    manifest["atlases"]["floor"] = atlas.speichere("floor")

    # FIGHTOBJ (ohne 126/127)
    objects_atlas(manifest, pal, fobj, "objects")

    # Dieselben Atlanten mit den Farben jeder Szenenpalette und jedes Hintergrunds (Plätze 96–127): im Spiel tauscht
    # `FightPalette` nur die Atlas-Textur der TileSets; die Anordnung ist in allen gleich
    manifest["palette_atlases"] = {}
    for szene in SZENENPALETTEN:
        for hg in HINTERGRUENDE + SONDER_HINTERGRUENDE:
            p = kampfpalette(szene, hg)
            key = f"{szene}_{hg}".lower()
            manifest["palette_atlases"][key] = {"board": board_atlas(None, p, fobj, "board_" + key),
                                                "objects": objects_atlas(None, p, fobj, "objects_" + key)}

    if not a.ohne_figuren:
        figuren(manifest)
    else:
        manifest["figures"] = {n: {} for n in [*HELDEN.values(), *(n for _, n in GEGNER.values())]}
    gegner(manifest)
    kaempfe(manifest)
    sonderkaempfe(manifest)

    with open(os.path.join(ZIEL, "manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    beute_in_szenen(manifest)
    ohne = sorted({g["monster"] for k in manifest["fights"] for g in k["enemies"] if not g["figure"]})
    print(f"geschrieben: {os.path.relpath(ZIEL, REPO)} – {len(manifest['objects'])} Objekte, {len(manifest['figures'])} Figuren, "
          f"{len(manifest['fights'])} Kämpfe" + (f"; Monster ohne Figur: {ohne}" if ohne else ""))


if __name__ == "__main__":
    main()
