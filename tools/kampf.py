# -*- coding: utf-8 -*-
"""kampf.py - Kampfdaten aus STAR.DAT (T6.1): FIGHT.LST, SCENARIO.LST, MONSTER.DAT-Blatt.

Formate (docs/regeln/KAMPF.md Abschnitt 7):

FIGHT.LST     u16 Anzahl (171), dann je Kampf 216 Byte:
              0x00 Name (19 Byte), 0x13 Intro gesehen, 0x14 u16 Szenario (1-basiert),
              0x16 20 Gegner a 5 Byte (Monster, x, y, Blick, Erscheinungsrunde),
              0x7A 7 Heldenplaetze a 4 Byte (x, y, Blick, Erscheinungsrunde),
              0x96 30 Beuteplaetze a 2 Byte (Gegenstand, 0), 0xD2/0xD4/0xD6 u16 D/S/H.
SCENARIO.LST  u16 Anzahl (108), dann je Szenario 621 Byte:
              0x00 Name (20 Byte), 0x14 Hintergrund, 0x15 Brett 24 Zeilen a 25 Byte.
              Brett: 0 frei, 0xFE ausserhalb der Raute, 50-143 Objekt FIGHTOBJ.NVF Bild (Wert-50).

Aufruf:
  python tools/kampf.py export [-o tools/daten/kampf_daten.json]
  python tools/kampf.py zeige-szenario NR      (Brett als Text, NR 1-basiert)
  python tools/kampf.py zeige-kampf NR         (Kampfsatz, NR 0-basiert)
  python tools/kampf.py bild NR [--raster] [--kampf K] [-o screens/kampf_NR.png]
              Pruefbild (T6.2): Hintergrund + Szenario-Objekte (+ Raster, + Startplaetze
              eines Kampfes) nach der Projektion des Originals. Braucht extracted/STAR
              (nlt.py unpack).

  python tools/kampf.py grafik [--ids 14,16] [--json tools/daten/animationen.json]
              Grafik-Katalog (T6.3a): alle Kampf-ACE (mehrere Gruppen) mit Gruppen-IDs,
              Ankern und Einzelbildern als JSON; je Animations-ID ein Kontaktbogen
              nach extracted/kampf/ids/id_NNN.png (alle Figuren nebeneinander, alle
              Bilder der Gruppe untereinander, am Fusspunkt ausgerichtet).

Projektion (Ursprung 10/116): Feld (x = Spalte, y = Zeile)
  Bild-x = 10 + 10*(x+y) - Breite/2 + Versatz_x,  Bild-y = 116 + 5*(x-y) - Hoehe + Versatz_y
  Versatz je FIGHTOBJ-Bild aus der Tabelle fightobj_versatz (x, y je int16). Brettwerte 0x89-0x8C (und 0x9C/0x9D)
  sind flach und werden in den Hintergrund gezeichnet, der Rest sind Figuren,
  gezeichnet nach x aufsteigend, bei gleichem x nach y absteigend.
"""
import argparse
import json
import os
import struct
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(REPO, "tools"))
import items as items_mod  # noqa: E402
import nlt  # noqa: E402
import quellen  # noqa: E402

FIGHT_GROESSE = 216
SZENARIO_GROESSE = 621
BRETT_ZEILEN, BRETT_SPALTEN = 24, 25
HINTERGRUND = {0: "Dungeon (DUNGBACK)", 1: "Stadt (CITYBACK)", 2: "Land (LANDBACK)",
               3: "Wald (Vermutung: LANDBACK-Variante)"}
BLICK = "NOSW"   # Vermutung: 0..3 wie Heldenblick, Bedeutung in T6.2 pruefen


def _star():
    r = nlt.read_container(quellen.STAR_DAT)
    return {x[0]: x[2] for x in r}


def _texte(roh):
    return [t.decode("cp850") for t in roh.split(b"\0")]


