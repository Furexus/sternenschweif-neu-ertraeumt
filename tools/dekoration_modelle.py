"""Modelle der eigenen Kampfdekoration (tools/dekoration_grafik.py): je Funktion eine Dekoration.

`@deko(...)` meldet sie an: Name, Klasse (welches Originalobjekt sie ersetzt bzw. `zusatz`, `flach`, `wand`), Felder
relativ zum Ankerfeld (vorderstes Feld), ob man darueber hinwegsieht, Themen (wo sie vorkommt).
"""
import math

import numpy as np

from dekor3d import F, Szene, drehung, norm

STOFFE = {
    "fels": {"farben": "101010 28283c 303030 49495d 515151 69697d 717171 929292 b2b2b2 d3d3d3", "rausch": (3.2, 0.12), "korn": 0.05},
    "fels_warm": {"farben": "181008 302000 514114 69583c 716134 928255 b2a275 d0c49c", "rausch": (3.0, 0.12), "korn": 0.06},
    "rinde": {"farben": "100000 200800 300800 410800 510800 611800 712800 823800 924910 b26941", "rillen": (2.6, 0.30), "korn": 0.07},
    "rinde_braun": {"farben": "140c04 281804 302000 402c0c 4d3800 604814 716134 8a7848", "rillen": (2.6, 0.28), "korn": 0.07},
    "birke": {"farben": "303030 515151 717171 929292 b2b2b2 c8c8c0 e0e0d8", "korn": 0.05, "heller": 0.12},
    "holz": {"farben": "200800 300800 410800 510800 611800 712800 823800 924910 a86030", "rausch": (2.4, 0.10), "korn": 0.06},
    "holz_hell": {"farben": "302000 4d3800 6a4818 82610c 9a7428 b28a40 c8a45c", "rausch": (2.4, 0.10), "korn": 0.06},
    "schnitt": {"farben": "82610c a27c38 b2925c c8ac78 e0c898", "korn": 0.05, "heller": 0.1},
    "laub": {"heller": -0.06, "farben": "041c00 043800 005500 186500 288200 3ca200 49b618 59cf30", "rausch": (1.6, 0.30), "korn": 0.16},
    "laub_oliv": {"farben": "1c1c00 283c00 3c4c00 495d00 697d00 82960c a0b028", "rausch": (1.6, 0.30), "korn": 0.16},
    "laub_rot": {"farben": "300800 510800 712800 924910 b26918 cf8a20", "rausch": (1.6, 0.30), "korn": 0.16},
    "nadel": {"farben": "001408 042810 043800 0c4818 005500 186500 288200 4c9c30", "rausch": (1.4, 0.24), "korn": 0.12},
    "moos": {"farben": "043800 283c00 186500 495d00 288200 697d00", "korn": 0.18, "heller": -0.1},
    "gras": {"farben": "043800 005500 186500 288200 00a200 49b618 5de345", "korn": 0.10, "gewicht": 1.5},
    "gras_trocken": {"farben": "302000 4d3800 716134 82610c a88a34 c8ac58 e0cc84", "korn": 0.10, "gewicht": 1.5},
    "schilf": {"farben": "283c00 495d00 697d00 82902c a8a850 c8c07c", "korn": 0.08, "gewicht": 1.6},
    "kolben": {"farben": "200800 410800 611800 823800", "korn": 0.05, "gewicht": 1.5},
    "beere": {"farben": "200020 500828 901040 d04070", "gewicht": 2.5, "heller": 0.2},
    "bluete_gelb": {"farben": "a27c10 cf9200 efc318 fff060", "gewicht": 3.0, "heller": 0.25},
    "bluete_weiss": {"farben": "a0a0b0 d0d0d8 ffffff", "gewicht": 3.0, "heller": 0.3},
    "bluete_lila": {"farben": "501878 8038b0 b070e0", "gewicht": 3.0, "heller": 0.2},
    "pilz_rot": {"farben": "500808 8c1010 c02010 e84028", "gewicht": 1.6, "heller": 0.1},
    "pilz_braun": {"farben": "4d2808 7a4818 a06c30 c89858", "gewicht": 1.6, "heller": 0.1},
    "stiel": {"farben": "928255 b2a275 d8cca0 f0e8c8", "gewicht": 1.5, "heller": 0.15},
    "erde": {"farben": "200800 302000 4d2c08 604018 71582c 82703c", "rausch": (2.0, 0.16), "korn": 0.14},
    "knochen": {"farben": "514114 716134 928255 b2a275 d8cca0 f0e8c8", "korn": 0.05, "heller": 0.12, "gewicht": 1.4},
    "schwarz": {"farben": "000000 080808 101010 181818", "korn": 0.05},
    "eisen": {"farben": "101018 28283c 383848 49495d 69697d 9292a2 c8c8d8", "korn": 0.05, "gewicht": 1.5},
    "rost": {"farben": "200800 410800 611800 823800 a25930", "korn": 0.10, "gewicht": 1.5},
    "gold": {"farben": "4d3800 82610c ba9228 cf9200 f3c351 fff0a0", "korn": 0.05, "gewicht": 1.8, "heller": 0.05},
    "leinen": {"farben": "514114 716134 928255 b2a275 d0c49c e8dcb8", "rausch": (4.0, 0.08), "korn": 0.04, "heller": 0.05},
    "fell": {"farben": "281004 401c08 5a300c 704418 8c5c28 a87840", "rausch": (1.8, 0.20), "korn": 0.12},
    "tuch_rot": {"farben": "400404 680808 8c1010 a21404 c83820", "korn": 0.05},
    "tuch_blau": {"farben": "000830 081458 142c80 2848a8 5078d0", "korn": 0.05},
    "tuch_gruen": {"farben": "042010 083c1c 105c28 208040 48a860", "korn": 0.05},
    "seil": {"farben": "4d3800 716134 928255 b2a275", "gewicht": 1.6, "korn": 0.10},
    "papier": {"farben": "928255 b2a275 d8cca0 f0e8c8", "gewicht": 1.3, "heller": 0.15},
    "glut": {"farben": "a21404 d83c08 f78e00 efd318 fff8b0", "leuchtet": True, "gewicht": 2.0, "heller": 0.15, "korn": 0.18},
    "kerze": {"farben": "f78e00 efd318 fffcc0", "leuchtet": True, "gewicht": 4.0, "heller": 0.4},
    "wasser": {"farben": "101820 203040 344c60 507088 a0c0d0", "korn": 0.10, "rausch": (3.0, 0.15)},
    "trank": {"farben": "084820 109040 40e070 c0ffc0", "leuchtet": True, "gewicht": 2.5, "heller": 0.1},
    "kristall": {"farben": "180830 38186c 5c30a0 8858d8 b890ff f0e0ff", "korn": 0.04, "heller": 0.05},
    "pilzlicht": {"farben": "0c4040 188080 30c0b0 90ffe0", "leuchtet": True, "gewicht": 1.8, "heller": 0.1},
    "mauer": {"farben": "28180c 302000 303030 40381c 514114 515151 716134 717171 928255", "rausch": (2.6, 0.18), "korn": 0.10},
    "marmor": {"farben": "303038 515158 717178 929298 b2b2b8 d3d3d8 f0f0f4", "rausch": (5.0, 0.12), "korn": 0.03},
    "blut": {"farben": "300000 500404 780808 a01010", "korn": 0.06, "gewicht": 1.5, "leuchtet": True},
    "schleier": {"farben": "69697d 9292a2 c0c0c8", "korn": 0.10, "gewicht": 1.5, "leuchtet": True},
}

LISTE = {}
BAUM = [(0, 0), (0, 1), (-1, 1), (-1, 0)]
PAAR = [(0, 0), (-1, 0)]
DICKICHT = [(0, 0), (0, 1), (-1, 0), (-1, 1), (0, 2)]
# Klasse -> Felder (wie das ersetzte Originalobjekt), man sieht darueber hinweg
KLASSEN = {"baum": (BAUM, False), "gross": (BAUM, False), "paar": (PAAR, False), "stein": ([(0, 0)], False),
           "strauch": ([(0, 0)], True), "dickicht": (DICKICHT, True)}


def block(breite, laenge):
    """Felder a × b, Anker = vorderstes Feld"""
    return [(-x, y) for x in range(breite) for y in range(laenge)]


def deko(name, klasse, themen, felder=None, niedrig=None, titel="", dicht=False, bilder=1, gewicht=1.0, gegner=(), beide=False,
         links=60, rechts=60, hoch=100, tief=24, muster=None):
    """`beide`: auch in der anderen Richtung (Name + "_q"); `gegner`: Figuren, zu denen es passt; `dicht`: verdeckt, was
    dahinter steht (nur, wo dahinter kaum jemand stehen kann); `bilder`: Zahl der Animationsbilder"""
    def an(f):
        fe, nie = (felder, niedrig) if felder is not None else KLASSEN.get(klasse, ([], True))
        LISTE[name] = {"f": f, "klasse": klasse, "themen": themen.split(), "felder": fe, "niedrig": bool(nie), "titel": titel or name,
                       "dicht": dicht, "bilder": bilder, "gewicht": gewicht, "gegner": list(gegner), "quer": False,
                       "flaeche": (links, rechts, hoch, tief)}
        if beide:
            q = dict(LISTE[name], quer=True, felder=sorted(((-y, -x) for x, y in fe), key=lambda c: (-c[0], c[1])),
                     flaeche=(rechts, links, hoch, tief))
            LISTE[name + "_q"] = q
        return f
    return an


def feld(x, y, h=0.0):
    return np.array([x * F, y * F, h])


NATUR = "wald steppe aue gebirge sumpf"


# --- Helfer -----------------------------------------------------------------------------------------------------------

def bueschel(s, x, y, n, hoehe, stoff, weite=4.0, neigung=0.5, dicke=0.55, breite=3.0):
    """Grashalme, die sich nach aussen biegen"""
    z = s.zufall
    for i in range(n):
        w = z.uniform(0, 2 * math.pi)
        l = hoehe * z.uniform(0.6, 1.0)
        a, b = x + math.cos(w) * z.uniform(0, breite), y + math.sin(w) * z.uniform(0, breite)
        aus = weite * z.uniform(0.3, 1.0)
        p = [(a, b, 0), (a + math.cos(w) * aus * 0.3, b + math.sin(w) * aus * 0.3, l * 0.6),
             (a + math.cos(w) * aus, b + math.sin(w) * aus, l * (1 - neigung * 0.3 * z.random()))]
        s.kette(p, dicke, dicke * 0.45, stoff, z.uniform(-0.16, 0.16))


def wolke(s, mitte, masse, stoff, n=30, r=4.0, blaetter=160, heller=0.0):
    """Laubwerk: Ballen auf einem Ellipsoid und einzelne Blaetter am Rand"""
    z = s.zufall
    m, c = np.array(masse, float), np.asarray(mitte, float)
    s.kugel(c, m * 0.75, stoff, heller - 0.2)
    for i in range(n):
        d = norm([z.gauss(0, 1), z.gauss(0, 1), z.gauss(0.15, 1)])
        s.kugel(c + d * m * z.uniform(0.6, 0.85), r * z.uniform(0.7, 1.15), stoff, heller + z.uniform(-0.1, 0.08))
    for i in range(blaetter):
        d = norm([z.gauss(0, 1), z.gauss(0, 1), z.gauss(0.1, 1)])
        s.kugel(c + d * (m + r * 0.35) * z.uniform(0.82, 1.08), z.uniform(0.6, 1.2), stoff, heller + z.uniform(-0.12, 0.22))


def ast(s, p, d, laenge, r, stoff, tiefe, krumm=0.5, enden=None, auf=0.12, teile=2):
    """Verzweigter Ast; sammelt die Enden"""
    z = s.zufall
    p, d = np.asarray(p, float), norm(d)
    punkte = [p]
    n = 5
    for i in range(n):
        d = norm(d + np.array([z.gauss(0, krumm), z.gauss(0, krumm), z.gauss(auf, krumm * 0.7)]) * 0.5)
        p = p + d * laenge / n
        punkte.append(p)
    s.kette(punkte, r, r * 0.55, stoff, z.uniform(-0.05, 0.05))
    if tiefe <= 0:
        if enden is not None:
            enden.append(p)
        return
    for i in range(teile):
        w = norm(d + np.array([z.gauss(0, 0.8), z.gauss(0, 0.8), z.gauss(0.1, 0.45)]))
        ast(s, punkte[-1 - (i % 2)], w, laenge * z.uniform(0.6, 0.8), r * 0.58, stoff, tiefe - 1, krumm, enden, auf, teile)


def wurzeln(s, x, y, r, stoff, n=6, weite=9.0):
    for i in range(n):
        w = 2 * math.pi * i / n + s.zufall.uniform(-0.3, 0.3)
        l = weite * s.zufall.uniform(0.7, 1.1)
        s.kette([(x + math.cos(w) * r * 0.5, y + math.sin(w) * r * 0.5, r * 1.3),
                 (x + math.cos(w) * l * 0.55, y + math.sin(w) * l * 0.55, 1.6), (x + math.cos(w) * l, y + math.sin(w) * l, 0)],
                r * 0.5, 0.7, stoff, -0.05)


def grund(s, x, y, weite, stoff="gras", n=14, hoehe=3.0):
    """Grasbueschel am Fuss, wie bei den Felsen des Originals"""
    for i in range(n):
        w = s.zufall.uniform(0, 2 * math.pi)
        bueschel(s, x + math.cos(w) * weite * s.zufall.uniform(0.7, 1.05), y + math.sin(w) * weite * s.zufall.uniform(0.7, 1.05),
                 3, hoehe, stoff, 1.5, 0.5, 0.45, 1.0)


