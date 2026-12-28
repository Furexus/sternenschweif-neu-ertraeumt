#!/usr/bin/env python3
"""koepfe_bilder.py - Köpfe der Dungeontafeln ausarbeiten: aus den Rohformen (`koepfe.py`) werden gealterter Stein, Holz, Bronze

    python tools/koepfe_bilder.py --proben screens/koepfe.png [--nur daemon] [--staerken 0.45,0.6] [--saaten 1,2]
    python tools/koepfe_bilder.py [--nur daemon]             # die Auswahl aus BILDER -> tools/daten/koepfe/bilder/

Läuft nur beim Entwickeln und braucht ein örtliches ComfyUI (wie `texturen_aussicht.py`). Vorlage ist allein die eigene Rohform aus
CC0-Modellen, nie ein Bild des Originals. Umriss und Tiefe bleiben die der Rohform.
"""
import argparse
import io
import json
import time
import urllib.parse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import tafel
from koepfe import kopf
from texturen_ebene import MODELL, _anfrage, _hochladen

ZIEL = Path(__file__).parent / "daten" / "koepfe" / "bilder"
STIL = "%s, front view, centered, museum photograph, natural weathered material, chipped, fine cracks, dramatic side light, plain dark background, highly detailed"
OHNE = "cartoon, plastic, clay, smooth, toy, cgi, text, watermark, frame, modern, glasses, blurry, deformed, extra eyes, saturated colors, skin, photo of a person"
OHNE_BILD = "text, watermark, frame, people, cartoon, vector art, flat, modern, photo, buildings, neon, oversharpened"
GEMALT = ", traditional oil painting, painterly brushwork, muted natural colors, soft hazy light, fantasy landscape background"
FREI = ", muted natural colors, isolated on a plain white background, no shadow"
STEIN = [(168, 158, 146)] * 8
## Name -> (Rohform, Farben der Stoffe, Beschreibung, Stärke, Saat)
BILDER = {
    "frau": ("frau", STEIN, "ancient carved limestone head of a serene woman, classical sculpture, wavy hair, blank stone eyes", 0.5, 1),
    "goettin": ("goettin", STEIN, "ancient carved limestone head of a goddess with long flowing curly hair, classical sculpture, blank stone eyes", 0.45, 1),
    "zwerg": ("zwerg", STEIN, "ancient carved stone head of an angry old dwarf king, wild hair, huge curly beard and moustache, deep furrowed brow, blank stone eyes, relief sculpture", 0.5, 1),
    "schrei": ("schrei", STEIN, "ancient carved stone head of a screaming man in terror, wide open mouth, furrowed brow, deep eye sockets, grotesque mascaron, relief sculpture", 0.5, 1),
    "schmal": ("schmal", STEIN, "ancient carved stone head of a gaunt sinister elf king, narrow face, sunken cheeks, slanted brows, blank stone eyes, relief sculpture", 0.45, 1),
    "daemon": ("daemon", STEIN, "ancient carved stone gargoyle demon head, long curved horns, snarling open mouth with fangs, bat ears, menacing, gothic grotesque sculpture", 0.5, 1),
    "krieger": ("krieger", [(196, 128, 72), (128, 66, 24), (222, 204, 160), (24, 10, 6), (112, 108, 104), (206, 186, 146), (160, 116, 50), (230, 220, 200)],
                "painted wood carving of a fierce laughing viking warrior, iron helmet with horns, brass band, braided red beard, tavern figurehead", 0.5, 1),
    "schaedel": ("schaedel", [(206, 184, 140)] * 2 + [(226, 208, 168), (14, 8, 6)] + [(206, 184, 140)] * 4, "real human skull, old yellowed bone, cracks, museum specimen", 0.45, 1),
    "bueste": ("bueste", [(176, 130, 62)] * 8, "antique bronze bust of a horned man, dark patina, classical sculpture", 0.45, 1),
    # ganze Figuren: Rohform ist die gebaute Tafel
    "f3dwarf": ("tafel", None, "carved dark stone statue of a stout dwarf king, horned helmet, long beard, arms at his sides, wide belt, squatting guardian, relief sculpture", 0.45, 1),
    "f1stat4": ("tafel", None, "carved dark stone statue of a hooded monk in a long black robe holding a chalice with both hands, pale gaunt face, gothic sculpture", 0.45, 2),
    "k5fount1": ("tafel", None, "carved stone gargoyle fountain, crouching horned demon with bat wings, open mouth, gothic cathedral sculpture", 0.55, 1),
    "z1box2": ("tafel", None, "snarling wolf beast crouching in the dark, brown fur, bared fangs, side view, oil painting", 0.5, 1),
    "z1stat1": ("tafel", None, "dark brown oak wood carving relief panel, monochrome wood, snarling demonic reaper with horned helmet holding a big scythe, black raven sitting on his shoulder", 0.65, 1),
    "z1stat2": ("tafel", None, "dark brown oak wood carving relief panel, monochrome wood, huge grinning face of a fierce orc warrior with horned iron helmet, bared teeth, evil slanted eyes, round spiked pauldrons", 0.55, 1),
    "z1exit1": ("tafel", None, "|nordic highland valley in bright morning light, snowy grey rocky mountains, dark fir forest, meadow with winding dirt path, bare old tree at the right, pale blue sky" + GEMALT, 0.5, 2),
    "z1exit2": ("tafel", None, "|nordic highland valley at night, moonlight, dark blue sky with few stars, black rocky mountains, dark fir forest, winding path, bare old tree at the right" + GEMALT, 0.5, 2),
    # freie Bilder ohne Rohform (Größe in Bildpunkten), vor hellem Grund zum Freistellen
    "barrier1": ((512, 768), None, "|full body fantasy painting of a stout medieval viking guard standing, horned helmet, steel breastplate, round black shield, curved sabre in hand, red leather boots, front view" + FREI, 1.0, 1),
    "barrier2": ((960, 384), None, "|three round medieval canvas tents side by side in a row, brown ochre cloth, military camp, small pennants, fantasy painting" + FREI, 1.0, 3),
    "hensger": ((704, 768), None, "|full body fantasy painting of a 17th century wanderer with long brown hair and beard sitting on the ground leaning back, one knee up, red leather vest, grey shirt, red trousers, boots, dagger" + FREI, 1.0, 1),
    "traeger": ((512, 768), None, "|full body golden statue of the titan atlas wearing a tunic and sandals, both arms raised high above his head holding up the sky, one leg forward, polished gold, baroque sculpture" + FREI, 1.0, 3),
    "kartusche": ((512, 640), None, "|carved green and cream marble relief wall panel, coat of arms shield with a human skull in the centre, symmetrical hanging pearl garlands left and right, ribbon bow below, baroque stucco ornament, front view, flat even lighting", 1.0, 1),
    "k2skelet": ("tafel", None, "standing real human skeleton, old yellowed bones, anatomical, full body, skull, ribcage, black background", 0.5, 1),
    "f2sk02": ("tafel", None, "human skeleton seen from behind, back view, spine, shoulder blades, back of the skull, old yellowed bones, hanging, black background", 0.5, 1),
    "ph_skel1": ("tafel", None, "human skeleton hanging in chains by the wrists, arms up, old yellowed bones, dungeon, black background", 0.5, 2),
}
GRUND = (30, 28, 27)
KANTE = 768                # längste Seite beim Rechnen


