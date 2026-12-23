#!/usr/bin/env python3
"""texturen_ebene.py - eigene Ebenen der großen 3D-Texturen machen (siehe texturen_gross.py)

    python tools/texturen_ebene.py [--nur tavern,floor] [--neu] [--bogen screens/texturen.png]
    python tools/texturen_ebene.py --nur-mischen            # nur die Anteile in FEIN geändert: ohne ComfyUI

Läuft nur beim Entwickeln: braucht SciPy und ein örtliches ComfyUI (http://127.0.0.1:8188) mit den Modellen unten.
  1. Auflösen: zwei Hochskalierer (einer bewahrt Struktur, einer beruhigt), zu gleichen Teilen gemischt. Rundungen und
     Schrägen nutzen danach alle Bildpunkte.
  2. Feinstruktur: ein sehr schwacher Bild-zu-Bild-Lauf; davon zählt nur die Helligkeit im Kleinen, mit dem Anteil aus
     `FEIN` (Mauern voll, Häuser und Holz wenig, Freigestelltes, Schriften und Animationen gar nicht).
  3. Ebene = Unterschied der Helligkeit zur hochskalierten Vorlage, als Schwarz oder Weiß mit Deckkraft, verschlüsselt mit der Vorlage.
Zwischenbilder liegen in build/texturen/ (nicht im Repository); vorhandene rechnet nur `--neu` noch einmal.
"""
import argparse
import fnmatch
import io
import json
import re
import sys
import time
import urllib.parse
import urllib.request
import uuid
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).resolve().parent))
from texturen_gross import EBENEN, QUELLE, REPO, grundform, oeffnen, verschliessen, zusammensetzen  # noqa: E402

COMFY = "http://127.0.0.1:8188"
MODELL = "DreamShaper8_LCM.safetensors"
HOCH = ("4x_foolhardy_Remacri.pth", "4x-Fatality.pth")
STIL = ("%s, hand painted 1990s role playing game texture, soft natural light, low contrast, aged, organic irregular surface, "
        "subtle fine detail")
OHNE = "outlines, ink lines, cartoon, sharp edges, high contrast, oversharpened, glossy, 3d render, text, people"
ZWISCHEN = REPO / "build" / "texturen"
RAND = 16           # Fortsetzung am Rand der Vorlage in Pixeln
UMFORMUNG = 0.2     # Stärke des Bild-zu-Bild-Laufs
SONST = ("weathered old surface of wood, plaster and stone", 0.3)
## Muster -> (Beschreibung, Anteil der Feinstruktur); das erste passende gilt
FEIN = (
    # der Himmel braucht seine genauen Pixelspalten, die Fernsichten bleiben ruhig
    ("bluesky", None),
    # Ausblicke mit eigenem Bild (texturen_aussicht.py)
    ("b1city01 z1exit1 z1exit2", None),
    ("b1dung01 n_exit", ("", 0)),
    # Schriften, Animationen, Gesichter
    ("f3tafel* ph_boron f01t? water? smoke? n_floo5? n_corps? ph_pg0? z1fire? z2fire1 fackel? ph_coal? k2relief f3b0?", ("", 0)),
    ("sfloor kamin", ("wall of rounded field stones", 1.0)),
    ("k?wall? k7wall? f1w0? f1wa01 f2w0? f3w0? b1wall? ph_wall? z?wall? k2step f2st* f3st* mauer02 n_wall? n_tower? stone",
     ("rough old stone wall", 1.0)),
    ("k?floor? ph_flor? b1floor b1ceil* z?ceil? z?floor? ph_ceil? dmount1", ("rough old stone surface", 0.8)),
    ("tavern wfhaus* b1healer b1shop b1smith b1tavern b1temple zwerg* ordt ordtor", ("old stone house wall with wooden door", 0.6)),
    ("floor grass n_flo* stone04", ("", 0)),
)


def einstellung(name):
    for muster, wert in FEIN:
        if any(fnmatch.fnmatchcase(name.lower(), m) for m in muster.split()):
            return wert
    return ("", 0) if name.lower() in freigestellt() else SONST


@lru_cache(None)
def freigestellt():
    """Texturen, die ein Modell mit Ausschnitt zeigt (Gitter, Figuren, Pflanzen)"""
    aus = set()
    for datei in (QUELLE.parent / "modelle").glob("*.mtl"):
        material = ""
        for zeile in datei.read_text(encoding="utf-8", errors="replace").splitlines():
            if zeile.startswith("newmtl"):
                material = zeile
            elif zeile.startswith("map_Kd") and "__cut" in material:
                aus.add(re.split(r"[\\/]", zeile.strip())[-1].lower().rsplit(".", 1)[0])
    return aus


def _anfrage(pfad, daten=None, kopf=None):
    with urllib.request.urlopen(urllib.request.Request(COMFY + pfad, daten, kopf or {}), timeout=60) as a:
        return a.read()