def bretter(s, mitte, masse, achse, n, stoff="holz", dreh=None):
    """Flaeche aus n Brettern, nebeneinander entlang `achse` (0 a, 1 b, 2 h)"""
    R = np.eye(3) if dreh is None else dreh
    m = np.array(masse, float)
    b = m[achse] / n
    for i in range(n):
        o = np.zeros(3)
        o[achse] = -m[achse] / 2 + b * (i + 0.5)
        k = m.copy()
        k[achse] = b * 0.93
        s.quader(np.asarray(mitte, float) + R @ o, k, stoff, s.zufall.uniform(-0.09, 0.09), dreh)


def kiste(s, x, y, h, g, dreh=0.0, stoff="holz"):
    R = drehung(dreh)
    m = np.array([x, y, h + g / 2])
    s.quader(m, (g * 0.94, g * 0.94, g * 0.94), stoff, -0.06, R,
             lambda p: np.where(np.abs(((p[:, 2] - h) / g * 4) % 1 - 0.5) > 0.4, -0.18, 0.0))
    for u in (-1, 1):
        for w in (-1, 1):
            s.quader(m + R @ np.array([u * g * 0.45, w * g * 0.45, 0]), (g * 0.14, g * 0.14, g), stoff, 0.12, R)
            s.quader(m + R @ np.array([u * g * 0.45, 0, w * g * 0.45]), (g * 0.14, g, g * 0.14), stoff, 0.12, R)
            s.quader(m + R @ np.array([0, u * g * 0.45, w * g * 0.45]), (g, g * 0.14, g * 0.14), stoff, 0.12, R)


def fass(s, x, y, h=0.0, r=5.6, hoehe=15.0, dreh=None, stoff="holz"):
    R = np.eye(3) if dreh is None else dreh
    fuss = np.array([x, y, h], float)
    dauben = lambda p: np.where((np.arctan2((p - fuss) @ R[:, 1], (p - fuss) @ R[:, 0]) * 14 / (2 * math.pi)) % 1 < 0.18, -0.16, 0.0)
    n = 6
    for i in range(n):
        u, o = i / n, (i + 1) / n
        ru, ro = (r * (0.80 + 0.20 * math.sin(math.pi * w)) for w in (u, o))
        s.walze(fuss + R @ np.array([0, 0, hoehe * u]), ru, hoehe / n, stoff, 0.0, R, ro, muster=dauben)
    for w in (0.12, 0.34, 0.66, 0.88):
        rr = r * (0.80 + 0.20 * math.sin(math.pi * w)) + 0.45
        s.walze(fuss + R @ np.array([0, 0, hoehe * w - 0.7]), rr, 1.4, "eisen", 0.0, R)
    s.walze(fuss + R @ np.array([0, 0, hoehe - 0.6]), r * 0.72, 0.8, stoff, -0.12, R)


def rad(s, mitte, r, achse_a=True, stoff="holz", kippen=0.0):
    """Speichenrad; Achse entlang a oder b"""
    R = drehung(0, 0, 90) if achse_a else drehung(0, 90, 0)
    if kippen:
        R = drehung(0, kippen, 0) @ R
    m = np.asarray(mitte, float)
    n = 22
    pkt = [m + R @ np.array([math.cos(2 * math.pi * i / n) * r, math.sin(2 * math.pi * i / n) * r, 0]) for i in range(n + 1)]
    s.kette(pkt, 1.15, 1.15, stoff, 0.05)
    for i in range(8):
        w = 2 * math.pi * i / 8 + 0.2
        s.kette([m, m + R @ np.array([math.cos(w) * r, math.sin(w) * r, 0])], 0.65, 0.65, stoff, -0.02)
    s.kugel(m, 1.9, "eisen")


def kugelhaufen(s, x, y, weite, hoehe, stoff, n, r, flach=0.8):
    for i in range(n):
        w, d = s.zufall.uniform(0, 2 * math.pi), math.sqrt(s.zufall.random())
        rr = r * s.zufall.uniform(0.6, 1.2)
        s.fels((x + math.cos(w) * d * weite, y + math.sin(w) * d * weite, hoehe * (1 - d) * s.zufall.uniform(0.6, 1) + rr * 0.3),
               (rr, rr, rr * flach), stoff, s.zufall.uniform(-0.1, 0.1), 11)


def schaedel(s, x, y, h, r=2.8, um=45.0):
    R = drehung(um)  # Gesicht nach −b gedreht
    m = np.array([x, y, h + r], float)
    s.kugel(m, (r * 0.9, r * 1.05, r), "knochen")
    s.quader(m + R @ np.array([0, -r * 0.6, -r * 0.75]), (r * 1.0, r * 0.7, r * 0.7), "knochen", -0.05, R)
    for u in (-1, 1):
        s.kugel(m + R @ np.array([u * r * 0.42, -r * 0.9, -r * 0.02]), r * 0.30, "schwarz")


def knochen(s, x, y, h, l, um, dicke=0.8):
    d = np.array([math.cos(um), math.sin(um), 0]) * l / 2
    m = np.array([x, y, h + dicke])
    s.kette([m - d, m + d], dicke, dicke, "knochen")
    for u in (-1, 1):
        s.kugel(m + d * u, dicke * 1.5, "knochen", 0.05)


# --- Baeume (ersetzen den Baum) ---------------------------------------------------------------------------------------

def tanne(s, hoehe, r, stufen, stoff="nadel"):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x, y, hoehe * 0.95)], 2.6, 0.6, "rinde_braun")
    wurzeln(s, x, y, 2.6, "rinde_braun", 5, 6)
    for i in range(stufen):
        t = i / (stufen - 1)
        h = hoehe * (0.16 + 0.80 * t)
        rr = r * (1 - t) ** 0.85 + 1.2
        n = max(int(5 + rr * 1.0), 5)
        for j in range(n):
            w = 2 * math.pi * (j + (i % 2) * 0.5) / n + s.zufall.uniform(-0.15, 0.15)
            l = rr * s.zufall.uniform(0.86, 1.1)
            d = np.array([math.cos(w), math.sin(w), 0])
            p = np.array([x, y, h])
            hell = s.zufall.uniform(-0.12, 0.10) - 0.10 * (1 - t)
            s.kette([p + (0, 0, l * 0.20), p + d * l * 0.55 - (0, 0, l * 0.08), p + d * l - (0, 0, l * 0.30)], 1.5 + rr * 0.10, 0.6, stoff, hell)
            for k in range(int(l / 2.0)):
                f = s.zufall.uniform(0.35, 1.0)
                q = p + d * l * f + np.array([s.zufall.uniform(-1.8, 1.8), s.zufall.uniform(-1.8, 1.8), -l * 0.30 * f - s.zufall.uniform(0.6, 2.6)])
                s.kugel(q, 0.7, stoff, hell + s.zufall.uniform(-0.1, 0.2))
    s.kette([(x, y, hoehe * 0.93), (x, y, hoehe * 1.03)], 0.9, 0.4, stoff, 0.1)


@deko("fir_tall", "baum", "wald gebirge", titel="Hohe Tanne", dicht=True, gewicht=2.0)
def _(s):
    tanne(s, 84, 17, 11)


@deko("fir_small", "baum", "wald gebirge aue", titel="Junge Tanne", gewicht=1.6)
def _(s):
    tanne(s, 52, 13, 8)


@deko("fir_dead", "baum", "gebirge sumpf", titel="Tote Tanne", gewicht=1.0)
def _(s):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x + 1, y, 40), (x, y + 1, 76)], 2.8, 0.5, "rinde_braun")
    wurzeln(s, x, y, 2.8, "rinde_braun", 6, 8)
    for i in range(26):
        h = 14 + i * 2.2
        w = i * 2.4
        l = (15 - i * 0.45) * s.zufall.uniform(0.5, 1.0)
        d = np.array([math.cos(w), math.sin(w), 0])
        p = np.array([x, y, h])
        s.kette([p, p + d * l * 0.6 - (0, 0, 1), p + d * l - (0, 0, 4)], 0.8, 0.4, "rinde_braun")
        if i % 3 == 0:
            s.kette([p + d * l * 0.7 - (0, 0, 2), p + d * l * 0.75 - (0, 0, 8)], 0.5, 0.3, "moos")


@deko("oak", "baum", "wald aue", titel="Eiche", dicht=True, gewicht=2.0)
def _(s):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x + 1, y, 14), (x - 1, y, 34)], 6.0, 4.2, "rinde_braun")
    wurzeln(s, x, y, 6.0, "rinde_braun", 7, 12)
    for w in (0.4, 2.3, 4.2, 5.4):
        d = np.array([math.cos(w), math.sin(w), 0])
        s.kette([(x, y, 27), np.array([x, y, 36]) + d * 9, np.array([x, y, 48]) + d * 17], 2.6, 1.4, "rinde_braun")
    for w, r, h in ((0.4, 13, 52), (1.7, 11, 58), (2.9, 14, 53), (4.3, 13, 50), (5.5, 12, 56)):
        wolke(s, (x + math.cos(w) * r, y + math.sin(w) * r, h), (12, 12, 9.5), "laub", 26, 3.6, 110)
    wolke(s, (x, y, 67), (14, 14, 11), "laub", 32, 3.8, 150, 0.04)


@deko("beech", "baum", "wald aue", titel="Junge Buche", dicht=True, gewicht=1.4)
def _(s):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x, y + 1, 20), (x + 1, y, 46)], 3.2, 2.0, "rinde_braun", 0.1)
    wurzeln(s, x, y, 3.2, "rinde_braun", 5, 7)
    wolke(s, (x, y, 40), (13, 13, 9), "laub_oliv", 26, 3.4, 120, -0.04)
    wolke(s, (x + 1, y - 1, 54), (12, 12, 11), "laub_oliv", 30, 3.6, 140)
    wolke(s, (x, y, 66), (7, 7, 7), "laub_oliv", 14, 3.0, 70, 0.05)


@deko("oak_autumn", "baum", "wald aue", titel="Herbstlicher Laubbaum", dicht=True, gewicht=0.8)
def _(s):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x - 1, y, 18), (x, y, 40)], 4.2, 2.6, "rinde")
    wurzeln(s, x, y, 4.2, "rinde", 6, 9)
    for w, h in ((0.3, 47), (2.2, 50), (4.1, 45), (5.4, 52)):
        wolke(s, (x + math.cos(w) * 11, y + math.sin(w) * 11, h), (10, 10, 8), "laub_rot", 20, 3.2, 100)
    wolke(s, (x, y, 60), (11, 11, 9), "laub_rot", 24, 3.4, 110, 0.05)


def birke(s, staemme):
    for x0, y0, dx, dy, hoehe in staemme:
        p = [(x0, y0, 0), (x0 + dx * 0.4, y0 + dy * 0.4, hoehe * 0.5), (x0 + dx, y0 + dy, hoehe)]
        band = lambda q: np.where((np.sin(q[:, 2] * 1.05 + np.sin(q[:, 2] * 0.37) * 3) > 0.72) & (np.sin(q[:, 0] * 1.3 + q[:, 2]) > -0.3), -0.7, 0.0)
        s.kette(p, 2.1, 0.8, "birke", 0, band)
        for i in range(17):
            t = 0.38 + 0.60 * i / 16
            q = np.array(p[0]) * (1 - t) + np.array(p[2]) * t
            w = i * 2.4 + x0
            l = (13 - 9 * abs(t - 0.6)) * s.zufall.uniform(0.7, 1.1) * hoehe / 74
            d = np.array([math.cos(w), math.sin(w), 0])
            e = q + d * l + (0, 0, l * 0.5)
            s.kette([q, q + d * l * 0.5 + (0, 0, l * 0.45), e], 0.6, 0.35, "rinde_braun")
            for k in range(3):  # haengende Zweige mit Laub
                f = e - d * l * 0.28 * k
                n = s.zufall.randint(5, 9)
                for j in range(n):
                    s.kugel(f + np.array([s.zufall.uniform(-1.6, 1.6), s.zufall.uniform(-1.6, 1.6), 1.5 - j * 1.35]), s.zufall.uniform(0.8, 1.5),
                            "laub_oliv", 0.10 + s.zufall.uniform(-0.12, 0.15))


@deko("birch", "baum", "steppe wald aue", titel="Birke", gewicht=2.0)
def _(s):
    birke(s, [(-F / 2, F / 2, 2, 3, 78)])


@deko("birch_pair", "baum", "steppe wald aue", titel="Birkenpaar", gewicht=1.6)
def _(s):
    birke(s, [(-F * 0.75, F * 0.6, -4, 4, 70), (-F * 0.35, F * 0.35, 4, -2, 56)])


def kahl(s, hoehe, r, stoff, richtungen, krumm=0.8):
    x, y = -F / 2, F / 2
    wurzeln(s, x, y, r, stoff, 8, r * 2.1)
    p = [(x, y, 0)]
    for i in range(1, 7):
        p.append((x + math.sin(i * 1.3 + r) * 2.2, y + math.cos(i * 1.1 + r) * 2.2, hoehe * i / 6))
    s.kette(p, r, r * 0.55, stoff)
    for w, h, l in richtungen:
        d = np.array([math.cos(w), math.sin(w), 0.55])
        ast(s, np.array(p[int(h * 6)]), d, l, r * 0.42, stoff, 3, krumm, None, 0.16)


@deko("bare_tree_wide", "baum", "wald steppe gebirge sumpf aue", titel="Kahler Baum mit breiter Krone", gewicht=1.5)
def _(s):
    kahl(s, 34, 5.6, "rinde", [(-0.6, 0.99, 17), (0.9, 0.99, 18), (2.4, 0.99, 17), (3.9, 0.85, 16), (5.2, 0.7, 15)])


@deko("bare_tree_split", "baum", "wald steppe gebirge sumpf", titel="Gespaltener kahler Baum", gewicht=1.3)
def _(s):
    x, y = -F / 2, F / 2
    wurzeln(s, x, y, 5.5, "rinde", 7, 12)
    s.kette([(x, y, 0), (x, y, 14)], 5.8, 4.4, "rinde")
    for dx, dy, h in ((-5, 5, 48), (5, -5, 40)):
        s.kette([(x, y, 12), (x + dx * 0.8, y + dy * 0.8, 26), (x + dx * 0.9, y + dy * 1.3, h)], 3.4, 1.8, "rinde")
        for w in (0.5, 2.1, 3.6, 5.1):
            ast(s, (x + dx * 0.9, y + dy * 1.3, h - 1), (math.cos(w), math.sin(w), 0.5), 13, 1.5, "rinde", 2, 0.8, None, 0.1)
    s.kugel((x + 2.4, y - 3.2, 9), (1.6, 1.6, 3), "schwarz")