def lade():
    st = _star()
    monnamen = [t.split(".")[0] for t in _texte(st["MONNAMES.LTX"])]
    roh_items = json.load(open(os.path.join(REPO, "tools/daten/items.json"),
                               encoding="utf-8"))["gegenstaende"]
    namen = items_mod.lade_namen(st["ITEMS.LTX"], len(roh_items))
    items = {g["index"]: namen[g["index"]] for g in roh_items}
    ap_werte = {m["index"]: m.get("ap_fuers_besiegen", 0) for m in json.load(
        open(os.path.join(REPO, "tools/daten/monster.json"), encoding="utf-8"))["monster"]}

    s = st["SCENARIO.LST"]
    szenarien = []
    for k in range(struct.unpack_from("<H", s, 0)[0]):
        r = s[2 + k * SZENARIO_GROESSE:2 + (k + 1) * SZENARIO_GROESSE]
        brett = [list(r[0x15 + y * BRETT_SPALTEN:0x15 + (y + 1) * BRETT_SPALTEN])
                 for y in range(BRETT_ZEILEN)]
        objekte = sorted({v - 50 for z in brett for v in z if 50 <= v < 0xF0})
        szenarien.append({"nr": k + 1, "name": r[:20].split(b"\0")[0].decode("cp850"),
                          "hintergrund": r[0x14], "objekte_fightobj": objekte, "brett": brett})

    f = st["FIGHT.LST"]
    kaempfe = []
    for k in range(struct.unpack_from("<H", f, 0)[0]):
        r = f[2 + k * FIGHT_GROESSE:2 + (k + 1) * FIGHT_GROESSE]
        sz = struct.unpack_from("<H", r, 0x14)[0]
        gegner = []
        for i in range(20):
            m, x, y, b, rd = r[0x16 + i * 5:0x1B + i * 5]
            if m:
                gegner.append({"monster": m, "name": monnamen[m] if m < len(monnamen) else "?",
                               "x": x, "y": y, "blick": b, "runde": rd})
        helden = [dict(zip(("x", "y", "blick", "runde"), r[0x7A + i * 4:0x7E + i * 4]))
                  for i in range(7)]
        beute = [r[0x96 + i * 2] for i in range(30) if r[0x96 + i * 2]]
        d, si, h = struct.unpack_from("<3H", r, 0xD2)
        # AP (KAMPF.md 16.3): erster Sieg ueber eine Monsterart
        # volle AP aus MONSTER.DAT, Arkandor (51) 750; spaeter je Gegner AP/10, mind. 1
        ap_erst = sum(750 if g["monster"] == 51 else ap_werte.get(g["monster"], 0) for g in gegner)
        ap_wdh = sum(max(1, ap_werte.get(g["monster"], 0) // 10) for g in gegner)
        kaempfe.append({"nr": k, "name": r[:0x13].split(b"\0")[0].decode("cp850"),
                        "szenario": sz, "szenario_name": szenarien[min(sz, len(szenarien)) - 1]["name"],
                        "gegner": gegner, "helden": helden,
                        "beute": [{"item": i, "name": items.get(i, "?")} for i in beute],
                        "geld": {"dukaten": d, "silber": si, "heller": h},
                        "ap": {"erster_sieg": ap_erst, "wiederholt": ap_wdh}})
    return kaempfe, szenarien


HINTERGRUND_AIF = {0: "DUNGBACK", 1: "CITYBACK", 2: "LANDBACK", 3: "SHIPBACK",
                   4: "DRAGON_1", 6: "FDEMON1"}
URSPRUNG = (10, 116)


def versatz_tabelle():
    """FIGHTOBJ-Bildversatz (Tabelle fightobj_versatz, 96 x (x, y) int16)."""
    daten, bereich = quellen.datenbereich()
    basis = bereich + quellen.tabelle("fightobj_versatz")
    return [struct.unpack_from("<hh", daten, basis + i * 4) for i in range(96)]


def anker(x, y):
    """Fusspunkt-Mitte eines Feldes auf dem Bildschirm."""
    return URSPRUNG[0] + 10 * (x + y), URSPRUNG[1] + 5 * (x - y)


# Zusatzfelder grosser Objekte je FIGHTOBJ-Bild
GRUNDFLAECHE = {}
for _b in (85, 86, 93):
    GRUNDFLAECHE[_b] = [(0, 1), (-1, 1), (-1, 0)]
for _b in (9, 19, 54, 64):
    GRUNDFLAECHE[_b] = [(1, 0), (0, -1)]
for _b in (72, 73, 77, 78, 79, 80, 81, 82, 83, 84):
    GRUNDFLAECHE[_b] = [(0, 1)]
GRUNDFLAECHE[89] = [(0, i) for i in range(1, 7)]
GRUNDFLAECHE[90] = [(i, 0) for i in range(1, 7)]
GRUNDFLAECHE[98] = [(-1, 1), (-1, 2), (0, 2)]
# Zweifeld-Gegner (Monster-ID) und Lage des Hinterteils je Blick
ZWEIFELD_MONSTER = [5, 35, 36, 71, 75, 94, 105, 108, 110, 111, 81, 114]
HINTERTEIL = {0: (-1, 0), 1: (0, 1), 2: (1, 0), 3: (0, -1)}


def brett_belegen(szenario):
    """Brett wie beim Kampfbeginn im Original: 0 frei, 0xFE gesperrt, 0xCD Sonderfeld (Wasser/
    Sumpf, FIGHTOBJ 106/107). Normale Objekte setzt erst die Figurenplatzierung; hier stehen
    sie als ('obj', Bild)."""
    b = [[0] * BRETT_SPALTEN for _ in range(BRETT_ZEILEN)]
    for y in range(BRETT_ZEILEN):
        for x in range(24):
            v = szenario["brett"][y][x]
            if v >= 0xFD:
                b[y][x] = v
            elif 0x89 <= v <= 0x8C:
                b[y][x] = 0xFE
                for i in range(1, 8):
                    if v == 0x8B and y + i < BRETT_ZEILEN:
                        b[y + i][x] = 0xFE
                    if v == 0x8C and x + i < BRETT_SPALTEN:
                        b[y][x + i] = 0xFE
            elif v in (0x9C, 0x9D):
                b[y][x] = 0xCD
            elif v >= 50:
                for dx, dy in GRUNDFLAECHE.get(v - 50, []):
                    if 0 <= x + dx < 24 and 0 <= y + dy < BRETT_ZEILEN:
                        b[y + dy][x + dx] = ("obj", v - 50)
                if b[y][x] in (0, 0xFE):
                    b[y][x] = ("obj", v - 50)
    for i in range(16):                       # hinterer Rand rechts oben
        if b[8 + i][23 - i] == 0:
            b[8 + i][23 - i] = 0xFE
    for i in range(8):
        if b[i][16 + i] == 0:
            b[i][16 + i] = 0xFE
    return b


def bild(szenario, kampf=None, raster=False, sperren=False):
    from PIL import Image, ImageDraw
    ext = os.path.join(REPO, "extracted", "STAR")
    hg = HINTERGRUND_AIF.get(szenario["hintergrund"], "LANDBACK")
    im = Image.open(os.path.join(ext, "AIF", hg + ".png")).convert("RGBA")
    vers = versatz_tabelle()

    def obj(nr):
        o = Image.open(os.path.join(ext, "NVF", "FIGHTOBJ.NVF", "%03d.png" % nr))
        rgba = o.convert("RGBA")
        maske = o.point(lambda v: 255 if v else 0).convert("L")
        rgba.putalpha(maske)
        return rgba

    felder = [(x, y, v) for y, z in enumerate(szenario["brett"]) for x, v in enumerate(z)
              if 50 <= v < 0xF0]
    flach = [f for f in felder if 0x89 <= f[2] <= 0x8C or f[2] in (0x9C, 0x9D)]
    rest = sorted((f for f in felder if f not in flach), key=lambda f: (f[0], -f[1]))
    for x, y, v in flach + rest:
        o = obj(v - 50)
        ax, ay = anker(x, y)
        dx, dy = vers[v - 50]
        im.alpha_composite(o, (ax - o.width // 2 + dx, ay - o.height + dy))
    dr = ImageDraw.Draw(im, "RGBA")
    if raster:
        for y, z in enumerate(szenario["brett"]):
            for x, v in enumerate(z):
                if v == 0xFE:
                    continue
                ax, ay = anker(x, y)
                dr.polygon([(ax - 10, ay), (ax, ay - 5), (ax + 10, ay), (ax, ay + 5)],
                           outline=(255, 0, 255, 160))
    if sperren:
        lage = Image.new("RGBA", im.size)
        dl = ImageDraw.Draw(lage)
        for y, z in enumerate(brett_belegen(szenario)):
            for x, v in enumerate(z):
                farbe = {0xFE: (255, 0, 0, 90), 0xCD: (0, 160, 255, 110)}.get(v) if not isinstance(v, tuple)                     else (255, 255, 0, 90)
                if farbe and szenario["brett"][y][x] != 0xFE:
                    ax, ay = anker(x, y)
                    dl.polygon([(ax - 10, ay), (ax, ay - 5), (ax + 10, ay), (ax, ay + 5)], fill=farbe)
        im.alpha_composite(lage)
    if kampf:
        for g in kampf["gegner"]:
            ax, ay = anker(g["x"], g["y"])
            dr.ellipse((ax - 3, ay - 2, ax + 3, ay + 2), fill=(255, 40, 40, 255))
        for h in kampf["helden"]:
            ax, ay = anker(h["x"], h["y"])
            dr.ellipse((ax - 3, ay - 2, ax + 3, ay + 2), fill=(40, 120, 255, 255))
    return im


def kampf_ace():
    """Alle mehrgruppigen ACE (Kampfanimationen) aus STAR.DAT: {Name: parse_ace-Ergebnis}."""
    out = {}
    for name, _, blob in nlt.read_container(quellen.STAR_DAT):
        if blob and blob[:4] == b"ACE\x00" and blob[6] > 1:
            out[name[:-4]] = nlt.parse_ace(blob)
    return out


def _farben(ace_pal, fuell):
    """ACE-Palette; unbelegte (schwarze) Plaetze ausser 0 aus der Kampfpalette fuellen."""
    cols = list(ace_pal)
    for i in range(1, 256):
        if cols[i] in (None, (0, 0, 0)) and fuell[i] not in (None,):
            cols[i] = fuell[i]
    return cols


def grafik(ids=None, json_ziel=None, bild_ziel=None):
    from PIL import Image, ImageDraw
    aces = kampf_ace()
    st = _star()
    fuell = nlt.parse_aif(st["LANDBACK.AIF"])["palette"] if hasattr(nlt, "parse_aif") else [None] * 256
    katalog = {}
    for name, a in sorted(aces.items()):
        katalog[name] = [{"id": g["id"], "W": g["W"], "H": g["H"], "dx": g["dx"], "dy": g["dy"],
                          "bilder": [[f["w"], f["h"], f["dx"], f["dy"]] for f in g["frames"]]}
                         for g in a["groups"]]
    if json_ziel:
        kopf = {"_quelle": "STAR.DAT, alle ACE mit mehreren Gruppen (tools/kampf.py grafik, T6.3a)",
                "_hinweis": "Je Datei die Gruppen in Dateireihenfolge: id = Animationsnummer "
                            "(gemeinsamer Nummernraum), W/H Zielgroesse, dx/dy Gruppenanker, "
                            "bilder = [w, h, dx, dy] je Einzelbild. Bedeutung der IDs: "
                            "docs/formate/KAMPFGRAFIK.md."}
        namen = sorted(katalog)
        with open(json_ziel, "w", encoding="utf-8", newline="\n") as fh:
            # eine Gruppe je Zeile, damit die Datei klein und diff-freundlich bleibt
            fh.write(json.dumps(kopf, ensure_ascii=False)[:-1] + ',\n "dateien": {\n')
            for i, n in enumerate(namen):
                fh.write("  %s: [\n" % json.dumps(n))
                gs = katalog[n]
                for j, g in enumerate(gs):
                    fh.write("   " + json.dumps(g, separators=(",", ":"))
                             + ("," if j < len(gs) - 1 else "") + "\n")
                fh.write("  ]" + ("," if i < len(namen) - 1 else "") + "\n")
            fh.write(" }\n}\n")
    alle_ids = sorted({g["id"] for a in aces.values() for g in a["groups"]})
    ziel = bild_ziel or os.path.join(REPO, "extracted", "kampf", "ids")
    os.makedirs(ziel, exist_ok=True)
    for gid in (ids or alle_ids):
        spalten = []
        for name, a in sorted(aces.items()):
            gs = [g for g in a["groups"] if g["id"] == gid and g["frames"]]
            if not gs:
                continue
            g = gs[0]
            cols = _farben(a["palette"], fuell)
            magenta = {k for k, c in enumerate(a["palette"]) if c == (255, 0, 255)}
            bilder = []
            for f in g["frames"]:
                im = nlt.to_image(f["w"], f["h"], f["px"], cols, True, magenta).convert("RGBA")
                bilder.append((im, f["dx"], f["dy"]))
            spalten.append((name, g, bilder))
        if not spalten:
            continue
        zw, zh = 72, 80                      # Zelle; Fusspunkt bei (36, 66)
        n = max(len(b) for _, _, b in spalten)
        bild = Image.new("RGBA", (zw * len(spalten), 14 + zh * n), (90, 90, 90, 255))
        dr = ImageDraw.Draw(bild)
        for si, (name, g, bilder) in enumerate(spalten):
            dr.text((si * zw + 2, 1), name[:11], fill=(255, 255, 255, 255))
            for bi, (im, fdx, fdy) in enumerate(bilder):
                fx, fy = si * zw + 36, 14 + bi * zh + 66
                dr.line((fx - 10, fy, fx, fy - 5, fx + 10, fy, fx, fy + 5, fx - 10, fy),
                        fill=(160, 160, 160, 255))
                bild.alpha_composite(im, (fx + g["dx"] + fdx, fy + g["dy"] + fdy))
        bild = bild.resize((bild.width * 2, bild.height * 2), 0)
        bild.save(os.path.join(ziel, "id_%03d.png" % gid))
    return katalog, alle_ids


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    e = sub.add_parser("export")
    e.add_argument("-o", default=os.path.join(REPO, "tools/daten/kampf_daten.json"))
    z = sub.add_parser("zeige-szenario")
    z.add_argument("nr", type=int)
    k = sub.add_parser("zeige-kampf")
    k.add_argument("nr", type=int)
    gr = sub.add_parser("grafik")
    gr.add_argument("--ids", help="nur diese IDs, z. B. 14,16")
    gr.add_argument("--json", help="Katalog als JSON schreiben")
    b = sub.add_parser("bild")
    b.add_argument("nr", type=int, help="Szenario, 1-basiert")
    b.add_argument("--raster", action="store_true")
    b.add_argument("--sperren", action="store_true",
                   help="Belegung einfaerben: rot gesperrt, gelb Objekt, blau Sonderfeld")
    b.add_argument("--kampf", type=int, help="Startplaetze dieses Kampfes einzeichnen")
    b.add_argument("--zoom", type=int, default=3)
    b.add_argument("-o")
    a = ap.parse_args()
    if a.cmd == "grafik":
        ids = [int(x) for x in a.ids.split(",")] if a.ids else None
        katalog, alle = grafik(ids, a.json)
        print("%d Kampf-ACE, %d Animations-IDs -> extracted/kampf/ids/" % (len(katalog), len(alle)))
        return
    kaempfe, szenarien = lade()
    if a.cmd == "export":
        out = {"_quelle": "STAR.DAT: FIGHT.LST, SCENARIO.LST (tools/kampf.py, T6.1)",
               "_hinweis": "Szenario-Nummern 1-basiert (Satz (Nr-1)*621+2); Brett 24 Zeilen "
                           "x 25 Spalten als Hex (2 Zeichen je Feld), 00 frei, fe ausserhalb, "
                           "32-8f Objekt = FIGHTOBJ-Bild Wert-50. "
                           "Hintergrund 0 Dungeon, 1 Stadt, 2 Land, 3 Wald (Vermutung).",
               "kaempfe": kaempfe,
               "szenarien": [dict(s, brett=["".join("%02x" % v for v in z) for z in s["brett"]])
                             for s in szenarien]}
        with open(a.o, "w", encoding="utf-8", newline="\n") as fh:
            json.dump(out, fh, ensure_ascii=False, indent=1)
            fh.write("\n")
        print("%d Kaempfe, %d Szenarien -> %s" % (len(kaempfe), len(szenarien), os.path.relpath(a.o, REPO)))
    elif a.cmd == "bild":
        im = bild(szenarien[a.nr - 1], kaempfe[a.kampf] if a.kampf is not None else None, a.raster,
                   a.sperren)
        im = im.resize((im.width * a.zoom, im.height * a.zoom), 0)
        ziel = a.o or os.path.join(REPO, "screens", "kampf_szenario_%03d.png" % a.nr)
        os.makedirs(os.path.dirname(ziel), exist_ok=True)
        im.save(ziel)
        print(ziel)
    elif a.cmd == "zeige-szenario":
        s = szenarien[a.nr - 1]
        print(s["nr"], s["name"], "Hintergrund", HINTERGRUND.get(s["hintergrund"], s["hintergrund"]))
        for y, z in enumerate(s["brett"]):
            print("%2d " % y + " ".join(" ." if v == 0 else " #" if v == 254 else "%02d" % (v - 50) for v in z))
    else:
        print(json.dumps(kaempfe[a.nr], ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
