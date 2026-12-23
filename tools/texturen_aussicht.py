#!/usr/bin/env python3
"""texturen_aussicht.py - eigene Bilder für den Blick aus einem Dungeon nach draußen (große 3D-Texturen)

    python tools/texturen_aussicht.py --proben screens/aussicht.png [--nur z1exit1] [--staerken 0.65,0.8] [--saaten 1,2,3]
    python tools/texturen_aussicht.py [--nur z1exit1]       # die Auswahl aus BILDER -> godot/assets/eigen/textures_large/eigene/

Läuft nur beim Entwickeln und braucht ein örtliches ComfyUI wie `texturen_ebene.py`. Anders als dort entsteht hier ein neues
Bild: Die Vorlage gibt nur den groben Aufbau vor, das Ergebnis wird eingepasst und sonst nicht verändert (keine Palette).
`texturen_gross.py` nimmt es statt Grundform und Ebene; es liegt verschlüsselt im Repository wie die Ebenen.
"""
import argparse
import io
import json
import sys
import time
import urllib.parse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).resolve().parent))
from texturen_ebene import HOCH, MODELL, _anfrage, _hochladen  # noqa: E402
from texturen_gross import EIGENE, QUELLE, REPO, grundform, verschliessen  # noqa: E402

STIL = "%s, traditional oil painting, painterly soft brushwork, muted natural earthy colors, soft hazy light, fantasy landscape background"
OHNE = ("people, text, watermark, frame, border, arch, cartoon, comic, engraving, ink lines, outlines, oversharpened, high contrast, "
        "neon, saturated, photo, modern, tall buildings, towers, castle, storm clouds")
## Name -> (Beschreibung, Rechengröße, Stärke, Saat)
BILDER = {
    "z1exit1": ("nordic highland valley in bright soft morning daylight, old weathered grey brown bare trees with fine branches left and right, "
                "winding dirt path through heather and moss, a few grey rocks, misty blue grey mountains in the distance, bright pale blue sky with light white clouds",
                (768, 536), 0.64, 3),
    "z1exit2": ("barren rocky valley at night, black silhouettes of gnarled dead leafless trees left and right, stony path leading to "
                "distant mountains, moonlit clouds, few stars, dim grey blue light", (768, 536), 0.35, 2),
    "b1city01": ("dwarven town, small squat single storey stone cottages with low tiled roofs and tiny round doors left and right, massive "
                 "rough stone blocks, wide empty town square, small stone temple at the far end, red brown cobblestone pavement, blue sky "
                 "with white clouds", (832, 536), 0.26, 1),
}
## Größe im Spiel: Vom Feld davor ist ein Texturpunkt genau ein Bildpunkt (`WIDE_VIEW_SCALE` in map_loader.gd)
GROESSE = {"z1exit1": (460, 320), "z1exit2": (460, 320), "b1city01": (636, 507)}
## Höhen im Bild (neu, gerechnet), 0 = oben: Das Spiel rückt die Bilder etwas heran (`WIDE_VIEW_SCALE`),
## damit neben ihnen keine Mauer mehr zu sehen ist. Die Häuser der Stadt rücken dafür tiefer, sonst fehlten ihre Dächer
HOEHEN = {"b1city01": ((0, 0.46, 0.76, 1), (0, 0.35, 0.65, 1))}


## Zweiter Durchgang in höherer Auflösung (Größe, Stärke), wenn der erste bei wenig Stärke noch weich ist
SCHARF = {"b1city01": ((1248, 808), 0.3)}


