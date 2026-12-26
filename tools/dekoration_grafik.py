"""Eigene Dekoration der Kampffelder (A122): zeichnet die Modelle aus tools/dekoration_modelle.py und legt sie als einen
Atlas ab. Ausgabe (im Repo): godot/assets/eigen/fight/decor/decor.png und decor.json; danach in Godot --import und
res://tools/BuildFightDecor.tscn (TileSet godot/combat/decor/fight_decor.tres).

    python tools/dekoration_grafik.py                    # alles
    python tools/dekoration_grafik.py --bogen screens/dekoration.png [--nur oak,birch]   # nur Kontaktbogen (dreifach)

Dekorationen ueber mehr als zwei Felder werden senkrecht in Stuecke geschnitten, je eines am vorderen Feld seiner Spalte
(so liegen auch die Objekte des Originals): Dann stimmt die Reihenfolge mit den Figuren davor und dahinter.
"""
import argparse
import hashlib
import json
import pickle
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import dekoration_modelle as M
import dekoration_riesen as R
import dekoration_schiff as S
import dekoration_stuecke as T
import dekoration_waende as W
from dekor3d import Szene

REPO = Path(__file__).resolve().parent.parent
ZIEL = REPO / "godot/assets/eigen/fight/decor"
EINHEIT = 8
THEMEN = {"wald": "forest", "steppe": "steppe", "aue": "river_meadow", "gebirge": "mountain", "sumpf": "swamp", "stadt": "town",
          "taverne": "tavern", "haus": "house", "magier": "mage", "kanzlei": "office", "markt": "market", "strasse": "road",
          "lager": "camp", "friedhof": "graveyard", "burg": "castle", "tempel": "temple", "mine": "mine", "hoehle": "cave",
          "kerker": "prison", "gruft": "crypt", "schiff": "ship"}
KLASSEN = {"baum": "tree", "gross": "large", "paar": "pair", "stein": "rock", "strauch": "shrub", "dickicht": "thicket",
           "zusatz": "extra", "flach": "flat", "wand": "wall", "riese": "giant"}
SPALTEN = 128  # Atlasbreite in Einheiten


def zeichnen(name):
    """Bilder der Dekoration und Lage der linken oberen Ecke zum Fusspunkt des Ankerfelds"""
    d = M.LISTE[name]
    bilder = []
    for i in range(d["bilder"]):
        s = Szene(M.STOFFE, name.removesuffix("_snow").removesuffix("_q"), *d["flaeche"])
        s.bild_nr = i
        s.schnee = d.get("schnee", False)
        if d["quer"]:  # an der Blickachse gespiegelt: −b wird +a, das vorderste Feld bleibt der Anker
            s.dreh = np.array([[0, -1, 0], [-1, 0, 0], [0, 0, 1.0]])
        d["f"](s)
        bilder.append(s.bild())
    kasten = [b.getbbox() for b in bilder]
    k = (min(b[0] for b in kasten), min(b[1] for b in kasten), max(b[2] for b in kasten), max(b[3] for b in kasten))
    rand = (k[0] == 0) or (k[1] == 0) or (k[2] == bilder[0].width)
    li, _, ho, _ = d["flaeche"]
    return name, [b.crop(k) for b in bilder], (k[0] - li, k[1] - ho), rand


