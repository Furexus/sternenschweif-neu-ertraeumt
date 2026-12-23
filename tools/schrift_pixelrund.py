"""Pixelschrift „Pixelrund“ aus Comfortaa (Playtest PT34): je Größe ohne Kantenglättung herausgerendert und nachgearbeitet.

Comfortaa (SIL OFL 1.1) hat den reservierten Schriftnamen „Comfortaa“; eine abgeleitete Schrift muss anders heißen,
daher „Pixelrund“. Der Lizenztext liegt bei Comfortaa (godot/assets/eigen/fonts/comfortaa/OFL.txt) und gilt auch hier.

Ablauf je Größe und Schnitt:
  1. Jede Glyphe achtfach vergrößert rendern, waagerecht um Bruchteile eines Pixels verschoben, und die Lage nehmen, bei
     der die Zielpixel am klarsten voll oder leer sind. Ein Zielpixel ist gesetzt, wenn er zu mindestens `SCHWELLE`
     bedeckt ist.
  2. Punkte (i, j, Umlaute; kleine eigene Teile der Glyphe) werden für sich verkleinert: mindestens ihr stärkster Pixel,
     und eine Zeile Abstand zum Rest, sonst würde aus „i“ ein „l“. Über der Oberlänge bleibt Platz für Umlaute auf
     Großbuchstaben.
  3. Atlas (PNG, weiß auf durchsichtig) und BMFont-Beschreibung (.fnt) nach godot/assets/eigen/fonts/pixelrund/.

    python tools/schrift_pixelrund.py                 # Schriften schreiben
    python tools/schrift_pixelrund.py --vorschau      # zusätzlich Vergleichsbild nach screens/pixelrund_vorschau.png
    python tools/schrift_pixelrund.py --vorlage       # fehlende Bearbeitungsbögen schreiben (vorhandene bleiben)

Handarbeit: Liegt `pixelrund/vorlagen/pixelrund_<Größe>.png` vor, kommen die Glyphen dieser Größe daraus statt aus der
Berechnung. Je Zeichen eine Zelle (16 je Zeile, Zeichen darüber im blauen Streifen); schwarze bzw. dunkle Pixel sind
gesetzt, alles Helle ist leer, andere helle Farben darf man als Notiz benutzen. Die blaue Marke im oberen Gitter ist der
Ursprung des Zeichens (x = 0), die rote im linken Gitter die Grundlinie (unterste Pixelzeile der Großbuchstaben). Gitter
und Marken nicht verschieben; die Zellen sind breiter als nötig, rechts ist Platz. Der Vorschub (Abstand zum nächsten
Zeichen) folgt der Breite: der berechnete, mindestens aber die Glyphe plus ein Pixel.
"""
import argparse
import hashlib
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
QUELLE = os.path.join(REPO, "godot", "assets", "eigen", "fonts", "comfortaa", "static")
ZIEL = os.path.join(REPO, "godot", "assets", "eigen", "fonts", "pixelrund")
VORSCHAU = os.path.join(REPO, "screens", "pixelrund_vorschau.png")
# Bearbeitungsbögen (eigene Grafik, Quelle der Glyphen, sobald vorhanden); .gdignore, Godot importiert sie nicht
VORLAGEN = os.path.join(ZIEL, "vorlagen")
VORLAGE_SPALTEN = 16
VORLAGE_RAND = 2   # freie Pixel links und rechts in jeder Zelle
VORLAGE_BESCHRIFTUNG = 11   # Zeile über jeder Zelle mit dem Zeichen
FARBE_PAPIER = (255, 255, 255)
FARBE_TINTE = (0, 0, 0)
FARBE_GITTER = (190, 190, 190)
FARBE_BESCHRIFTUNG_GRUND = (225, 235, 245)
FARBE_BESCHRIFTUNG = (60, 90, 160)
FARBE_URSPRUNG = (0, 120, 255)
FARBE_GRUNDLINIE = (255, 0, 0)
DUNKEL = 200   # Summe R+G+B darunter: Pixel gesetzt