def rohbild(name):
    form, farben, *_ = BILDER[name]
    if isinstance(form, tuple):
        return Image.new("RGB", form, (255, 255, 255)), 0
    if form == "tafel":
        import dungeon_tafeln  # noqa: F401 - meldet die Tafeln an
        tafel.ROH = True
        f, n, _ = tafel.TAFEL[name]
        t = f(n)
        return Image.fromarray(np.where(t.alpha[..., None], t.bild(), np.array(GRUND, float)).astype(np.uint8)).resize((round(t.w * 5), round(t.h * 5)), Image.LANCZOS), 0
    z, art, licht, m = kopf(form)
    a = np.array(farben, float)[art] * licht[..., None] * 1.02
    a = np.where(m[..., None], a, np.array(GRUND, float))
    rand = 24
    a = np.pad(a, ((rand, rand), (rand, rand), (0, 0)), mode="constant")
    a[:rand], a[-rand:], a[:, :rand], a[:, -rand:] = GRUND, GRUND, GRUND, GRUND
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), rand


def rechnen(name, staerke, saat, warten=300):
    roh, rand = rohbild(name)
    f = KANTE / max(roh.size)
    b, h = (round(s * f / 64) * 64 for s in roh.size)
    a = {"1": {"class_type": "LoadImage", "inputs": {"image": _hochladen(roh.resize((b, h), Image.LANCZOS)) + " [temp]"}},
         "2": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": MODELL}},
         "3": {"class_type": "VAEEncode", "inputs": {"pixels": ["1", 0], "vae": ["2", 2]}},
         "4": {"class_type": "CLIPTextEncode", "inputs": {"text": BILDER[name][2][1:] if BILDER[name][2][0] == "|" else STIL % BILDER[name][2], "clip": ["2", 1]}},
         "5": {"class_type": "CLIPTextEncode", "inputs": {"text": OHNE_BILD if BILDER[name][2][0] == "|" else OHNE, "clip": ["2", 1]}},
         "6": {"class_type": "KSampler", "inputs": {"model": ["2", 0], "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["3", 0], "seed": saat,
               "steps": 16, "cfg": 2.0, "sampler_name": "lcm", "scheduler": "sgm_uniform", "denoise": staerke}},
         "7": {"class_type": "VAEDecode", "inputs": {"samples": ["6", 0], "vae": ["2", 2]}},
         "8": {"class_type": "PreviewImage", "inputs": {"images": ["7", 0]}}}
    nr = json.loads(_anfrage("/prompt", json.dumps({"prompt": a}).encode(), {"Content-Type": "application/json"}))["prompt_id"]
    ende = time.time() + warten
    while time.time() < ende:
        stand = json.loads(_anfrage("/history/" + nr)).get(nr)
        if stand and stand["status"]["status_str"] == "error":
            raise RuntimeError("ComfyUI: " + json.dumps(stand["status"]["messages"][-1])[:600])
        if stand and stand["status"].get("completed"):
            ort = urllib.parse.urlencode(stand["outputs"]["8"]["images"][0])
            bild = Image.open(io.BytesIO(_anfrage("/view?" + ort))).convert("RGB").resize(roh.size, Image.LANCZOS)
            return bild.crop((rand, rand, roh.width - rand, roh.height - rand))
        time.sleep(0.4)
    raise TimeoutError("ComfyUI braucht länger als %d s" % warten)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--nur", default=",".join(BILDER))
    a.add_argument("--proben")
    a.add_argument("--staerken", default="0.45,0.6")
    a.add_argument("--saaten", default="1,2")
    a = a.parse_args()
    namen = a.nur.split(",")
    if a.proben:
        wahl = [(float(s), int(n)) for s in a.staerken.split(",") for n in a.saaten.split(",")]
        with ThreadPoolExecutor(3) as p:
            bilder = list(p.map(lambda w: rechnen(*w), [(n, *w) for n in namen for w in wahl]))
        s = len(wahl) + 1
        aus = Image.new("RGB", (s * 300, len(namen) * 330))
        for y, n in enumerate(namen):
            for x in range(s):
                b = rohbild(n)[0] if x == 0 else bilder[y * len(wahl) + x - 1]
                b.thumbnail((298, 314))
                aus.paste(b, (x * 300, y * 330 + 14))
                ImageDraw.Draw(aus).text((x * 300, y * 330), n if x == 0 else "%s %.2f/%d" % (n, *wahl[x - 1]), fill=(255, 255, 0))
        aus.save(a.proben)
        return
    ZIEL.mkdir(parents=True, exist_ok=True)
    for n in namen:
        rechnen(n, *BILDER[n][3:]).save(ZIEL / f"{n}.jpg", quality=92)
        print(n)


if __name__ == "__main__":
    main()
