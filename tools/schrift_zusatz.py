#!/usr/bin/env python3
"""schrift_zusatz.py - eigene Zeichen der Pixelschriften FONT.NVF und FONT2.NVF (G17.7, docs/formate/KAMPF_UI.md 4).

Das Original kennt nur ASCII-Buchstaben, Ziffern, Umlaute, ß und wenige Satzzeichen. Für Übersetzungen, die
Pseudolokalisierung und Zeichen wie „…“ oder „→“ in den eigenen Texten ergänzt der Port:

- **Akzentbuchstaben** (Latin-1, Latin Extended-A und einige weitere): Grundbuchstabe aus der Schrift plus ein eigenes
  Zeichen darüber bzw. darunter, zerlegt nach `unicodedata` (z. B. „é“ = „e“ + U+0301). Bei Großbuchstaben sitzt das
  Zeichen wie beim Original-„Ä“ direkt auf dem Buchstaben und darf eine Zeile über die Zeichenhöhe ragen; bei
  Kleinbuchstaben bleibt eine Zeile Abstand, wenn Platz ist. „i“ und „j“ verlieren dabei ihren Punkt.
- **Zusammengesetzte Zeichen** („Æ“ = „A“ und „E“ nebeneinander, „…“ = drei Punkte).
- **Eigene Zeichnungen** im Stil des Originals (Pfeile, ©, «», ¿, ¡, durchgestrichene Buchstaben …).
- **Kombinierende Zeichen** (U+0300–U+036F, z. B. aus Godots eingebauter Pseudolokalisierung) ohne Breite.

Alles hier sind eigene Pixel, keine Originaldaten. Glyphen werden als Zeilen aus '.' (leer), '#' (Schrift) und 'o'
(Schatten, nur FONT2) beschrieben; `tools/ui_godot.py` baut daraus die BMFont-Atlanten.
"""

import unicodedata

# --- Zeichen über bzw. unter dem Buchstaben ------------------------------------------------------------------------
# je kombinierendem Zeichen: (Muster FONT, Muster FONT2, unten?). Ein Muster ist eine Liste von Zeilen ('#' = Pixel),
# es wird über der Mitte des Buchstabenkopfs ausgerichtet. FONT2 bekommt den Schatten wie das Original rechts daneben.
AKZENTE = {
    "̀": ([("#."), (".#")], ["##..", ".##."], False),           # Gravis
    "́": ([(".#"), ("#.")], ["..##", ".##."], False),           # Akut
    "̂": ([".#.", "#.#"], [".##.", "#..#"], False),             # Zirkumflex
    "̃": ([".#.#", "#.#."], [".#.#", "#.#."], False),           # Tilde
    "̄": (["###"], ["####"], False),                             # Makron
    "̆": (["#..#", ".##."], ["#..#", ".##."], False),           # Breve
    "̇": (["#"], ["##"], False),                                 # Punkt
    "̈": (["#...#"], ["##.##"], False),                          # Trema (wie Ä, ä im Original)
    "̊": (["##", "##"], [".##.", "#..#", ".##."], False),       # Ring
    "̋": (["#.#", "#.#"], [".#.#", "#.#."], False),             # Doppelakut
    "̌": (["#.#", ".#."], ["#..#", ".##."], False),             # Hatschek
    "̣": (["#"], ["##"], True),                                  # Punkt darunter
    "̦": (["#"], ["#", "#"], True),                              # Komma darunter
    "̧": (["#"], [".#", "##"], True),                            # Cedille
    "̨": (["#"], ["#.", ".#"], True),                            # Ogonek (rechts unten)
}
OGONEK = "̨"

