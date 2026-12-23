"""Weitere Modelle der eigenen Kampfdekoration (Fortsetzung von tools/dekoration_modelle.py): Moebel mit Rueckwand und ihre
Rueckseiten, Kamin, Kerkergeraet, Grabnische, Luke, Faesser (Pulver, brennend, verkohlt) und die verschneiten Fassungen."""
import math

import numpy as np

import dekoration_modelle as M
from dekoration_modelle import F, LISTE, MAGIER, RAEUBER, block, bretter, deko, fass, knochen, schaedel, wand
from dekor3d import drehung

M.STOFFE.update({
    "schnee": {"farben": "707088 9c9cb4 bcbcd0 d8d8e8 f0f0f8 ffffff", "korn": 0.03, "heller": 0.12, "gewicht": 1.5},
    "kohle": {"farben": "000000 0c0808 181414 282020 3c3030", "korn": 0.12},
    "rauch": {"farben": "303030 484848 606060 787878", "leuchtet": True, "korn": 0.10},
})

# Moebel, die eine Wand brauchen: "behind" = Rueckwand an der Mauer, "front" = Schauseite zur Mauer, man sieht die Rueckseite
WAND = {"bookcase": "behind", "wardrobe": "behind", "bookcase_back": "front", "wardrobe_back": "front", "fireplace": "behind", "rack_wine": "behind"}


def flammen(s, x, y, h, weite, hoehe, n=16):
    """Feuer: Zungen, die mit der Bildnummer steigen"""
    t = s.bild_nr
    for i in range(n):
        w, r = i * 2.4 + t * 0.7, weite * math.sqrt((i + 0.5) / n)
        auf = (i * 0.37 + t * 0.25) % 1.0
        l = hoehe * (1 - r / weite * 0.6) * (0.5 + 0.5 * auf)
        p = np.array([x + math.cos(w) * r, y + math.sin(w) * r, h])
        s.kette([p, p + (math.sin(t * 1.6 + i) * 0.8, math.cos(t * 1.6 + i) * 0.8, l * 0.6), p + (0, 0, l)], weite * 0.26, 0.4, "glut", -0.25 + 0.5 * (1 - auf))


@deko("bookcase_back", "zusatz", "magier haus", block(1, 2), False, "Bücherschrank von hinten", dicht=True, beide=True, gewicht=1.2, gegner=MAGIER)
def _(s):
    y = F * 0.5
    bretter(s, (3.2, y, 17), (1.6, 24, 33), 0, 1, "holz")
    for i in range(6):      # Bretter der Rueckwand
        s.quader((3.4, y - 10 + i * 4, 17), (1.7, 3.7, 33), "holz", -0.16 + 0.05 * (i % 3))
    for h in (3, 17, 31):
        s.quader((4.6, y, h), (1.0, 25, 2), "holz", 0.10)
    for w in (-1, 1):
        s.quader((0, y + w * 12.4, 17), (8, 1.4, 34), "holz")
    s.quader((0, y, 34), (9, 26, 1.4), "holz", 0.08)
    for i, h in enumerate((1.5, 2.6)):
        s.quader((-0.5, y - 6 + i * 7, 35 + h / 2), (5, 5, h), ("tuch_rot", "tuch_blau")[i], 0.05, drehung(12 - i * 30))


@deko("wardrobe_back", "zusatz", "haus", block(1, 2), False, "Schrank von hinten", dicht=True, beide=True, gewicht=0.7)
def _(s):
    y = F * 0.5
    s.quader((0.5, y, 16), (9, 23, 32), "holz", -0.12)
    for i in range(5):
        s.quader((5, y - 9 + i * 4.5, 16), (0.8, 4.1, 31), "holz", -0.14 + 0.06 * (i % 2))
    for h in (5, 26):
        s.quader((5.8, y, h), (0.9, 23, 2), "holz", 0.08)
    s.quader((0.5, y, 32.5), (11, 25, 2), "holz", 0.1)


