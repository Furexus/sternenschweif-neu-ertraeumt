#!/usr/bin/env python3
"""Eigene Pixelgrafiken der modernen Zauberdarstellung nach godot/assets/eigen/fight/spells/ (eigene Arbeit, im Repo).

Alle Bilder sind Pixel 1:1 im 640×360-Raster und werden im Spiel nie vergrößert, verkleinert oder gedreht: Größen und
Winkel sind eigene Einzelbilder, nebeneinander auf einem Streifen.

  eye.png       Adleraug: goldenes Auge, 6 Bilder (geschlossen … offen, zwei Stufen Glut), je 35 × 25
  reticle.png   Scharfes Auge: Zielscheibe, 5 Bilder von weit nach eng, je 57 × 57
  gold_bar.png  Große Gier: leuchtender Goldbarren über dem Kopf, 6 Bilder (Glanz wandert), je 19 × 15
  broom.png     Radau: Hexenbesen in 9 Winkeln vom Ausholen bis zum Schlag, je 64 × 64, Drehpunkt = Bildmitte
  weight.png    Plumbumbarum: Bleigewicht, 1 Bild, 17 × 17
  evil_eyes.png Böser Blick: Augenpaar, 4 Bilder (öffnet sich, glüht), je 31 × 15

Der Totenkopf des Horriphobus (horriphobus_skull.png, 2 Bilder zu 50 × 65) ist eine Grafik des Projekts und entsteht
nicht hier.

    python tools/zauber_grafik.py
"""
import math
import os

from PIL import Image

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(WURZEL, "godot", "assets", "eigen", "fight", "spells")

UMRISS = (46, 24, 8, 255)
GOLD = [(92, 52, 12, 255), (156, 98, 24, 255), (214, 154, 44, 255), (246, 204, 88, 255), (255, 238, 164, 255)]


def streifen(name, bilder):
    breite, hoehe = bilder[0].size
    ganz = Image.new("RGBA", (breite * len(bilder), hoehe), (0, 0, 0, 0))
    for i, bild in enumerate(bilder):
        ganz.paste(bild, (i * breite, 0))
    ganz.save(os.path.join(ZIEL, name))
    print(name, ganz.size)


def leer(breite, hoehe):
    return Image.new("RGBA", (breite, hoehe), (0, 0, 0, 0))


