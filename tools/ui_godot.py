#!/usr/bin/env python3
"""ui_godot.py - Schrift, Popup-Fenster und Menütexte des Originals für Godot (docs/formate/KAMPF_UI.md).

Schreibt nach godot/assets/nlt/ui/ (nicht im Repo, Originaldaten):

  fonts/font_nvf.png + font_nvf.fnt   FONT.NVF als BMFont (Godot importiert .fnt direkt). Glyphen weiß
                                      auf durchsichtig, damit die Schriftfarbe im Theme wirkt.
  fonts/font2_nvf.png + .fnt          FONT2.NVF, die verzierte 15-px-Schrift (Index 1 weiß, Schatten
                                      Index 2 schwarz)
  popup/popup_frame.png               Popup-Rahmen aus POPUP.NVF als 9-Patch (Ränder 32/32/16/12, Mitte 64 × 32)
  popup/option_icon.png               Kästchen vor einem Menüpunkt (POPUP.NVF 13)
  popup/option_icon_hover.png         dasselbe unter der Maus (POPUP.NVF 12, grün)
  popup/scroll_*.png                  Scrollbalken: Pfeile (POPUP.NVF 15–18), Block (14)
  popup/ok_button*.png                OK-Knopf (POPUP.NVF 19 normal, 20 gedrückt)

Die Texte (LTX, TLK) exportiert tools/texte_godot.py.

  python tools/ui_godot.py
"""

import os

from PIL import Image

import schrift_zusatz

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

NVF = os.path.join(REPO, "extracted", "STAR", "NVF")
UI = os.path.join(REPO, "godot", "assets", "nlt", "ui")

# Zeichenfolge der Glyphen in FONT.NVF (wie im Original; CP437):
# Glyphe i zeigt Zeichen ZEICHEN[i]. '<' und '>' zeichnet das Spiel als „ und “ (nltext.SPECIAL),
# '[' und ']' als Sondersymbole.
ZEICHEN = (" ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ1234567890abcdefghijklmnopqrstuvwxyzäöüß"
           "()!?:„“/_,.'-[];&")
ZUSATZ = {'"': "“", "<": "„", ">": "“",       # weitere Zeichen, die auf eine vorhandene Glyphe zeigen
          "–": "-", "—": "-", "×": "x"}
# FONT2.NVF hat dieselbe Folge, nur mit echten „<“ „>“, einem „\“ nach dem Punkt und „"“ am Ende
# (Bilder geprüft 30.10.2026).
ZEICHEN2 = (" ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ1234567890abcdefghijklmnopqrstuvwxyzäöüß"
            "()!?:<>/_,.\\'-[];&\"")
ZUSATZ2 = {"„": '"', "“": '"', "–": "-", "—": "-", "×": "x"}
ABSTAND = 1                                    # Vorschub = Glyphenbreite + 1
# Eigene Glyphen für Zeichen, die FONT.NVF fehlen (Würfelfenster: „+4“, „= 13“; Hilfetexte der
# Debug-Konsole), im Stil der Originalzeichen (Großbuchstaben in Zeile 1-6, Unterlänge Zeile 7).
# „[“ und „]“ sind in FONT.NVF die beiden Hälften eines Dolchs, den kein Text benutzt; sie werden
# durch echte Klammern ersetzt. Keine Originaldaten.
EIGENE_GLYPHEN = {
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", ".....", "....."],
    "=": ["....", "....", "####", "....", "####", "....", "....", "...."],
    "[": ["...", "##.", "#..", "#..", "#..", "#..", "##.", "..."],
    "]": ["..", "##", ".#", ".#", ".#", ".#", "##", ".."],
    "|": [".", "#", "#", "#", "#", "#", "#", "#"],
    "%": [".....", "##..#", "##.#.", "..#..", ".#.##", "#..##", ".....", "....."],
    "*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", ".....", "....."],
    "~": [".....", ".....", ".##.#", "#.##.", ".....", ".....", ".....", "....."],
    "^": ["..#..", ".#.#.", "#...#", ".....", ".....", ".....", ".....", "....."],
    "$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#..", "....."],
    "{": ["...", "..#", ".#.", "#..", ".#.", ".#.", "..#", "..."],
    "}": ["...", "#..", ".#.", "..#", ".#.", ".#.", "#..", "..."],
    "\\": [".....", "#....", ".#...", "..#..", "...#.", "....#", ".....", "....."],
    "#": [".....", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".....", "....."],
    "@": [".....", ".###.", "#..##", "#.#.#", "#..##", "#....", ".###.", "....."],
}


def _glyphe(bild, farben):
    """NVF-Bild (Palettenindex) als Glyphe aus Zeilen ('#' Schrift, 'o' Schatten)"""
    return schrift_zusatz.Glyphe(["".join(farben.get(bild.getpixel((x, y)), ".") for x in range(bild.width))
                                  for y in range(bild.height)])


