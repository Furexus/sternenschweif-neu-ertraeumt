#!/usr/bin/env python3
"""texturen_gross.py - 3D-Texturen in doppelter Größe zusammensetzen: Grundform aus den Originaldaten plus eigene Ebene

    python tools/texturen_gross.py                    # alle -> godot/assets/nlt/texturen_gross/
    python tools/texturen_gross.py --nur tavern,armf

Die **Grundform** ist nur die hochskalierte Textur des Spielers (`godot/assets/nlt/texturen/`), sie entsteht hier und liegt
nie im Repository. Darüber kommt die **eigene Ebene** (`godot/assets/eigen/textures_large/<name>.ebene`, im Repository): nur
Schwarz und Weiß mit Deckkraft, also wie viel dunkler oder heller ein Bildpunkt wird, sonst durchsichtig. Farben und Motiv
kommen allein aus der Vorlage. Die Datei ist mit den Bildpunkten der Vorlage verschlüsselt: Ohne die Originaldaten ist sie
nicht zu öffnen, und passt die Vorlage nicht (Schrifttafeln anderer Sprachen), bleibt es bei der kleinen Textur. Zum Schluss kommt das Ergebnis auf die Farben der Vorlage und
ihrer Szenenpalette, ohne Dithering. Die Ebenen macht `tools/texturen_ebene.py`; eine Textur ohne Ebene lässt dieses Skript
aus, das Spiel zeigt dann die kleine. In `eigene/` liegen ganze Bilder (`tools/texturen_aussicht.py`), die Grundform und Ebene
ersetzen, ebenso verschlüsselt. Läuft beim Spieler, braucht deshalb nur Pillow und NumPy.
"""
import argparse
import hashlib
import io
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parent.parent
QUELLE = REPO / "godot" / "assets" / "nlt" / "texturen"
EBENEN = REPO / "godot" / "assets" / "eigen" / "textures_large"
## vollständig eigene Bilder: sie ersetzen Grundform und Ebene (tools/texturen_aussicht.py)
EIGENE = EBENEN / "eigene"
ENDUNG = ".ebene"
ZIEL = REPO / "godot" / "assets" / "nlt" / "texturen_gross"
PALETTEN = REPO / "extracted" / "STAR" / "AIF"
SZENENPALETTEN = ("TOWNPAL", "NATPAL", "BIN1PAL", "BING2PAL", "FIN1PAL", "FIN2PAL", "FIN3PAL", "PHEXTEMP", "BLUT")
## Ruhe der Flächen: so viel darf eine Farbe danebenliegen, um zu ihren Nachbarn zu passen (gegen Einzelpixel)
RUHE = 0.0008
NACHBARN = ((0, 1, 1), (0, -1, 1), (1, 0, 1), (-1, 0, 1), (1, 1, .6), (1, -1, .6), (-1, 1, .6), (-1, -1, .6))


def _schluesselstrom(name, laenge):
    """Aus Größe und sichtbaren Bildpunkten der Vorlage; ein einziger anderer Punkt ergibt einen anderen Strom"""
    a = np.array(Image.open(QUELLE / (name + ".png")).convert("RGBA"))
    a[a[..., 3] < 128] = 0
    a[..., 3][a[..., 3] >= 128] = 255
    kopf = "%s %dx%d" % (name, a.shape[1], a.shape[0])
    return np.frombuffer(hashlib.shake_256(kopf.encode() + a.tobytes()).digest(laenge), np.uint8)


def verschliessen(bild, name, ordner=EBENEN):
    """Bild als PNG samt Prüfsumme mit der Vorlage verschlüsselt ablegen (<name>.ebene)"""
    puffer = io.BytesIO()
    bild.save(puffer, "PNG", optimize=True)
    klar = hashlib.sha256(puffer.getvalue()).digest()[:8] + puffer.getvalue()
    (ordner / (name + ENDUNG)).write_bytes((np.frombuffer(klar, np.uint8) ^ _schluesselstrom(name, len(klar))).tobytes())