@deko("bare_tree_leaning", "baum", "steppe gebirge sumpf", titel="Windschiefer Baum", gewicht=1.2)
def _(s):
    x, y = -F / 2, F / 2
    wurzeln(s, x, y, 4.4, "rinde_braun", 7, 10)
    s.kette([(x, y, 0), (x + 1, y + 2, 14), (x + 5, y + 7, 28), (x + 8, y + 13, 38)], 4.6, 2.2, "rinde_braun")
    for w, a, h, l in ((0.8, 1.0, 38, 15), (1.3, 1.0, 38, 17), (0.3, 0.8, 33, 13), (1.9, 0.7, 30, 12), (1.0, 0.9, 36, 13)):
        ast(s, (x + 8 * a, y + 13 * a - (1 - a) * 6, h), (math.cos(w), math.sin(w), 0.3), l, 1.5, "rinde_braun", 3, 0.55, None, 0.05)


@deko("willow", "baum", "aue sumpf", titel="Weide", dicht=True, gewicht=2.0)
def _(s):
    x, y = -F / 2, F / 2
    s.kette([(x, y, 0), (x + 1, y, 16), (x - 1, y + 1, 34)], 6.0, 4.4, "rinde_braun")
    wurzeln(s, x, y, 6.0, "rinde_braun", 7, 11)
    wolke(s, (x, y, 50), (17, 17, 9), "laub_oliv", 30, 3.4, 90, -0.02)
    for i in range(70):
        w = i * 2.39996
        r = 11 + 12 * s.zufall.random()
        o = np.array([x + math.cos(w) * r, y + math.sin(w) * r, 54 - (r - 11) * 0.7])
        l = s.zufall.uniform(18, 38)
        s.kette([o, o + (math.cos(w) * 2, math.sin(w) * 2, -l * 0.5), o + (math.cos(w) * 2, math.sin(w) * 2, -l)], 1.0, 0.45, "laub_oliv",
                s.zufall.uniform(-0.18, 0.16))


# --- grosse Felsen und Buesche (2 x 2) --------------------------------------------------------------------------------

@deko("boulder_mossy", "gross", NATUR, titel="Bemooster Findling", gewicht=2.0)
def _(s):
    s.bewuchs = ("moos", 0.62, 0.62)
    s.fels((-F / 2, F / 2, 9), (15, 14, 16), "fels", 0, 26, 5)
    s.fels((-F * 0.05, F * 0.15, 3), (7, 6, 6), "fels", 0, 14, 8)
    s.bewuchs = None
    grund(s, -F / 2, F / 2, 14, "gras", 16)


@deko("boulders_stacked", "gross", "steppe gebirge wald", titel="Aufgetürmte Felsen", gewicht=1.6)
def _(s):
    s.fels((-F * 0.75, F * 0.55, 7), (10, 11, 11), "fels", 0, 22, 11)
    s.fels((-F * 0.2, F * 0.3, 6), (9, 9, 9), "fels", 0, 20, 12)
    s.fels((-F * 0.35, F * 0.85, 6), (9, 9, 9), "fels", -0.03, 20, 14)
    s.fels((-F * 0.5, F * 0.5, 19), (9, 9, 7), "fels", 0.03, 20, 13)
    grund(s, -F / 2, F / 2, 14, "gras_trocken", 12)


@deko("rock_needle", "gross", "gebirge steppe", titel="Felsnadel", gewicht=1.2)
def _(s):
    s.fels((-F * 0.5, F * 0.5, 18), (8, 8, 25), "fels", 0, 24, 21)
    s.fels((-F * 0.15, F * 0.6, 9), (7, 6, 14), "fels", 0, 20, 22)
    s.fels((-F * 0.8, F * 0.3, 5), (7, 7, 8), "fels", 0, 18, 23)
    grund(s, -F / 2, F / 2, 13, "gras", 12)


@deko("hazel_bush", "gross", "wald aue", titel="Haselstrauch", gewicht=1.6)
def _(s):
    x, y = -F / 2, F / 2
    for i in range(9):
        w = i * 0.7
        s.kette([(x, y, 0), (x + math.cos(w) * 7, y + math.sin(w) * 7, 18)], 1.1, 0.6, "rinde_braun")
    for w in (0.2, 1.8, 3.3, 4.9):
        wolke(s, (x + math.cos(w) * 7, y + math.sin(w) * 7, 13), (9, 9, 8), "laub", 18, 3.0, 90)
    wolke(s, (x, y, 21), (10, 10, 8), "laub", 22, 3.0, 110, 0.05)


@deko("spruce_bush", "gross", "wald gebirge", titel="Niedrige Fichten", gewicht=1.4)
def _(s):
    for dx, dy, h in ((-F * 0.8, F * 0.75, 26), (-F * 0.2, F * 0.25, 22), (-F * 0.3, F * 0.9, 18)):
        for i in range(6):
            t = i / 5
            for j in range(9):
                w = 2 * math.pi * (j + (i % 2) * 0.5) / 9
                l = 9 * (1 - t) + 1.2
                p = np.array([dx, dy, 3 + (h - 3) * t])
                d = np.array([math.cos(w), math.sin(w), 0])
                s.kette([p + (0, 0, 2), p + d * l - (0, 0, l * 0.35)], 1.7, 0.7, "nadel", s.zufall.uniform(-0.12, 0.12))
        s.kette([(dx, dy, h - 2), (dx, dy, h + 3)], 0.9, 0.4, "nadel", 0.1)
    grund(s, -F / 2, F / 2, 13, "gras", 8)


@deko("root_plate", "gross", "wald sumpf aue", titel="Wurzelteller eines umgestürzten Baums", gewicht=0.9)
def _(s):
    x, y = -F * 0.35, F * 0.35
    s.kugel((x, y, 11), (5, 14, 14), "erde", 0, drehung(0, 0, 0))
    for i in range(26):
        w = i * 2.4
        r = 8 + 9 * s.zufall.random()
        d = np.array([0.0, math.cos(w), math.sin(w)])
        p = np.array([x + 3, y, 12])
        s.kette([p + d * 5, p + d * r * 0.7 + (3, 0, 0), p + d * r + (s.zufall.uniform(1, 6), 0, 0)], 1.4, 0.5, "rinde_braun", s.zufall.uniform(-0.1, 0.1))
    s.kette([(x, y, 11), (x - 16, y, 8)], 5, 4.4, "rinde_braun")
    grund(s, -F / 2, F / 2, 13, "gras", 10)


@deko("menhir", "gross", "steppe wald", titel="Menhir mit Runen", gewicht=0.6)
def _(s):
    s.bewuchs = ("moos", 0.75, 0.5)
    s.fels((-F * 0.45, F * 0.45, 20), (8, 6, 28), "fels", 0, 26, 33)
    s.bewuchs = None
    for i, h in enumerate((14, 21, 28)):
        z = [(-2, 0), (0, 2.6), (2, 0)] if i % 2 else [(0, -2.6), (0, 2.6)]
        # Runen auf der linken Schauseite
        s.kette([(-F * 0.45 + u, F * 0.45 - 6.2 + abs(h - 20) * 0.03, h + w) for u, w in z], 0.6, 0.6, "schwarz")
    for w in (0.4, 2.6, 4.4):
        s.fels((-F / 2 + math.cos(w) * 12, F / 2 + math.sin(w) * 12, 2), (4, 4, 3), "fels")
    grund(s, -F / 2, F / 2, 10, "gras", 12)


# --- Felsen 1 x 2 und 1 x 1 -------------------------------------------------------------------------------------------

@deko("slab", "paar", NATUR, titel="Schräge Steinplatte")
def _(s):
    R = drehung(10, 14, -20)
    s.quader((-F * 0.5, 0, 9), (24, 6, 19), "fels", 0, R, lambda p: (np.sin(p[:, 2] * 1.4 + p[:, 0] * 0.3) > 0.8) * -0.2)
    s.fels((-F * 0.05, -1, 3), (6, 5, 5), "fels")
    grund(s, -F / 2, 0, 10, "gras", 10)


@deko("rock_ridge", "paar", NATUR, titel="Gezackte Felsen")
def _(s):
    for x, h, r in ((-1.15, 11, 6), (-0.65, 17, 7), (-0.15, 12, 6.5)):
        s.fels((x * F, s.zufall.uniform(-2, 2), h * 0.55), (r, r * 0.9, h), "fels", 0, 18)
    grund(s, -F / 2, 0, 10, "gras", 10)


@deko("rock_ferns", "paar", "wald aue sumpf gebirge", titel="Felsen mit Farn")
def _(s):
    s.bewuchs = ("moos", 0.6, 0.6)
    s.fels((-F * 0.8, 0, 8), (9, 8, 14), "fels", 0, 20)
    s.fels((-F * 0.2, 0, 5), (8, 7, 9), "fels", 0, 18)
    s.bewuchs = None
    farn(s, F * 0.15, -F * 0.25, 9, 7)
    farn(s, -F * 0.75, -F * 0.4, 8, 6)


@deko("rock_tall", "stein", NATUR, titel="Spitzer Fels")
def _(s):
    s.fels((0, 0, 11), (8, 7, 16), "fels", 0, 18, 41)
    s.fels((4, -4, 3), (4, 4, 4), "fels", 0, 12, 42)
    grund(s, 0, 0, 7, "gras", 8)


@deko("rock_round_moss", "stein", NATUR, titel="Runder Stein mit Moos")
def _(s):
    s.bewuchs = ("moos", 0.55, 0.75)
    s.fels((0, 0, 7), (9, 9, 11), "fels", 0, 26, 51)
    s.bewuchs = None
    grund(s, 0, 0, 8, "gras", 9)


@deko("rock_layers", "stein", "steppe gebirge", titel="Geschichteter Fels")
def _(s):
    for i, (r, h) in enumerate(((8.5, 0), (7.5, 5), (8, 10), (6, 15))):
        s.quader((s.zufall.uniform(-1, 1), s.zufall.uniform(-1, 1), h + 2.6), (r * 1.8, r * 1.7, 4.8), "fels_warm", 0.04 * i - 0.04, drehung(12 * i - 10))
    grund(s, 0, 0, 8, "gras_trocken", 8)


@deko("cairn", "stein", "gebirge steppe", titel="Steinmännchen", gewicht=0.6)
def _(s):
    h = 0
    for r in (8, 6.6, 5.6, 4.4, 3.2, 2.0):
        s.fels((s.zufall.uniform(-0.8, 0.8), s.zufall.uniform(-0.8, 0.8), h + r * 0.45), (r, r, r * 0.62), "fels", 0, 16)
        h += r * 0.85


# --- Straeucher (1 Feld, niedrig) -------------------------------------------------------------------------------------

def farn(s, x, y, n=11, l=11):
    for i in range(n):
        w = 2 * math.pi * i / n + s.zufall.uniform(-0.2, 0.2)
        d = np.array([math.cos(w), math.sin(w), 0])
        q = np.array([-math.sin(w), math.cos(w), 0])
        ll = l * s.zufall.uniform(0.8, 1.1)
        hell = s.zufall.uniform(-0.12, 0.12)
        m = 7
        bogen = [np.array([x, y, 0]) + d * ll * t + (0, 0, ll * (1.9 * t - 1.5 * t * t) + 1) for t in np.linspace(0, 1, m + 1)]
        s.kette(bogen, 0.6, 0.3, "gras", hell + 0.28)
        for j in range(1, m):  # Fiederblaetter, abwechselnd hell und dunkel
            b = 2.8 * math.sin(math.pi * (j + 1.2) / (m + 1.6))
            for u in (-1, 1):
                s.kette([bogen[j], bogen[j] + q * u * b + d * 1.0 - (0, 0, 1.0)], 0.6, 0.4, "gras", hell - 0.30 + 0.16 * (j % 2))


@deko("fern", "strauch", "wald sumpf aue gebirge", titel="Farn", gewicht=2.0)
def _(s):
    farn(s, 0, 0, 10, 13)


@deko("ferns_small", "strauch", "wald sumpf aue", titel="Junge Farne", gewicht=1.4)
def _(s):
    for x, y in ((-3, 3), (4, 0), (-1, -5)):
        farn(s, x, y, 7, 8)


@deko("bramble", "strauch", "wald aue gebirge", titel="Brombeerstrauch", gewicht=1.6)
def _(s):
    for i in range(16):
        w = i * 2.4
        d = np.array([math.cos(w), math.sin(w), 0])
        l = 9 * s.zufall.uniform(0.7, 1.1)
        p = [(0, 0, 0), d * l * 0.5 + (0, 0, 11), d * l + (0, 0, 4)]
        s.kette(p, 0.7, 0.45, "rinde")
        for j in range(12):
            t = s.zufall.uniform(0.2, 1)
            q = d * l * t + np.array([s.zufall.uniform(-2, 2), s.zufall.uniform(-2, 2), 11 * (1 - abs(t - 0.5) * 1.3) + s.zufall.uniform(-1.5, 1.5)])
            s.kugel(q, 1.1, "laub", s.zufall.uniform(-0.1, 0.15))
        if i % 2:
            s.kugel(d * l * 0.8 + (0, 0, 8), 0.9, "beere")