@deko("rack_wine", "zusatz", "taverne haus", block(1, 2), False, "Regal mit Krügen und Flaschen", dicht=True, beide=True, gewicht=1.3)
def _(s):
    y = F * 0.5
    s.quader((-3, y, 15), (2, 25, 30), "holz", -0.25)
    for w in (-1, 1):
        s.quader((0, y + w * 12.4, 15), (8, 1.4, 30), "holz_hell")
    for i in range(4):
        s.quader((0, y, 1 + i * 9.4), (8, 25, 1.4), "holz_hell", 0.05)
    farben = ("tuch_gruen", "leinen", "eisen", "tuch_blau", "fell", "tuch_gruen", "holz_hell")
    for i in range(3):
        for k in range(6):
            r = 1.3 + 0.4 * ((i + k) % 3)
            f = farben[(i * 3 + k * 2) % 7]
            s.walze((1, y - 10 + k * 4, 1.8 + i * 9.4), r, 4.2, f, 0.08)
            if (i + k) % 2:
                s.walze((1, y - 10 + k * 4, 6.0 + i * 9.4), 0.55, 2.2, f, 0.08)


@deko("fireplace", "zusatz", "haus taverne magier", block(1, 2), False, "Kamin", dicht=True, beide=True, bilder=4, gewicht=1.4)
def _(s):
    y = F * 0.5
    s.quader((-3, y, 14), (7, 26, 28), "bruch_kamin", -0.05)
    s.quader((0.9, y, 9), (1, 15, 16), "schwarz")
    for w in (-1, 1):
        for i in range(4):
            s.quader((1.8, y + w * 10, 2.4 + i * 4.6), (4.2, 5.4 - (i % 2) * 0.8, 4.2), "bruch_kamin", 0.10 - 0.08 * ((i + w) % 2))
    s.quader((1.5, y, 20), (8, 28, 3), "holz", 0.10)
    s.quader((-2.5, y, 33), (6.5, 18, 12), "bruch_kamin", 0.04)
    s.walze((2.5, y - 8, 21.5), 1.2, 4, "eisen", 0.1)
    s.walze((2.5, y + 8, 21.5), 0.5, 3.4, "stiel")
    s.kugel((2.5, y + 8, 25.6), (0.7, 0.7, 1.4), "kerze")
    s.quader((3.6, y, 0.6), (6, 20, 1.2), "bruch_kamin", -0.1)
    for u in (-3, 0, 3):
        s.kette([(2.2, y + u - 3, 2), (2.2, y + u + 3, 2.6)], 1.3, 1.1, "rinde")
    flammen(s, 2.4, y, 2.5, 5, 11)


M.STOFFE["bruch_kamin"] = {"farben": "202020 343430 4a4840 605c50 787262 908a76 a8a18a", "rausch": (2.6, 0.14), "korn": 0.07}


@deko("torture_rack", "zusatz", "kerker", block(1, 2), True, "Streckbank", beide=True, gewicht=1.3)
def _(s):
    y = F * 0.5
    for u in (-1, 1):
        for w in (-1, 1):
            s.quader((u * 4.6, y + w * 9, 3.4), (1.6, 1.6, 7), "holz")
        s.quader((u * 4.6, y, 7.6), (1.6, 27, 1.8), "holz", 0.05)
    for i in range(6):
        s.quader((0, y - 9 + i * 3.6, 7.8), (8, 1.6, 1.0), "holz_hell", -0.08)
    for w in (-1, 1):
        m = np.array([-6.4, y + w * 12, 8.2])
        s.walze(m, 1.5, 12.8, "holz", 0, drehung(0, 90, 0) if False else drehung(0, 0, 90))
        for k in range(4):
            a = k * math.pi / 2 + 0.5
            s.kette([(6.6, y + w * 12, 8.2), (6.6, y + w * 12 + math.cos(a) * 4.6, 8.2 + math.sin(a) * 4.6)], 0.6, 0.6, "holz_hell")
        for u in (-2.4, 2.4):
            s.kette([(u, y + w * 11, 9), (u, y + w * 6.5, 9)], 0.35, 0.35, "seil")
            s.kugel((u, y + w * 6, 9), (1.1, 0.7, 0.8), "eisen")


