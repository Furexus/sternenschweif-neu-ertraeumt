"""Grosse Motive der eigenen Kampfdekoration (Fortsetzung von tools/dekoration_modelle.py): Felsmassive,
Baumgruppen, Teiche und Ruinen ueber 2 x 2 bis 8 x 9 Felder. Sie gliedern die Umgebung des
Kampffelds (`FightSurroundings`); was `brett` traegt, steht auch auf den Brettern selbst (`FightDecorPlanner`)."""
import math

import numpy as np

import dekoration_modelle as M
import dekoration_stuecke  # noqa: F401  (Stoffe und Reihenfolge der Liste)
from dekoration_modelle import F, LISTE, ast, block, bueschel, deko, farn, grund, kugelhaufen, saeule, schaedel, wolke, wurzeln
from dekor3d import drehung, norm, rauschen

M.STOFFE.update({
    "wiese": {"farben": "182804 243808 30480c 3c5810 4a6818 5a7820 6c882c 80983c", "rausch": (1.5, 0.22), "korn": 0.12, "heller": -0.08},
    "wiese_trocken": {"farben": "302408 443410 58461a 6c5a24 806c30 947f40 a89454", "rausch": (1.5, 0.20), "korn": 0.12, "heller": -0.06},
    "sumpfgras": {"farben": "10180c 1c2810 283814 34481c 445424 546430", "rausch": (1.5, 0.22), "korn": 0.12, "heller": -0.06},
    "geroell": {"farben": "20201c 34342e 48483e 5c5a4e 706c5e 868070 a09a88", "rausch": (1.1, 0.30), "korn": 0.12},
    "heide": {"farben": "281c18 3a2820 4c3430 5c3c48 704860 865c7c", "rausch": (1.4, 0.24), "korn": 0.12},
    "teich": {"farben": "0c1c24 142c38 1c3c4c 285060 3c687c 6c98a8", "rausch": (5.0, 0.16), "korn": 0.05, "heller": -0.22},
    "ziegel": {"farben": "300c04 481808 60240c 783014 904020 a85834", "rausch": (1.6, 0.16), "korn": 0.08},
})
VORHER = set(LISTE)


def riese(name, themen, a, b, titel, hoehe, ueber=6, brett=False, **kw):
    """a x b Felder; `ueber`: so weit ragt das Bild seitlich ueber die Felder, `brett`: auch auf den Kampfbrettern"""
    assert name not in VORHER, "Name schon vergeben: " + name

    def an(f):
        deko(name, "riese", themen, block(a, b), kw.pop("niedrig", False), titel, links=a * 10 + ueber, rechts=b * 10 + ueber,
             hoch=int(hoehe + (a + b) * 5 + 8), tief=10, **kw)(f)
        for n in (name, name + "_q"):
            if n in LISTE:
                LISTE[n]["brett"] = brett
        return f
    return an


def mitte(a, b):
    return -(a - 1) / 2 * F, (b - 1) / 2 * F


def feines(x, y, weite, samen=0.0):
    p = np.stack([np.ravel(x) / weite + 50, np.ravel(y) / weite + 50, np.full(np.size(x), samen + 0.5)], 1)
    return rauschen(p).reshape(np.shape(x))


def kuppe(x, y, cx, cy, ra, rb, h, eckig=2.6, flach=1.0):
    """Sanfter Buckel; `flach` < 1: breiter Ruecken, `eckig`: 2 rund, hoeher fuellt die Felder"""
    d = (np.abs((x - cx) / ra) ** eckig + np.abs((y - cy) / rb) ** eckig) ** (1 / eckig)
    return h * (1 - np.clip(d, 0, 1) ** (2 / flach)) ** 1.35


def flecken(weite=11.0, staerke=0.16):
    """Helle und dunkle Stellen auf grossen Flaechen"""
    return lambda p: (feines(p[:, 0], p[:, 1], weite, 3) - 0.5) * 2 * staerke


def huegel(s, a, b, h, stoff, hang=None, flach=1.0, rauh=2.2, samen=0.0, steil=0.62):
    """Huegel ueber a x b Felder; liefert seine Hoehenfunktion fuer das, was darauf steht"""
    cx, cy = mitte(a, b)
    ra, rb = a * F / 2 + 1, b * F / 2 + 1

    def hoehe(x, y):
        k = kuppe(x, y, cx, cy, ra, rb, h, flach=flach)
        return k + (feines(x, y, 9, samen) - 0.55) * rauh * np.minimum(k / 4, 1) - 0.8 * feines(x, y, 5, samen + 9)
    s.gelaende(hoehe, cx - ra, cx + ra, cy - rb, cy + rb, h + rauh + 1, stoff, hang, steil, flecken())
    return lambda x, y: float(max(hoehe(np.array([[x]], float), np.array([[y]], float))[0, 0], 0))


def bewachsen(s, a, b, hoehe, n, stoff, l=3.4, rand=0.92):
    """Grasbueschel auf dem Gelaende"""
    cx, cy = mitte(a, b)
    for i in range(n):
        w, r = s.zufall.uniform(0, 2 * math.pi), math.sqrt(s.zufall.random()) * rand
        x, y = cx + math.cos(w) * r * a * F / 2, cy + math.sin(w) * r * b * F / 2
        h = hoehe(x, y) - 0.3
        for j in range(4):
            u = s.zufall.uniform(0, 2 * math.pi)
            s.kette([(x, y, h), (x + math.cos(u) * 1.6, y + math.sin(u) * 1.6, h + l * s.zufall.uniform(0.6, 1))], 0.5, 0.3, stoff, s.zufall.uniform(-0.1, 0.15))


