#!/usr/bin/env python3
"""Eigene Pixelgrafiken des Optionsbildschirms (G9.3) im Holzstil der Popup-Fenster, nach
godot/assets/eigen/ui/options/ (eigene Arbeit, im Repo; Pixel 1:1 im 640×360-Raster).

  grabber.png, grabber_hover.png   Knopf der Schieberegler (7 × 11)
  toggle_on.png, toggle_off.png    Ein/Aus-Schalter (22 × 10): Holzschlitz, goldener Knopf, Lämpchen grün bzw. rot
  rule_dsa2.png, rule_modern.png   Regelschalter (22 × 10) ohne Lämpchen: Knopf links = DSA2, rechts = modern
  speaker_low.png, speaker_high.png  Lautsprecher leise/laut links und rechts der Lautstärke (9 × 7)
  play.png, play_hover.png         „Probe hören“ (7 × 7)
  arrow_down.png                   Pfeil der Auswahllisten (7 × 4)

    python tools/optionen_grafik.py
"""
import os

from PIL import Image

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(WURZEL, "godot", "assets", "eigen", "ui", "options")

FARBEN = {
    "#": (25, 12, 4, 255),       # Umriss
    "d": (60, 30, 12, 255),      # Holz dunkel
    "m": (110, 60, 25, 255),     # Holz
    "g": (230, 180, 80, 255),    # Gold
    "G": (255, 225, 140, 255),   # Gold hell
    "b": (160, 110, 40, 255),    # Gold dunkel
    "r": (170, 30, 20, 255),     # Lämpchen rot
    "R": (110, 15, 10, 255),
    "e": (90, 200, 70, 255),     # Lämpchen grün
    "E": (40, 120, 30, 255),
}

KNOPF = [
    ".#####.",
    "#GGGGg#",
    "#Ggggb#",
    "#Ggggb#",
    "#Gg#gb#",
    "#Gg#gb#",
    "#Gg#gb#",
    "#Ggggb#",
    "#Ggggb#",
    "#gbbbb#",
    ".#####.",
]

SCHALTER_AN = [
    ".####################.",
    "#dddddddddddd#GGGGGg##",
    "#d#EE#ddddddd#Ggggggb#",
    "#d#ee#ddddddd#Gggggbb#",
    "#d#ee#ddddddd#Ggggggb#",
    "#d#EE#ddddddd#Gggggbb#",
    "#dddddddddddd#Ggggggb#",
    "#dddddddddddd#gbbbbbb#",
    "#mmmmmmmmmmmm#########",
    ".####################.",
]

SCHALTER_AUS = [
    ".####################.",
    "##GGGGGg#dddddddddddd#",
    "#Ggggggb#ddddddd#RR#d#",
    "#Gggggbb#ddddddd#rr#d#",
    "#Ggggggb#ddddddd#rr#d#",
    "#Gggggbb#ddddddd#RR#d#",
    "#Ggggggb#dddddddddddd#",
    "#gbbbbbb#dddddddddddd#",
    "#########mmmmmmmmmmmm#",
    ".####################.",
]

# Regelschalter (Startbildschirm, Optionen): neutral ohne Lämpchen – Knopf links = DSA2, rechts = modern
REGEL_LINKS = [
    ".####################.",
    "##GGGGGg#dddddddddddd#",
    "#Ggggggb#dddddddddddd#",
    "#Gggggbb#dddddddddddd#",
    "#Ggggggb#dddddddddddd#",
    "#Gggggbb#dddddddddddd#",
    "#Ggggggb#dddddddddddd#",
    "#gbbbbbb#dddddddddddd#",
    "#########mmmmmmmmmmmm#",
    ".####################.",
]

REGEL_RECHTS = [
    ".####################.",
    "#dddddddddddd#GGGGGg##",
    "#dddddddddddd#Ggggggb#",
    "#dddddddddddd#Gggggbb#",
    "#dddddddddddd#Ggggggb#",
    "#dddddddddddd#Gggggbb#",
    "#dddddddddddd#Ggggggb#",
    "#dddddddddddd#gbbbbbb#",
    "#mmmmmmmmmmmm#########",
    ".####################.",
]

LEISE = [
    ".........",
    "...g.....",
    "..gg.....",
    "gggg.g...",
    "..gg.....",
    "...g.....",
    ".........",
]

LAUT = [
    "...g...g.",
    "..gg.g..g",
    "gggg..g.g",
    "gggg..g.g",
    "gggg..g.g",
    "..gg.g..g",
    "...g...g.",
]

PFEIL = [
    "g......",
    "ggg....",
    "ggggg..",
    "ggggggg",
    "ggggg..",
    "ggg....",
    "g......",
]

RUNTER = [
    "ggggggg",
    ".ggggg.",
    "..ggg..",
    "...g...",
]


def bild(zeilen, ersetzen=None):
    farben = dict(FARBEN)
    farben.update(ersetzen or {})
    b = Image.new("RGBA", (len(zeilen[0]), len(zeilen)), (0, 0, 0, 0))
    for y, zeile in enumerate(zeilen):
        for x, z in enumerate(zeile):
            if z in farben:
                b.putpixel((x, y), farben[z])
    return b


def main():
    os.makedirs(ZIEL, exist_ok=True)
    hell = {"g": FARBEN["G"], "b": FARBEN["g"]}
    bilder = {
        "grabber.png": bild(KNOPF),
        "grabber_hover.png": bild(KNOPF, hell),
        "toggle_on.png": bild(SCHALTER_AN),
        "toggle_off.png": bild(SCHALTER_AUS),
        "rule_dsa2.png": bild(REGEL_LINKS),
        "rule_modern.png": bild(REGEL_RECHTS),
        "speaker_low.png": bild(LEISE),
        "speaker_high.png": bild(LAUT),
        "play.png": bild(PFEIL),
        "play_hover.png": bild(PFEIL, {"g": FARBEN["G"]}),
        "arrow_down.png": bild(RUNTER),
    }
    for name, b in bilder.items():
        b.save(os.path.join(ZIEL, name))
    print("geschrieben: %d Bilder nach %s" % (len(bilder), os.path.relpath(ZIEL, WURZEL)))


if __name__ == "__main__":
    main()