def stuecke(d, bilder, ecke):
    """[(Feld, Bilder, Ecke zum Fusspunkt des Felds)]"""
    f = d["felder"]
    xs, ys = [x for x, y in f], [y for x, y in f]
    if not f or d["klasse"] not in ("zusatz", "riese") or max(max(xs) - min(xs), max(ys) - min(ys)) < 2:
        return [((0, 0), bilder, ecke)]
    felder = [(x, 0) for x in range(min(xs), 0)] + [(0, 0)] + [(0, y) for y in range(1, max(ys) + 1)]
    out = []
    w, h = bilder[0].size
    for x, y in felder:
        # Spalten des Felds: links vom Anker seine linke, rechts davon seine rechte Haelfte, der Anker beide
        von, bis = (10 * x - 10, 10 * x) if x < 0 else (10 * y, 10 * y + 10) if y > 0 else (-10, 10)
        if x == min(xs) and y == 0:
            von = -999
        if y == max(ys) and x == 0:
            bis = 999
        a, b = max(von - ecke[0], 0), min(bis - ecke[0], w)
        if a >= b:
            continue
        teile = [t.crop((a, 0, b, h)) for t in bilder]
        kk = [t.getbbox() for t in teile if t.getbbox()]
        if not kk:
            continue
        k = (min(q[0] for q in kk), min(q[1] for q in kk), max(q[2] for q in kk), max(q[3] for q in kk))
        fx, fy = 10 * (x + y), 5 * (x - y)
        out.append(((x, y), [t.crop(k) for t in teile], (ecke[0] + a + k[0] - fx, ecke[1] + k[1] - fy)))
    return out


def mauer(stil):
    return stil, W.stuecke(stil, {**M.STOFFE, **W.STOFFE_WAND})


def gemerkt(name, dateien, rechne):
    """Ergebnis von `rechne` aus dem Temp-Ordner, solange sich die Modelldateien nicht aendern"""
    kern = hashlib.sha256()
    for d in ("dekor3d.py", *dateien):
        kern.update((REPO / "tools" / d).read_bytes())
    ablage = Path(tempfile.gettempdir()) / ("sternenschweif_dekor_%s_%s.pickle" % (name, kern.hexdigest()[:16]))
    if ablage.exists():
        return pickle.loads(ablage.read_bytes())
    aus = rechne()
    for alt in ablage.parent.glob("sternenschweif_dekor_%s_*.pickle" % name):
        alt.unlink()
    ablage.write_bytes(pickle.dumps(aus))
    return aus