@deko("gorse", "strauch", "steppe gebirge", titel="Ginster", gewicht=1.6)
def _(s):
    for i in range(46):
        w = i * 2.4
        l = s.zufall.uniform(9, 16)
        d = np.array([math.cos(w), math.sin(w), 0]) * s.zufall.uniform(1, 7)
        s.kette([d * 0.2, d * 0.7 + (0, 0, l * 0.7), d + (0, 0, l)], 0.6, 0.4, "gras", -0.22 + s.zufall.uniform(-0.08, 0.1))
        for j in range(3):
            s.kugel(d * (0.8 + 0.1 * j) + (s.zufall.uniform(-0.8, 0.8), 0, l * (0.75 + 0.12 * j)), 0.75, "bluete_gelb", s.zufall.uniform(-0.2, 0.1))


@deko("steppe_grass", "strauch", "steppe", titel="Hohes Steppengras", gewicht=2.4)
def _(s):
    bueschel(s, 0, 0, 70, 15, "gras_trocken", 6, 0.6, 0.55, 4)


@deko("steppe_grass_mixed", "strauch", "steppe gebirge aue", titel="Grasbüschel", gewicht=1.8)
def _(s):
    bueschel(s, -3, 2, 30, 11, "gras_trocken", 5, 0.6, 0.55, 3)
    bueschel(s, 3, -2, 34, 10, "gras", 5, 0.6, 0.55, 3)


@deko("thistles", "strauch", "steppe gebirge", titel="Disteln", gewicht=1.2)
def _(s):
    bueschel(s, 0, 0, 22, 5, "gras", 6, 0.6, 0.7, 3)
    for x, y, h in ((-3, 2, 14), (2, 3, 12), (4, -2, 15), (-1, -4, 11), (0, 0, 17)):
        s.kette([(x * 0.6, y * 0.6, 0), (x, y, h)], 0.7, 0.55, "gras", -0.15)
        for i in range(4):
            w = i * 1.7
            s.kette([(x * 0.8, y * 0.8, h * (0.3 + 0.13 * i)), (x * 0.8 + math.cos(w) * 3, y * 0.8 + math.sin(w) * 3, h * (0.3 + 0.13 * i) + 1.5)], 0.6, 0.4, "gras")
        s.kugel((x, y, h), 1.5, "gras", -0.1)
        s.kugel((x, y, h + 1.5), 1.4, "bluete_lila")


@deko("heather", "strauch", "steppe gebirge", titel="Heidekraut", gewicht=1.4)
def _(s):
    for i in range(60):
        w, r = i * 2.4, 7.5 * math.sqrt(i / 60)
        h = 7 - r * 0.35 + s.zufall.uniform(-1, 1.5)
        x, y = math.cos(w) * r, math.sin(w) * r
        s.kette([(x * 0.6, y * 0.6, 0), (x, y, h)], 0.6, 0.6, "gras", -0.25)
        s.kugel((x, y, h), 0.9, "bluete_lila" if i % 4 else "gras", s.zufall.uniform(-0.25, 0.1))


@deko("reeds", "strauch", "sumpf aue", titel="Schilf", gewicht=2.4)
def _(s):
    bueschel(s, 0, 0, 60, 21, "schilf", 5, 0.5, 0.6, 5.5)


@deko("cattails", "strauch", "sumpf aue", titel="Rohrkolben", gewicht=2.0)
def _(s):
    bueschel(s, 0, 0, 34, 16, "gras", 5, 0.5, 0.6, 5)
    for i in range(8):
        w = i * 2.4
        x, y, h = math.cos(w) * 1.0 * (i % 4 + 1), math.sin(w) * 1.0 * (i % 4 + 1), 17 + (i * 7) % 7
        s.kette([(x * 0.7, y * 0.7, 0), (x, y, h)], 0.45, 0.45, "schilf")
        s.kette([(x, y, h - 3), (x, y, h + 1.5)], 1.15, 1.15, "kolben")


@deko("stump", "strauch", "wald aue gebirge sumpf", titel="Baumstumpf", gewicht=1.6)
def _(s):
    s.bewuchs = None
    wurzeln(s, 0, 0, 5.2, "rinde_braun", 7, 10)
    s.kette([(0, 0, 0), (0, 0, 6)], 5.8, 5.2, "rinde_braun")
    s.walze((0, 0, 2), 5.4, 7, "rinde_braun")
    ringe = lambda p: np.where(np.sin(np.hypot(p[:, 0], p[:, 1]) * 3.4) > 0.55, -0.28, 0.0)
    s.walze((0, 0, 8.6), 4.8, 0.7, "schnitt", 0, None, None, 24, ringe)
    s.kugel((4, -3, 3), (2.4, 1.6, 1.4), "moos")


@deko("stump_axe", "strauch", "wald", titel="Baumstumpf mit Axt", gewicht=0.8)
def _(s):
    LISTE["stump"]["f"](s)
    s.kette([(0, 0, 10), (-5, 7, 20)], 0.9, 0.8, "holz_hell")
    s.quader((0.6, -0.6, 10.4), (1.2, 5.5, 4.4), "eisen", 0.15, drehung(0, 35, 0))


@deko("ant_hill", "strauch", "wald steppe", titel="Ameisenhaufen", gewicht=0.8)
def _(s):
    s.kugel((0, 0, 0), (9, 9, 13), "erde")
    for i in range(130):
        w, t = s.zufall.uniform(0, 6.28), s.zufall.random()
        r = 9 * math.sqrt(1 - t * t)
        p = np.array([math.cos(w) * r, math.sin(w) * r, 13 * t])
        s.kette([p, p + (s.zufall.uniform(-2, 2), s.zufall.uniform(-2, 2), -1)], 0.35, 0.35, "gras_trocken", -0.2)


@deko("animal_skeleton", "strauch", "steppe gebirge", titel="Tiergerippe", gewicht=0.8)
def _(s):
    s.kette([(-6, 5, 6), (0, 0, 8), (6, -4, 6)], 0.9, 0.8, "knochen")
    for i in range(4):
        t = i / 3
        x, y = -5 + 8 * t, 4.4 - 7 * t
        for u in (-1, 1):
            s.kette([(x, y, 8), (x + u * 4.4, y + u * 4.8, 6), (x + u * 4, y + u * 4.4, 0.5)], 0.45, 0.35, "knochen", 0.1 if u > 0 else -0.25)
    schaedel(s, 7.5, -5.5, 0, 2.6, 60)
    for u in (-1, 1):
        s.kette([(7.5 + u * 1.5, -5.5 + u * 1.5, 5), (7.5 + u * 4.5, -5.5 + u * 4.5, 8)], 0.7, 0.3, "knochen")


@deko("log_pile", "strauch", "wald", titel="Holzstapel", gewicht=0.6)
def _(s):
    holzstapel(s)


def holzstapel(s):
    for r, reihe in enumerate((3, 2, 1)):
        for i in range(reihe):
            a = (i - (reihe - 1) / 2) * 5.0
            R = drehung(0, 90, 0)
            s.walze((a, 7.5, 2.5 + r * 4.4), 2.5, 15, "rinde_braun", s.zufall.uniform(-0.05, 0.05), R)
            s.walze((a, -7.2, 2.5 + r * 4.4), 2.0, 0.6, "schnitt", 0, R)


@deko("red_mushrooms", "strauch", "wald sumpf", titel="Große Fliegenpilze", gewicht=0.7)
def _(s):
    for x, y, h, r in ((-2, 2, 9, 5), (4, -2, 6, 3.6), (-3, -5, 4, 2.6)):
        s.kette([(x, y, 0), (x, y, h)], r * 0.32, r * 0.26, "stiel")
        s.kugel((x, y, h), (r, r, r * 0.62), "pilz_rot")
        for i in range(9):
            w, t = i * 2.4, 0.25 + 0.6 * (i / 9)
            s.kugel((x + math.cos(w) * r * t, y + math.sin(w) * r * t, h + r * 0.62 * math.sqrt(1 - t * t)), 0.6, "bluete_weiss")


# --- Dickicht (5 Felder, niedrig) -------------------------------------------------------------------------------------

@deko("fallen_trunk", "dickicht", "wald aue gebirge sumpf", titel="Umgestürzter Stamm", gewicht=2.4)
def _(s):
    s.bewuchs = ("moos", 0.62, 0.6)
    s.kette([(-F * 0.35, -F * 0.3, 5.5), (-F * 0.3, F * 1.0, 5.2), (-F * 0.25, F * 2.3, 4.4)], 5.6, 4.2, "rinde_braun")
    s.bewuchs = None
    R = drehung(0, 90, 0)
    ringe = lambda p: np.where(np.sin(np.hypot(p[:, 0] + F * 0.35, p[:, 2] - 5.5) * 3.2) > 0.5, -0.28, 0.0)
    s.walze((-F * 0.35, -F * 0.62, 5.5), 4.9, 1.0, "schnitt", 0, R, None, 24, ringe)
    for y, d, l in ((0.6, (-0.9, 0.1, 0.8), 11), (1.4, (0.7, 0.3, 0.9), 9), (1.8, (-0.5, 0.5, 1), 8)):
        ast(s, (-F * 0.3, F * y, 7), d, l, 1.3, "rinde_braun", 1, 0.5)
    s.kugel((-F * 0.05, F * 0.5, 7), (3.0, 3.0, 0.9), "pilz_braun")
    s.kugel((-F * 0.03, F * 0.8, 5), (2.6, 2.6, 0.8), "pilz_braun")
    grund(s, -F * 0.4, F * 0.7, 13, "gras", 14)


@deko("bramble_hedge", "dickicht", "wald aue steppe", titel="Brombeerhecke", gewicht=1.4)
def _(s):
    for x, y in ((-0.5, 0.2), (0, 0.5), (-0.6, 0.9), (0, 1.4), (0, 2.0)):
        for i in range(9):
            w = i * 2.4 + y
            d = np.array([math.cos(w), math.sin(w), 0])
            l = 9 * s.zufall.uniform(0.7, 1.1)
            b = feld(x, y)
            s.kette([b, b + d * l * 0.5 + (0, 0, 12), b + d * l + (0, 0, 4)], 0.7, 0.45, "rinde")
            for j in range(9):
                t = s.zufall.uniform(0.2, 1)
                q = b + d * l * t + np.array([s.zufall.uniform(-2, 2), s.zufall.uniform(-2, 2), 11 * (1 - abs(t - 0.5) * 1.3) + s.zufall.uniform(-2, 1.5)])
                s.kugel(q, 1.1, "laub", s.zufall.uniform(-0.1, 0.15))
            if i % 3 == 0:
                s.kugel(b + d * l * 0.8 + (0, 0, 8), 0.9, "beere")


@deko("reed_belt", "dickicht", "sumpf aue", titel="Schilfgürtel", gewicht=2.4)
def _(s):
    for x, y in ((-0.7, 0.1), (0, 0), (-0.6, 0.9), (0, 1.0), (0, 1.9)):
        b = feld(x, y)
        bueschel(s, b[0], b[1], 34, 20 + s.zufall.uniform(-3, 3), "schilf", 5, 0.5, 0.6, 6)
        s.kette([b, b + (1, 1, 22)], 0.45, 0.45, "schilf")
        s.kette([b + (1, 1, 19), b + (1, 1, 23.5)], 1.15, 1.15, "kolben")


@deko("rubble_field", "dickicht", "gebirge steppe", titel="Geröll", gewicht=1.8)
def _(s):
    for x, y in ((-0.6, 0.1), (0, 0), (-0.6, 0.9), (0, 1.0), (0, 1.9)):
        b = feld(x, y)
        kugelhaufen(s, b[0], b[1], 7, 4, "fels", 8, 4.2)
    grund(s, -F * 0.3, F * 0.8, 14, "gras_trocken", 10)


@deko("steppe_grass_field", "dickicht", "steppe", titel="Hohes Gras", gewicht=2.4)
def _(s):
    for x, y in ((-0.7, 0.1), (0, 0), (-0.6, 0.9), (0, 1.0), (0, 1.9)):
        b = feld(x, y)
        bueschel(s, b[0], b[1], 42, 15 + s.zufall.uniform(-3, 3), "gras_trocken", 6, 0.6, 0.55, 6)


# --- Flach (kein Hindernis) -------------------------------------------------------------------------------------------

@deko("flowers", "flach", "wald aue steppe", titel="Blumen", gewicht=1.6)
def _(s):
    for i in range(9):
        x, y = s.zufall.uniform(-5, 5), s.zufall.uniform(-5, 5)
        s.kette([(x, y, 0), (x, y, 2.6)], 0.5, 0.4, "gras")
        s.kugel((x, y, 3.2), 0.95, ("bluete_gelb", "bluete_weiss", "bluete_lila")[i % 3])


@deko("mushrooms", "flach", "wald sumpf aue", titel="Pilze", gewicht=1.4)
def _(s):
    for i in range(6):
        x, y = s.zufall.uniform(-4.5, 4.5), s.zufall.uniform(-4.5, 4.5)
        s.kette([(x, y, 0), (x, y, 2)], 0.6, 0.6, "stiel")
        s.kugel((x, y, 2.3), (1.7, 1.7, 1.1), "pilz_braun")


@deko("leaves", "flach", "wald aue stadt", titel="Laub", gewicht=1.6)
def _(s):
    for i in range(30):
        w, r = s.zufall.uniform(0, 6.28), 6.5 * math.sqrt(s.zufall.random())
        s.kugel((math.cos(w) * r, math.sin(w) * r, 0.3), (1.0, 0.8, 0.3), "laub_rot", s.zufall.uniform(-0.1, 0.3))


@deko("pebbles", "flach", "steppe gebirge aue mine hoehle stadt markt", titel="Kiesel", gewicht=1.4)
def _(s):
    for i in range(9):
        r = s.zufall.uniform(0.8, 1.9)
        s.fels((s.zufall.uniform(-6, 6), s.zufall.uniform(-6, 6), r * 0.4), (r, r, r * 0.7), "fels", 0, 10)


@deko("grass_tuft", "flach", "steppe wald aue gebirge sumpf stadt", titel="Grasbüschel, niedrig", gewicht=1.6)
def _(s):
    bueschel(s, -3, 1, 9, 5, "gras", 3, 0.5, 0.45, 1.5)
    bueschel(s, 3, -2, 7, 4, "gras", 3, 0.5, 0.45, 1.5)