def oeffnen(name, ordner=EBENEN):
    """Gegenstück zu `verschliessen`; None, wenn die Vorlage nicht dieselbe ist"""
    geheim = np.frombuffer((ordner / (name + ENDUNG)).read_bytes(), np.uint8)
    klar = (geheim ^ _schluesselstrom(name, len(geheim))).tobytes()
    if hashlib.sha256(klar[8:]).digest()[:8] != klar[:8]:
        return None
    return Image.open(io.BytesIO(klar[8:]))


def _auffuellen(rgb, deckend, runden=6):
    """Durchsichtige Pixel mit den Farben ihrer Nachbarn füllen, damit beim Skalieren kein schwarzer Rand entsteht"""
    rgb, da = rgb.astype(np.float32).copy(), deckend.copy()
    for _ in range(runden):
        if da.all():
            break
        summe, zahl = np.zeros_like(rgb), np.zeros(da.shape, np.float32)
        p, m = np.pad(rgb, ((1, 1), (1, 1), (0, 0))), np.pad(da, 1)
        for dy in (0, 1, 2):
            for dx in (0, 1, 2):
                t = m[dy:dy + da.shape[0], dx:dx + da.shape[1]]
                summe += p[dy:dy + da.shape[0], dx:dx + da.shape[1]] * t[..., None]
                zahl += t
        neu = ~da & (zahl > 0)
        rgb[neu] = summe[neu] / zahl[neu][:, None]
        da |= neu
    return rgb


def _beruhigen(rgb, weite=26.0):
    """Gemusterte Pixel (Dithering der Vorlage) mitteln, Kanten stehen lassen"""
    summe, gewicht = rgb.copy(), np.ones(rgb.shape[:2] + (1,), np.float32)
    p = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
    for dy, dx, w in NACHBARN:
        n = p[1 + dy:1 + dy + rgb.shape[0], 1 + dx:1 + dx + rgb.shape[1]]
        g = w * np.exp(-((n - rgb) ** 2).sum(-1, keepdims=True) / (2 * weite * weite))
        summe += n * g
        gewicht += g
    return summe / gewicht


def _doppelt(kanal, filter_):
    """Ein Kanal in doppelter Größe; der Rand wird vorher fortgesetzt"""
    p = np.pad(kanal.astype(np.float32), 4, mode="edge")
    b = Image.fromarray(p, "F").resize((p.shape[1] * 2, p.shape[0] * 2), filter_)
    return np.asarray(b)[8:-8, 8:-8]


def grundform(bild):
    """(RGB als float, deckend) in doppelter Größe"""
    a = np.asarray(bild.convert("RGBA"))
    deckend = a[..., 3] > 127
    rgb = _beruhigen(_auffuellen(a[..., :3], deckend))
    gross = np.stack([_doppelt(rgb[..., k], Image.LANCZOS) for k in range(3)], -1)
    maske = _doppelt(deckend * 1.0, Image.BICUBIC) > 0.5
    return np.clip(gross, 0, 255), maske


def _oklab(rgb):
    c = np.asarray(rgb, np.float32) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.cbrt(c @ np.array([[.4122, .2119, .0883], [.5363, .6807, .2817], [.0515, .1074, .6300]], np.float32))
    return (m @ np.array([[.2105, 1.9780, .0259], [.7936, -2.4286, .7828], [-.0041, .4506, -.8087]], np.float32)).astype(np.float32)


@lru_cache(None)
def _szenenpaletten():
    aus = []
    for name in SZENENPALETTEN:
        datei = PALETTEN / (name + "_palette.json")
        if datei.exists():
            farben = json.loads(datei.read_text(encoding="utf-8"))["colors"]
            aus.append(frozenset(tuple(int(f[i:i + 2], 16) for i in (0, 2, 4)) for f in farben if f))
    return aus


def palette(bild):
    """Farben der Vorlage, dazu die Szenenpalette, aus der sie (fast) ganz stammen"""
    a = np.asarray(bild.convert("RGBA"))
    eigene = {tuple(f) for f in np.unique(a[a[..., 3] > 127][:, :3], axis=0).tolist()}
    beste = max(_szenenpaletten(), key=lambda p: len(eigene & p), default=frozenset())
    if len(eigene & beste) >= 0.95 * len(eigene):
        eigene |= beste
    return np.array(sorted(eigene) or [(0, 0, 0)], np.uint8)