def rechnen(name, staerke, saat, warten=900):
    motiv, (b, h), _, _ = BILDER[name]
    bild = Image.open(QUELLE / (name + ".png"))
    if name == "z1exit2":      # das Modell zeigt nur die oberen Zeilen
        bild = bild.crop((0, 0, bild.width, 97))
    # durchsichtige Ecken (dahinter liegt der Torbogen) mit der nächsten Farbe füllen, sonst werden sie schwarz
    leer = np.asarray(bild.convert("RGBA"))[..., 3] < 128
    if leer.any():
        i = nd.distance_transform_edt(leer, return_distances=False, return_indices=True)
        voll = np.asarray(bild.convert("RGB"))[tuple(i)].astype(np.float32)
        weich = nd.gaussian_filter(voll, (12, 12, 0))
        bild = Image.fromarray(np.where(leer[..., None], weich, voll).astype(np.uint8))
    rgb, _ = grundform(bild)
    vorlage = Image.fromarray(rgb.astype(np.uint8)).resize((b, h), Image.BICUBIC)
    a = {"1": {"class_type": "LoadImage", "inputs": {"image": _hochladen(vorlage) + " [temp]"}},
         "2": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": MODELL}},
         "3": {"class_type": "VAEEncode", "inputs": {"pixels": ["1", 0], "vae": ["2", 2]}},
         "4": {"class_type": "CLIPTextEncode", "inputs": {"text": STIL % motiv, "clip": ["2", 1]}},
         "5": {"class_type": "CLIPTextEncode", "inputs": {"text": OHNE, "clip": ["2", 1]}},
         "6": {"class_type": "KSampler", "inputs": {"model": ["2", 0], "positive": ["4", 0], "negative": ["5", 0],
               "latent_image": ["3", 0], "seed": saat, "steps": 14, "cfg": 2.0, "sampler_name": "lcm",
               "scheduler": "sgm_uniform", "denoise": staerke}},
         "7": {"class_type": "VAEDecode", "inputs": {"samples": ["6", 0], "vae": ["2", 2]}},
         "8": {"class_type": "PreviewImage", "inputs": {"images": ["7", 0]}}}
    if name in SCHARF:
        (gb, gh), nochmal = SCHARF[name]
        a["9"] = {"class_type": "UpscaleModelLoader", "inputs": {"model_name": HOCH[0]}}
        a["10"] = {"class_type": "ImageUpscaleWithModel", "inputs": {"upscale_model": ["9", 0], "image": ["7", 0]}}
        a["11"] = {"class_type": "ImageScale", "inputs": {"image": ["10", 0], "upscale_method": "lanczos", "width": gb, "height": gh,
                   "crop": "disabled"}}
        a["12"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["11", 0], "vae": ["2", 2]}}
        a["13"] = {"class_type": "KSampler", "inputs": dict(a["6"]["inputs"], latent_image=["12", 0], denoise=nochmal)}
        a["14"] = {"class_type": "VAEDecode", "inputs": {"samples": ["13", 0], "vae": ["2", 2]}}
        a["8"]["inputs"]["images"] = ["14", 0]
    nr = json.loads(_anfrage("/prompt", json.dumps({"prompt": a}).encode(), {"Content-Type": "application/json"}))["prompt_id"]
    ende = time.time() + warten
    while time.time() < ende:
        stand = json.loads(_anfrage("/history/" + nr)).get(nr)
        if stand and stand["status"]["status_str"] == "error":
            raise RuntimeError("ComfyUI: " + json.dumps(stand["status"]["messages"][-1])[:600])
        if stand and stand["status"].get("completed"):
            ort = urllib.parse.urlencode(stand["outputs"]["8"]["images"][0])
            return Image.open(io.BytesIO(_anfrage("/view?" + ort))).convert("RGB")
        time.sleep(0.5)
    raise TimeoutError("ComfyUI braucht länger als %d s" % warten)


def einpassen(name, bild):
    """Auf die Größe im Spiel bringen"""
    if name in HOEHEN:
        a = np.asarray(bild).astype(np.float32)
        y = np.interp(np.linspace(0, 1, bild.height), *HOEHEN[name]) * (bild.height - 1)
        u = np.minimum(y.astype(int), bild.height - 2)
        t = (y - u)[:, None, None]
        bild = Image.fromarray((a[u] * (1 - t) + a[u + 1] * t).astype(np.uint8))
    return bild.resize(GROESSE[name], Image.LANCZOS)


def proben(namen, staerken, saaten, ziel):
    reihen = []
    for name in namen:
        for s in staerken:
            reihen.append([(("%s %.2f/%d" % (name, s, n)), rechnen(name, s, n).resize((480, 330), Image.LANCZOS)) for n in saaten])
    aus = Image.new("RGB", (484 * len(saaten), 334 * len(reihen)))
    for y, reihe in enumerate(reihen):
        for x, (text, bild) in enumerate(reihe):
            aus.paste(bild, (x * 484, y * 334))
            ImageDraw.Draw(aus).text((x * 484 + 5, y * 334 + 4), text, fill=(255, 255, 0))
    aus.save(REPO / ziel)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--nur", help="nur diese Bilder, durch Komma getrennt")
    ap.add_argument("--proben", help="nichts übernehmen, Varianten als ein Bild hierhin schreiben")
    ap.add_argument("--staerken", default="0.65,0.8")
    ap.add_argument("--saaten", default="1,2,3")
    a = ap.parse_args()
    namen = a.nur.split(",") if a.nur else list(BILDER)
    if a.proben:
        proben(namen, [float(s) for s in a.staerken.split(",")], [int(s) for s in a.saaten.split(",")], a.proben)
        return 0
    EIGENE.mkdir(parents=True, exist_ok=True)
    for name in namen:
        verschliessen(einpassen(name, rechnen(name, *BILDER[name][2:])), name, EIGENE)
        print("%s -> %s" % (name, EIGENE.relative_to(REPO)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