# Zeichen aus zwei oder mehr Glyphen nebeneinander (Abstand wie im Text)
VERBUNDEN = {
    "Æ": "AE", "æ": "ae", "Œ": "OE", "œ": "oe", "Ĳ": "IJ", "ĳ": "ij", "ŉ": "'n", "Ŀ": "L.", "ŀ": "l.",
    "…": "...", "‰": "%o", "№": "No", "™": "TM",
}
VERBUNDEN2 = dict(VERBUNDEN, **{"→": "->", "←": "<-", "©": "(c)", "®": "(R)", "«": "<<", "»": ">>",
                               "‹": "<", "›": ">", "Ŀ": "L.", "ŀ": "l."})

# Zeichen, die auf eine vorhandene Glyphe zeigen
GLEICH = {
    " ": " ", " ": " ", " ": " ", " ": " ",
    "‐": "-", "‑": "-", "‒": "-", "−": "-", "­": "-",
    "‘": "'", "’": "'", "‛": "'", "´": "'", "`": "'", "′": "'", "‚": ",",
    "”": "“", "‟": "“", "″": "“",
    "ĸ": "k", "ſ": "f", "ı": "i", "ȷ": "j",
}
GLEICH2 = dict(GLEICH, **{"Ŋ": "N", "ŋ": "n", "Þ": "P", "þ": "p", "Ð": "D", "ð": "d", "Đ": "D", "đ": "d",
                          "Ħ": "H", "ħ": "h", "Ŧ": "T", "ŧ": "t", "Ł": "L", "ł": "l", "Ø": "O", "ø": "o",
                          "·": ".", "•": ".", "¡": "!", "¿": "?", "−": "-", "÷": ":", "°": "o",
                          "¹": "1", "²": "2", "³": "3", "µ": "u", "ª": "a", "º": "o",
                          "”": '"', "“": '"', "„": '"', "‟": '"', "″": '"'})