def umrandet(bild, farbe=UMRISS):
    """Ein Pixel dunkler Rand um alles Deckende."""
    aus = bild.copy()
    b, h = bild.size
    for y in range(h):
        for x in range(b):
            if bild.getpixel((x, y))[3]:
                continue
            if any(0 <= x + dx < b and 0 <= y + dy < h and bild.getpixel((x + dx, y + dy))[3] == 255
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                aus.putpixel((x, y), farbe)
    return aus


def auge(offen, glut):
    b, h = 35, 25
    bild = leer(b, h)
    mx, my = b // 2, h // 2
    halb = 13.0
    for y in range(h):
        for x in range(b):
            dx, dy = x - mx, y - my
            rand = max(0.0, 1.0 - (dx / halb) ** 2)
            oben, unten = -7.4 * offen * rand ** 0.8, 5.8 * offen * rand ** 0.8
            if abs(dx) > halb:
                continue
            if oben <= dy <= unten:
                r = math.hypot(dx, dy * 1.02)
                if r <= 5.6:
                    winkel = math.atan2(dy, dx)
                    strahl = 0.5 + 0.5 * math.sin(winkel * 11.0)
                    if abs(dx) <= (1.2 if abs(dy) < 3.4 else 0.4):
                        farbe = (24, 10, 4, 255)
                    elif r > 4.9:
                        farbe = (122, 58, 8, 255)
                    elif r > 3.2:
                        farbe = (236, 150, 26, 255) if strahl > 0.45 else (204, 108, 16, 255)
                    else:
                        farbe = (255, 220, 92, 255) if strahl > 0.3 else (250, 184, 44, 255)
                    if glut and farbe[0] > 150:
                        farbe = tuple(min(255, c + 34) for c in farbe[:3]) + (255,)
                else:
                    farbe = (255, 246, 214, 255) if dy > oben + 2.2 else (206, 178, 128, 255)
                    if abs(dx) > 9:
                        farbe = (226, 196, 146, 255)
                bild.putpixel((x, y), farbe)
    # Glanzlicht
    if offen > 0.7:
        for x, y in ((mx - 3, my - 3), (mx - 2, my - 3), (mx - 3, my - 2)):
            bild.putpixel((x, y), (255, 255, 255, 255))
    # Lider: goldener Strich oben (doppelt) und unten, Falkenstrich zur Schläfe
    for dx in range(-14, 15):
        rand = max(0.0, 1.0 - (dx / 14.0) ** 2)
        oben = my + round(-7.4 * offen * rand ** 0.8)
        unten = my + round(5.8 * offen * rand ** 0.8)
        for k, farbe in ((-1, GOLD[3]), (-2, GOLD[2])) if offen > 0.1 else ((0, GOLD[2]), (-1, GOLD[3])):
            if 0 <= oben + k < h:
                bild.putpixel((mx + dx, oben + k), farbe)
        if offen > 0.1:
            bild.putpixel((mx + dx, unten + 1), GOLD[2])
    for k in range(5):
        bild.putpixel((mx - 5 - k, min(h - 2, my + round(5.8 * offen) + 1 + k // 2)), GOLD[3 if k < 3 else 2])
    bild = umrandet(bild)
    # Schein: gerasterte Pixel um das Auge, dichter bei Glut
    if offen > 0.5:
        weit = 1.42 if glut else 1.22
        for y in range(h):
            for x in range(b):
                if bild.getpixel((x, y))[3]:
                    continue
                r = math.hypot((x - mx) / 14.0, (y - my) / 9.0)
                if r < weit:
                    staerke = (weit - r) / (weit - 0.8)
                    if (x + y) % 2 == 0 or staerke > 0.75:
                        bild.putpixel((x, y), (255, 206, 90, int(170 * max(0.0, min(1.0, staerke)))))
    return bild


def zielscheibe(radius):
    b = 57
    bild = leer(b, b)
    m = b // 2

    def ring(r, dick, luecke):
        for y in range(b):
            for x in range(b):
                dx, dy = x - m, y - m
                if abs(math.hypot(dx, dy) - r) > dick / 2.0:
                    continue
                if min(abs(dx), abs(dy)) <= luecke:
                    continue
                hell = -(dx + dy) / (r * 1.42)
                bild.putpixel((x, y), GOLD[max(1, min(4, round(2.6 + hell * 1.7)))])
    ring(radius, 2.0, 1.5)
    ring(radius * 0.5, 1.0, 1.0)
    for k in range(int(radius * 0.62), int(radius) + 5):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            hell = GOLD[4] if k < radius else GOLD[3]
            bild.putpixel((m + dx * k, m + dy * k), hell)
    # Skalenstriche zwischen den Balken (auf den engen Ringen kein Platz)
    for i in range(24 if radius >= 15 else 0):
        if i % 6 == 0:
            continue
        w = i * math.tau / 24
        for k in (radius - 2.2,) + ((radius - 3.2,) if i % 3 == 0 else ()):
            bild.putpixel((m + round(math.cos(w) * k), m + round(math.sin(w) * k)), GOLD[2])
    bild.putpixel((m, m), (255, 80, 40, 255))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        bild.putpixel((m + dx, m + dy), (190, 32, 16, 255))
    return umrandet(bild, (46, 24, 8, 190))


def barren(schritt):
    b, h = 19, 15
    bild = leer(b, h)
    # Oberseite (Trapez) und Vorderseite
    for y in range(3):
        for x in range(5 - y, 14 + y):
            bild.putpixel((x, 4 + y), GOLD[4] if y == 0 or x == 5 - y else GOLD[3])
    for y in range(5):
        links = 3 - (y + 1) // 2 + 0
        for x in range(links, 18 - links + 1 - 0):
            farbe = GOLD[2] if y < 3 else GOLD[1]
            if x == links:
                farbe = GOLD[3]
            if x >= 18 - links:
                farbe = GOLD[1]
            bild.putpixel((x, 7 + y), farbe)
    for x in range(7, 12):   # Prägung
        bild.putpixel((x, 9), GOLD[1])
        bild.putpixel((x, 10), GOLD[3])
    # Glanz wandert schräg darüber
    lage = -4 + schritt * 5
    for y in range(h):
        for k in range(2):
            x = lage + k + (h - y) // 2
            if 0 <= x < b and bild.getpixel((x, y))[3] == 255:
                bild.putpixel((x, y), (255, 255, 232, 255))
    bild = umrandet(bild)
    stern = {1: (4, 3), 3: (13, 2), 5: (16, 8)}.get(schritt)
    if stern:
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (0, 2), (0, -2)):
            x, y = stern[0] + dx, stern[1] + dy
            if 0 <= x < b and 0 <= y < h:
                bild.putpixel((x, y), (255, 255, 240, 255))
    for y in range(h):
        for x in range(b):
            if bild.getpixel((x, y))[3] == 0 and (x + y + schritt) % 2 == 0:
                r = math.hypot((x - 9) / 10.0, (y - 7.5) / 7.5)
                if r < 1.05:
                    bild.putpixel((x, y), (255, 214, 96, 110))
    return bild


def besen(grad):
    """Stiel vom Griff (Bildmitte) nach außen, am Ende der Reisig; `grad` 0 = waagerecht links, 90 = senkrecht hoch."""
    b = 64
    bild = leer(b, b)
    m = b // 2
    w = math.radians(grad)
    vor = (-math.cos(w), -math.sin(w))
    quer = (-vor[1], vor[0])
    for y in range(b):
        for x in range(b):
            dx, dy = x - m, y - m
            lang = dx * vor[0] + dy * vor[1]
            seite = dx * quer[0] + dy * quer[1]
            farbe = None
            if -8 <= lang <= 14 and abs(seite) <= 1.0:
                farbe = (176, 118, 58, 255) if seite < 0 else (124, 76, 34, 255)
                if int(lang) % 7 == 3:
                    farbe = (146, 94, 44, 255)
            if 13 < lang <= 29:
                k = (lang - 13) / 16.0
                breit = 2.0 + 5.2 * min(1.0, k * 1.5) - (1.4 * max(0.0, k - 0.8) / 0.2)
                if abs(seite) <= breit:
                    halm = math.floor(seite / max(0.35, k + 0.25) * 0.9)
                    zacke = (halm * 7) % 4
                    if lang <= 29 - zacke:
                        farbe = [(214, 168, 78, 255), (180, 130, 52, 255), (236, 196, 108, 255), (142, 96, 36, 255)][halm % 4]
                if 15 < lang <= 17.2 and abs(seite) <= breit:
                    farbe = (150, 34, 26, 255)   # Bindung
                elif 19.5 < lang <= 20.6 and abs(seite) <= breit:
                    farbe = (112, 24, 20, 255)
            if farbe:
                bild.putpixel((x, y), farbe)
    return umrandet(bild)


GEWICHT = [
    "......#####......",
    ".....#gGGgg#.....",
    ".....#g###g#.....",
    ".....#g#.#d#.....",
    "....##g###d##....",
    "...#GGGgggggd#...",
    "...#GggggggdD#...",
    "..#GGggggggddD#..",
    "..#Ggg#g##ggdD#..",
    "..#Ggg#g#.#gdD#..",
    ".#GGgg#g##ggddD#.",
    ".#Gggg#g#.#gddD#.",
    ".#Gggg#g##ggddD#.",
    "#GGgggggggggdddD#",
    "#GgggggggggddddD#",
    "#dddddddddDDDDDD#",
    ".###############.",
]


def gewicht():
    farben = {"#": (28, 30, 40, 255), "G": (212, 220, 236, 255), "g": (148, 156, 176, 255), "d": (104, 110, 130, 255),
              "D": (72, 76, 94, 255)}
    bild = leer(17, 17)
    for y, zeile in enumerate(GEWICHT):
        for x, zeichen in enumerate(zeile):
            if zeichen in farben:
                bild.putpixel((x, y), farben[zeichen])
    return bild


def boeser_blick(offen, glut):
    b, h = 31, 15
    bild = leer(b, h)
    for seite in (-1, 1):
        cx, cy = 15 + seite * 7, 8
        for y in range(h):
            for x in range(b):
                dx, dy = (x - cx) * seite, y - cy   # dx > 0: nach außen
                if abs(dx) > 5.5:
                    continue
                rand = max(0.0, 1.0 - (dx / 5.8) ** 2)
                # die Brauen fallen zur Nase hin ab
                oben = -4.0 * offen * rand - dx * 0.42 + 0.6
                unten = 2.9 * offen * rand - dx * 0.12
                if oben <= dy <= unten:
                    r = math.hypot(dx + 0.6, dy)
                    if abs(dx + 0.6) < 0.7 and abs(dy) < 2.6:
                        farbe = (24, 0, 36, 255)
                    elif r < 2.4:
                        farbe = (255, 236, 255, 255) if glut else (238, 180, 255, 255)
                    elif r < 3.8:
                        farbe = (208, 112, 255, 255) if glut else (180, 84, 240, 255)
                    else:
                        farbe = (128, 44, 188, 255)
                    bild.putpixel((x, y), farbe)
    bild = umrandet(bild, (30, 6, 46, 255))
    if glut:
        for y in range(h):
            for x in range(b):
                if bild.getpixel((x, y))[3] == 0 and (x + y) % 2 == 0:
                    r = min(math.hypot((x - 8) / 8.0, (y - 7) / 6.5), math.hypot((x - 22) / 8.0, (y - 7) / 6.5))
                    if r < 1.1:
                        bild.putpixel((x, y), (190, 96, 255, 120))
    return bild


def main():
    os.makedirs(ZIEL, exist_ok=True)
    streifen("eye.png", [auge(o, g) for o, g in ((0.0, False), (0.3, False), (0.65, False), (1.0, False), (1.0, True),
                                                 (0.96, True))])
    streifen("reticle.png", [zielscheibe(r) for r in (23.0, 19.0, 15.0, 12.0, 10.0)])
    streifen("gold_bar.png", [barren(i) for i in range(6)])
    streifen("broom.png", [besen(g) for g in (112, 100, 86, 70, 52, 34, 16, 0, -14)])
    streifen("weight.png", [gewicht()])
    streifen("evil_eyes.png", [boeser_blick(o, g) for o, g in ((0.3, False), (0.7, False), (1.0, False), (1.0, True))])


if __name__ == "__main__":
    main()