@deko("bones_flat", "flach", "steppe burg hoehle mine", titel="Verstreute Knochen", gewicht=0.9, gegner=("skeleton", "ghoul", "zombie", "skeleton_warrior", "mummy"))
def _(s):
    for i in range(5):
        knochen(s, s.zufall.uniform(-5, 5), s.zufall.uniform(-5, 5), 0, s.zufall.uniform(4, 7), s.zufall.uniform(0, 3), 0.6)


@deko("puddle", "flach", "burg hoehle mine stadt sumpf", titel="Pfütze", gewicht=1.2)
def _(s):
    for x, y, r in ((0, 0, 5.5), (-3, 2, 3.5), (3, -1.5, 3.5)):
        s.walze((x, y, -0.4), r, 0.5, "wasser", -0.25)


@deko("crack", "flach", "burg tempel mine kerker stadt", titel="Riss im Boden", gewicht=1.2)
def _(s):
    p = np.array([-7.0, 1, 0])
    for i in range(6):
        q = p + (2.4, s.zufall.uniform(-3, 3), 0)
        s.kette([p, q], 0.55, 0.55, "schwarz")
        if i == 3:
            s.kette([q, q + (1, 4, 0)], 0.45, 0.4, "schwarz")
        p = q


@deko("cobweb", "flach", "burg hoehle mine tempel kerker", titel="Spinnweben", gewicht=0.5, gegner=("spider",))
def _(s):
    for i in range(8):
        w = i * math.pi / 4 + 0.2
        s.kette([(0, 0, 0.4), (math.cos(w) * 7, math.sin(w) * 7, 0.4)], 0.22, 0.22, "schleier")
    for r in (4.0, 6.8):
        s.kette([(math.cos(i * math.pi / 4 + 0.2) * r, math.sin(i * math.pi / 4 + 0.2) * r, 0.4) for i in range(9)], 0.22, 0.22, "schleier")


def kreis_flach(s, r, stoff, dicke=0.5, n=64, h=0.3, x=0.0, y=0.0):
    s.kette([(x + math.cos(2 * math.pi * i / n) * r, y + math.sin(2 * math.pi * i / n) * r, h) for i in range(n + 1)], dicke, dicke, stoff)


@deko("summoning_circle", "flach", "", felder=None, titel="Beschwörungskreis", gewicht=1.0, gegner=("black_mage", "battle_mage", "demon_heshthot", "zant"),
      links=40, rechts=40, hoch=30, tief=24)
def _(s):
    kreis_flach(s, 19, "blut", 0.7)
    kreis_flach(s, 15.5, "blut", 0.45)
    p = [(math.cos(2 * math.pi * i * 2 / 5 + 0.3) * 15.5, math.sin(2 * math.pi * i * 2 / 5 + 0.3) * 15.5, 0.3) for i in range(6)]
    s.kette(p, 0.5, 0.5, "blut")
    for i in range(5):
        w = 2 * math.pi * i / 5 + 0.3
        x, y = math.cos(w) * 19, math.sin(w) * 19
        s.kette([(x, y, 0), (x, y, 4)], 0.9, 0.9, "stiel")
        s.kugel((x, y, 5.4), (0.6, 0.6, 1.2), "kerze")


# --- Strasse, Lager ---------------------------------------------------------------------------------------------------

RAEUBER = ("robber", "robber_captain", "thorwaler", "pirate", "strangler", "merchant")
ORKS = ("orc", "goblin", "orc_veteran", "ogre", "war_ogre")
UNTOTE = ("skeleton", "ghoul", "zombie", "skeleton_warrior", "mummy")
MAGIER = ("black_mage", "battle_mage")
WEGE = "wald steppe aue gebirge"


@deko("barrel", "zusatz", "stadt mine burg lager", [(0, 0)], True, "Fass", gewicht=1.6, gegner=RAEUBER)
def _(s):
    fass(s, 0, 0)


@deko("barrel_lying", "zusatz", "stadt mine lager", [(0, 0)], True, "Liegendes Fass", gegner=RAEUBER)
def _(s):
    fass(s, -1, 7.5, 5.8, 5.6, 15, drehung(0, 90, 0))
    s.quader((3.5, -3, 1), (3, 3, 2), "holz")


@deko("barrels_stacked", "zusatz", "stadt mine", [(0, 0), (-1, 0)], False, "Fässerstapel", beide=True)
def _(s):
    fass(s, 0, 0)
    fass(s, -F * 0.92, 0)
    fass(s, -F * 0.46, 1, 15.2)


@deko("crate", "zusatz", "stadt mine burg lager", [(0, 0)], True, "Kiste", gewicht=1.6, gegner=RAEUBER)
def _(s):
    kiste(s, 0, 0, 0, 12, 8)


@deko("crates_stacked", "zusatz", "stadt mine burg", [(0, 0), (-1, 0)], False, "Kistenstapel", beide=True)
def _(s):
    kiste(s, 0, 0, 0, 12.5, 0)
    kiste(s, -F, 0, 0, 12.5, 6)
    kiste(s, -F * 0.6, 0, 12.6, 11, -14)


@deko("sacks", "zusatz", "stadt mine lager", [(0, 0)], True, "Säcke", gegner=RAEUBER)
def _(s):
    for x, y, h, r in ((-3.4, 3.4, 13, 4.8), (3.4, -2.4, 10.5, 4.8), (-4, -4, 9, 4.2)):
        s.kugel((x, y, h * 0.36), (r, r, h * 0.42), "leinen", -0.10)
        s.kugel((x, y, h * 0.62), (r * 0.72, r * 0.72, h * 0.28), "leinen", -0.06)
        s.walze((x, y, h * 0.84), 1.5, 1.0, "rinde_braun")
        s.walze((x, y, h * 0.90), 1.2, 2.2, "leinen", 0, None, 2.4)


@deko("kettle", "zusatz", "lager", [(0, 0)], True, "Kochkessel am Dreibein", bilder=4, gewicht=1.2, gegner=ORKS + RAEUBER)
def _(s):
    t = s.bild_nr
    for i in range(7):
        w = i * 0.9
        s.fels((math.cos(w) * 6.5, math.sin(w) * 6.5, 1), (1.9, 1.9, 1.6), "fels", 0, 10)
    for w in (0.4, 2.0, 3.6, 5.2):
        s.kette([(math.cos(w) * 5, math.sin(w) * 5, 1), (0, 0, 2.4)], 1.0, 0.8, "rinde")
    for i in range(9):
        w = i * 2.4 + t
        r = 2.6 * (i % 3) / 2
        s.kugel((math.cos(w) * r, math.sin(w) * r, 2 + (i * 1.7 + t * 1.3) % 4), (1.0, 1.0, 1.7), "glut")
    s.kugel((0, 0, 10), (5, 5, 4.4), "eisen", -0.12)
    s.walze((0, 0, 12.4), 4.6, 1.2, "eisen", 0.1)
    s.walze((0, 0, 13.3), 3.9, 0.5, "holz_hell", -0.1)
    for w in (0.8, 2.9, 5.0):
        s.kette([(math.cos(w) * 9, math.sin(w) * 9, 0), (0, 0, 24)], 0.8, 0.7, "holz")
    s.kette([(0, 0, 24), (0, 0, 14)], 0.4, 0.4, "eisen")


@deko("firewood", "zusatz", "lager", [(0, 0)], True, "Brennholz", gegner=ORKS + RAEUBER)
def _(s):
    holzstapel(s)


@deko("bedroll", "zusatz", "lager", [(0, 0), (0, 1)], True, "Schlaflager", beide=True, gegner=RAEUBER + ORKS)
def _(s):
    s.quader((0, F * 0.5, 0.9), (11, 25, 1.8), "fell")
    s.quader((0, F * 0.35, 2.0), (10, 18, 1.4), "tuch_gruen", 0, None, lambda p: np.where(np.sin(p[:, 1] * 0.9) > 0.8, 0.2, 0.0))
    s.kugel((0, F * 1.15, 3), (4.4, 2.8, 2.2), "leinen")


def zelt(s, stoff, stange):
    """3 x 3 Felder, First entlang b, Eingang nach vorn links (−b)"""
    x, y = -F, F
    b, l, h = 19.5, 38.0, 32.0
    R = drehung(0, 0, 0)
    n1 = norm([h, 0, b])
    d = h * b / math.hypot(h, b)
    muster = lambda p: np.where(np.abs((p[:, 1] / 9.5) % 1 - 0.5) > 0.44, -0.14, 0.0) + np.where(np.abs(p[:, 2] - 12) < 0.7, -0.12, 0.0)
    s.konvex((x, y, 0), [n1, n1 * (-1, 1, 1), (0, 1, 0), (0, -1, 0), (0, 0, -1)], [d, d, l / 2, l / 2, 0.01], stoff, 0, R, muster)
    # Eingang: dunkles Dreieck, eine Klappe zurueckgeschlagen
    n2 = norm([22, 0, 8.5])
    d2 = 22 * 8.5 / math.hypot(22, 8.5)
    s.konvex((x, y - l / 2 - 0.2, 0), [n2, n2 * (-1, 1, 1), (0, 1, 0), (0, -1, 0), (0, 0, -1)], [d2, d2, 0.5, 0.5, 0.01], "schwarz")
    s.kette([(x - 8, y - l / 2 - 1, 0.5), (x - 5, y - l / 2 - 1.6, 9), (x - 0.5, y - l / 2 - 1, 21)], 1.8, 0.8, stoff, 0.12)
    for e in (-1, 1):
        s.kette([(x - 3, y + e * l / 2, h - 5), (x + 3, y + e * l / 2, h + 6)], 0.8, 0.7, stange)
        s.kette([(x + 3, y + e * l / 2, h - 5), (x - 3, y + e * l / 2, h + 6)], 0.8, 0.7, stange)
    for u in (-1, 1):
        for w in (-14, 0, 14):
            s.kette([(x + u * b * 0.97, y + w, 1), (x + u * (b + 1.6), y + w, 0)], 0.6, 0.6, "holz")


@deko("tent_hide", "zusatz", "lager", block(3, 3), False, "Fellzelt", dicht=True, beide=True, gewicht=2.0, gegner=ORKS)
def _(s):
    zelt(s, "fell", "holz")
    s.dreh, s.ort = np.eye(3), np.zeros(3)


@deko("tent_canvas", "zusatz", "lager", block(3, 3), False, "Leinenzelt", dicht=True, beide=True, gewicht=2.0, gegner=RAEUBER)
def _(s):
    zelt(s, "leinen", "holz_hell")


def wagen_unterbau(s, x, y, b, l, h, r):
    for e in (-1, 1):
        for u in (-1, 1):
            rad(s, (x + u * (b / 2 + 1.4), y + e * l * 0.32, r), r)
        s.kette([(x - b / 2, y + e * l * 0.32, r), (x + b / 2, y + e * l * 0.32, r)], 1, 1, "holz")
    bretter(s, (x, y, h), (b, l, 2.0), 1, 9)
    s.kette([(x, y - l / 2, h - 1), (x, y - l / 2 - 9, 1.2)], 1.1, 0.9, "holz")


@deko("covered_wagon", "zusatz", "strasse", block(2, 4), False, "Planwagen", dicht=True, beide=True, gewicht=2.0, gegner=RAEUBER, links=70, rechts=80)
def _(s):
    x, y, b, l, h = -F / 2, F * 1.6, 17, 44, 9
    wagen_unterbau(s, x, y, b, l, h, 7)
    for u in (-1, 1):
        bretter(s, (x + u * b / 2, y, h + 4), (1.6, l, 7), 2, 2)
    # Plane: Halbtonne mit Buegeln
    s.kugel((x, y, h + 7), (1, 1, 1), "leinen")
    buegel = lambda p: np.where(np.abs(((p[:, 1] - y) / (l / 4)) % 1 - 0.5) > 0.43, -0.2, 0.0)
    s.walze((x, y + l / 2 - 1, h + 8), b / 2 + 1.6, l - 2, "leinen", 0, drehung(0, 90, 0), None, 28, buegel)
    s.walze((x, y + l / 2 - 1, h + 13), b / 2 + 1.0, l - 2, "leinen", 0, drehung(0, 90, 0), None, 28, buegel)
    s.walze((x, y - l / 2 + 1.4, h + 11.5), b / 2 - 1.2, 0.8, "schwarz", 0, drehung(0, 90, 0))
    bretter(s, (x, y - l / 2, h + 4), (b, 1.6, 7), 2, 2)


@deko("carriage", "zusatz", "strasse", block(2, 4), False, "Reisekutsche", dicht=True, beide=True, gewicht=0.8, gegner=("robber", "robber_captain"), links=70, rechts=80)
def _(s):
    x, y, b, l = -F / 2, F * 1.6, 15, 26
    for e, r in ((-1, 6.5), (1, 8)):
        for u in (-1, 1):
            rad(s, (x + u * (b / 2 + 1.6), y + e * 14, r), r)
        s.kette([(x - b / 2, y + e * 14, r), (x + b / 2, y + e * 14, r)], 1, 1, "holz")
    s.quader((x, y, 8), (b * 0.5, 40, 2), "holz")
    s.quader((x, y + 2, 13), (b * 0.92, l * 0.9, 8), "tuch_blau", -0.05)
    s.quader((x, y + 2, 23), (b, l, 14), "tuch_blau")
    for u in (-1, 1):
        for w in (-8, 8):
            s.quader((x + u * b / 2, y + 2 + w, 24.5), (0.8, 6, 7.5), "schwarz")
            for k in (-1, 1):
                s.quader((x + u * (b / 2 + 0.2), y + 2 + w + k * 3.4, 24.5), (0.8, 0.9, 9), "gold")
            s.quader((x + u * (b / 2 + 0.2), y + 2 + w, 28.7), (0.8, 7.6, 0.9), "gold")
            s.quader((x + u * (b / 2 + 0.2), y + 2 + w, 20.4), (0.8, 7.6, 0.9), "gold")
    s.quader((x, y + 2, 31), (b + 2, l + 2, 2), "holz", -0.1)
    s.quader((x, y + 5, 34.5), (b * 0.7, 9, 5), "holz_hell")
    s.quader((x, y - l / 2 - 3, 15), (b * 0.8, 7, 2), "holz")
    s.quader((x, y - l / 2 + 0.3, 20), (b * 0.8, 1.6, 9), "tuch_rot")
    s.kette([(x, y - 20, 8), (x, y - 30, 2)], 1.1, 0.9, "holz")