# Eigene Zeichnungen für FONT (8 Zeilen, Großbuchstaben in Zeile 1–6, Kleinbuchstaben 2–6, Unterlänge 7)
EIGENE = {
    "Ø": [".....", ".####", "#..##", "#.#.#", "#.#.#", "##..#", "####.", "....."],
    "ø": [".....", ".....", ".####", "#..##", "#.#.#", "##..#", "####.", "....."],
    "Ł": ["....", "#...", "#...", "#.#.", "##..", "#...", "####", "...."],
    "ł": ["...", "##.", ".#.", ".##", "##.", ".#.", "###", "..."],
    "Đ": ["......", ".####.", ".#...#", "####.#", ".#...#", ".#...#", ".####.", "......"],
    "Ð": ["......", ".####.", ".#...#", "####.#", ".#...#", ".#...#", ".####.", "......"],
    "đ": [".....", "...##", ".####", "#...#", "#...#", "#...#", ".####", "....."],
    "ð": [".....", ".##..", "..##.", ".####", "#...#", "#...#", ".###.", "....."],
    "Ħ": [".....", "#...#", "#####", "#...#", "#####", "#...#", "#...#", "....."],
    "ħ": [".....", "#....", "###..", "####.", "#...#", "#...#", "#...#", "....."],
    "Ŧ": [".....", "#####", "..#..", ".###.", "..#..", "..#..", "..#..", "....."],
    "ŧ": ["...", ".#.", "###", ".#.", "###", ".#.", "..#", "..."],
    "Þ": [".....", "#....", "####.", "#...#", "####.", "#....", "#....", "....."],
    "þ": [".....", "#....", "####.", "#...#", "#...#", "#...#", "####.", "#...."],
    "Ŋ": [".....", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "..##."],
    "ŋ": [".....", ".....", "####.", "#...#", "#...#", "#...#", "#...#", "..##."],
    "→": [".....", "..#..", "...#.", "#####", "...#.", "..#..", ".....", "....."],
    "←": [".....", "..#..", ".#...", "#####", ".#...", "..#..", ".....", "....."],
    "↑": [".....", "..#..", ".###.", "#.#.#", "..#..", "..#..", "..#..", "....."],
    "↓": [".....", "..#..", "..#..", "..#..", "#.#.#", ".###.", "..#..", "....."],
    "©": ["......", ".####.", "#.##.#", "##...#", "##...#", "#.##.#", ".####.", "......"],
    "®": ["......", ".####.", "##..##", "#.#..#", "##.#.#", "#.#..#", ".####.", "......"],
    "«": ["....", "....", "....", ".#.#", "#.#.", ".#.#", "....", "...."],
    "»": ["....", "....", "....", "#.#.", ".#.#", "#.#.", "....", "...."],
    "‹": ["..", "..", "..", ".#", "#.", ".#", "..", ".."],
    "›": ["..", "..", "..", "#.", ".#", "#.", "..", ".."],
    "¡": [".", "#", ".", "#", "#", "#", "#", "."],
    "¿": ["....", ".#..", "....", ".#..", "#...", "#..#", ".##.", "...."],
    "°": ["...", ".#.", "#.#", ".#.", "...", "...", "...", "..."],
    "·": [".", ".", ".", "#", ".", ".", ".", "."],
    "•": ["..", "..", "..", "##", "##", "..", "..", ".."],
    "€": [".....", "..###", ".#...", "####.", "####.", ".#...", "..###", "....."],
    "£": [".....", "..##.", ".#..#", ".#...", "###..", ".#...", "#####", "....."],
    "¥": [".....", "#...#", ".#.#.", "#####", "..#..", "#####", "..#..", "....."],
    "¢": [".....", "..#..", ".####", "#.#..", "#.#..", ".####", "..#..", "....."],
    "§": ["....", ".###", "#...", ".##.", "#..#", ".##.", "...#", "###."],
    "¶": [".....", ".####", "###.#", "###.#", ".##.#", "..#.#", "..#.#", "....."],
    "±": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "#####", "....."],
    "÷": [".....", "..#..", ".....", "#####", ".....", "..#..", ".....", "....."],
    "µ": [".....", ".....", "#...#", "#...#", "#...#", "#...#", "####.", "#...."],
    "¹": [".#.", "##.", ".#.", "###", "...", "...", "...", "..."],
    "²": ["##.", "..#", ".#.", "###", "...", "...", "...", "..."],
    "³": ["##.", ".##", "..#", "##.", "...", "...", "...", "..."],
    "ª": ["###", "..#", "###", "###", "...", "...", "...", "..."],
    "º": [".#.", "#.#", ".#.", "###", "...", "...", "...", "..."],
    "¬": [".....", ".....", ".....", "#####", "....#", ".....", ".....", "....."],
    "¦": [".", "#", "#", "#", ".", "#", "#", "#"],
    "¨": ["#.#", "...", "...", "...", "...", "...", "...", "..."],
    "¯": ["###", "...", "...", "...", "...", "...", "...", "..."],
    "¸": ["..", "..", "..", "..", "..", "..", "..", ".#"],
}

# Weitere Buchstaben aus anderen Blöcken, die sich zerlegen lassen (Godots Pseudolokalisierung, Vietnamesisch …)
WEITERE = "ḂḃḄḅḊḋḌḍḞḟḢḣḤḥḰḱḲḳḶḷḾḿṀṁṂṃṄṅṆṇṔṕṖṗṘṙṚṛṠṡṢṣṪṫṬṭṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẞǴǵǰǸǹ" \
          "ǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǦǧǨǩǪǫǬǭȘșȚț"


def _zerlegen(zeichen):
    """'é' -> ('e', ['́']); mehrstufig ('ǖ' -> 'u', Trema, Makron). None, wenn es nicht geht."""
    marken = []
    while True:
        teile = unicodedata.decomposition(zeichen).split()
        if len(teile) != 2 or teile[0].startswith("<"):
            break
        zeichen, marke = chr(int(teile[0], 16)), chr(int(teile[1], 16))
        marken.insert(0, marke)
    return (zeichen, marken) if marken else None


def kandidaten():
    """Alle Zeichen, die der Port über das Original hinaus anbietet (Reihenfolge fest)"""
    out = [chr(c) for c in range(0xA0, 0x180)] + list(WEITERE) + list(EIGENE) + list(VERBUNDEN2) + list(GLEICH2)
    out += ["←", "→", "↑", "↓", "€", "™", "‰", "№", "…"]
    return list(dict.fromkeys(out))