def auf_palette(rgb, pal):
    """Jeder Bildpunkt bekommt eine Palettenfarbe; bei fast gleicher Wahl die seiner Nachbarn"""
    gewicht = np.array([1, 1.6, 1.6], np.float32)
    lp, l = _oklab(pal) * gewicht, (_oklab(rgb) * gewicht).reshape(-1, 3)
    kosten = (l ** 2).sum(-1, keepdims=True) - 2 * l @ lp.T + (lp ** 2).sum(-1)
    # nur die nächsten Farben kommen in Frage; das spart fast die ganze Rechenzeit
    if len(pal) > 8:
        wahl = np.argpartition(kosten, 8, axis=1)[:, :8]
        kosten = np.take_along_axis(kosten, wahl, 1)
    else:
        wahl = np.broadcast_to(np.arange(len(pal)), kosten.shape)
    zeile = np.arange(len(l))
    index = wahl[zeile, kosten.argmin(1)].reshape(rgb.shape[:2])
    fein = np.minimum(np.sqrt(((lp[:, None] - lp[None]) ** 2).sum(-1)), 0.08) / 0.08
    for _ in range(2):
        n = np.pad(index, 1, mode="edge")
        summe = kosten.copy()
        for dy, dx, w in NACHBARN:
            nachbar = n[1 + dy:1 + dy + index.shape[0], 1 + dx:1 + dx + index.shape[1]].reshape(-1, 1)
            summe += RUHE * w * fein[nachbar, wahl]
        index = wahl[zeile, summe.argmin(1)].reshape(index.shape)
    return pal[index]


def zusammensetzen(bild, ebene):
    """Grundform + eigene Ebene in den Farben der Vorlage -> RGBA-Bild"""
    rgb, maske = grundform(bild)
    e = np.asarray(ebene.convert("LA")).astype(np.float32)
    deckung = e[..., 1:] / 255.0
    rgb = rgb * (1 - deckung) + e[..., :1] * deckung
    aus = np.dstack([auf_palette(rgb, palette(bild)), maske * np.uint8(255)])
    aus[~maske] = 0
    return Image.fromarray(aus, "RGBA")


def _auftrag(name):
    """Eine große Textur schreiben; False, wenn die Vorlage nicht zur Ebene passt"""
    klein = Image.open(QUELLE / (name + ".png"))
    eigen = (EIGENE / (name + ENDUNG)).exists()
    gross = oeffnen(name, EIGENE if eigen else EBENEN)
    if gross is None:
        (ZIEL / (name + ".png")).unlink(missing_ok=True)
        return False
    if not eigen and gross.size != (klein.width * 2, klein.height * 2):
        raise SystemExit("%s: Ebene hat nicht die doppelte Größe" % name)
    (gross.convert("RGBA") if eigen else zusammensetzen(klein, gross)).save(ZIEL / (name + ".png"))
    return True


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--nur", help="nur diese Texturen, durch Komma getrennt")
    a = ap.parse_args()
    nur = set(a.nur.split(",")) if a.nur else None
    ZIEL.mkdir(parents=True, exist_ok=True)
    namen = sorted({e.stem for ordner in (EBENEN, EIGENE) for e in ordner.glob("*" + ENDUNG)})
    if not nur:   # Reste früherer Läufe, deren Ebene es nicht mehr gibt
        for alt in ZIEL.glob("*.png"):
            if alt.stem not in namen:
                alt.unlink()
                alt.with_name(alt.name + ".import").unlink(missing_ok=True)
    namen = [n for n in namen if not nur or n in nur]
    fehlt = [n for n in namen if not (QUELLE / (n + ".png")).exists()]
    namen = [n for n in namen if n not in fehlt]
    # Fäden statt Prozesse: läuft auch im gepackten Hilfsprogramm der Einrichtung
    with ThreadPoolExecutor(6) as pool:
        ok = list(pool.map(_auftrag, namen))
    anders = [n for n, gut in zip(namen, ok) if not gut]
    print("%d große Texturen -> %s" % (sum(ok), ZIEL.relative_to(REPO))
          + ("; ohne Vorlage: " + ", ".join(fehlt) if fehlt else "")
          + ("; andere Vorlage, bleiben klein: " + ", ".join(anders) if anders else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