@deko("cart", "zusatz", "strasse stadt", block(2, 3), True, "Karren", beide=True, gewicht=1.6, gegner=RAEUBER, links=60, rechts=70)
def _(s):
    x, y, b, l, h = -F / 2, F * 1.1, 16, 27, 9
    for u in (-1, 1):
        rad(s, (x + u * (b / 2 + 1.4), y + 1, 8), 8)
    bretter(s, (x, y, h), (b, l, 1.6), 1, 7)
    for u in (-1, 1):
        bretter(s, (x + u * b / 2, y, h + 3.4), (1.4, l, 5.4), 2, 2)
        s.kette([(x + u * 5, y - l / 2, h), (x + u * 5, y - l / 2 - 12, 3)], 0.9, 0.8, "holz")
    bretter(s, (x, y + l / 2, h + 3.4), (b, 1.4, 5.4), 2, 2)
    for i in range(9):
        s.kugel((x + s.zufall.uniform(-5, 5), y + s.zufall.uniform(-9, 9), h + 4.5), (4, 4, 3), "gras_trocken", s.zufall.uniform(-0.1, 0.1))


@deko("cart_broken", "zusatz", "strasse", block(2, 3), True, "Umgestürzter Karren", beide=True, gewicht=1.4, gegner=RAEUBER + ORKS, links=60, rechts=70)
def _(s):
    x, y = -F * 0.45, F * 1.0
    R = drehung(0, 0, 58)
    bretter(s, (x, y, 8), (17, 27, 1.6), 1, 7, "holz", R)
    for w in (-1, 1):
        bretter(s, np.array([x, y, 8]) + R @ np.array([w * 8, 0, 3]), (1.4, 27, 5.4), 2, 2, "holz", R)
    rad(s, np.array([x, y, 8]) + R @ np.array([-9.5, 2, -2]), 8, True, "holz")
    rad(s, (x + 12, y - 12, 1.6), 7, True, "holz", 0)
    kiste(s, x + 9, y + 4, 0, 7, 25)
    s.kugel((x + 10, y - 2, 2.5), (4, 3, 2.6), "leinen")


@deko("signpost", "zusatz", WEGE + " strasse", [(0, 0)], True, "Wegweiser", gewicht=0.35)
def _(s):
    s.kette([(0, 0, 0), (0, 0, 28)], 1.4, 1.2, "holz")
    for h, um, l in ((24, 30, 15), (18, 160, 13)):
        R = drehung(um)
        s.quader(np.array([0, 0, h]) + R @ np.array([l * 0.32, 0, 0]), (l, 1.2, 4), "holz_hell", 0, R, lambda p: np.where(np.abs(p[:, 2] - h) < 0.5, -0.35, 0.0))
    s.fels((3, -2, 1), (3, 3, 2.4), "fels")
    grund(s, 0, 0, 4, "gras", 5)


@deko("milestone", "zusatz", WEGE + " strasse", [(0, 0)], True, "Meilenstein", gewicht=0.35)
def _(s):
    s.quader((0, 0, 6), (8, 6, 12), "fels", 0, drehung(12))
    s.walze((0, 0, 9.5), 4, 6, "fels", 0, drehung(12) @ drehung(0, 90, 0) @ np.eye(3))
    s.quader((0, -3.3, 8), (4.5, 0.6, 0.9), "schwarz", 0, drehung(12))
    s.quader((0, -3.3, 5.5), (3, 0.6, 0.9), "schwarz", 0, drehung(12))
    grund(s, 0, 0, 6, "gras", 7)


@deko("grave", "zusatz", "friedhof", [(0, 0), (0, 1)], True, "Grab", beide=True, gewicht=1.5, gegner=UNTOTE)
def _(s):
    s.kugel((0, F * 0.4, 0), (5.5, 11, 3), "erde")
    s.quader((0, F * 1.2, 6), (9, 2.6, 12), "fels")
    s.walze((0, F * 1.2 + 1.3, 12), 4.5, 2.6, "fels", 0, drehung(0, 90, 0))
    s.quader((0, F * 1.2 - 1.5, 11), (0.9, 0.5, 6), "schwarz")
    s.quader((0, F * 1.2 - 1.5, 12), (4, 0.5, 0.9), "schwarz")
    grund(s, 0, F * 0.5, 7, "gras", 7)


@deko("wooden_cross", "zusatz", "friedhof strasse", [(0, 0)], True, "Schiefes Grabkreuz", gewicht=0.4, gegner=UNTOTE)
def _(s):
    R = drehung(30, 0, 12)
    s.kugel((0, 0, 0), (7, 5, 2.4), "erde")
    s.quader(R @ np.array([0, 0, 9]), (2, 1.6, 20), "holz", 0, R)
    s.quader(R @ np.array([0, -0.4, 13]), (11, 1.6, 2.2), "holz", 0.05, R)


@deko("fence", "zusatz", "stadt aue", [(0, 0), (0, 1)], True, "Zaun", beide=True, gewicht=0.7)
def _(s):
    for y in (-0.3, 0.5, 1.3):
        s.kette([(0, F * y, 0), (s.zufall.uniform(-1, 1), F * y, 13)], 1.2, 1.0, "holz")
    for h in (5, 10):
        s.kette([(0.6, -F * 0.45, h), (0.6, F * 0.5, h + 0.8), (0.6, F * 1.45, h)], 0.9, 0.9, "holz", 0.08)


@deko("palisade", "zusatz", "lager", [(0, 0), (0, 1)], False, "Palisade", beide=True, gewicht=0.8, gegner=ORKS)
def _(s):
    for i in range(7):
        y, h = -F * 0.38 + i * 4.3, 26 + s.zufall.uniform(-3, 3)
        s.kette([(0, y, 0), (s.zufall.uniform(-1, 1), y, h - 5)], 2.3, 2.1, "rinde")
        s.walze((0, y, h - 5), 2.1, 6, "schnitt", -0.1, None, 0.2, 12)
    for h in (8, 17):
        s.kette([(1.8, -F * 0.45, h), (1.8, F * 1.45, h)], 0.7, 0.7, "seil")


@deko("orc_totem", "zusatz", "lager", [(0, 0)], True, "Orkisches Totem", gewicht=1.2, gegner=ORKS)
def _(s):
    s.kette([(0, 0, 0), (0, 0, 28)], 2.6, 2.2, "rinde")
    s.quader((0, 0, 21), (10, 10, 2), "holz", 0, drehung(45))
    schaedel(s, 0, 0, 26, 4.0, 45)
    for u in (-1, 1):
        d = np.array([1, 1, 0]) * _S
        s.kette([d * u * 2.5 + (0, 0, 31), d * u * 8 + (0, 0, 33), d * u * 9 + (0, 0, 39)], 1.3, 0.4, "knochen")
        for k in range(3):
            q = d * u * (3 + k * 2)
            s.kette([q + (0, 0, 20), q + (0, 0, 13 - k)], 0.7, 0.5, ("tuch_rot", "fell", "tuch_rot")[k])
    s.quader((1.6, -1.6, 13), (3.5, 3.5, 1.2), "blut", 0, drehung(45))
    for i in range(5):
        s.fels((math.cos(i * 1.26) * 6, math.sin(i * 1.26) * 6, 1), (2.4, 2.4, 2), "fels")


_S = math.sqrt(0.5)


@deko("skull_post", "zusatz", "lager", [(0, 0)], True, "Pfahl mit Schädel", gewicht=1.0, gegner=ORKS + UNTOTE)
def _(s):
    s.kette([(0, 0, 0), (0.5, 0, 17)], 1.3, 1.0, "rinde")
    schaedel(s, 0.5, 0, 16, 3.2, 40)
    s.kette([(0, 0, 13), (3, -2, 9)], 0.6, 0.5, "tuch_rot")
    schaedel(s, 4, -4, 0, 2.6, 60)


@deko("weapon_rack", "zusatz", "lager burg", [(0, 0), (0, 1)], True, "Waffenständer", beide=True, gewicht=0.8, gegner=ORKS + ("warrior", "guard", "knight"))
def _(s):
    for y in (-0.25, 1.25):
        for u in (-1, 1):
            s.kette([(u * 4, F * y, 0), (0, F * y, 16)], 0.9, 0.9, "holz")
    s.kette([(0, -F * 0.35, 15), (0, F * 1.35, 15)], 1.0, 1.0, "holz")
    for i in range(4):
        y = i * F * 0.36
        s.kette([(4.5, y, 0.5), (0.8, y, 24)], 0.6, 0.55, "holz_hell")
        if i % 2:
            s.walze((0.6, y, 24), 1.5, 5, "eisen", 0.1, drehung(0, 0, -9), 0.2, 8)
        else:
            s.quader((0.9, y + 1.6, 23), (1, 4.4, 5.5), "eisen", 0.1, drehung(0, 0, -9))


@deko("war_banner", "zusatz", "lager", [(0, 0)], True, "Kriegsbanner", gewicht=0.9, gegner=ORKS + ("robber_captain",))
def _(s):
    s.kette([(0, 0, 0), (0, 0, 42)], 1.1, 0.9, "holz")
    s.kette([(-6, -6, 38), (6, 6, 38)], 0.8, 0.8, "holz")
    R = drehung(45)
    fetzen = lambda p: np.where(np.abs(p[:, 2] - 28) < 0.8, 0.25, 0.0)
    for i in range(6):
        l = 17 + (i * 5) % 6
        s.quader(R @ np.array([-6 + i * 2.4, -0.8, 37 - l / 2]), (2.5, 0.8, l), "tuch_rot", (i % 2) * 0.06, R, fetzen)
    s.kugel(R @ np.array([0, -1.6, 30]), (3.0, 1.2, 3.0), "schwarz", 0, R)
    for u in (-1, 1):
        s.kugel(R @ np.array([u * 1.2, -2.7, 30.4]), (0.7, 0.5, 0.7), "tuch_rot", 0.4, R)


# --- Stadt, Innenraeume -----------------------------------------------------------------------------------------------

def krug(s, x, y, h):
    s.walze((x, y, h), 1.5, 3.2, "holz_hell")
    s.walze((x, y, h + 3), 1.5, 0.8, "bluete_weiss")


@deko("table", "zusatz", "taverne haus", block(1, 2), True, "Tisch mit Krügen", beide=True, gewicht=2.0)
def _(s):
    y = F * 0.5
    for u in (-1, 1):
        for w in (-1, 1):
            s.quader((u * 4.5, y + w * 10.5, 5), (1.8, 1.8, 10), "holz")
    bretter(s, (0, y, 10.6), (12.5, 25, 1.6), 0, 4)
    krug(s, 2, y - 6, 11.4)
    krug(s, -3, y + 4, 11.4)
    s.walze((2, y + 7, 11.4), 2.6, 0.7, "eisen")
    s.kugel((2, y + 7, 12.4), (1.8, 1.4, 1.2), "holz_hell")


@deko("bench", "zusatz", "taverne haus", block(1, 2), True, "Bank", beide=True, gewicht=1.0)
def _(s):
    y = F * 0.5
    for w in (-1, 1):
        s.quader((0, y + w * 9, 3), (6, 1.8, 6), "holz")
    bretter(s, (0, y, 6.6), (6.5, 24, 1.4), 0, 2)


@deko("stool_fallen", "zusatz", "taverne haus", [(0, 0)], True, "Umgeworfener Hocker", gewicht=0.9)
def _(s):
    R = drehung(25, 0, 100)
    m = np.array([0, 0, 5.2])
    s.walze(m + R @ np.array([0, 0, 3]), 5, 1.6, "holz", 0, R)
    for w in (0.5, 2.6, 4.7):
        s.kette([m + R @ np.array([math.cos(w) * 3, math.sin(w) * 3, 3]), m + R @ np.array([math.cos(w) * 4.4, math.sin(w) * 4.4, -6])], 0.9, 0.8, "holz")


@deko("counter", "zusatz", "taverne", block(1, 3), True, "Tresen mit Zapffass", beide=True, gewicht=1.2)
def _(s):
    y = F
    s.quader((0, y, 6), (9, 39, 12), "holz", -0.08, None, lambda p: np.where(np.abs((p[:, 1] / 6.5) % 1 - 0.5) > 0.42, -0.2, 0.0))
    bretter(s, (0, y, 12.8), (12, 41, 1.8), 0, 3)
    fass(s, 0, y + 17, 18, 4.2, 9.5, drehung(0, 90, 0))
    s.kette([(0, y + 7.5, 16), (0, y + 5.5, 15.4)], 0.6, 0.6, "gold")
    krug(s, 2, y, 13.6)
    krug(s, -2, y - 6, 13.6)
    krug(s, 3, y - 12, 13.6)


def buecher(s, x, y0, y1, h, hoehe):
    y = y0
    f = ("tuch_rot", "tuch_blau", "tuch_gruen", "fell", "leinen")
    while y < y1:
        b = s.zufall.uniform(1.3, 2.4)
        s.quader((x, y + b / 2, h + hoehe * 0.42), (4, b * 0.92, hoehe * s.zufall.uniform(0.72, 0.92)), s.zufall.choice(f), 0.10)
        y += b