@deko("pillory", "zusatz", "kerker markt", [(0, 0)], True, "Pranger", beide=True, gewicht=0.9)
def _(s):
    s.quader((0, 0, 1), (12, 13, 2), "holz", -0.05)
    for w in (-1, 1):
        s.quader((0, w * 5.6, 12), (1.8, 1.8, 22), "holz")
    s.quader((0, 0, 18.5), (1.6, 13, 7.5), "holz_hell", 0.05)
    s.quader((0.9, 0, 18.5), (0.4, 13, 0.6), "schwarz")
    s.walze((0.4, 0, 18.5), 1.7, 0.8, "schwarz", 0, drehung(0, 0, 90))
    for w in (-3.9, 3.9):
        s.walze((0.4, w, 18.5), 0.9, 0.8, "schwarz", 0, drehung(0, 0, 90))
    s.quader((1.2, 6.2, 18.5), (1, 1.2, 2.4), "eisen", 0.1)


@deko("hatch", "flach", "haus taverne schiff magier", titel="Luke im Boden", gewicht=0.8)
def _(s):
    s.quader((0, 0, 0.2), (12, 12, 0.6), "schwarz")
    for i in range(4):
        s.quader((0, -4.1 + i * 2.75, 0.5), (11, 2.4, 0.6), "holz", -0.08 + 0.05 * (i % 2))
    for u in (-3.6, 3.6):
        s.quader((u, 0, 0.9), (1.2, 11, 0.4), "eisen", 0.0)
    s.kette([(math.cos(w) * 1.4, math.sin(w) * 1.4 - 3, 1.2) for w in np.linspace(0, 6.3, 9)], 0.4, 0.4, "eisen", 0.25)


@deko("scorch_mark", "flach", "", titel="Brandfleck", gewicht=0.0, links=40, rechts=40, hoch=30, tief=24)
def _(s):
    for i in range(46):
        w, r = i * 2.4, 13 * math.sqrt(i / 46)
        s.kugel((math.cos(w) * r, math.sin(w) * r, -0.6), (2.6 - r * 0.10, 2.6 - r * 0.10, 0.9), "kohle", s.zufall.uniform(-0.2, 0.15))
    for i in range(7):
        w = i * 0.9
        s.kette([(math.cos(w) * 9, math.sin(w) * 9, 0), (math.cos(w) * 17, math.sin(w) * 17, 0)], 0.9, 0.3, "kohle", 0.1)


# --- Faesser ----------------------------------------------------------------------------------------------------------

@deko("powder_keg", "zusatz", "mine burg schiff lager", [(0, 0)], True, "Pulverfass", gewicht=1.0, gegner=RAEUBER)
def _(s):
    fass(s, 0, 0, stoff="kohle_fass")
    s.quader((5.9, 0, 7.4), (0.8, 6.4, 6), "blut", 0.25, drehung(0))
    s.quader((0, -5.9, 7.4), (6.4, 0.8, 6), "blut", 0.25)
    for d in (np.array([6.5, 0, 8.4]), np.array([0, -6.5, 8.4])):       # Totenkopf
        s.kugel(d, (1.5, 1.5, 1.5), "knochen", 0.2)
        s.kugel(d - (0, 0, 1.6), (0.9, 0.9, 0.8), "knochen", 0.1)
    s.kette([(0, 0, 15), (1.5, -1, 17), (0.5, -3, 18.5)], 0.45, 0.4, "seil")
    s.kugel((-6.5, -5, -0.2), (3, 2.4, 0.8), "schwarz")


M.STOFFE["kohle_fass"] = {"farben": "100808 201010 341814 4a201a 602c20 78402c", "rausch": (2.4, 0.10), "korn": 0.06}


@deko("powder_kegs", "zusatz", "mine burg", [(0, 0), (-1, 0)], False, "Pulverfässer", beide=True, gewicht=0.5)
def _(s):
    fass(s, 0, 0, stoff="kohle_fass")
    fass(s, -F * 0.92, 0, stoff="kohle_fass")
    fass(s, -F * 0.46, 1, 15.2, stoff="kohle_fass")
    s.quader((-F * 0.46, -5, 22.6), (6.4, 0.8, 6), "blut", 0.25)
    s.kugel((-F * 0.46, -5.6, 23.4), 1.5, "knochen", 0.2)
    s.kugel((-F * 0.46, -5.6, 21.8), 0.9, "knochen", 0.1)