def baum(s, x, y, h, hoehe, breit, laub="laub", rinde="rinde_braun", heller=0.0):
    """Laubbaum an beliebiger Stelle"""
    s.kette([(x, y, h), (x + 0.6, y, h + hoehe * 0.35), (x, y, h + hoehe * 0.7)], breit * 0.17 + 0.8, breit * 0.09 + 0.5, rinde)
    wurzeln(s, x, y, breit * 0.16 + 0.8, rinde, 5, breit * 0.45)
    w0 = s.zufall.uniform(0, 6)
    for i in range(4):
        w = w0 + i * 1.57
        wolke(s, (x + math.cos(w) * breit * 0.5, y + math.sin(w) * breit * 0.5, h + hoehe * s.zufall.uniform(0.60, 0.74)),
              (breit * 0.55, breit * 0.55, hoehe * 0.16), laub, 18, breit * 0.2, 70, heller - 0.03)
    wolke(s, (x, y, h + hoehe * 0.86), (breit * 0.62, breit * 0.62, hoehe * 0.15), laub, 22, breit * 0.2, 90, heller + 0.04)


def nadelbaum(s, x, y, h, hoehe, r, stoff="nadel"):
    s.kette([(x, y, h), (x, y, h + hoehe * 0.9)], 1.9, 0.5, "rinde_braun")
    stufen = max(int(hoehe / 7), 5)
    for i in range(stufen):
        t = i / (stufen - 1)
        rr, z = r * (1 - t) ** 0.85 + 1.1, h + hoehe * (0.14 + 0.84 * t)
        n = max(int(6 + rr * 0.9), 5)
        for j in range(n):
            w = 2 * math.pi * (j + (i % 2) * 0.5) / n + s.zufall.uniform(-0.15, 0.15)
            l = rr * s.zufall.uniform(0.85, 1.1)
            d, p = np.array([math.cos(w), math.sin(w), 0]), np.array([x, y, z])
            s.kette([p + (0, 0, l * 0.2), p + d * l * 0.55 - (0, 0, l * 0.08), p + d * l - (0, 0, l * 0.32)], 1.5 + rr * 0.10, 0.6, stoff,
                    s.zufall.uniform(-0.14, 0.12) - 0.10 * (1 - t))


def massiv(s, brocken, moos=None):
    """Felsen aus [(Feld a, Feld b, halbe Masse a, b, Hoehe)]"""
    if moos:
        s.bewuchs = (moos, 0.70, 0.55)
    for i, (x, y, ma, mb, h) in enumerate(brocken):
        s.fels((x * F, y * F, h * 0.42), (ma, mb, h * 0.72), "fels", s.zufall.uniform(-0.04, 0.04), 26, 40 + i * 7 + len(brocken))
    s.bewuchs = None


# --- Felsen -----------------------------------------------------------------------------------------------------------

@riese("crag", "gebirge steppe wald strasse", 3, 3, "Felsblock", 46, brett=True, gewicht=1.8)
def _(s):
    massiv(s, [(-1.3, 1.3, 19, 18, 34), (-0.4, 0.9, 12, 12, 20), (-1.2, 0.2, 11, 10, 14), (-0.3, 1.9, 9, 9, 12)], "moos")
    grund(s, -F, F, 21, "gras", 16)


@riese("massif", "gebirge", 5, 5, "Felsmassiv", 92, gewicht=2.4)
def _(s):
    massiv(s, [(-2.7, 2.7, 26, 24, 76), (-1.7, 3.2, 19, 20, 52), (-3.0, 1.4, 20, 18, 48), (-1.2, 1.7, 19, 19, 38), (-0.6, 2.9, 13, 13, 22),
               (-2.0, 0.6, 14, 12, 24), (-0.5, 0.8, 10, 10, 13)])
    grund(s, -2 * F, 2 * F, 34, "gras", 22)


@riese("boulder_giant", "wald aue gebirge steppe strasse sumpf", 3, 3, "Großer Findling", 34, brett=True, gewicht=1.6)
def _(s):
    s.bewuchs = ("moos", 0.66, 0.60)
    s.fels((-F * 1.05, F * 1.0, 11), (23, 21, 21), "fels", 0, 34, 77)
    s.bewuchs = None
    s.fels((-F * 0.05, F * 0.4, 3), (7, 7, 6), "fels", 0, 16, 5)
    grund(s, -F, F, 21, "gras", 24, 4)


@riese("rock_steps", "gebirge steppe strasse", 4, 4, "Geschichtete Felsplatten", 36, brett=True, gewicht=1.4)
def _(s):
    for i, (x, y, a, b, h) in enumerate(((-1.5, 1.5, 48, 46, 7), (-1.75, 1.7, 38, 38, 8), (-1.9, 1.9, 28, 27, 8), (-2.1, 1.9, 16, 18, 7))):
        z = sum((7, 8, 8, 7)[:i]) + h / 2 - 1
        for j in range(3):
            s.fels((x * F + (j - 1) * a * 0.24, y * F + (j % 2 * 2 - 1) * b * 0.13, z), (a * 0.36, b * 0.40, h * 0.86), "fels", 0.03 * i, 30, i * 10 + j)
    grund(s, -1.5 * F, 1.5 * F, 28, "gras_trocken", 20)


# --- Baeume und Buesche -----------------------------------------------------------------------------------------------

@riese("massif_large", "gebirge steppe", 7, 7, "Felsgruppe", 118, gewicht=1.6)
def _(s):
    massiv(s, [(-4.4, 4.3, 32, 30, 104), (-2.9, 4.8, 24, 25, 72), (-4.7, 2.4, 25, 24, 66), (-3.0, 2.9, 25, 24, 56), (-1.5, 4.6, 17, 18, 38), (-4.6, 1.0, 17, 17, 34),
               (-1.7, 2.2, 18, 18, 30), (-0.7, 3.2, 12, 12, 18), (-2.8, 1.0, 13, 12, 18), (-0.7, 5.2, 11, 11, 15), (-5.2, 0.4, 10, 10, 13)], "moos")
    grund(s, -3 * F, 3 * F, 46, "gras", 30)


