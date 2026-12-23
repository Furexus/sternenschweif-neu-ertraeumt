#!/usr/bin/env python3
"""zwischensequenzen_godot.py - die Zwischensequenzen der DSA-Ereignisse nach Godot (godot/assets/nlt/cutscenes/)

Vier Szenen laufen im Original über ein eigenes Szenensystem statt über das Ereignisfenster (
docs/regeln/ZWISCHENSEQUENZEN.md):

  kvirasim_elsurion, kvirasim_alatzer  K1 Ankunft in Kvirasim: Rahmen ADFRAME.AIF, BOB ELSUR1/2
                                       bzw. ALATZ1/2 bei (56,21), Zeilen für Elsurion (SEQUENCE 0-8, SPEECH
                                       201-209) und den Alatzer (SEQUENCE 10-17, SPEECH 210-217)
  gashok_lynch_mob                     G17 Lynchmob: Rahmen FRAME.AIF, GASBACK.NVF + GASHOK*.ACE,
                                       Untertitel SEQUENCE 20-29, SPEECHCD 1-10
  first_inn_dream                      W4 Traum der ersten Herbergsnacht: Rahmen ADFRAME.AIF,
                                       ACEBACK.NVF + AD*_FORE.ACE, Untertitel ADEPT 0-17 über die Bildmarken der ACE
  black_mages                          P41/P100 Schwarzmagier: SMAGIER.BOB bei (0,12) mit drei Abspiellisten,
                                       Untertitel SEQUENCE 30-37 im Streifen darunter, SPEECH 218-227

Ausgabe: je ACE ein Ordner <ACE>/ mit bg.png (Hintergrundbild in der Palette der ACE, Index 0 durchsichtig) und
gG_NNN.png je Einzelbild (Index 0 durchsichtig), die Rahmen FRAME.png und ADFRAME.png (Index 0 durchsichtig) und
cutscenes.json mit den Bilddaten der ACE (Versatz, Bildmarke) und dem Ablauf jeder Szene. Die BOB-Bilder kommen aus
tools/gebaeude_godot.py (assets/nlt/bob/). Abspieler: godot/ui/cutscene/cutscene_player.gd.

    python tools/zwischensequenzen_godot.py
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nlt                      # noqa: E402
import quellen                  # noqa: E402
from quellen import STAR_DAT    # noqa: E402

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(WURZEL, "godot", "assets", "nlt", "cutscenes")

# Lage des Bildausschnitts im Rahmen (Bildschirm 320 x 200): Traum und Kvirasim (0x38, 0x15);
# Gashok (0x39, 0x12). Das Bild (209 × 136)
# füllt genau das Fenster von FRAME.png (57,33 bis 265,168); bei y = 18 ragte es oben 15 Zeilen über den Rahmen, und
# unten blieb ein schwarzer Streifen (Nutzerbefund 21.11.2026). Vermutung: Das Original zeichnet die ganze Gashok-Szene
# samt Rahmen 15 Zeilen höher; hier bleibt der Rahmen, wo er ist, und das Bild sitzt im Fenster.
FENSTER = (56, 21)
FENSTER_GASHOK = (57, 33)
# Untertitel: Streifen unter dem Rahmenschwert bzw. unter dem Schwarzmagier-Bild (ab Zeile 172, 28 hoch)
UNTERTITEL = [20, 174, 280, 24]
UNTERTITEL_MAGIER = [10, 172, 300, 28]

# Gashok (ACE, Bild in GASBACK.NVF); Bildtakt: Szenen 1, 2, 3, 10, 11 -> 3,
# Szene 8 -> 5, sonst 4; Wiederholungen = 3 in den Szenen 0, 4, 6, 7. Untertitel je Szene
# (SEQUENCE 20 + Fall, Sprache SPEECHCD Fall + 1): Fall 1, 2, 3 ohne Text, 4 und 5 ohne Sprache (die Einträge
# SPEECHCD 2-5 fehlen auch auf der CD).
GASHOK = [
    ("GASHOK1", 0, 4, 3, 20, 1), ("GASHOK2A", 1, 3, 0, None, None), ("GASHOK2B", 1, 3, 0, None, None),
    ("GASHOK2C", 9, 3, 0, None, None), ("GASHOK3", 2, 4, 3, 23, None), ("GASHOK4", 3, 4, 0, 24, None),
    ("GASHOK5", 4, 4, 3, 25, 6), ("GASHOK6", 5, 4, 3, 26, 7), ("GASHOK7", 6, 5, 0, None, None),
    ("GASHOK8", 7, 4, 0, 29, 10), ("GASHOK9", 8, 3, 0, None, None), ("GASHOK10", 9, 3, 0, None, None),
]
# Englische Fassung: Szene 0-9 -> Untertitel SEQUENCE 20+Fall und Sprache SPEECHCD 1001-1010, Szene 2 ohne beides.
# Die deutschen Einträge MOB_1-4 (SPEECHCD 2-5) sind leer, die englischen nicht: englisch kommen Szene 1 und 3 mit
# SEQ21/SEQ22 und die Szenen 1, 3, 4, 5 mit MOB_1-4 (LOKALISIERUNG.md 5h)
GASHOK_EN = {1: (21, 2), 3: (22, 3), 4: (23, 4), 5: (24, 5)}
if quellen.SPRACHE == "en":
    for _i, (_t, _s) in GASHOK_EN.items():
        GASHOK[_i] = GASHOK[_i][:4] + (_t, _s)
# Traum (Textfassung ohne CD-Sprache): (ACE, Bild in ACEBACK.NVF, Lage je Gruppe auf
# dem Bildschirm, Szenenzähler A, Wiederholungen). AD2 hat zwei Gruppen (Mund, Kopf), die zusammen laufen.
TRAUM = [
    ("AD8_FORE", 1, [(56, 21)], 0, 0), ("AD1_FORE", 2, [(56, 21)], 0, 0),
    ("AD2_FORE", 3, [(189, 124), (159, 44)], 0, 0), ("AD3_FORE", 8, [(56, 21)], 1, 0),
    ("AD4_FORE", 4, [(76, 41)], 2, 3), ("AD7_FORE", 5, [(118, 66)], 3, 3), ("AD6_FORE", 5, [(56, 18)], 4, 0),
    ("AD5_FORE", 5, [(118, 66)], 5, 3), ("AD7_FORE", 5, [(118, 66)], 6, 3), ("AD7_FORE", 5, [(118, 66)], 7, 3),
    ("AD9_FORE", 8, [(56, 21)], 9, 0), ("AD0_FORE", 7, [(56, 21)], 10, 0),
]
# Nummer n = Bildmarke + 4 * A -> ADEPT-Zeile; n = 1 löscht den Untertitel
TRAUM_SAETZE = [5, 9, 11, 13, 14, 15, 17, 18, 21, 22, 23, 24, 25, 26, 27, 29, 30, 31]
# Kvirasim, Zeilen (Text, Sprache SPEECH, BOB-Datei 0x3B5-0x3B8): Elsurion bzw. der Alatzer
ELSURION = [(0, 201, "ELSUR1"), (1, 202, "ELSUR1"), (2, 203, "ELSUR2"), (3, 204, "ELSUR2"), (4, 205, "ELSUR2"),
            (5, 206, "ELSUR1"), (6, 207, "ELSUR1"), (7, 208, "ELSUR2"), (8, 209, "ELSUR2")]
ALATZER = [(10, 210, "ALATZ1"), (11, 211, "ALATZ1"), (12, 212, "ALATZ2"), (13, 213, "ALATZ2"), (14, 214, "ALATZ2"),
           (15, 215, "ALATZ1"), (16, 216, "ALATZ1"), (17, 217, "ALATZ2")]


def zeile(datei, nummer, sprache=None, cd=False, weiblich=None, bob=None):
    z = {"text": [datei, nummer] if nummer is not None else None}
    if sprache is not None:
        z["speech"] = sprache
        z["cd"] = cd
    if weiblich is not None:
        z["speech_female"] = weiblich
    if bob is not None:
        z["bob"] = bob
    return z


def ablauf():
    """Ablauf je Szene. Takt: Standzeit der ACE-Bilder in Ticks (`delay`), die Länge eines Ticks steht im Abspieler."""
    def gashok_szene(i, text=None, sprache=None):
        ace, bild, takt, wdh, t, s = GASHOK[i]
        if text is not None:
            t, s = text, sprache
        return {"ace": ace, "background": bild, "background_at": list(FENSTER_GASHOK), "groups": [list(FENSTER_GASHOK)], "delay": takt, "repeat": wdh,
                "end_marker_sum": 24, "line": zeile("SEQUENCE", t, s, cd=True) if t is not None else None}

    gemeinsam = [gashok_szene(i) for i in range(8)]
    gashok = {
        # Musik 0x0e (SEQUENCE) startet mit der Szene (aus dem Übernachten in der Herberge)
        "frame": "FRAME", "subtitle_rect": UNTERTITEL, "music": 14,
        # Variante 0: ohne Dokument (`game_document_missing` ≠ 0) - Szene 8 mit SEQ27, dann GASHOK9 und GASHOK10 ohne Text
        # Variante 1: mit Dokument - Szene 8 mit SEQ28, dann GASHOK8 mit SEQ29
        "variants": [
            gemeinsam + [gashok_szene(8, 27, 8), gashok_szene(10), gashok_szene(11)],
            gemeinsam + [gashok_szene(8, 28, 9), gashok_szene(9)],
        ],
    }
    traum_szenen = []
    for ace, bild, lagen, a, wdh in TRAUM:
        traum_szenen.append({"ace": ace, "background": bild, "background_at": list(FENSTER), "groups": [list(p) for p in lagen], "delay": None,
                             "repeat": wdh, "counter": a, "clear_before": ace == "AD9_FORE"})
    # die erste Szene (Übergang 3) blendet ein, wartet und spielt dann das Geräusch 0xa8
    traum_szenen[0]["sound"] = 0xA8
    traum = {
        "frame": "ADFRAME", "subtitle_rect": UNTERTITEL, "music": 27,
        # Marke n = 1: Untertitel weg, Geräusch 0x84
        "clear_sound": 0x84,
        "sentences": {str(n): zeile("ADEPT", i, 18 + i if i < 6 else 228 + i - 6) for i, n in enumerate(TRAUM_SAETZE)},
        "variants": [traum_szenen],
    }

    def bob_szene(zeilen):
        return {"frame": "ADFRAME", "subtitle_rect": UNTERTITEL, "music": 39,
                "variants": [[{"bob": zeilen[0][2], "at": list(FENSTER),
                               "lines": [zeile("SEQUENCE", t, s, bob=b) for t, s, b in zeilen]}]]}

    magier = {
        "frame": None, "subtitle_rect": UNTERTITEL_MAGIER, "music": 14,
        "variants": [
            # 0: die Magier fordern den Stein (SEQ30-32), Abspielliste 0
            [{"bob": "SMAGIER", "at": [0, 12], "script": 0,
              "lines": [zeile("SEQUENCE", 30 + i, 218 + i) for i in range(3)]}],
            # 1: herausgegeben - der erste Held antwortet (SMAGRM1/RF1), Liste 1, SEQ36 mit SMAG4
            [{"bob": "SMAGIER", "at": [0, 12], "script": 1,
              "lines": [zeile("SEQUENCE", None, 224, weiblich=226), zeile("SEQUENCE", 36, 221)]}],
            # 2: verweigert - SMAGRM2/RF2, Liste 2, SEQ37 mit SMAG5
            [{"bob": "SMAGIER", "at": [0, 12], "script": 2,
              "lines": [zeile("SEQUENCE", None, 225, weiblich=227), zeile("SEQUENCE", 37, 222)]}],
        ],
    }
    return {"kvirasim_elsurion": bob_szene(ELSURION), "kvirasim_alatzer": bob_szene(ALATZER),
            "gashok_lynch_mob": gashok, "first_inn_dream": traum, "black_mages": magier}


def rgba(w, h, px, pal, durchsichtig=True):
    im = Image.frombytes("P", (w, h), bytes(px))
    im.putpalette(pal)
    out = im.convert("RGBA")
    if durchsichtig:
        out.putalpha(Image.frombytes("L", (w, h), bytes(0 if v == 0 else 255 for v in px)))
    return out


def main():
    recs = {n: b for n, _, b in nlt.read_container(str(STAR_DAT)) if b}
    os.makedirs(ZIEL, exist_ok=True)
    for rahmen in ("FRAME", "ADFRAME"):
        aif = nlt.parse_aif(recs[rahmen + ".AIF"])
        w, h, px = aif["frames"][0]
        rgba(w, h, px, nlt.flat_palette(aif["palette"])).save(os.path.join(ZIEL, rahmen + ".png"))
    hintergruende = {}
    for ace, bild, *_ in GASHOK:
        hintergruende[ace] = ("GASBACK.NVF", bild)
    for ace, bild, *_ in TRAUM:
        hintergruende[ace] = ("ACEBACK.NVF", bild)
    aces = {}
    for name, (nvf, bild) in hintergruende.items():
        ace = nlt.parse_ace(recs[name + ".ACE"])
        pal = nlt.flat_palette(ace["palette"])
        ordner = os.path.join(ZIEL, name)
        os.makedirs(ordner, exist_ok=True)
        bw, bh, bpx = nlt.parse_nvf(recs[nvf])["frames"][bild]
        rgba(bw, bh, bpx, pal).save(os.path.join(ordner, "bg.png"))
        gruppen = []
        for gi, g in enumerate(ace["groups"]):
            bilder = []
            for i, fr in enumerate(g["frames"]):
                rgba(fr["w"], fr["h"], fr["px"], pal).save(os.path.join(ordner, "g%d_%03d.png" % (gi, i)))
                bilder.append({"dx": fr["dx"], "dy": fr["dy"], "marker": fr["unk"]})
            # Gruppenbyte 13 (`mode`): 1 = läuft im Kreis (AD4/5/7, GASHOK1/3/5/6 - genau die Szenen mit Wiederholungen)
            gruppen.append({"width": g["W"], "height": g["H"], "loop": g["unk"] == 1, "frames": bilder})
        # Kopfbyte 7: Bildtakt in Ticks (Vermutung; das Original überschreibt ihn je Szene)
        aces[name] = {"delay": ace["meta"]["unk7"], "groups": gruppen}
        print("%s: %s Bilder auf %s %d" % (name, "+".join(str(len(g["frames"])) for g in gruppen), nvf, bild))
    with open(os.path.join(ZIEL, "cutscenes.json"), "w", encoding="utf-8") as f:
        json.dump({"aces": aces, "sequences": ablauf()}, f, indent=1, ensure_ascii=False)
    print("Zwischensequenzen: %d ACE, %d Szenen -> %s" % (len(aces), len(ablauf()), ZIEL))


if __name__ == "__main__":
    main()