def _brennend(f, stapel):
    def an(s):
        f(s)
        if stapel:
            flammen(s, -F * 0.46, 0, 26, 5.4, 15, 16)
            flammen(s, -F * 0.92, -1, 8, 5.4, 14, 14)
        flammen(s, 0, 0, 10, 5.4, 17, 18)
        flammen(s, 1, -3, 1, 6, 12, 12)
        for i in range(3):
            h = 27 + (i * 6 + s.bild_nr * 1.5) % 14
            s.kugel((math.sin(h * 0.4) * 1.6 - 1, 1, h), (1.8, 1.8, 1.5), "rauch", -0.1)
    return an


def _verkohlt_stapel(s):
    _verkohlt(s)
    s.ort = np.array([-F * 0.92, 0, 0])
    _verkohlt(s)


def _verkohlt(s):
    fass(s, 0, 0, hoehe=8.5, stoff="kohle")
    for i in range(7):
        w = i * 0.9
        s.quader((math.cos(w) * 4.4, math.sin(w) * 4.4, 8.6 + (i % 3)), (1.2, 1.8, 3 + i % 4), "kohle", 0.1 * (i % 2), drehung(math.degrees(w)))
    s.walze((0, 0, 7.6), 3.4, 1.2, "schwarz")
    for i in range(4):
        s.kugel((math.cos(i * 1.7) * 2, math.sin(i * 1.7) * 2, 8.8), 0.7, "glut", -0.3)
    for i in range(6):
        w = i * 1.1
        s.fels((math.cos(w) * 6.6, math.sin(w) * 6.6, 0.4), (1.4, 1.2, 0.8), "kohle", 0.1, 9)


# Zustaende eines Fasses, das angezuendet wurde (FightDecor.BARRELS); ohne Themen, sie werden nie ausgewuerfelt
for _name, _felder in (("barrel", [(0, 0)]), ("barrel_lying", [(0, 0)]), ("barrels_stacked", [(0, 0), (-1, 0)]), ("barrels_stacked_q", None)):
    _d = LISTE[_name]
    for _art, _f, _n in (("burning", _brennend(_d["f"], "stacked" in _name), 4), ("burnt", _verkohlt_stapel if "stacked" in _name else _verkohlt, 1)):
        LISTE[_name + "_" + _art] = dict(_d, f=_f, bilder=_n, themen=[], gegner=[], gewicht=0.0, titel={"burning": "Brennendes Fass", "burnt": "Verkohltes Fass"}[_art])


@wand("grave_niche", "gruft tempel burg", "Grabnische mit Gebeinen", gewicht=0.8)
def _(s):
    b = M.B
    s.quader((0, b - 0.2, 17), (13, 1, 12), "mauer", 0.18)
    s.quader((0, b - 0.7, 17), (11, 0.8, 9.5), "schwarz")
    schaedel(s, -3.4, b - 1.4, 13, 1.9, 0)
    for i in range(3):
        knochen(s, 1.4, b - 1.4, 12.6 + i * 1.3, 7 - i, 0.1 * (i - 1), 0.6)


@wand("barred_window", "kerker burg", "Vergittertes Fenster", gewicht=1.2)
def _(s):
    b = M.B
    s.quader((0, b - 0.2, 26), (12, 1, 12), "mauer", 0.2)
    s.quader((0, b - 0.7, 26), (9.6, 0.8, 9.6), "schwarz")
    for u in (-3.2, 0, 3.2):
        s.quader((u, b - 1.3, 26), (0.9, 0.8, 9.6), "eisen", 0.15)
    s.quader((0, b - 1.4, 26), (9.6, 0.8, 0.9), "eisen", 0.1)


# --- Winter -----------------------------------------------------------------------------------------------------------

OHNE_SCHNEE = ("oak_autumn", "red_mushrooms", "ant_hill", "heather", "bramble", "hazel_bush")
for _name, _d in list(LISTE.items()):
    if _d["klasse"] in ("baum", "gross", "paar", "stein", "strauch", "dickicht") and _name not in OHNE_SCHNEE:
        LISTE[_name + "_snow"] = dict(_d, titel=_d["titel"] + " im Schnee", schnee=True)