@riese("tree_ancient", "wald aue", 3, 3, "Uralte Eiche", 112, 26, dicht=True, gewicht=1.4)
def _(s):
    x, y = -F, F
    s.kette([(x, y, 0), (x + 1.5, y, 18), (x - 1, y + 1, 40)], 11, 7.5, "rinde_braun")
    wurzeln(s, x, y, 11, "rinde_braun", 10, 21)
    s.kugel((x + 7, y - 7, 15), (3.4, 3.4, 5.5), "schwarz")
    for i in range(7):
        w = i * 0.9 + 0.3
        d = np.array([math.cos(w), math.sin(w), 0])
        s.kette([(x, y, 34), np.array([x, y, 50]) + d * 14, np.array([x, y, 62]) + d * 26], 4.4, 1.8, "rinde_braun")
        wolke(s, np.array([x, y, 62 + (i % 3) * 5]) + d * 24, (17, 17, 11), "laub", 34, 4.6, 150, -0.03)
    for i in range(4):
        w = i * 1.57 + 0.5
        wolke(s, (x + math.cos(w) * 12, y + math.sin(w) * 12, 80), (17, 17, 11), "laub", 34, 4.6, 150, 0.03)
    wolke(s, (x, y, 91), (16, 16, 9), "laub", 30, 4.4, 140, 0.07)


@riese("grove_firs", "wald gebirge strasse", 4, 4, "Tannengruppe", 92, 12, dicht=True, gewicht=2.4)
def _(s):
    for x, y, h, r in ((-2.7, 2.6, 88, 16), (-1.1, 2.9, 66, 13), (-2.8, 1.0, 72, 14), (-1.3, 1.2, 80, 15), (-0.2, 0.7, 44, 11), (-0.4, 2.0, 36, 9)):
        nadelbaum(s, x * F, y * F, 0, h, r)
    grund(s, -1.5 * F, 1.5 * F, 28, "gras", 20)


@riese("grove_leaves", "wald aue strasse", 4, 4, "Baumgruppe", 82, 14, dicht=True, gewicht=2.4)
def _(s):
    for i, (x, y, h, r) in enumerate(((-2.5, 2.5, 74, 17), (-0.9, 2.5, 60, 15), (-2.5, 0.8, 64, 15), (-0.7, 0.8, 52, 14))):
        baum(s, x * F, y * F, 0, h, r, "laub_oliv" if i == 1 else "laub")
    grund(s, -1.5 * F, 1.5 * F, 28, "gras", 20)