# Größe in Pixeln -> Schnitt; 20 = Heldenname im Inventar, 14 = Klasse, 16 = Text im Würfelfenster
GROESSEN = {20: "SemiBold", 16: "SemiBold", 14: "SemiBold"}
ZEICHEN = [chr(c) for c in range(32, 127)] + [chr(c) for c in range(0xA0, 0x100)] + list("–—„“”‚‘’…€")
UEBERABTASTUNG = 8
# Bedeckung, ab der ein Pixel gesetzt ist, je Größe
SCHWELLE = {20: 0.45, 16: 0.45, 14: 0.45}
SPLITTER_GROESSE = 0.06   # kleinere Teile sind Splitter und fallen weg
PUNKT_SCHWELLE = 0.15   # schwächster Punkt, der noch gesetzt wird (siehe _maske)
PUNKT_GROESSE = 0.2   # Teile, die in beiden Richtungen kleiner sind als dieser Anteil der Schriftgröße, sind Punkte
RAND = 4   # Zeilen über der Oberlänge
ABSTAND = 1   # Pixel zwischen zwei Zeichen


def _maske(text_font, zeichen, groesse):
    """Gesetzte Zielpixel; liefert (Pixel-Zeilen, Versatz links, Vorschub). Oben `RAND` Zeilen Platz für Umlautpunkte
    und Akzente über Großbuchstaben, die über die Oberlänge hinausragen.

    Jeder zusammenhängende Teil der Glyphe wird für sich verkleinert. Kleine Teile (Punkte auf i, j, Umlauten) bekommen
    mindestens ihren stärksten Pixel und rücken nach oben, wenn sie sonst den Rest berühren würden (aus „i“ würde „l“)."""
    gross = groesse * UEBERABTASTUNG
    aufstieg, abstieg = text_font.getmetrics()
    rand = RAND * UEBERABTASTUNG
    vorschub = text_font.getlength(zeichen)
    breite = -(-(int(vorschub) + gross) // UEBERABTASTUNG) * UEBERABTASTUNG
    hoehe = -(-(aufstieg + abstieg + rand) // UEBERABTASTUNG) * UEBERABTASTUNG
    w, h = breite // UEBERABTASTUNG, hoehe // UEBERABTASTUNG

    def verkleinern(teil):
        return teil.reshape(h, UEBERABTASTUNG, w, UEBERABTASTUNG).mean(axis=(1, 3))

    def zeichnen(dx):
        bild = Image.new("L", (breite, hoehe), 0)
        ImageDraw.Draw(bild).text((gross // 2 + dx, rand), zeichen, font=text_font, fill=255)
        return np.asarray(bild, dtype=np.float32) / 255.0

    # Lage im Pixelraster: die waagerechte Verschiebung (Bruchteil eines Pixels), bei der die Zielpixel am klarsten
    # voll oder leer sind; so werden senkrechte Striche gleich dick statt mal ein, mal zwei Pixel
    beste, hoch = -1.0, None
    for dx in range(-(UEBERABTASTUNG // 2), UEBERABTASTUNG // 2):
        versuch = zeichnen(dx)
        klarheit = float(np.abs(verkleinern(versuch) - 0.5).sum())
        if klarheit > beste + 1e-6:
            beste, hoch = klarheit, versuch

    marken, anzahl = ndimage.label(hoch > 0.5, structure=np.ones((3, 3)))
    gross_teile = np.zeros((h, w), dtype=bool)
    klein_teile = []
    for nummer, teil in enumerate(ndimage.find_objects(marken), start=1):
        maske = marken == nummer
        deckung = verkleinern(np.where(maske, hoch, 0.0))
        teil_hoehe = teil[0].stop - teil[0].start
        teil_breite = teil[1].stop - teil[1].start
        if max(teil_hoehe, teil_breite) < gross * PUNKT_GROESSE:
            if min(teil_hoehe, teil_breite) < gross * SPLITTER_GROESSE:
                continue   # Splitter der Kantenglättung, kein Punkt
            klein_teile.append(deckung)
        else:
            gross_teile |= deckung >= SCHWELLE[groesse]
    gross_teile = _ohne_noppen(gross_teile)
    pixel = gross_teile.copy()
    umgebung = ndimage.binary_dilation(gross_teile, structure=np.ones((3, 3)))
    for deckung in klein_teile:
        punkt = deckung >= SCHWELLE[groesse]
        if not punkt.any():
            punkt = deckung == deckung.max()
            if deckung.max() < PUNKT_SCHWELLE:
                continue
        for _ in range(2):
            if not (punkt & umgebung).any():
                break
            punkt = np.roll(punkt, -1, axis=0)
        pixel |= punkt
    return [list(zeile) for zeile in pixel], groesse // 2, round(vorschub / UEBERABTASTUNG)


def _ohne_noppen(p):
    """Überschwinger runder Buchstaben: ein Pixel ohne waagerechte Nachbarn, der allein über bzw. unter einer
    durchgehenden waagerechten Kante (links, mittig, rechts gesetzt) sitzt, fällt weg"""
    h, w = p.shape
    q = p.copy()
    for y in range(h):
        for x in range(1, w - 1):
            if not p[y, x] or p[y, x - 1] or p[y, x + 1]:
                continue
            for dy in (-1, 1):
                ny, gy = y + dy, y - dy
                if 0 <= ny < h and p[ny, x - 1:x + 2].all() and not (0 <= gy < h and p[gy, x]):
                    q[y, x] = False
    return q


def _zuschneiden(p, versatz):
    """Leere Spalten links und rechts weg; liefert (Zeilen, linker Rand relativ zum Ursprung, Breite)"""
    spalten = [x for x in range(len(p[0])) if any(zeile[x] for zeile in p)] if p else []
    if not spalten:
        return [], 0, 0
    links, rechts = spalten[0], spalten[-1]
    return [zeile[links:rechts + 1] for zeile in p], links - versatz, rechts - links + 1


def baue(groesse, schnitt, vorlage_schreiben=False, neu=False):
    text_font = ImageFont.truetype(os.path.join(QUELLE, f"Comfortaa-{schnitt}.ttf"), groesse * UEBERABTASTUNG)
    aufstieg, abstieg = text_font.getmetrics()
    hoehe = -(-(aufstieg + abstieg) // UEBERABTASTUNG)   # Zeilenhöhe
    atlas_hoehe = hoehe + RAND
    basis = round(aufstieg / UEBERABTASTUNG)
    glyphen = {}
    for z in ZEICHEN:
        pixel, versatz, vorschub = _maske(text_font, z, groesse)
        zeilen, links, breite = _zuschneiden(pixel, versatz)
        glyphen[z] = (zeilen, links, breite, vorschub)
    vorlage = os.path.join(VORLAGEN, f"pixelrund_{groesse}.png")
    if vorlage_schreiben and (neu or not os.path.exists(vorlage)):
        _vorlage_schreiben(vorlage, glyphen, atlas_hoehe, basis + RAND)
        print("Vorlage geschrieben:", os.path.relpath(vorlage, REPO))
    if os.path.exists(vorlage):
        glyphen = _vorlage_lesen(vorlage, glyphen, atlas_hoehe)
    _schreiben(f"pixelrund_{groesse}", groesse, glyphen, hoehe, atlas_hoehe, basis, umriss=False)
    # Fassung mit eingebautem schwarzem Umriss (1 Pixel, auch über Eck, durchgehend: auch in Innenräumen wie in „e“,
    # Nutzerentscheidung 20.12.2026). Godot zeichnet bei Bitmapschriften keinen Umriss; die Schriftfarbe färbt nur das
    # Innere (Würfelfenster)
    _schreiben(f"pixelrund_{groesse}_umriss", groesse, glyphen, hoehe, atlas_hoehe, basis, umriss=True)
    return glyphen, hoehe


def _schreiben(name, groesse, glyphen, hoehe, atlas_hoehe, basis, umriss):
    """Atlas und BMFont-Beschreibung; `umriss`: jede Glyphe einen Pixel größer mit schwarzem Rand"""
    rand = 1 if umriss else 0
    atlas_breite = sum(g[2] + 1 + 2 * rand for g in glyphen.values()) + 1
    atlas_hoehe_r = atlas_hoehe + 2 * rand
    atlas = Image.new("RGBA", (atlas_breite, atlas_hoehe_r), (0, 0, 0, 0))
    lage, x = {}, 1
    for z, (zeilen, links, breite, vorschub) in glyphen.items():
        gesetzt = {(px, py) for py, zeile in enumerate(zeilen[:atlas_hoehe]) for px, an in enumerate(zeile) if an}
        if umriss:
            for px, py in gesetzt:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        atlas.putpixel((x + rand + px + dx, rand + py + dy), (0, 0, 0, 255))
        for px, py in gesetzt:
            atlas.putpixel((x + rand + px, rand + py), (255, 255, 255, 255))
        lage[z] = x
        x += breite + 1 + 2 * rand
    os.makedirs(ZIEL, exist_ok=True)
    atlas.save(os.path.join(ZIEL, name + ".png"))
    # Godot bettet den Atlas beim Import in die Schrift ein und importiert nur neu, wenn sich die .fnt ändert: die
    # Prüfsumme des Atlas im (bei Unicode-Schriften bedeutungslosen) Feld charset sorgt dafür
    pruefsumme = hashlib.sha1(atlas.tobytes()).hexdigest()[:12]
    zeilen = [f'info face="Pixelrund" size={groesse} bold=0 italic=0 charset="{pruefsumme}" unicode=1 stretchH=100 '
              f'smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
              f"common lineHeight={hoehe} base={basis} scaleW={atlas_breite} scaleH={atlas_hoehe_r} pages=1 packed=0",
              f'page id=0 file="{name}.png"',
              f"chars count={len(glyphen)}"]
    for z, (glyph, links, breite, vorschub) in sorted(glyphen.items(), key=lambda e: ord(e[0])):
        vor = max(vorschub, breite + links) + ABSTAND if breite else vorschub
        zeilen.append(f"char id={ord(z)} x={lage[z]} y=0 width={breite + 2 * rand if breite else 0} "
                      f"height={atlas_hoehe_r if breite else 0} xoffset={links - rand} yoffset={-RAND - rand} "
                      f"xadvance={vor + rand} page=0 chnl=15")
    with open(os.path.join(ZIEL, name + ".fnt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen) + "\n")


def _vorlage_schreiben(pfad, glyphen, hoehe, grundlinie):
    """Bearbeitungsbogen: je Zeichen eine Zelle, Glyphenpixel schwarz auf weiß; darüber das Zeichen zum Nachlesen"""
    links_min = min((g[1] for g in glyphen.values() if g[2]), default=0)
    ursprung = VORLAGE_RAND - min(links_min, 0)
    zelle_b = max(g[1] + g[2] for g in glyphen.values()) + ursprung + VORLAGE_RAND
    zellen = list(glyphen.items())
    reihen = -(-len(zellen) // VORLAGE_SPALTEN)
    bild = Image.new("RGB", (VORLAGE_SPALTEN * (zelle_b + 1) + 1, reihen * (VORLAGE_BESCHRIFTUNG + hoehe + 1) + 1),
                     FARBE_PAPIER)
    zeichnen = ImageDraw.Draw(bild)
    schrift = ImageFont.truetype(os.path.join(QUELLE, "Comfortaa-Bold.ttf"), VORLAGE_BESCHRIFTUNG - 1)
    for nummer, (z, (zeilen, links, breite, _)) in enumerate(zellen):
        zx = (nummer % VORLAGE_SPALTEN) * (zelle_b + 1)
        zy = (nummer // VORLAGE_SPALTEN) * (VORLAGE_BESCHRIFTUNG + hoehe + 1)
        streifen = Image.new("RGB", (zelle_b + 2, VORLAGE_BESCHRIFTUNG), FARBE_BESCHRIFTUNG_GRUND)
        ImageDraw.Draw(streifen).text((2, 0), z if z.strip() else f"{ord(z):02X}", font=schrift,
                                      fill=FARBE_BESCHRIFTUNG)
        bild.paste(streifen, (zx, zy))   # auf den Streifen beschnitten: nichts ragt in die Zelle
        oben = zy + VORLAGE_BESCHRIFTUNG + 1
        zeichnen.rectangle((zx, oben - 1, zx + zelle_b + 1, oben + hoehe), outline=FARBE_GITTER)
        # Marken im Gitter: Ursprung (oben, blau), Grundlinie (links, rot)
        bild.putpixel((zx + 1 + ursprung, oben - 1), FARBE_URSPRUNG)
        bild.putpixel((zx, oben + grundlinie - 1), FARBE_GRUNDLINIE)
        for py, zeile in enumerate(zeilen[:hoehe]):
            for px, gesetzt in enumerate(zeile):
                if gesetzt:
                    bild.putpixel((zx + 1 + ursprung + links + px, oben + py), FARBE_TINTE)
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(os.path.join(os.path.dirname(pfad), ".gdignore"), "w", encoding="utf-8") as f:
        f.write("")
    bild.save(pfad)


def _vorlage_lesen(pfad, glyphen, hoehe):
    """Glyphen aus dem Bearbeitungsbogen: dunkle Pixel einer Zelle sind gesetzt (andere Farben zählen nicht); Vorschub
    und Zeichenfolge bleiben wie berechnet"""
    bild = Image.open(pfad).convert("RGB")
    zellen = list(glyphen.items())
    # Zellbreite aus dem Gitter: Abstand der senkrechten Gitterlinien in der ersten Zellzeile
    oben = VORLAGE_BESCHRIFTUNG + 1
    gitter = [x for x in range(bild.width) if bild.getpixel((x, oben + hoehe // 2)) == FARBE_GITTER]
    zelle_b = gitter[1] - gitter[0] - 1
    neu = {}
    for nummer, (z, (alt_zeilen, alt_links, alt_breite, vorschub)) in enumerate(zellen):
        zx = (nummer % VORLAGE_SPALTEN) * (zelle_b + 1)
        zy = (nummer // VORLAGE_SPALTEN) * (VORLAGE_BESCHRIFTUNG + hoehe + 1) + VORLAGE_BESCHRIFTUNG + 1
        ursprung = next(x for x in range(zelle_b + 1) if bild.getpixel((zx + 1 + x, zy - 1)) == FARBE_URSPRUNG)
        pixel = [[sum(bild.getpixel((zx + 1 + x, zy + y))) < DUNKEL for x in range(zelle_b)] for y in range(hoehe)]
        zeilen, links, breite = _zuschneiden(pixel, ursprung)
        neu[z] = (zeilen, links, breite, vorschub)
    return neu


def _text_bild(glyphen, hoehe, text):
    breite = sum((max(g[3], g[2] + g[1]) + ABSTAND) if g[2] else g[3] for g in (glyphen[z] for z in text)) + 4
    bild = Image.new("RGB", (breite, hoehe + RAND), (120, 60, 20))
    x = 2
    for z in text:
        zeilen, links, b, vorschub = glyphen[z]
        for py, zeile in enumerate(zeilen):
            for px, gesetzt in enumerate(zeile):
                if gesetzt and 0 <= x + links + px < breite:
                    bild.putpixel((x + links + px, py), (242, 217, 38))
        x += (max(vorschub, b + links) + ABSTAND) if b else vorschub
    return bild


def vorschau(ergebnisse):
    texte = ["Yazinda  Arva Von Harben  Streunerin", "Körperkraft 13 – Gewandtheit 11 – Fuß, Bauch",
             "AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPp", "QqRrSsTtUuVvWwXxYyZz ÄÖÜäöüß 0123456789"]
    zeilen = []
    for groesse, (glyphen, hoehe) in ergebnisse.items():
        for t in texte:
            zeilen.append(_text_bild(glyphen, hoehe, t))
        zeilen.append(Image.new("RGB", (10, 6), (120, 60, 20)))
    breite = max(z.width for z in zeilen)
    hoehe = sum(z.height for z in zeilen)
    bild = Image.new("RGB", (breite, hoehe), (120, 60, 20))
    y = 0
    for z in zeilen:
        bild.paste(z, (0, y))
        y += z.height
    bild = bild.resize((bild.width * 3, bild.height * 3), Image.NEAREST)
    os.makedirs(os.path.dirname(VORSCHAU), exist_ok=True)
    bild.save(VORSCHAU)
    print("Vorschau:", VORSCHAU)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--vorschau", action="store_true")
    ap.add_argument("--vorlage", action="store_true", help="fehlende Bearbeitungsbögen aus der Berechnung schreiben")
    ap.add_argument("--neu", action="store_true", help="mit --vorlage: vorhandene Bögen überschreiben (Handarbeit weg!)")
    a = ap.parse_args()
    ergebnisse = {}
    for groesse, schnitt in GROESSEN.items():
        ergebnisse[groesse] = baue(groesse, schnitt, a.vorlage, a.neu)
        print(f"geschrieben: pixelrund_{groesse} ({schnitt}, {len(ergebnisse[groesse][0])} Zeichen, "
              f"Zeilenhöhe {ergebnisse[groesse][1]})")
    if a.vorschau:
        vorschau(ergebnisse)


if __name__ == "__main__":
    main()