def bogen(namen, ziel, erg):
    m, breite = 3, 1500
    lagen, x, y, hoch = [], 6, 6, 0
    for n in namen:
        b = erg[n][1][0]
        w = max(b.width * m, len(n) * 6) + 10
        if x + w > breite:
            x, y, hoch = 6, y + hoch + 22, 0
        lagen.append((n, b, x, y))
        x, hoch = x + w, max(hoch, b.height * m)
    im = Image.new("RGB", (breite, y + hoch + 24), (104, 78, 30))
    d = ImageDraw.Draw(im)
    for n, b, x, y in lagen:
        d.text((x, y), n, fill=(255, 255, 0))
        g = b.resize((b.width * m, b.height * m), 0)
        im.paste(g, (x, y + 13), g)
    im.save(ziel)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--bogen")
    p.add_argument("--nur", default="")
    a = p.parse_args()
    namen = [n for n in M.LISTE if not a.nur or any(n == t or n == t + "_q" or (t.endswith("*") and n.startswith(t[:-1])) for t in a.nur.split(","))]
    with ProcessPoolExecutor(max_workers=10) as pool:
        erg = {}
        rechne = lambda welche: list(pool.map(zeichnen, welche))
        modelle = ("dekoration_modelle.py", "dekoration_stuecke.py")
        for n, b, e, rand in rechne(namen) if a.nur else gemerkt("stuecke", modelle, lambda: rechne([n for n in namen if n not in R.NAMEN | S.NAMEN])) \
                + gemerkt("riesen", modelle + ("dekoration_riesen.py",), lambda: rechne([n for n in namen if n in R.NAMEN])) \
                + gemerkt("schiff", modelle + ("dekoration_riesen.py", "dekoration_schiff.py"), lambda: rechne([n for n in namen if n in S.NAMEN])):
            erg[n] = (n, b, e)
            if rand:
                print("Achtung, am Rand abgeschnitten:", n)
        waende = {} if a.nur else gemerkt("waende", ("dekoration_waende.py", "dekoration_modelle.py"), lambda: dict(pool.map(mauer, W.WAENDE)))
    if a.bogen:
        bogen(namen, a.bogen, erg)
        return
    ZIEL.mkdir(parents=True, exist_ok=True)
    daten, lagen, neu = {}, [], []
    for n in namen:
        d = M.LISTE[n]
        teile = []
        for feld, bilder, ecke in stuecke(d, erg[n][1], erg[n][2]):
            w, h = bilder[0].size
            gw, gh = -(-w // EINHEIT), -(-h // EINHEIT)
            teil = {"cell": list(feld), "size": [gw, gh], "top_left": list(ecke), "frames": len(bilder)}
            teile.append(teil)
            lagen.append((gh, gw * len(bilder), bilder, teil))
            neu.append(1 if n in R.NAMEN else 2 if n in S.NAMEN else 0)
        daten[n] = {"title": d["titel"], "class": KLASSEN[d["klasse"]], "themes": [THEMEN[t] for t in d["themen"]], "cells": [list(c) for c in d["felder"]],
                    "low": d["niedrig"], "dense": d["dicht"], "weight": d["gewicht"], "enemies": d["gegner"], "parts": teile}
        if d["klasse"] == "riese":
            daten[n]["board"] = d.get("brett", False)
        if n.removesuffix("_q") in T.WAND:
            daten[n]["wall"] = T.WAND[n.removesuffix("_q")]
    # Mauerstuecke: "<stil>/<high|low><Form><Lage>"
    stile = {}
    for stil, st in waende.items():
        w = W.WAENDE[stil]
        stile[stil] = {"title": w["titel"], "kind": {"stein": "stone", "duenn": "thin"}[w["art"]], "themes": [THEMEN[t] for t in w["themen"]],
                       "weight": w["gewicht"], "ornaments": w["schmuck"]}
        for stueck, (b, ecke) in st.items():
            teil = {"cell": [0, 0], "size": [-(-b.width // EINHEIT), -(-b.height // EINHEIT)], "top_left": list(ecke), "frames": 1}
            lagen.append((teil["size"][1], teil["size"][0], [b], teil))
            neu.append(3 if "W" in stueck else 0)
            felder = [[0, 0]] + ([[1, 0], [0, -1]] if "A" in stueck else [])
            if stueck[-2] in "OQ" and stueck[-1] in "12":
                felder = []      # der Durchgang einer offenen Tuer
            # auch niedrige Mauern sperren die Sicht (wie im Original)
            daten[stil + "/" + stueck] = {"title": w["titel"], "class": "masonry", "themes": [], "cells": felder, "low": False,
                                          "dense": True, "weight": 0, "enemies": [], "parts": [teil]}
    # Regale, hohe Stuecke zuerst. Die grossen Motive stehen geschlossen darunter: So behalten alle aelteren ihren Platz im
    # Atlas, auf den Kampfszenen frueherer Einrichtungen verweisen
    x = y = hoch = 0
    vorher = 0
    for spaeter, gh, gw, bilder, teil in sorted(((s,) + l for s, l in zip(neu, lagen)), key=lambda t: (t[0], -t[1], -t[2])):
        if x + gw > SPALTEN or spaeter != vorher:
            vorher = spaeter
            x, y, hoch = 0, y + hoch, 0
        teil["atlas"] = [x, y]
        teil["_b"] = bilder
        x, hoch = x + gw, max(hoch, gh)
    atlas = Image.new("RGBA", (SPALTEN * EINHEIT, (y + hoch) * EINHEIT))
    for *_, teil in lagen:
        for i, b in enumerate(teil.pop("_b")):
            atlas.paste(b, ((teil["atlas"][0] + i * teil["size"][0]) * EINHEIT, teil["atlas"][1] * EINHEIT))
    atlas.save(ZIEL / "decor.png", optimize=True)
    (ZIEL / "decor.json").write_text(json.dumps({"_note": "Erzeugt von tools/dekoration_grafik.py", "unit": EINHEIT, "walls": stile, "decor": daten},
                                                ensure_ascii=False, separators=(",", ":")).replace('},"', '},\n"') + "\n", encoding="utf-8", newline="\n")
    print("%d Dekorationen und Mauerstuecke, Atlas %d x %d" % (len(daten), *atlas.size))


if __name__ == "__main__":
    main()