@riese("wood_firs", "wald gebirge", 6, 6, "Fichtenwald", 104, 14, dicht=True, gewicht=2.0)
def _(s):
    for i in range(17):
        x, y = -((i * 2) % 6) * 0.98 - 0.1 - (i // 6) * 0.35, (i // 3) * 0.98 + (i % 3) * 0.2 - 0.1
        x, y = max(x, -5.2), min(y, 5.2)
        nadelbaum(s, x * F, y * F, 0, 62 + (i * 13) % 38 - 24 * (x > -0.8 or y < 0.8), 12 + i % 3 * 1.5 - 2 * (x > -0.8 or y < 0.8))
    grund(s, -2.5 * F, 2.5 * F, 42, "gras", 24)


@riese("wood_leaves", "wald aue", 6, 6, "Laubwald", 96, 16, dicht=True, gewicht=2.0)
def _(s):
    for i, (x, y, h, r) in enumerate(((-4.6, 4.6, 84, 19), (-2.7, 4.7, 76, 17), (-4.7, 2.7, 78, 17), (-2.8, 2.8, 86, 18), (-0.9, 4.4, 60, 15), (-4.4, 0.8, 62, 15),
                                      (-1.2, 2.2, 66, 16), (-2.5, 1.0, 58, 15), (-0.5, 0.6, 44, 13))):
        baum(s, x * F, y * F, 0, h, r, "laub_oliv" if i in (1, 5, 8) else "laub")
    for x, y in ((-0.3, 3.3), (-3.5, 0.0), (-1.6, 0.1)):
        wolke(s, (x * F, y * F, 6), (9, 9, 6), "laub", 14, 2.6, 60)
    grund(s, -2.5 * F, 2.5 * F, 42, "gras", 24)


@riese("grove_birches", "steppe aue wald strasse", 4, 3, "Birkenhain", 84, 12, beide=True, gewicht=2.0)
def _(s):
    for i, (x, y, h) in enumerate(((-2.7, 1.8, 70), (-2.0, 0.4, 62), (-1.2, 1.6, 74), (-0.3, 0.5, 56), (-0.2, 1.9, 60))):
        a, b = x * F, y * F
        s.kette([(a, b, 0), (a + 1, b, h * 0.5), (a - 1, b + 1, h * 0.92)], 1.9, 0.6, "birke", 0,
                lambda p: np.where((feines(p[:, 0] * 0.3, p[:, 2], 1.6, 2) > 0.66), -0.5, 0.0))
        for j in range(5):
            w = j * 2.3 + i
            wolke(s, (a + math.cos(w) * 6, b + math.sin(w) * 6, h * (0.52 + j * 0.105)), (7 - j * 0.5, 7 - j * 0.5, 5.5), "laub_oliv", 10, 2.4, 70)
    grund(s, -1.5 * F, F, 24, "gras_trocken", 18)


@riese("tree_dead_giant", "sumpf gebirge", 3, 3, "Toter Riesenbaum", 104, 22, gewicht=2.0)
def _(s):
    x, y = -F, F
    s.kette([(x, y, 0), (x + 2, y, 22), (x - 2, y + 2, 48)], 9.5, 5.5, "rinde_braun")
    wurzeln(s, x, y, 9.5, "rinde_braun", 11, 22)
    for w, n in ((0.2, 1.0), (1.5, 0.8), (2.7, 1.1), (3.9, 0.8), (5.2, 1.0)):
        ast(s, np.array([x - 1, y + 1, 40.0]), norm([math.cos(w), math.sin(w), 0.9]), 25 * n, 3.4, "rinde_braun", 3)
    for i in range(6):
        w = i * 1.05
        p = np.array([x + math.cos(w) * 14, y + math.sin(w) * 14, 52 + i % 3 * 5])
        s.kette([p, p - (0, 0, 11)], 0.7, 0.3, "moos")
    farn(s, -0.2 * F, 0.3 * F, 9, 8)


@riese("trunk_giant", "wald aue sumpf strasse", 2, 5, "Gestürzter Baumriese", 36, 10, beide=True, brett=True, gewicht=1.6, niedrig=True)
def _(s):
    x = -F / 2
    s.bewuchs = ("moos", 0.72, 0.55)
    s.kette([(x, -2, 8), (x + 1, 2 * F, 8.5), (x, 4.1 * F, 7)], 9.4, 7, "rinde_braun")
    s.bewuchs = None
    s.walze((x, -7, 8), 8.6, 1.4, "schnitt", 0, drehung(0, 90, 0))
    for y, w in ((1.6, 0.6), (2.7, 2.6), (3.6, 1.2)):
        s.kette([(x, y * F, 13), (x + math.cos(w) * 6, y * F + 3, 21), (x + math.cos(w) * 8, y * F + 7, 28)], 2.2, 0.7, "rinde_braun")
    for i in range(8):
        w = i * 0.8
        s.kette([(x, 4.1 * F, 7), (x + math.cos(w) * 9, 4.4 * F, 8 + math.sin(w) * 8), (x + math.cos(w) * 13, 4.5 * F, 8 + math.sin(w) * 13)], 2.2, 0.6, "rinde_braun")
    for i in range(5):
        s.kugel((x + 7.4, (0.4 + i * 0.55) * F, 7 + i % 3 * 2), (2.2, 2.4, 0.9), "pilz_braun")
    farn(s, 0.1 * F, 1.2 * F, 9, 8)


@riese("thicket_giant", "wald aue strasse sumpf", 3, 3, "Großes Gebüsch", 32, 8, brett=True, gewicht=2.2)
def _(s):
    for i, (x, y, r, h) in enumerate(((-1.7, 1.7, 14, 17), (-0.5, 1.7, 13, 13), (-1.7, 0.5, 13, 13), (-0.5, 0.5, 12, 10), (-1.1, 1.1, 14, 20))):
        wolke(s, (x * F, y * F, h * 0.72), (r, r, h * 0.7), "laub" if i % 2 == 0 else "laub_oliv", 34, 3.4, 150, 0.03 * (i == 4))
    for i in range(18):
        w = i * 2.4
        r = 12 + i % 5 * 2.2
        s.kugel((-F * 1.1 + math.cos(w) * r, F * 1.1 + math.sin(w) * r, 15 + i % 4 * 2.6), 0.9, "beere")


@riese("bushes_dry", "steppe gebirge strasse", 3, 3, "Dornengestrüpp", 28, 8, brett=True, gewicht=1.6)
def _(s):
    for x, y, n in ((-1.6, 1.6, 9), (-0.5, 1.4, 8), (-1.4, 0.4, 8), (-0.4, 0.4, 7)):
        for i in range(n):
            w = i * 2 * math.pi / n + x
            ast(s, np.array([x * F, y * F, 0.0]), norm([math.cos(w), math.sin(w), 1.0]), 9, 1.1, "rinde_braun", 2)
        wolke(s, (x * F, y * F, 8), (10, 10, 6), "laub_oliv", 14, 2.4, 90, -0.08)


@riese("reeds_large", "aue sumpf", 3, 3, "Schilfgürtel", 34, 6, brett=True, gewicht=1.8, niedrig=True)
def _(s):
    for i in range(16):
        x, y = -s.zufall.uniform(-0.3, 2.3) * F, s.zufall.uniform(-0.3, 2.3) * F
        bueschel(s, x, y, 13, 26, "schilf", 5, 0.4, 0.6, 5)
        s.kette([(x, y, 0), (x + 1, y, 25)], 0.5, 0.4, "schilf")
        s.kette([(x + 1, y, 23), (x + 1, y, 29)], 1.2, 1.1, "kolben")


# --- Wasser -----------------------------------------------------------------------------------------------------------

def _teich(s, a, b, ufer, halme, samen):
    cx, cy = mitte(a, b)
    ra, rb = a * F / 2 + 1, b * F / 2 + 1

    def rand(x, y):
        d = (np.abs((x - cx) / ra) ** 2.3 + np.abs((y - cy) / rb) ** 2.3) ** (1 / 2.3)
        return d + (feines(x, y, 11, samen) - 0.5) * 0.22
    s.gelaende(lambda x, y: np.where(rand(x, y) < 0.74, 0.7, 0), cx - ra, cx + ra, cy - rb, cy + rb, 1, "teich", muster=flecken(16, 0.18))
    s.gelaende(lambda x, y: np.where(rand(x, y) < 0.74, 0, 3.4 * np.sin(np.pi * np.clip((rand(x, y) - 0.70) / 0.32, 0, 1))), cx - ra, cx + ra, cy - rb, cy + rb, 4, ufer,
               muster=flecken())
    for i in range(int((a + b) * 1.6)):
        w = i * 2.4
        x, y = cx + math.cos(w) * ra * 0.78, cy + math.sin(w) * rb * 0.78
        if i % 3 == 0:
            s.fels((x, y, 1.5), (4, 3.6, 3), "fels", 0, 16, 90 + i)
        elif x < cx or y > cy:   # vorn bleibt der Blick aufs Wasser frei
            bueschel(s, x, y, 9, 15, halme, 4, 0.4, 0.55, 3)


@riese("pond", "aue wald strasse", 5, 5, "Teich", 24, gewicht=1.4, niedrig=True)
def _(s):
    _teich(s, 5, 5, "wiese", "schilf", 31)
    for x, y in ((-2.4, 1.6), (-1.8, 2.5), (-2.9, 2.6), (-1.6, 1.5)):
        s.kugel((x * F, y * F, 0.8), (2.6, 2.6, 0.4), "gras", 0.1)
        s.kugel((x * F + 1, y * F, 1.6), 0.8, "bluete_weiss")


@riese("lake", "aue wald sumpf strasse", 8, 9, "Weiher", 30, beide=True, gewicht=1.2, niedrig=True)
def _(s):
    _teich(s, 8, 9, "wiese", "schilf", 43)
    for i in range(9):
        w = i * 2.4
        s.kugel((-4.4 * F + math.cos(w) * i * 1.6, 5.2 * F + math.sin(w) * i * 1.6, 0.8), (2.6, 2.6, 0.4), "gras", 0.1)
        if i % 3 == 0:
            s.kugel((-4.4 * F + math.cos(w) * i * 1.6 + 1, 5.2 * F + math.sin(w) * i * 1.6, 1.6), 0.8, "bluete_weiss")
    s.fels((-2.6 * F, 3.0 * F, 1), (7, 6, 5), "fels", 0, 18, 3)


@riese("pond_swamp", "sumpf", 5, 6, "Moortümpel", 24, beide=True, gewicht=2.2, niedrig=True)
def _(s):
    _teich(s, 5, 6, "sumpfgras", "schilf", 37)
    s.kette([(-2.6 * F, 1.8 * F, 0), (-2.0 * F, 2.4 * F, 5), (-1.4 * F, 3.2 * F, 9)], 2.6, 0.8, "rinde_braun")


# --- Bauwerke ---------------------------------------------------------------------------------------------------------

@riese("ruin_tower", "wald steppe gebirge aue strasse", 4, 4, "Turmruine", 78, 8, gewicht=0.9)
def _(s):
    cx, cy = mitte(4, 4)
    for lage in range(12):
        n = 18
        for i in range(n):
            w = 2 * math.pi * (i + (lage % 2) * 0.5) / n
            # zur Kamera hin eingestuerzt
            offen = max(math.cos(w + math.pi / 4), 0) * 9 + 1.5 * math.sin(i * 2.1)
            if lage > 11 - offen:
                continue
            s.quader((cx + math.cos(w) * 21, cy + math.sin(w) * 21, 2.6 + lage * 5.2), (6, 7.6, 5.0), "mauer", s.zufall.uniform(-0.05, 0.10),
                     drehung(math.degrees(w)))
    for i in range(18):
        w = -math.pi / 4 + s.zufall.uniform(-0.9, 0.9)
        r = s.zufall.uniform(6, 27)
        s.fels((cx + math.cos(w) * r, cy + math.sin(w) * r, 1.6), (3.4, 3, 2.6), "mauer", 0.05, 14, i)
    for w in (1.4, 2.6, 3.6):
        for j in range(5):
            wolke(s, (cx + math.cos(w) * 23, cy + math.sin(w) * 23, 6 + j * 7), (3, 5 - j * 0.5, 4), "laub", 7, 1.8, 26)
    grund(s, cx, cy, 28, "gras", 20)


@riese("ruin_corner", "wald steppe aue strasse gebirge", 4, 4, "Eingefallenes Gemäuer", 42, gewicht=0.8)
def _(s):
    for seite in (0, 1):
        for lage in range(7):
            for i in range(7):
                if lage > 6 - abs(math.sin(i * 1.7 + seite)) * 3 - i * 0.55:
                    continue
                t = i * 7.4 + (lage % 2) * 3.6
                p = (-3.0 * F + t, 3.0 * F) if seite == 0 else (-3.0 * F, 3.0 * F - t)
                s.quader((*p, 2.6 + lage * 5), (7.2, 6, 4.8) if seite == 0 else (6, 7.2, 4.8), "mauer", s.zufall.uniform(-0.06, 0.1))
    for i in range(16):
        s.fels((-s.zufall.uniform(0.3, 2.6) * F, s.zufall.uniform(0.4, 2.7) * F, 1.4), (3.6, 3, 2.6), "mauer", 0.04, 14, i)
    s.kette([(-2.2 * F, 1.2 * F, 1.5), (-0.9 * F, 2.1 * F, 7)], 2, 1.8, "holz")
    grund(s, -1.6 * F, 1.6 * F, 24, "gras", 22, 4)


@riese("stone_circle", "steppe wald aue strasse", 8, 8, "Großer Steinkreis", 52, gewicht=0.9)
def _(s):
    cx, cy = mitte(8, 8)

    def stein(w, r, h, breit, dick, kipp=0.0):
        s.konvex((cx + math.cos(w) * r, cy + math.sin(w) * r, h / 2), [[1, 0, 0.05], [-1, 0, 0.07], [0, 1, 0.07], [0, -1, 0.04], [0, 0.06, 1], [0, 0, -1]],
                 [dick, dick, breit, breit, h / 2, h / 2], "fels", s.zufall.uniform(-0.04, 0.07), drehung(math.degrees(w), 0, kipp))

    def sturz(w0, w1, r, h):
        w = (w0 + w1) / 2
        l = 2 * r * math.sin((w1 - w0) / 2) + 9
        s.quader((cx + math.cos(w) * r * 0.985, cy + math.sin(w) * r * 0.985, h + 2.6), (7.4, l, 5.6), "fels", 0.08, drehung(math.degrees(w)))
    n = 16
    winkel = [2 * math.pi * i / n + 0.12 for i in range(n)]
    fehlt, liegt = (3, 14), (13,)
    for i, w in enumerate(winkel):      # aeusserer Ring, zum Teil noch mit Decksteinen
        if i in fehlt:
            continue
        if i in liegt:
            s.quader((cx + math.cos(w) * 55, cy + math.sin(w) * 55, 3), (22, 8, 6), "fels", 0.05, drehung(30))
            continue
        stein(w, 48, 27 + (i % 3) * (0 if 5 <= i <= 11 else 1.5), 5.4, 3.2, (i * 5 % 5) - 2)
    for i in (5, 6, 7, 8, 9, 10, 0):
        sturz(winkel[i], winkel[i + 1], 48, 27.5)
    for w in (1.55, 2.36, 3.15):         # innen drei hohe Tore
        stein(w - 0.25, 27, 38, 3.2, 3.2)
        stein(w + 0.25, 27, 38, 3.2, 3.2)
        sturz(w - 0.25, w + 0.25, 27, 38)
    s.quader((cx + 3, cy - 3, 3.6), (9, 20, 6), "fels", 0.12, drehung(-45))
    grund(s, cx, cy, 54, "gras_trocken", 60)


@riese("ruin_chapel", "wald steppe aue gebirge strasse friedhof", 6, 8, "Verfallene Kapelle", 84, 8, beide=True, gewicht=0.9)
def _(s):
    x0, x1, y0, y1 = -5.2 * F, -0.4 * F, -0.1 * F, 7.1 * F

    def mauer(p, q, hoehe, dicke=5.6, fenster=()):
        p, q = np.array(p, float), np.array(q, float)
        l = np.linalg.norm(q - p)
        w = math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
        n = max(int(l / 7.6), 1)
        for lage in range(16):
            for i in range(n + 1):
                t = min((i + (lage % 2) * 0.5) / n, 1.0)
                h = 2.6 + lage * 5
                if h > hoehe(t) or any(abs(t - f) < b and u < h < o + 5 * (1 - abs(t - f) / b) for f, b, u, o in fenster):
                    continue
                m = p + (q - p) * t
                s.quader((m[0], m[1], h), (l / n - 0.3, dicke, 4.8), "mauer", s.zufall.uniform(-0.05, 0.10), drehung(w))
    z = lambda t, k: 3 * math.sin(t * 23 + k) + 2 * math.sin(t * 51 + k)
    mauer((x0, y0), (x0, y1), lambda t: 38 + z(t, 1) - 22 * (t < 0.12), fenster=[(0.3, 0.05, 12, 24), (0.52, 0.05, 12, 24), (0.74, 0.05, 12, 24)])
    mauer((x0, y1), (x1, y1), lambda t: 74 - abs(t - 0.5) * 72 + z(t, 2), fenster=[(0.5, 0.13, 14, 36)])
    mauer((x1, y1), (x1, y0), lambda t: 24 * (1 - t) ** 1.5 + 5 + z(t, 3))
    mauer((x0, y0), (x1, y0), lambda t: 20 - 14 * t + z(t, 4), fenster=[(0.55, 0.16, 0, 60)])
    for i in range(34):
        s.fels((s.zufall.uniform(x0 + 8, x1 - 4), s.zufall.uniform(y0 + 4, y1 - 6), 1.4), (3.4, 3, 2.4), "mauer", 0.05, 14, i)
    for a, b in ((0.2, 0.75), (0.55, 0.45)):
        s.kette([(x0 + 4, y0 + (y1 - y0) * a, 24), (x1 - 12, y0 + (y1 - y0) * b, 3)], 2.2, 2.0, "rinde_braun")
    s.quader(((x0 + x1) / 2, y1 - 14, 5), (17, 9, 10), "marmor", 0.0)
    for t, h in ((0.05, 6), (0.42, 5), (0.95, 9)):
        for j in range(h):
            wolke(s, (x0 + 4, y0 + (y1 - y0) * t, 5 + j * 4), (2.6, 5, 3.4), "laub", 7, 1.8, 26)
    grund(s, x1, (y0 + y1) / 2, 18, "gras", 16, 4)


@riese("skeleton_giant", "steppe gebirge sumpf strasse", 4, 8, "Gerippe eines Riesentiers", 50, 8, beide=True, gewicht=0.8)
def _(s):
    x = -1.5 * F
    ruecken = lambda t: np.array([x + math.sin(t * 5) * 3, (0.6 + 6.6 * t) * F, 8 + 25 * math.sin(math.pi * min(t * 0.9 + 0.12, 1))])
    for i in range(30):
        t = i / 29
        s.kugel(ruecken(t), 3.2 - 2.0 * max(t - 0.55, 0) * 2, "knochen", 0.05 * (i % 2))
        s.kette([ruecken(t), ruecken(t) + (0, 0, 5 - 4 * t)], 1.1, 0.7, "knochen", 0.05)
    for i in range(9):
        t = 0.16 + i * 0.058
        p = ruecken(t)
        w = 17 * math.sin(math.pi * (i + 1.6) / 11.5)
        for d in (-1, 1):
            if (i, d) in ((3, 1), (6, 1), (7, -1)):
                s.kette([p, p + (d * w * 0.8, 0, -4), p + (d * w * 1.0, 1, -9)], 1.5, 0.9, "knochen")
                continue
            s.kette([p, p + (d * w * 0.75, 0, -2), (p[0] + d * w * 1.1, p[1] + 1, p[2] * 0.5), (p[0] + d * w * 0.75, p[1] + 2, 1)], 1.5, 0.9, "knochen")
    k = np.array([x + 1, 0.05 * F, 9.0])   # Schaedel
    s.kugel(k + (0, 4, 1), (8, 9, 8), "knochen", 0.05)
    s.kugel(k + (0, -5, -2.5), (5.4, 9, 5), "knochen", 0.05)
    for d in (-1, 1):
        s.kugel(k + (d * 5.6, 0.5, 2.6), (2.4, 2.8, 2.8), "schwarz")
        s.kette([k + (d * 4, -11, -4), k + (d * 9, -19, -4), k + (d * 9, -26, 3)], 1.8, 0.5, "knochen", 0.15)
    for d in (-1, 1):
        s.kette([ruecken(0.62) + (d * 5, 0, -5), ruecken(0.62) + (d * 13, 3, -14), (x + d * 12, 5.4 * F, 1), (x + d * 13, 5.0 * F, 1)], 2.2, 1.6, "knochen")
    grund(s, x, 3.5 * F, 34, "gras_trocken", 24)


@riese("barrow", "friedhof steppe aue strasse", 5, 5, "Hügelgrab", 34, gewicht=0.8)
def _(s):
    h = huegel(s, 5, 5, 25, "wiese", samen=41, flach=0.85)
    bewachsen(s, 5, 5, h, 34, "wiese")
    x, y = -0.75 * F, 2 * F   # Eingang nach vorn links
    s.quader((x, y, 6), (12, 13, 12), "schwarz")
    for d in (-8, 8):
        s.quader((x + 3, y + d, 7.5), (9, 4.4, 15), "fels", 0.04)
    s.quader((x + 3, y, 16.5), (11, 24, 4.4), "fels", 0.1)
    schaedel(s, x + 11, y - 9, 2, 2.4, 45)


@riese("haystack", "aue stadt", 2, 2, "Heuhaufen", 34, 6, brett=True, gewicht=0.8)
def _(s):
    x, y = -F / 2, F / 2
    s.kugel((x, y, 10), (14, 14, 14), "gras_trocken")
    s.kugel((x, y, 19), (9, 9, 10), "gras_trocken", 0.05)
    for i in range(160):
        w, t = s.zufall.uniform(0, 6.28), s.zufall.random()
        r, h = 14.5 * math.sqrt(1 - t * t * 0.95), 6 + t * 22
        p = np.array([x + math.cos(w) * r, y + math.sin(w) * r, h])
        s.kette([p, p + (math.cos(w) * 1.6, math.sin(w) * 1.6, -3.4)], 0.5, 0.4, "gras_trocken", s.zufall.uniform(-0.2, 0.2))
    s.kette([(x, y, 24), (x, y, 34)], 0.9, 0.7, "holz")


@riese("timber_stack", "wald lager strasse", 2, 3, "Stapel dicker Stämme", 26, beide=True, brett=True, gewicht=0.8, niedrig=True)
def _(s):
    for r, reihe in enumerate((4, 3, 2)):
        for i in range(reihe):
            x, h = -F / 2 + (i - (reihe - 1) / 2) * 6.6, 3.3 + r * 5.6
            s.kette([(x, -4, h), (x, 2.3 * F, h)], 3.2, 3.0, "rinde_braun", s.zufall.uniform(-0.05, 0.06))
            s.kugel((x, -6.2, h), (2.6, 1.2, 2.6), "schnitt")
    for y in (0.3, 1.8):
        s.kette([(-F / 2 - 15, y * F, 0), (-F / 2 - 13, y * F, 13)], 1.3, 1.1, "holz")
        s.kette([(-F / 2 + 15, y * F, 0), (-F / 2 + 13, y * F, 13)], 1.3, 1.1, "holz")


@riese("fountain", "stadt markt burg", 4, 4, "Springbrunnen", 48, brett=True, gewicht=1.2)
def _(s):
    cx, cy = mitte(4, 4)
    s.walze((cx, cy, 0), 27, 2.4, "mauer", 0.05, seiten=8)
    for i in range(24):
        w = 2 * math.pi * i / 24
        s.quader((cx + math.cos(w) * 23, cy + math.sin(w) * 23, 6), (4.4, 6.4, 8), "marmor", 0.05 * (i % 2), drehung(math.degrees(w)))
    s.walze((cx, cy, 2), 21.5, 5, "teich", 0.15)
    s.walze((cx, cy, 5), 3.4, 15, "marmor")
    s.walze((cx, cy, 19), 4, 4, "marmor", 0.05, None, 10)
    s.walze((cx, cy, 22), 8.6, 1.4, "teich", 0.3)
    s.walze((cx, cy, 23), 2.2, 9, "marmor")
    for i in range(10):
        w = i * 0.628
        d = np.array([math.cos(w), math.sin(w), 0])
        p = np.array([cx, cy, 34.0])
        s.kette([p, p + d * 6 + (0, 0, 2), p + d * 11 - (0, 0, 10)], 0.6, 0.4, "wasser", 0.35)
        s.kette([p + d * 10 - (0, 0, 12), p + d * 14 - (0, 0, 17), p + d * 16 - (0, 0, 27)], 0.6, 0.4, "wasser", 0.3)


@riese("linden_bench", "stadt markt", 3, 3, "Linde mit Rundbank", 80, 14, brett=True, dicht=True, gewicht=1.2)
def _(s):
    x, y = -F, F
    baum(s, x, y, 0, 72, 21, "laub_oliv")
    for i in range(12):
        w = 2 * math.pi * i / 12
        s.quader((x + math.cos(w) * 13, y + math.sin(w) * 13, 7), (6, 7.4, 1.4), "holz_hell", 0.04 * (i % 2), drehung(math.degrees(w)))
        if i % 2 == 0:
            s.quader((x + math.cos(w) * 13, y + math.sin(w) * 13, 3.2), (2, 2, 6.4), "holz")


# --- Unter Tage und in Gemaeuern --------------------------------------------------------------------------------------

@riese("stalagmites_large", "hoehle mine", 3, 3, "Große Tropfsteine", 60, brett=True, gewicht=1.8)
def _(s):
    for i, (x, y, r, h) in enumerate(((-1.4, 1.4, 9, 54), (-0.3, 1.5, 6.4, 34), (-1.5, 0.3, 7, 38), (-0.5, 0.5, 5, 21), (-2.0, 1.9, 5, 25), (0.1, 0.9, 3.4, 13))):
        rillen = lambda p, x=x, y=y: np.where(np.cos(np.arctan2(p[:, 1] - y * F, p[:, 0] - x * F) * 7 + p[:, 2] * 0.12) > 0.4, -0.13, 0.05)
        for j in range(4):
            t = j / 4
            s.walze((x * F, y * F, h * t), r * (1 - t) ** 0.8 + 0.8, h / 4 + 0.3, "fels_warm", 0, None, r * (1 - t - 0.25) ** 0.8 + 0.6 if j < 3 else 0.5, 20, rillen)
    s.gelaende(lambda a, b: kuppe(a, b, -F, F, 21, 21, 5) - feines(a, b, 5), -F - 21, -F + 21, F - 21, F + 21, 6, "geroell")


@riese("rock_pillar", "hoehle mine", 3, 3, "Felspfeiler", 84, brett=True, dicht=True, gewicht=1.4)
def _(s):
    for i in range(7):
        r = 19 - 7 * math.sin(math.pi * i / 6)
        s.fels((-F + (i % 3 - 1) * 1.5, F + (i % 2) * 2 - 1, 5 + i * 11), (r, r, 11), "fels", -0.02 * (i % 2), 24, 100 + i)
    kugelhaufen(s, -0.1 * F, 0.3 * F, 7, 3, "geroell", 12, 2.4)


@riese("cave_pool", "hoehle mine", 4, 4, "Unterirdischer Teich", 18, brett=False, gewicht=1.4, niedrig=True)
def _(s):
    cx, cy = mitte(4, 4)
    rand = lambda x, y: (np.abs((x - cx) / 29) ** 2.2 + np.abs((y - cy) / 29) ** 2.2) ** (1 / 2.2) + (feines(x, y, 10, 5) - 0.5) * 0.25
    s.gelaende(lambda x, y: np.where(rand(x, y) < 0.8, 0.7, 0), cx - 29, cx + 29, cy - 29, cy + 29, 1, "teich", muster=flecken(14, 0.2))
    for i in range(22):
        w = 2 * math.pi * i / 22
        r = 24 + (i * 7 % 5) * 0.7
        g = 3.4 + (i * 5 % 4) * 0.8
        s.fels((cx + math.cos(w) * r, cy + math.sin(w) * r, 1.4), (g, g, g * 0.9), "fels", 0, 16, 120 + i)


@riese("rubble_large", "burg tempel mine hoehle gruft", 3, 3, "Großer Schutthaufen", 30, brett=True, gewicht=1.6, niedrig=True)
def _(s):
    hoehe = lambda a, b: kuppe(a, b, -F, F, 22, 22, 17) + (feines(a, b, 5, 8) - 0.6) * 6 * (kuppe(a, b, -F, F, 22, 22, 1) > 0.1)
    s.gelaende(hoehe, -F - 22, -F + 22, F - 22, F + 22, 22, "geroell")
    for i in range(34):
        w, r = i * 2.4, 20 * math.sqrt((i + 0.5) / 34)
        x, y = -F + math.cos(w) * r, F + math.sin(w) * r
        h = float(max(hoehe(np.array([[x]]), np.array([[y]]))[0, 0], 0))
        g = 2.6 + (i * 7 % 5) * 0.6
        if i % 3:
            s.quader((x, y, h + 1), (g * 2, g * 1.5, g * 1.2), "mauer", s.zufall.uniform(-0.05, 0.12), drehung(i * 40, i * 17 % 40, i * 29 % 40))
        else:
            s.fels((x, y, h + 1), (g, g, g), "mauer", 0.03, 14, i)
    s.kette([(-1.9 * F, 0.6 * F, 6), (-0.6 * F, 1.9 * F, 19)], 1.9, 1.7, "holz")


@riese("columns_fallen", "tempel burg", 3, 4, "Umgestürzte Säulen", 56, beide=True, brett=True, gewicht=1.4)
def _(s):
    saeule(s, -2 * F, 3 * F, 44, bruch=True)
    saeule(s, -2 * F, 0.2 * F, 17, bruch=True)
    for x0, y0, x1, y1, n in ((-1.2, 0.1, -0.7, 2.6, 5), (0.0, 0.9, -0.2, 2.9, 4)):   # Trommeln in einer Reihe
        p, q = np.array([x0 * F, y0 * F, 5.0]), np.array([x1 * F, y1 * F, 5.0])
        w = math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
        l = np.linalg.norm(q - p) / n
        for i in range(n):
            R = drehung(w + s.zufall.uniform(-7, 7), 0, 90)
            s.walze(p + (q - p) * i / n + (s.zufall.uniform(-1, 1), 0, 0), 4.8, l - 1.2, "marmor", 0.03 * (i % 2), R)
    for i in range(12):
        s.fels((-s.zufall.uniform(0, 2.2) * F, s.zufall.uniform(0, 3) * F, 1.2), (2.6, 2.4, 2.2), "marmor", 0, 14, i)


# --- Winter -----------------------------------------------------------------------------------------------------------

_OHNE = ("pond", "lake", "pond_swamp", "reeds_large", "fountain", "linden_bench", "stalagmites_large", "rock_pillar", "cave_pool", "rubble_large", "columns_fallen",
         "thicket_giant")
for _name, _d in list(LISTE.items()):
    if _name not in VORHER and _d["klasse"] == "riese" and _name.removesuffix("_q") not in _OHNE:
        LISTE[_name + "_snow"] = dict(_d, titel=_d["titel"] + " im Schnee", schnee=True)
NAMEN = set(LISTE) - VORHER