@deko("bookcase", "zusatz", "magier haus", block(1, 2), False, "Bücherschrank", dicht=True, beide=True, gewicht=2.0, gegner=MAGIER)
def _(s):
    y = F * 0.5
    s.quader((-3, y, 17), (2, 25, 34), "holz", -0.25)
    for w in (-1, 1):
        s.quader((0, y + w * 12.4, 17), (8, 1.4, 34), "holz")
    for i in range(5):
        s.quader((0, y, 1 + i * 8.1), (8, 25, 1.4), "holz", 0.08)
    for i in range(4):
        buecher(s, 0.6, y - 11.4, y + (11 if i != 2 else 3), 1.8 + i * 8.1, 7)
    schaedel(s, 0.6, y + 7.5, 18.2, 2.2, 90)


@deko("desk", "zusatz", "magier haus kanzlei", block(1, 2), True, "Schreibtisch", beide=True, gewicht=2.0, gegner=MAGIER)
def _(s):
    y = F * 0.5
    for w in (-1, 1):
        s.quader((0, y + w * 8.5, 5), (10, 6, 10), "holz", -0.05, None, lambda p: np.where(np.abs((p[:, 2] / 3.4) % 1 - 0.5) > 0.4, -0.22, 0.0))
        s.kugel((5.3, y + w * 8.5, 5.2), 0.7, "gold")
        s.kugel((5.3, y + w * 8.5, 8.6), 0.7, "gold")
    bretter(s, (0, y, 10.8), (12.5, 25, 1.6), 0, 3)
    s.quader((1.5, y - 2, 11.8), (6, 5, 0.5), "papier", 0, drehung(14), lambda p: np.where(np.sin(p[:, 0] * 4) > 0.5, -0.3, 0.0))
    s.quader((-1, y + 4, 11.9), (5, 4, 0.5), "papier", -0.1, drehung(-20))
    s.kette([(-2, y - 8, 11.6), (-2, y - 8, 15)], 0.9, 0.9, "stiel")
    s.kugel((-2, y - 8, 16.6), (0.7, 0.7, 1.4), "kerze")
    s.quader((-1, y + 9, 13), (5, 4, 3), "tuch_rot", 0, drehung(10))


@deko("bed", "zusatz", "haus", block(1, 2), True, "Bett", beide=True, gewicht=1.0)
def _(s):
    y = F * 0.5
    s.quader((0, y, 3), (12, 25, 4), "holz")
    s.quader((0, y - 1, 6.4), (11, 23, 3), "leinen")
    s.quader((0, y - 4.5, 7.4), (12, 16, 2.6), "tuch_rot", 0, None, lambda p: np.where((np.sin(p[:, 0] * 1.1) > 0.75) | (np.sin(p[:, 1] * 1.1) > 0.75), 0.18, 0.0))
    s.kugel((0, y + 8.5, 9), (4.4, 2.8, 1.8), "leinen", 0.1)
    s.quader((0, y + 12.6, 8), (12.6, 1.4, 15), "holz")
    s.quader((0, y - 12.6, 5), (12.6, 1.4, 9), "holz")


@deko("wardrobe", "zusatz", "haus", block(1, 2), False, "Schrank", dicht=True, beide=True, gewicht=1.0)
def _(s):
    y = F * 0.5
    s.quader((-0.5, y, 16), (9, 23, 32), "holz", -0.05)
    s.quader((-0.5, y, 32.5), (11, 25, 2), "holz", 0.1)
    for w in (-1, 1):
        s.quader((4.2, y + w * 5.6, 16), (0.9, 9.6, 26), "holz", 0.10, None, lambda p: np.where(np.abs(np.abs(p[:, 2] - 16) - 6.5) < 4.6, -0.12, 0.0))
        s.kugel((5, y + w * 1.6, 16), 0.8, "gold")


@deko("well", "zusatz", "stadt aue", block(2, 2), True, "Brunnen", gewicht=0.8)
def _(s):
    x, y = -F / 2, F / 2
    fugen = lambda p: np.where((np.abs((p[:, 2] / 3.4) % 1 - 0.5) > 0.40) | (np.abs((np.arctan2(p[:, 1] - y, p[:, 0] - x) * 2.2 + np.floor(p[:, 2] / 3.4) * 0.5) % 1 - 0.5) > 0.44), -0.25, 0.0)
    s.walze((x, y, 0), 11.5, 10.5, "fels", 0, None, None, 30, fugen)
    s.walze((x, y, 10.4), 12, 1.6, "fels", 0.08, None, None, 30)
    s.walze((x, y, 11.6), 9, 0.6, "schwarz")
    s.walze((x, y, 11.7), 7.5, 0.6, "wasser")
    for u in (-1, 1):
        s.kette([(x + u * 7.5, y + u * 7.5, 10), (x + u * 7.5, y + u * 7.5, 31)], 1.2, 1.2, "holz")
    s.kette([(x - 7.5, y - 7.5, 27), (x + 7.5, y + 7.5, 27)], 1.5, 1.5, "holz", 0.05)
    s.kette([(x, y, 26), (x, y, 18)], 0.4, 0.4, "seil")
    s.walze((x, y, 14), 2.2, 4, "holz_hell", 0, None, 2.6)