def _hochladen(bild):
    puffer = io.BytesIO()
    bild.save(puffer, "PNG")
    grenze = uuid.uuid4().hex
    teile = b""
    for k, v in (("overwrite", "true"), ("type", "temp")):
        teile += ('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (grenze, k, v)).encode()
    teile += ('--%s\r\nContent-Disposition: form-data; name="image"; filename="textur.png"\r\nContent-Type: image/png\r\n\r\n'
              % grenze).encode() + puffer.getvalue() + ("\r\n--%s--\r\n" % grenze).encode()
    return json.loads(_anfrage("/upload/image", teile, {"Content-Type": "multipart/form-data; boundary=" + grenze}))["name"]


def _rechnen(bild, motiv, warten=900):
    """In einem Auftrag: beide Hochskalierer, gemischt, dazu (mit `motiv`) der schwache Bild-zu-Bild-Lauf -> Felder"""
    a = {"1": {"class_type": "LoadImage", "inputs": {"image": _hochladen(bild) + " [temp]"}}}
    for i, m in enumerate(HOCH):
        a["2%d" % i] = {"class_type": "UpscaleModelLoader", "inputs": {"model_name": m}}
        a["3%d" % i] = {"class_type": "ImageUpscaleWithModel", "inputs": {"upscale_model": ["2%d" % i, 0], "image": ["1", 0]}}
    a["4"] = {"class_type": "ImageBlend", "inputs": {"image1": ["30", 0], "image2": ["31", 0], "blend_factor": 0.5, "blend_mode": "normal"}}
    a["5"] = {"class_type": "PreviewImage", "inputs": {"images": ["4", 0]}}
    if motiv:
        a["6"] = {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": MODELL}}
        a["7"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["4", 0], "vae": ["6", 2]}}
        a["8"] = {"class_type": "CLIPTextEncode", "inputs": {"text": STIL % motiv, "clip": ["6", 1]}}
        a["9"] = {"class_type": "CLIPTextEncode", "inputs": {"text": OHNE, "clip": ["6", 1]}}
        a["10"] = {"class_type": "KSampler", "inputs": {"model": ["6", 0], "positive": ["8", 0], "negative": ["9", 0],
                   "latent_image": ["7", 0], "seed": 1, "steps": 12, "cfg": 1.5, "sampler_name": "lcm",
                   "scheduler": "sgm_uniform", "denoise": UMFORMUNG}}
        a["11"] = {"class_type": "VAEDecode", "inputs": {"samples": ["10", 0], "vae": ["6", 2]}}
        a["12"] = {"class_type": "PreviewImage", "inputs": {"images": ["11", 0]}}
    nr = json.loads(_anfrage("/prompt", json.dumps({"prompt": a}).encode(), {"Content-Type": "application/json"}))["prompt_id"]
    ende = time.time() + warten
    while time.time() < ende:
        stand = json.loads(_anfrage("/history/" + nr)).get(nr)
        if stand and stand["status"]["status_str"] == "error":
            raise RuntimeError("ComfyUI: " + json.dumps(stand["status"]["messages"][-1])[:600])
        if stand and stand["status"].get("completed"):
            return [np.asarray(Image.open(io.BytesIO(_anfrage("/view?" + urllib.parse.urlencode(stand["outputs"][k]["images"][0])))).convert("RGB"))
                    for k in (("5", "12") if motiv else ("5",))]
        time.sleep(0.5)
    raise TimeoutError("ComfyUI braucht länger als %d s" % warten)


def _vorlage(name):
    """Vorlage mit fortgesetztem Rand; durchsichtige Stellen gefüllt, bei Flächen ohne Ausschnitt abgedunkelt (Fugen)"""
    a = np.asarray(Image.open(QUELLE / (name + ".png")).convert("RGBA"))
    rgb, leer = a[..., :3].astype(np.float32), a[..., 3] < 128
    if leer.any() and not leer.all():
        i = nd.distance_transform_edt(leer, return_distances=False, return_indices=True)
        rgb = rgb[tuple(i)]
        if name.lower() not in freigestellt():
            rgb = rgb * np.where(leer, 0.3, 1)[..., None]
    h, b = leer.shape
    # gekachelte Texturen gehen über den Rand weiter, die anderen werden gespiegelt
    art = []
    for achse in (0, 1):
        v = np.moveaxis(rgb, achse, 0)
        art.append("wrap" if len(v) > RAND and np.abs(v[0] - v[-1]).mean() < 1.4 * np.abs(np.diff(v, axis=0)).mean() + 1 else "symmetric")
    p = np.pad(rgb, ((RAND, RAND + (-h) % 8), (0, 0), (0, 0)), mode=art[0])
    p = np.pad(p, ((0, 0), (RAND, RAND + (-b) % 8), (0, 0)), mode=art[1])
    return Image.fromarray(p.astype(np.uint8)), b, h


def rechnen(name, motiv):
    bild, b, h = _vorlage(name)
    for versuch in range(3):      # ComfyUI setzt bei langen Reihen gelegentlich einmal aus
        try:
            felder = _rechnen(bild, motiv)
            break
        except (RuntimeError, OSError) as fehler:
            if versuch == 2:
                raise
            print("%s: noch ein Versuch (%s)" % (name, str(fehler)[:160]), flush=True)
            time.sleep(5)
    for k, a in enumerate(felder):
        Image.fromarray(a[RAND * 4:(RAND + h) * 4, RAND * 4:(RAND + b) * 4]).save(ZWISCHEN / ("%s%s.png" % (name, ("", "_fein")[k])))


def mischen(name, anteil):
    """Ebene aus den Zwischenbildern"""
    r = np.asarray(Image.open(ZWISCHEN / (name + ".png"))).astype(np.float32)
    datei = ZWISCHEN / (name + "_fein.png")
    if anteil and datei.exists():
        s = np.asarray(Image.open(datei)).astype(np.float32)
        d = (s - nd.gaussian_filter(s, (8, 8, 0)) - r + nd.gaussian_filter(r, (8, 8, 0))).mean(2, keepdims=True)
        # zum Rand hin auslaufen, damit Kacheln keine Naht bekommen
        w = [np.clip((np.minimum(np.arange(n), n - 1 - np.arange(n)) + 0.5) / 8, 0, 1) for n in d.shape[:2]]
        r = r + anteil * np.clip(d, -28, 28) * (w[0][:, None] * w[1][None])[..., None]
    h, b = r.shape[0] // 2, r.shape[1] // 2
    ziel = np.clip(r, 0, 255).reshape(h, 2, b, 2, 3).mean((1, 3))
    grund, maske = grundform(Image.open(QUELLE / (name + ".png")))
    hell = np.array([0.299, 0.587, 0.114], np.float32)
    z, g = ziel @ hell, grund @ hell
    deck = np.where(z < g, 1 - (z + 1) / (g + 1), (z - g) / (256 - g))
    deck = np.where(np.abs(z - g) < 1.5, 0, np.round(np.clip(deck, 0, 1) * 63) / 63)
    a = np.dstack([np.where((z > g) & (deck > 0), 255, 0), deck * 255 * maske]).round().astype(np.uint8)
    verschliessen(Image.fromarray(a, "LA"), name)


def bogen(namen, ziel, faktor, breite=1900):
    """Vergleich: Vorlage neben neuer Textur, beide gleich groß"""
    x = y = zeile = 0
    orte = []
    for n in namen:
        k = Image.open(QUELLE / (n + ".png")).convert("RGBA")
        g = zusammensetzen(k, oeffnen(n))
        w, h = g.width * faktor, g.height * faktor
        t = Image.new("RGB", (w * 2 + 4, h), (60, 0, 60))
        for i, q in enumerate((k, g)):
            q = q.resize((w, h), Image.NEAREST)
            t.paste(q, (i * (w + 4), 0), q)
        if x and x + t.width > breite:
            x, y, zeile = 0, y + zeile + 8, 0
        orte.append((x, y, t))
        x, zeile = x + t.width + 12, max(zeile, h)
    aus = Image.new("RGB", (max(o[0] + o[2].width for o in orte), y + zeile), (30, 0, 30))
    for ox, oy, t in orte:
        aus.paste(t, (ox, oy))
    aus.save(REPO / ziel)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--nur", help="nur diese Texturen, durch Komma getrennt")
    ap.add_argument("--neu", action="store_true", help="vorhandene Zwischenbilder neu rechnen")
    ap.add_argument("--nur-mischen", action="store_true", help="nichts rechnen, nur Ebenen aus den Zwischenbildern")
    ap.add_argument("--bogen", help="Vergleichsbild (Vorlage, neu) hierhin schreiben")
    ap.add_argument("--faktor", type=int, default=2)
    a = ap.parse_args()
    ZWISCHEN.mkdir(parents=True, exist_ok=True)
    EBENEN.mkdir(parents=True, exist_ok=True)
    fertig, beginn = [], time.time()
    for name in a.nur.split(",") if a.nur else [p.stem for p in sorted(QUELLE.glob("*.png"))]:
        wert = einstellung(name)
        if wert is None:
            continue
        motiv, anteil = wert
        if not a.nur_mischen and (a.neu or not (ZWISCHEN / (name + ("_fein" if anteil else "") + ".png")).exists()):
            rechnen(name, motiv if anteil else "")
        mischen(name, anteil)
        fertig.append(name)
        if len(fertig) % 20 == 0:
            print("%d Texturen, %.0f s" % (len(fertig), time.time() - beginn), flush=True)
    print("%d Ebenen -> %s (%.0f s)" % (len(fertig), EBENEN.relative_to(REPO), time.time() - beginn))
    if a.bogen:
        bogen(fertig, a.bogen, a.faktor)
    return 0


if __name__ == "__main__":
    sys.exit(main())
