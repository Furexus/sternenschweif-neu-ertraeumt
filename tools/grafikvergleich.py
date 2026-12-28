#!/usr/bin/env python3
"""grafikvergleich.py - großes Vergleichsbild aller 3D-Grafiken, wie sie im Spiel aussehen: links Original, rechts überarbeitet

    python tools/grafikvergleich.py [--nur K2DOOR,F1STATUE] [--ohne-fotos]

Fotografiert jedes Modell einmal (`godot/tools/CompareGraphics.tscn`, mehrere Läufe gleichzeitig) und setzt die Paare mit laufender
Nummer und Namen zusammen: screens/vergleich/alle.png und je Gegend ein Blatt (blatt_*.png). Nur lokal, enthält Originalgrafiken.
"""
import argparse
import json
import os
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

WURZEL = Path(__file__).parent.parent
BILDER = WURZEL / "screens" / "vergleich"
GODOT = os.environ.get("GODOT", r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe")
SCHRIFT = WURZEL / "godot" / "assets" / "eigen" / "fonts" / "CelticTime_ger.ttf"
KARTEN = "KVIRASIM LOWANGEN TIEFHUS GASHOK TJOLMAR FINSTER NATURE BINGE2 BINGE3 BINGE4 BINGE5 BINGE6A BINGE6B BINGE7 BLUT1 BLUT2 BLUT3 PHEXTEMP FINAL1 FINAL2 FINAL3".split()
GEGENDEN = [("staedte", "Städte und Freies", KARTEN[:6]), ("sumpf", "Sumpf und Wald", KARTEN[6:7]), ("binge", "Zwergenbinge", KARTEN[7:14]),
            ("blutzinnen", "Blutzinnen", KARTEN[14:17]), ("phextempel", "Phextempel", KARTEN[17:18]), ("finale", "Finale", KARTEN[18:])]
FREI = {
    "FLOOR": "Erdboden", "SFLOOR": "Pflaster", "GRASS": "Gras", "WATER": "Wasser", "PALISADE": "Palisade", "TREE1": "Bäume", "TREE2": "Herbstbäume", "TREE3": "Baum mit Wanderer",
    "STONEH1": "Bürgerhaus 1", "STONEH2": "Bürgerhaus 2", "STONEH3": "Bürgerhaus 3", "STONEH4": "Bürgerhaus 4", "MANURE": "Misthaufen", "BUSH": "Büsche", "STONE": "Felsen",
    "FENCE": "Zaun", "FENCE2": "Beet", "BARRIER": "Wassergitter", "BARRIER2": "Sperrmauer mit Wache", "TENT": "Marktzelt", "TENT2": "Zeltgerüst", "TEMPLE": "Tempel", "TAVERN": "Taverne",
    "HEALER": "Heiler", "HERBIST": "Kräuterladen", "SHOP": "Krämer", "INN": "Herberge", "TRAVEL": "Wegweiser", "CITYWALL": "Stadtmauer", "WELL": "Brunnen", "NOBLE1": "Magistrat",
    "NOBLE2": "Patrizierhaus", "CASTLE1": "Burg", "CASTLE2": "Burgmauer", "PORTAL": "Stadttor", "BRIDGE": "Brücke", "BROTHEL": "Bordell", "SMITH": "Schmiede", "ARMORY": "Waffenladen",
    "GUARD": "Wache", "GUARD2": "Torgitter", "BUOY1": "Boje 1", "BUOY2": "Boje 2", "MILL": "Mühle", "DMOUNT1": "Berg", "DMOUNT2": "Bergecke", "DWARF1": "Zwergenhaus 1", "DWARF2": "Zwergenhaus 2",
    "DWARF3": "Zwergenhaus 3", "B1PORTAL": "Portal", "B1PORT02": "Portalwand links", "B1PORT03": "Portalwand rechts", "N_HEDGE": "Hecke", "N_TREE": "Waldbäume", "N_TOWER": "Turm", "N_HOUSE": "Waldhaus",
    "N_WITCH": "Hexenhaus", "N_CHEST": "Truhe", "N_CORPSE": "Skelett im Sumpf", "N_WALL1": "Ruinenmauer", "N_REPT": "Erdhügel", "N_FLOOR1": "Lehmboden", "N_FLOOR2": "Inselufer", "N_FLOOR3": "Wiese",
    "N_FLOOR4": "Inselufer Ecke", "N_FLOOR5": "Sumpf", "N_FLOOR6": "Laubboden", "N_FLOOR7": "Steg", "N_FLOOR9": "Steg offen", "N_FLOO10": "Steg Ecke", "N_FLOO11": "Steg Abzweig",
    "N_FLOO12": "Sumpfbaum", "N_FLOO13": "Wurzelstock", "N_EXIT1": "Ausgang", "N_EXIT2": "Ausgang Wiese", "N_EXIT3": "Ausgang Steg"}
BESONDERS = {"F1STATUE": "Steingesicht Göttin", "F1STAT2": "Steingesicht Göttin", "F3STAT1": "Schreikopf", "F3STAT2": "Statue", "F3STAT3": "Schädelbecken", "F3DWARF": "Zwergenstatue", "Z1STATUE": "Holzbilder",
             "Z2STATUE": "Büste", "K2RELIEF": "Zwergenhaupt", "F3SIGN": "Holzschild mit Schrift", "PH_BORON": "Borons Fluch", "F1TREE": "Springbrunnen", "PH_WALL5": "Wandgemälde", "PH_COAL": "Kohlebecken", "K7COAL": "Kohlen"}
WOERTER = [("RATHOL", "Rattenloch"), ("LOCKER", "Schrank"), ("CHIMNE", "Kamin"), ("SKELET", "Skelett"), ("SKEL", "Skelett"), ("RUBBLE", "Schutt"), ("DAYWOR", "Tagwerk"), ("LATRIN", "Abtritt"),
           ("BUFFER", "Prellbock"), ("WINDOW", "Fenster"), ("PORTAL", "Portal"), ("MECHAN", "Mechanik"), ("CISTER", "Zisterne"), ("ORNAME", "Bodenmosaik"), ("HEARTH", "Herd"), ("SHRINE", "Schrein"),
           ("SUPLY", "Vorräte"), ("SPONG", "Geflecht"), ("CHOIR", "Chorgitter"), ("BRIDG", "Brücke"), ("BROOK", "Bach"), ("FOUNT", "Brunnenfigur"), ("DRAIN", "Abfluss"), ("ANVIL", "Amboss"), ("ALTAR", "Altar"),
           ("CHEST", "Truhe"), ("CHST", "Truhe"), ("DOOR", "Tür"), ("FLOOR", "Boden"), ("FLOR", "Boden"), ("STAIR", "Treppe"), ("STAI", "Treppe"), ("STRAW", "Strohlager"), ("SHELF", "Regal"), ("TABLE", "Tisch"),
           ("FORGE", "Esse"), ("GRAVE", "Grab"), ("LEVER", "Hebel"), ("LORRY", "Lore"), ("SLIDE", "Rutsche"), ("TRACK", "Gleis"), ("ABYSS", "Abgrund"), ("WHEEL", "Rad"), ("PLATE", "Druckplatte"),
           ("WATER", "Wasser"), ("BLOCK", "Block"), ("CASK", "Fass"), ("EXIT", "Ausgang"), ("SARC", "Sarkophag"), ("SANC", "Heiligtum"), ("TELE", "Bannkreis"), ("TREE", "Baum"), ("BUSH", "Strauch"),
           ("WALL", "Wand"), ("FPAN", "Feuerpfanne"), ("FIRE", "Feuerstelle"), ("GATE", "Gitter"), ("HOLE", "Loch"), ("WELL", "Brunnen"), ("STAT", "Statue"), ("BED", "Bett"), ("BOX", "Kiste"), ("PIT", "Grube"),
           ("ORE", "Erz"), ("ICE", "Eisblock"), ("SEC", "Geheimtür"), ("WEB", "Spinnennetz")]


def deutsch(modell):
    if modell in FREI or modell in BESONDERS:
        return FREI.get(modell) or BESONDERS[modell]
    kern = modell[3:] if modell[2] == "_" else modell[2:]
    for teil, wort in WOERTER:
        if kern.startswith(teil):
            return (wort + " " + kern[len(teil):].lstrip("E").strip()).strip()
    return kern.capitalize()


def modelle():
    """Modell -> Karte, auf der es fotografiert wird (die mit den meisten seiner Art in der ersten Gegend, in der es steht)"""
    zahl, ort = {}, {}
    for karte in KARTEN:
        d = json.loads((WURZEL / f"godot/assets/nlt/karten/{karte}.json").read_text(encoding="utf8"))
        for k in d["kachel_je_feld"]:
            name = (d["kacheln"].get(str(k), {}).get("modell") or "")[:-3]
            if name:
                zahl.setdefault(name, {}).setdefault(karte, 0)
                zahl[name][karte] += 1
    for name, karten in zahl.items():
        gegend = next(g[2] for g in GEGENDEN if any(k in karten for k in g[2]))
        ort[name] = max((k for k in gegend if k in karten), key=lambda k: karten[k])
    return ort


def fotografieren(ort, laeufe=8):
    teile = []
    for karte in KARTEN:
        n = sorted(m for m in ort if ort[m] == karte)
        teile += [(karte, n[i:i + 12]) for i in range(0, len(n), 12)]
    plaene = [[] for _ in range(laeufe)]
    for karte, n in sorted(teile, key=lambda t: -len(t[1])):
        min(plaene, key=lambda p: sum(len(x[1]) + 3 for x in p)).append((karte, n))

    def lauf(plan):
        text = ",".join("%s:%s" % (k, "+".join(n)) for k, n in plan)
        aus = subprocess.run([GODOT, "--path", str(WURZEL / "godot"), "res://tools/CompareGraphics.tscn", "--", "--mute", "--plan=" + text], capture_output=True, timeout=580)
        return aus.stdout.decode("utf8", "replace")
    with ThreadPoolExecutor(laeufe) as p:
        zeilen = [z for aus in p.map(lauf, [p for p in plaene if p]) for z in aus.splitlines()]
    (BILDER / "protokoll.txt").write_text("\n".join(zeilen), encoding="utf8")
    for z in zeilen:
        if re.search(r"fehlt|kein Standort|SCRIPT ERROR|SHADER ERROR", z) or re.search(r" 0\.0[0-2]\d$", z):
            print(z)


def blatt(paare, titel, ziel, je_reihe):
    gross, klein = ImageFont.truetype(str(SCHRIFT), 32), ImageFont.truetype(str(SCHRIFT), 16)
    b, h = Image.open(BILDER / f"{paare[0][1]}_neu.png").size
    zw, zh, kopf = 2 * b + 6, h + 30, 60
    reihen = -(-len(paare) // je_reihe)
    aus = Image.new("RGB", (je_reihe * (zw + 14) + 14, kopf + reihen * zh + 10), (28, 24, 22))
    d = ImageDraw.Draw(aus)
    d.fontmode = "1"
    d.text((16, 12), titel + "   -   links Original, rechts überarbeitet", font=gross, fill=(240, 206, 130))
    for i, (nr, modell) in enumerate(paare):
        x, y = 14 + i % je_reihe * (zw + 14), kopf + i // je_reihe * zh
        d.text((x, y + 3), str(nr), font=klein, fill=(255, 210, 90))
        d.text((x + 44, y + 3), "%s  (%s)" % (deutsch(modell), modell), font=klein, fill=(236, 228, 214))
        for k, art in enumerate(("original", "neu")):
            aus.paste(Image.open(BILDER / f"{modell}_{art}.png").convert("RGB"), (x + k * (b + 6), y + 22))
    if ziel.suffix == ".jpg":
        aus.save(ziel, quality=88)
    else:
        aus.save(ziel, optimize=True)
    print(ziel.name, aus.size, "%.1f MB" % (ziel.stat().st_size / 1e6))


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--nur")
    a.add_argument("--ohne-fotos", action="store_true")
    a = a.parse_args()
    ort = modelle()
    if not a.ohne_fotos:
        fotografieren({m: k for m, k in ort.items() if not a.nur or m in a.nur.split(",")})
    alle, je_gegend = [], []
    for datei, titel, karten in GEGENDEN:
        teil = []
        for m in sorted((m for m in ort if ort[m] in karten), key=lambda m: (karten.index(ort[m]) if datei != "staedte" else 0, m)):
            if (BILDER / f"{m}_neu.png").exists():
                alle.append((len(alle) + 1, m))
                teil.append(alle[-1])
        je_gegend.append((datei, titel, teil))
    for datei, titel, teil in je_gegend:
        if teil:
            blatt(teil, titel, BILDER / f"blatt_{datei}.png", 3)
    blatt(alle, "Alle 3D-Grafiken", BILDER / "alle.jpg", 8)


if __name__ == "__main__":
    main()