@deko("market_stall", "zusatz", "markt", block(2, 2), False, "Marktstand", dicht=True, beide=True, gewicht=1.5)
def _(s):
    x, y = -F / 2, F / 2
    for u in (-1, 1):
        for w in (-1, 1):
            s.kette([(x + u * 11, y + w * 11, 0), (x + u * 11, y + w * 11, 27 + (3 if u < 0 else -2))], 0.9, 0.9, "holz")
    bretter(s, (x + 5, y, 10), (11, 24, 1.6), 0, 3)
    s.quader((x + 9.6, y, 5), (1.2, 23, 9), "holz", -0.1)
    for i in range(16):
        s.kugel((x + 2 + (i % 4) * 2.4, y - 10 + (i // 4) * 5 + (i % 2), 12), 1.5, ("bluete_gelb", "pilz_rot", "laub")[(i // 4) % 3], -0.1)
    streifen = lambda p: np.zeros(len(p))
    R = drehung(0, 0, 11)
    for i in range(8):
        s.quader(np.array([x + 1, y - 13 + i * 3.7, 30]), (28, 3.7, 1.0), ("tuch_rot", "leinen")[i % 2], 0, R, streifen)


# --- Dungeon ----------------------------------------------------------------------------------------------------------

def saeule(s, x, y, hoehe, r=4.6, bruch=False, stoff="marmor"):
    s.quader((x, y, 1.5), (13, 13, 3), stoff, -0.02)
    s.walze((x, y, 3), r + 1.2, 2, stoff)
    rillen = lambda p: np.where(np.cos(np.arctan2(p[:, 1] - y, p[:, 0] - x) * 12) > 0.5, -0.16, 0.0) + \
        np.where(np.abs((p[:, 2] / 13.0) % 1 - 0.5) > 0.47, -0.2, 0.0)
    if bruch:
        s.walze((x, y, 5), r, hoehe - 5, stoff, 0, None, None, 24, rillen)
        for i in range(5):
            s.fels((x + s.zufall.uniform(-3, 3), y + s.zufall.uniform(-3, 3), hoehe), (2.6, 2.6, 3), stoff, 0, 12)
    else:
        s.walze((x, y, 5), r, hoehe - 10, stoff, 0, None, r * 0.9, 24, rillen)
        s.walze((x, y, hoehe - 5), r, 2.4, stoff, 0.04, None, r + 1.6)
        s.quader((x, y, hoehe - 1.2), (13, 13, 2.8), stoff, 0.05)


@deko("column", "zusatz", "tempel burg", [(0, 0)], False, "Säule", gewicht=2.0)
def _(s):
    saeule(s, 0, 0, 50)


@deko("column_broken", "zusatz", "tempel burg hoehle", [(0, 0)], True, "Zerbrochene Säule", gewicht=1.6)
def _(s):
    saeule(s, 0, 0, 19, bruch=True)
    kugelhaufen(s, 4, -4, 3, 1, "marmor", 5, 2.0)


@deko("rubble", "zusatz", "burg tempel mine hoehle", [(0, 0)], True, "Schutthaufen", gewicht=1.8)
def _(s):
    kugelhaufen(s, 0, 0, 7.5, 6, "mauer", 26, 3.2)


@deko("bone_pile", "zusatz", "burg hoehle", [(0, 0)], True, "Knochenhaufen", gewicht=1.0, gegner=UNTOTE + ("ogre", "war_ogre"))
def _(s):
    for i in range(24):
        w, d = i * 2.4, 6.5 * math.sqrt(i / 24)
        knochen(s, math.cos(w) * d, math.sin(w) * d, (6.5 - d) * 0.75, s.zufall.uniform(5, 8), s.zufall.uniform(0, 3.1), 0.7)
    schaedel(s, 0, 0, 5, 2.8, 45)
    schaedel(s, 5, -4, 0.5, 2.6, 20)
    schaedel(s, -5, -3, 1, 2.6, 75)


@deko("brazier", "zusatz", "tempel burg", [(0, 0)], True, "Kohlebecken", bilder=4, gewicht=1.5)
def _(s):
    t = s.bild_nr
    for w in (0.5, 2.6, 4.7):
        s.kette([(math.cos(w) * 6, math.sin(w) * 6, 0), (math.cos(w) * 2, math.sin(w) * 2, 7), (math.cos(w) * 5, math.sin(w) * 5, 13)], 0.8, 0.8, "eisen")
    s.walze((0, 0, 10), 3, 5, "eisen", 0, None, 6.6)
    s.walze((0, 0, 14.6), 6.8, 1.2, "eisen", 0.12)
    s.walze((0, 0, 15.2), 5.6, 0.8, "glut", -0.45)
    for i in range(15):
        w = i * 2.4
        r = 4.2 * math.sqrt((i % 8) / 8)
        h = (i * 2.3 + t * 2.1) % 8.5
        s.kugel((math.cos(w) * r * (1 - h / 11), math.sin(w) * r * (1 - h / 11), 16 + h), (1.5 - h * 0.12, 1.5 - h * 0.12, 2.0), "glut", 0.25 - h * 0.075)


@deko("statue", "zusatz", "tempel burg", [(0, 0)], False, "Statue eines Kriegers", gewicht=1.0)
def _(s):
    s.quader((0, 0, 3.5), (13, 13, 7), "fels")
    s.quader((0, 0, 7.6), (11, 11, 1.2), "fels", 0.1)
    R = drehung(45)
    p = lambda x, y, h: R @ np.array([x, y, 0]) + np.array([0, 0, h + 8])
    for u in (-1, 1):
        s.kette([p(u * 2, 0, 0), p(u * 1.6, 0, 11)], 1.8, 2.0, "marmor")
        s.kette([p(u * 4, 0, 20), p(u * 4.6, -2, 14), p(u * 0.6, -4, 13)], 1.4, 1.2, "marmor")
    s.kugel(p(0, 0, 16), (3.8, 2.6, 6), "marmor", 0, R)
    s.kugel(p(0, 0, 20), (4.6, 2.4, 2.4), "marmor", 0, R)
    s.walze(p(0, 0, 7), 4.4, 5, "marmor", 0, None, 3.2)
    s.kugel(p(0, -0.3, 25), (2.0, 2.2, 2.7), "marmor")
    s.walze(p(0, 0, 25.6), 2.4, 2.2, "fels", 0.05, None, 1.4)
    s.quader(p(0, -4.4, 7), (1.5, 0.9, 14), "fels", 0.1, R)
    s.quader(p(0, -4.4, 14), (6, 1.2, 1.2), "fels", 0.1, R)


@deko("altar", "zusatz", "tempel", block(1, 2), True, "Altar", beide=True, gewicht=1.0)
def _(s):
    y = F * 0.5
    s.quader((0, y, 1.2), (13, 27, 2.4), "marmor", -0.05)
    s.quader((0, y, 6), (9, 21, 8), "marmor")
    s.quader((0, y, 11), (12, 25, 2.4), "marmor", 0.05)
    s.quader((0, y, 12.6), (12.4, 9, 0.8), "tuch_rot")
    s.quader((6.4, y, 9), (0.6, 9, 7), "tuch_rot")
    for w in (-1, 1):
        s.kette([(0, y + w * 9, 12), (0, y + w * 9, 16)], 1.0, 1.0, "stiel")
        s.kugel((0, y + w * 9, 17.8), (0.7, 0.7, 1.5), "kerze")
    s.walze((0, y, 13), 2.0, 1, "gold")
    s.walze((0, y, 14), 0.8, 2.4, "gold")
    s.walze((0, y, 16.2), 1.0, 2.4, "gold", 0, None, 2.6)


@deko("sarcophagus", "zusatz", "burg tempel gruft", block(1, 2), True, "Sarkophag", beide=True, gewicht=1.0, gegner=UNTOTE)
def _(s):
    y = F * 0.5
    s.quader((0, y, 1), (13, 27, 2), "fels", -0.05)
    s.quader((0, y, 6), (10.5, 24, 9), "fels", 0, None, lambda p: np.where((np.abs(p[:, 2] - 6) < 2.6) & (np.abs((p[:, 1] / 6.0) % 1 - 0.5) < 0.32), -0.16, 0.0))
    s.quader((0.8, y - 0.6, 11.6), (12, 26, 2.4), "fels", 0.06, drehung(5))
    s.kugel((0.8, y - 1, 12.8), (2.8, 8, 1.8), "fels", 0.08, drehung(5))
    s.kugel((0.2, y + 8.5, 13.4), (2.0, 2.2, 1.9), "fels", 0.1)
    s.quader((0.8, y - 3, 14.4), (1.0, 11, 0.8), "fels", 0.2, drehung(5))


@deko("mine_cart", "zusatz", "mine", block(1, 2), True, "Lore", beide=True, gewicht=2.0)
def _(s):
    y = F * 0.5
    for u in (-1, 1):
        s.quader((u * 4, y, 0.8), (1.0, 28, 1.0), "eisen")
        for w in (-1, 1):
            s.walze((u * 5.0 - 0.6, y + w * 6.5, 3.2), 2.8, 1.2, "eisen", 0, drehung(0, 0, 90))
    for i in range(5):
        s.quader((0, y - 12 + i * 6, 0.3), (12, 2.2, 0.8), "holz")
    s.quader((0, y, 5), (9, 20, 2), "eisen", -0.1)
    s.quader((0, y, 9.6), (11, 22, 8), "rost", 0.05, None, lambda p: np.where(np.abs((p[:, 1] / 7.3) % 1 - 0.5) > 0.42, 0.16, 0.0))
    s.quader((0, y, 13.8), (12, 23, 1.2), "eisen", 0.1)
    for i in range(18):
        s.fels((s.zufall.uniform(-3.6, 3.6), y + s.zufall.uniform(-8.5, 8.5), 14.6), (2.6, 2.6, 2.4), "fels" if i % 4 else "gold", 0, 10)


@deko("ore_pile", "zusatz", "mine", [(0, 0)], True, "Erzhaufen", gewicht=1.5)
def _(s):
    kugelhaufen(s, 0, 0, 7, 7, "fels", 24, 3.0)
    for i in range(6):
        w = i * 2.4
        s.fels((math.cos(w) * 4 + 1, math.sin(w) * 4 - 1, 5), (1.3, 1.3, 1.3), "gold", 0.1, 8)


@deko("anvil", "zusatz", "mine", [(0, 0)], True, "Amboss", gewicht=1.0)
def _(s):
    s.walze((0, 0, 0), 5, 6, "rinde_braun")
    s.walze((0, 0, 5.8), 4.6, 0.5, "schnitt")
    s.quader((0, 0, 7.4), (5, 6, 2.4), "eisen")
    s.quader((0, 0, 9.6), (3, 4, 3), "eisen", -0.05)
    s.quader((0, 0.6, 12), (4.6, 9, 3), "eisen", 0.12)
    s.kette([(0, -4, 12), (0, -9, 12.6)], 1.7, 0.4, "eisen", 0.12)
    s.kette([(3, 2, 14.4), (-3, 5, 14.4)], 0.6, 0.6, "holz_hell")


@deko("prop_beams", "zusatz", "mine", [(0, 0)], False, "Stützbalken", gewicht=1.0)
def _(s):
    s.quader((0, 0, 21), (4, 4, 42), "holz")
    s.quader((0, 0, 41), (16, 4.4, 4), "holz", 0.06, drehung(45))
    for u in (-1, 1):
        d = np.array([1, 1, 0]) * _S
        s.kette([(0, 0, 30), d * u * 7 + (0, 0, 39)], 1.3, 1.3, "holz")
    s.fels((3, -4, 1.4), (3, 3, 2.4), "fels")
    s.fels((-4, -2, 1.2), (2.6, 2.6, 2), "fels")


@deko("alchemy_table", "zusatz", "magier", block(1, 2), True, "Alchimistentisch", beide=True, gewicht=1.8, gegner=MAGIER)
def _(s):
    y = F * 0.5
    for u in (-1, 1):
        for w in (-1, 1):
            s.quader((u * 4.5, y + w * 10.5, 5), (1.8, 1.8, 10), "holz")
    bretter(s, (0, y, 10.6), (12.5, 25, 1.6), 0, 4)
    s.kugel((1, y - 7, 14), 2.6, "trank")
    s.kette([(1, y - 7, 16), (1, y - 7, 19)], 0.8, 0.8, "marmor")
    s.walze((-1, y - 1, 11.4), 2.6, 2.4, "eisen")
    s.kugel((-1, y - 1, 16.6), 2.5, "kristall")
    s.kette([(-1, y - 1, 19), (-1, y + 2, 21), (0, y + 5, 16)], 0.7, 0.6, "marmor")
    s.walze((0, y + 5, 11.4), 1.5, 4, "blut")
    s.quader((1, y + 9.4, 12), (5, 4.4, 1.2), "tuch_gruen", 0, drehung(12))
    s.quader((1, y + 9.4, 12.8), (4.4, 4, 0.6), "papier", 0, drehung(12))


@deko("stalagmite", "zusatz", "hoehle mine", [(0, 0)], True, "Tropfsteine", gewicht=1.4)
def _(s):
    for x, y, r, h in ((-2, 2, 4.4, 19), (4, -1, 3.2, 12), (-3, -5, 2.8, 9), (3, 5, 2.6, 14)):
        wulst = lambda p: np.where(np.sin(p[:, 2] * 1.7) > 0.4, -0.12, 0.0)
        s.walze((x, y, 0), r, h, "fels_warm", 0, None, 0.4, 16, wulst)


@deko("crystals", "zusatz", "hoehle mine", [(0, 0)], True, "Kristalle", gewicht=1.0)
def _(s):
    for w, k, l, r in ((0, 0, 18, 2.6), (0.8, 24, 14, 2.2), (2.6, 28, 13, 2.0), (4.2, 26, 15, 2.2), (5.4, 36, 10, 1.8)):
        R = drehung(math.degrees(w), 0, k)
        s.walze((math.cos(w) * 1.5, math.sin(w) * 1.5, 0), r, l * 0.75, "kristall", 0, R, r, 6)
        s.walze(np.array([math.cos(w) * 1.5, math.sin(w) * 1.5, 0]) + R @ np.array([0, 0, l * 0.75]), r, l * 0.25, "kristall", 0.08, R, 0.2, 6)
    kugelhaufen(s, 0, 0, 6, 1, "fels", 7, 2.2)


@deko("glow_mushrooms", "zusatz", "hoehle mine", [(0, 0)], True, "Leuchtpilze", gewicht=1.0)
def _(s):
    for x, y, h, r in ((-2, 2, 11, 4.6), (4, 0, 7, 3.4), (-4, -3, 5, 2.8), (2, -5, 4, 2.2), (3, 5, 9, 2.8)):
        s.kette([(x * 0.8, y * 0.8, 0), (x, y, h)], r * 0.28, r * 0.22, "stiel", -0.2)
        s.kugel((x, y, h), (r, r, r * 0.6), "pilzlicht")


@deko("cage", "zusatz", "kerker", [(0, 0)], True, "Käfig", gewicht=1.4)
def _(s):
    s.quader((0, 0, 1), (13, 13, 2), "eisen", -0.1)
    for u in (-1, 1):
        for i in range(5):
            t = -6 + i * 3
            s.kette([(u * 6, t, 2), (u * 6, t, 23)], 0.5, 0.5, "eisen")
            s.kette([(t, u * 6, 2), (t, u * 6, 23)], 0.5, 0.5, "eisen")
    for h in (12, 23):
        s.kette([(-6, -6, h), (6, -6, h), (6, 6, h), (-6, 6, h), (-6, -6, h)], 0.8, 0.8, "eisen", 0.05)
    schaedel(s, 0, 0, 2, 2.6, 45)
    knochen(s, 2, 2, 2, 6, 1.0, 0.6)


@deko("rope_coil", "zusatz", "schiff", [(0, 0)], True, "Taurolle", gewicht=1.5)
def _(s):
    for h in range(3):
        kreis_flach(s, 6.4 - h * 0.4, "seil", 1.2, 40, 1.2 + h * 2.1)
    s.kette([(6, 0, 1), (9, -3, 0.8), (7, -7, 0.8)], 1.1, 1.0, "seil")


@deko("chest_wood", "zusatz", "burg mine tempel hoehle kerker", [(0, 0)], True, "Alte Truhe", gewicht=0.7)
def _(s):
    R = drehung(0)
    s.quader((0, 0, 3.6), (9, 13, 7), "holz", 0, R, lambda p: np.where(np.abs((p[:, 2] / 2.4) % 1 - 0.5) > 0.4, -0.16, 0.0))
    s.walze((0, 6.5, 7), 4.6, 13, "holz", 0.06, drehung(0, 90, 0))
    for w in (-5, 0, 5):
        s.walze((0, w + 0.7, 7), 4.95, 1.5, "eisen", 0, drehung(0, 90, 0))
        s.quader((0, w, 3.5), (9.7, 1.5, 7), "eisen")
    s.quader((5, 0, 7), (0.8, 2.8, 3.2), "gold")


# --- Wandschmuck ------------------------------------------------------------------------------------------------------
# Liegt auf der linken Schauseite (−b) eines Mauerfelds; `_q` ist die rechte (+a). u = entlang der Wand, h = Hoehe.

B = -F / 2


def wand(name, themen, titel, **kw):
    return deko(name, "wand", themen, [], True, titel, beide=True, links=16, rechts=16, hoch=56, tief=12, **kw)


@wand("wall_torch", "burg mine tempel kerker", "Fackel an der Wand", bilder=4, gewicht=1.6)
def _(s):
    t = s.bild_nr
    s.quader((0, B - 0.4, 24), (2.6, 1, 5), "eisen")
    s.kette([(0, B - 0.8, 22), (0, B - 3.4, 30)], 1.0, 1.3, "holz")
    s.walze((0, B - 3.4, 29), 1.7, 2.2, "eisen")
    for i in range(9):
        h = (i * 1.9 + t * 2.3) % 9
        s.kugel((math.sin(i * 2.4 + t) * (1.5 - h * 0.12), B - 3.6, 32 + h), (1.9 - h * 0.17, 1.2, 1.9), "glut", 0.3 - h * 0.08)


@wand("wall_rings", "burg kerker", "Eisenringe und Ketten", gewicht=1.0)
def _(s):
    for u in (-3.4, 3.4):
        s.quader((u, B - 0.4, 33), (2.4, 0.9, 2.4), "eisen", 0.1)
        for i in range(7):
            s.kugel((u + 0.5 * math.sin(i * 2), B - 0.8, 31 - i * 2.2), (0.8 if i % 2 else 1.1, 0.6, 1.1), "eisen", 0.2 if i % 2 else -0.05)
        s.kette([(u + math.cos(w) * 1.6, B - 0.9, 14.5 + math.sin(w) * 1.6) for w in np.linspace(0, 6.3, 10)], 0.55, 0.55, "rost")


@wand("wall_banner", "burg tempel", "Schmaler Wandteppich", gewicht=0.8)
def _(s):
    s.kette([(-5, B - 0.9, 42), (5, B - 0.9, 42)], 0.8, 0.8, "holz")
    rand = lambda p: np.where(np.abs(p[:, 0]) > 3.0, 0.3, 0.0) + np.where(np.abs(np.abs(p[:, 0]) + np.abs(p[:, 2] - 28) * 0.7 - 2.6) < 0.8, 0.45, 0.0)
    s.quader((0, B - 0.6, 28), (8.4, 0.6, 27), "tuch_rot", 0.05, None, rand)
    for i in range(5):
        s.kette([(-3.6 + i * 1.8, B - 0.7, 14.5), (-3.6 + i * 1.8, B - 0.7, 12)], 0.45, 0.45, "gold")


@wand("wall_moss", "burg mine hoehle kerker", "Moos an der Mauer", gewicht=1.8)
def _(s):
    for i in range(60):
        u = s.zufall.uniform(-6.5, 6.5)
        h = s.zufall.triangular(0, 38, 2)
        s.kugel((u, B - 0.2, h), (1.5, 0.4, s.zufall.uniform(0.8, 2.4)), "moos", s.zufall.uniform(-0.2, 0.1))
    for u in (-4, 1, 4.5):
        s.kette([(u, B - 0.5, 44), (u + 0.6, B - 0.6, 44 - s.zufall.uniform(8, 20))], 0.7, 0.4, "moos")


@wand("wall_crack", "burg mine tempel kerker hoehle", "Riss in der Mauer", gewicht=1.8)
def _(s):
    p = np.array([-1.0, B - 0.2, 40])
    for i in range(8):
        q = p + (s.zufall.uniform(-2.6, 2.6), 0, -4.2)
        q[0] = min(max(q[0], -5.5), 5.5)
        s.kette([p, q], 0.7 - i * 0.04, 0.6 - i * 0.04, "schwarz")
        if i in (2, 5):
            s.kette([q, q + (s.zufall.choice((-3, 3)), 0, -3)], 0.5, 0.3, "schwarz")
        p = q


@wand("wall_hole", "burg mine hoehle", "Ausgebrochene Steine", gewicht=1.2)
def _(s):
    s.quader((0.5, B - 0.1, 26), (9, 0.6, 8.5), "schwarz", 0.1)
    s.quader((-1.5, B - 0.1, 18.5), (6, 0.6, 7), "schwarz")
    for u, h in ((4.6, 23.4), (-3.6, 22.4), (1.6, 16)):
        s.fels((u, B - 0.4, h), (1.8, 1.0, 1.4), "mauer", 0.1, 10)
    for i in range(6):
        s.fels((s.zufall.uniform(-5, 5), B - 2.2, 1.0), (2, 1.6, 1.6), "mauer", 0, 10)


@wand("wall_shield", "burg", "Schild und Schwerter", gewicht=0.7)
def _(s):
    for u in (-1, 1):
        s.kette([(u * 5, B - 0.5, 18), (-u * 5, B - 0.5, 36)], 0.7, 0.6, "eisen", 0.15)
        s.kette([(u * 5.6, B - 0.6, 20.5), (u * 3.2, B - 0.6, 18.8)], 0.6, 0.6, "gold")
    s.kugel((0, B - 0.8, 28), (4.4, 1.2, 5.2), "tuch_blau", 0.05)
    s.quader((0, B - 2.1, 28), (1.2, 0.6, 8), "gold")
    s.quader((0, B - 2.1, 29), (6, 0.6, 1.2), "gold")


@wand("wall_grate", "kerker burg", "Vergittertes Fenster", gewicht=0.7)
def _(s):
    s.quader((0, B - 0.1, 31), (9, 0.6, 12), "schwarz")
    for u in (-3.3, 0, 3.3):
        s.kette([(u, B - 0.7, 25), (u, B - 0.7, 37)], 0.6, 0.6, "eisen", 0.1)
    s.kette([(-4.5, B - 0.7, 31), (4.5, B - 0.7, 31)], 0.55, 0.55, "eisen")
    s.quader((0, B - 0.8, 24.4), (11, 1.6, 1.6), "fels", 0.1)