def zeichensatz(original):
    """Zeichen, die FONT.NVF im Port darstellt (für Prüfungen ohne Originaldaten): `original` = die Zeichenfolge der
    Schrift samt Zuordnungen (`ZEICHEN` + `ZUSATZ` + eigene ASCII-Glyphen aus ui_godot.py)"""
    vorhanden = set(original)
    out = set(vorhanden)
    for z in kandidaten():
        if z in EIGENE or z in GLEICH or z in VERBUNDEN:
            out.add(z)
            continue
        zerlegt = _zerlegen(z)
        if zerlegt and zerlegt[0] in vorhanden | {"ı", "ȷ"} and all(m in AKZENTE for m in zerlegt[1]):
            out.add(z)
    out |= {chr(c) for c in range(0x300, 0x370)}
    return out


# --- Bauen ----------------------------------------------------------------------------------------------------------

class Glyphe:
    """Zeilen aus '.', '#', 'o' und die Lage der obersten Zeile zur Zeichenoberkante (negativ = ragt darüber)"""

    def __init__(self, zeilen, oben=0):
        self.zeilen = [list(z) for z in zeilen]
        self.oben = oben

    @property
    def breite(self):
        return len(self.zeilen[0]) if self.zeilen else 0

    def text(self):
        return ["".join(z) for z in self.zeilen]

    def zeilen_mit_pixeln(self):
        return [y for y, z in enumerate(self.zeilen) if "#" in z]

    def pixel(self, x, y):
        """Pixel in Zeichenkoordinaten (y = 0 ist die Oberkante der Schrift)"""
        y -= self.oben
        if 0 <= y < len(self.zeilen) and 0 <= x < self.breite:
            return self.zeilen[y][x]
        return "."

    def setzen(self, x, y, wert):
        while y < self.oben:
            self.zeilen.insert(0, ["."] * self.breite)
            self.oben -= 1
        while y - self.oben >= len(self.zeilen):
            self.zeilen.append(["."] * self.breite)
        while x >= self.breite:
            for z in self.zeilen:
                z.append(".")
        if 0 <= x:
            self.zeilen[y - self.oben][x] = wert


def ohne_punkt(g):
    """„i“/„j“ ohne den Punkt (alles über der ersten Leerzeile unter dem Punkt)"""
    reihen = g.zeilen_mit_pixeln()
    if not reihen:
        return g
    erste = reihen[0]
    leer = next((y for y in range(erste, len(g.zeilen)) if "#" not in g.zeilen[y]), None)
    if leer is None or not any("#" in z for z in g.zeilen[leer:]):
        return g
    neu = Glyphe(g.text(), g.oben)
    for y in range(0, leer):
        neu.zeilen[y] = ["." if c in "#o" else c for c in neu.zeilen[y]]
    return neu


def akzent(grund, marke, muster, schatten):
    """Grundglyphe plus Zeichen `marke` (Muster) darüber bzw. darunter; neue Glyphe"""
    g = Glyphe(grund.text(), grund.oben)
    reihen = [y + g.oben for y in g.zeilen_mit_pixeln()]
    oberste, unterste = reihen[0], reihen[-1]
    zeilen = [list(z) for z in muster]
    hoehe, breite = len(zeilen), len(zeilen[0])
    unten = AKZENTE[marke][2]
    # Ausrichtung: Mitte der Pixel in den obersten (bzw. untersten) drei Zeilen des Buchstabens
    bereich = range(unterste - 2, unterste + 1) if unten else range(oberste, oberste + 3)
    xs = [x for y in bereich for x in range(g.breite) if g.pixel(x, y) == "#"]
    if marke == OGONEK:
        x0 = max(xs) - breite + 1
    else:
        mitte = (min(xs) + max(xs)) / 2
        x0 = int(round(mitte - (breite - 1) / 2))
    x0 = max(0, x0)
    if unten:
        y0 = unterste + 1
    else:
        abstand = 1 if oberste - hoehe - 1 >= 0 else 0
        y0 = oberste - abstand - hoehe
    for dy, zeile in enumerate(zeilen):
        for dx, c in enumerate(zeile):
            if c == "#":
                g.setzen(x0 + dx, y0 + dy, "#")
    if schatten:
        for dy, zeile in enumerate(zeilen):
            for dx, c in enumerate(zeile):
                if c == "#" and g.pixel(x0 + dx + 1, y0 + dy) == ".":
                    g.setzen(x0 + dx + 1, y0 + dy, "o")
    return g