def _bmfont(name, face, glyphen, zuordnung, hoehe, farben):
    """BMFont-Atlas: `glyphen` = [(Zeichen oder None, Glyphe)], `zuordnung` = {Zeichen: Nummer in glyphen}. Glyphen,
    die über die Zeichenhöhe ragen (Akzente auf Großbuchstaben), bekommen einen negativen yoffset."""
    atlas_hoehe = max(len(g.zeilen) for _, g in glyphen)
    breite = sum(max(g.breite, 1) + 1 for _, g in glyphen)
    bild = Image.new("RGBA", (breite, atlas_hoehe), (0, 0, 0, 0))
    lage, x = [], 0
    for _, g in glyphen:
        for py, zeile in enumerate(g.zeilen):
            for px, c in enumerate(zeile):
                if c in farben:
                    bild.putpixel((x + px, py), farben[c])
        lage.append((x, g))
        x += max(g.breite, 1) + 1
    ziel = os.path.join(UI, "fonts")
    os.makedirs(ziel, exist_ok=True)
    bild.save(os.path.join(ziel, name + ".png"))
    zeilen = [f'info face="{face}" size={hoehe} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 '
              f'padding=0,0,0,0 spacing=1,1',
              f"common lineHeight={hoehe} base={hoehe - 1} scaleW={breite} scaleH={atlas_hoehe} pages=1 packed=0",
              f'page id=0 file="{name}.png"',
              f"chars count={len(zuordnung)}"]
    for code, i in sorted((ord(c), i) for c, i in zuordnung.items()):
        gx, g = lage[i]
        vorschub = g.breite + ABSTAND if g.breite else 0
        zeilen.append(f"char id={code} x={gx} y=0 width={g.breite} height={len(g.zeilen)} xoffset=0 "
                      f"yoffset={g.oben} xadvance={vorschub} page=0 chnl=15")
    with open(os.path.join(ziel, name + ".fnt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen) + "\n")
    return len(zuordnung)


def _schrift_bauen(name, face, datei, folge, zusatz, eigene, farben_nvf, zweite):
    """Originalglyphen (Folge `folge`), eigene ASCII-Glyphen, Zuordnungen und die Ergänzungen aus schrift_zusatz"""
    glyphen = [(c, _glyphe(Image.open(os.path.join(NVF, datei, f"{i:03d}.png")), farben_nvf))
               for i, c in enumerate(folge)]
    hoehe = max(len(g.zeilen) for _, g in glyphen)
    for c, zeilen in eigene.items():
        glyphen.append((c, schrift_zusatz.Glyphe(zeilen)))
    zuordnung = {}
    for i, (c, _) in enumerate(glyphen):
        zuordnung[c] = i                      # eigene ASCII-Glyphen ersetzen gleichnamige Originalglyphen ([ ])
    for c, z in zusatz.items():
        zuordnung.setdefault(c, zuordnung[z])
    vorhanden = {c: glyphen[i][1] for c, i in zuordnung.items()}
    neu, gleich = schrift_zusatz.ergaenzen(vorhanden, zweite, ABSTAND)
    for c, g in neu.items():
        glyphen.append((c, g))
        zuordnung[c] = len(glyphen) - 1
    for c, z in gleich.items():
        zuordnung.setdefault(c, zuordnung[z])
    farben = {"#": (255, 255, 255, 255), "o": (0, 0, 0, 255)}
    return _bmfont(name, face, glyphen, zuordnung, hoehe, farben)


def schrift():
    return _schrift_bauen("font_nvf", "Sternenschweif", "FONT.NVF", ZEICHEN, ZUSATZ, EIGENE_GLYPHEN, {1: "#"}, False)


def schrift2():
    return _schrift_bauen("font2_nvf", "Sternenschweif Zier", "FONT2.NVF", ZEICHEN2, ZUSATZ2, {}, {1: "#", 2: "o"},
                          True)


def popup():
    def teil(nr):
        return Image.open(os.path.join(NVF, "POPUP.NVF", f"{nr:03d}.png")).convert("RGBA")
    # Das Spiel setzt Fenster aus 32 px breiten Stücken zusammen: oben 0 | 1/2 … | 3 (16 hoch),
    # Mitte 8 | 10/11 … | 9 (32 hoch), unten 4 | 5/6 … | 7 (12 hoch). Index 0 ist durchsichtig
    # (die Zierecken ragen über den Rand). Die Mittelstücke wechseln von links her ab (1, 2, 1, …),
    # deshalb ist die Mitte des 9-Patch zwei Stücke breit; Godot kachelt sie von links.
    rahmen = Image.new("RGBA", (128, 60), (0, 0, 0, 0))
    for y, nummern in ((0, (0, 1, 2, 3)), (16, (8, 10, 11, 9)), (48, (4, 5, 6, 7))):
        for spalte, nr in enumerate(nummern):
            rahmen.alpha_composite(teil(nr), (32 * spalte, y))
    ziel = os.path.join(UI, "popup")
    os.makedirs(ziel, exist_ok=True)
    rahmen.save(os.path.join(ziel, "popup_frame.png"))
    teil(13).save(os.path.join(ziel, "option_icon.png"))
    teil(12).save(os.path.join(ziel, "option_icon_hover.png"))
    # Scrollbalken der Auswahlfenster (D_SELECT): Pfeile hoch/runter, gedrückt dunkler, und das
    # gerahmte Feld 14, das der Port als ziehbaren Block streckt (9-Patch)
    for nr, name in ((14, "scroll_grabber"), (15, "scroll_up"), (16, "scroll_down"),
                     (17, "scroll_up_pressed"), (18, "scroll_down_pressed"),
                     (19, "ok_button"), (20, "ok_button_pressed")):
        teil(nr).save(os.path.join(ziel, name + ".png"))


def main():
    n1, n2 = schrift(), schrift2()
    popup()
    print(f"geschrieben: {os.path.relpath(UI, REPO)}/fonts ({n1} bzw. {n2} Zeichen), /popup")


if __name__ == "__main__":
    main()