def verbinden(glyphen, abstand):
    """Glyphen nebeneinander zu einer"""
    oben = min(g.oben for g in glyphen)
    unten = max(g.oben + len(g.zeilen) for g in glyphen)
    breite = sum(g.breite for g in glyphen) + abstand * (len(glyphen) - 1)
    neu = Glyphe(["." * breite] * (unten - oben), oben)
    x = 0
    for g in glyphen:
        for y in range(len(g.zeilen)):
            for px in range(g.breite):
                if g.zeilen[y][px] != ".":
                    neu.zeilen[y + g.oben - oben][x + px] = g.zeilen[y][px]
        x += g.breite + abstand
    return neu


def ergaenzen(glyphen, zweite, abstand=1, schatten=None, muster=None):
    """Fehlende Zeichen zu `glyphen` ({Zeichen: Glyphe} der Schrift) hinzufügen; `zweite` = FONT2 bzw. eine andere
    Schrift als FONT (keine eigenen Zeichnungen, Ersatz aus vorhandenen Glyphen). `schatten` (Vorgabe: `zweite`) und
    `muster` (0 = Akzentmuster von FONT, 1 = von FONT2; Vorgabe nach `zweite`) für weitere Pixelschriften wie
    CelticTime (tools/schrift_celtic.py). Gibt {Zeichen: Glyphe} der neuen Zeichen zurück (ohne die nur zugeordneten)
    und {Zeichen: vorhandenes Zeichen} für die Zuordnungen."""
    schatten = zweite if schatten is None else schatten
    muster = (1 if zweite else 0) if muster is None else muster
    neu, gleich = {}, {}
    vorhanden = dict(glyphen)
    for z, ziel in (GLEICH2 if zweite else GLEICH).items():
        if z not in vorhanden and ziel in vorhanden:
            gleich[z] = ziel
    if not zweite:
        for z, zeilen in EIGENE.items():
            if z not in vorhanden:
                neu[z] = vorhanden[z] = Glyphe(zeilen)
    for z, teile in (VERBUNDEN2 if zweite else VERBUNDEN).items():
        if z not in vorhanden and all(t in vorhanden for t in teile):
            neu[z] = vorhanden[z] = verbinden([vorhanden[t] for t in teile], abstand)
    for z in kandidaten():
        if z in vorhanden or z in gleich:
            continue
        zerlegt = _zerlegen(z)
        if not zerlegt:
            continue
        grund, marken = zerlegt
        if grund in "ij" or grund in "ıȷ":
            basis = vorhanden.get({"ı": "i", "ȷ": "j"}.get(grund, grund))
            basis = ohne_punkt(basis) if basis is not None and any(not AKZENTE.get(m, (0, 0, True))[2] for m in marken) else basis
        else:
            basis = vorhanden.get(grund)
        if basis is None or not all(m in AKZENTE for m in marken):
            continue
        g = basis
        for m in marken:
            g = akzent(g, m, AKZENTE[m][muster], schatten)
        neu[z] = vorhanden[z] = g
    # kombinierende Zeichen: ohne Breite, nichts zu sehen
    for c in range(0x300, 0x370):
        if chr(c) not in vorhanden:
            neu[chr(c)] = Glyphe([""])
    return neu, gleich
