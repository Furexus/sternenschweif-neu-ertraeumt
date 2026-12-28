"""Höhenbilder von Köpfen aus CC0-Modellen (Quellen: tools/daten/koepfe/QUELLEN.md): jedes Modell wird gedreht, zugeschnitten und
von vorn abgetastet. Nur nötig, wenn eine Vorlage dazukommt oder sich ihre Lage ändert; die Bilder liegen im Repo.

    python tools/koepfe_vorlagen.py <Ordner mit den Modellen> [--bogen screens/koepfe.png]
"""
from __future__ import annotations

import argparse
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ZIEL = Path(__file__).parent / "daten" / "koepfe"
GROSS = 400
# Name: Datei, Grundstellung (Drehung um x), behalten ab/bis (Anteil der Höhe), Drehung um y, x, z in Grad
KOEPFE = {
    "mann": ("marble_bust_01.gltf", 0, 0.53, 1.0, (15, -3, 1)),
    "bueste": ("marble_bust_01.gltf", 0, 0.17, 1.0, (12, 0, 0)),
    "streng": ("caracalla.stl", 0, 0.62, 1.0, (-58, -10, -14)),
    "frau": ("slave.stl", -90, 0.862, 1.0, (-48, -18, 2)),
    "loewe": ("lion_head.gltf", 0, 0.10, 1.0, (0, 0, 0)),
    "stier": ("bull_head.gltf", 0, 0.40, 1.0, (0, 0, 0)),
}


def gltf(pfad):
    d, roh = json.loads(pfad.read_text(encoding="utf8")), pfad.with_suffix(".bin").read_bytes()
    art = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}

    def lesen(i, n):
        a = d["accessors"][i]
        v = d["bufferViews"][a["bufferView"]]
        typ = np.dtype(art[a["componentType"]])
        ab, schritt = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", typ.itemsize * n)
        stellen = np.arange(a["count"])[:, None] * schritt + np.arange(typ.itemsize * n) + ab
        return np.frombuffer(roh, np.uint8)[stellen].copy().view(typ).reshape(-1, n)
    ecken, flaechen, zahl = [], [], 0
    for netz in d["meshes"]:
        for teil in netz["primitives"]:
            v = lesen(teil["attributes"]["POSITION"], 3)
            flaechen.append(lesen(teil["indices"], 1).reshape(-1, 3).astype(int) + zahl)
            ecken.append(v)
            zahl += len(v)
    return np.concatenate(ecken).astype(float)[np.concatenate(flaechen)]


def stl(pfad):
    b = pfad.read_bytes()
    n = struct.unpack("<I", b[80:84])[0]
    return np.frombuffer(b, np.dtype([("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]), n, 84)["v"].astype(float)


def drehung(x, y, z):
    (a, b, c) = np.radians([x, y, z])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    ry = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (rz @ rx @ ry).T


def abtasten(dreiecke, gross=GROSS):
    """Höhe zum Betrachter hin in Bildpunkten (x rechts, y oben, z nach vorn), nan = leer"""
    p = dreiecke.reshape(-1, 3)
    unten, oben = p.min(0), p.max(0)
    s = gross / max(oben[0] - unten[0], oben[1] - unten[1])
    b, h = (np.ceil((oben - unten)[:2] * s)).astype(int)
    q = np.stack([(dreiecke[..., 0] - unten[0]) * s, (oben[1] - dreiecke[..., 1]) * s, dreiecke[..., 2] * s], -1)
    lang = np.maximum(np.ptp(q[..., 0], 1), np.ptp(q[..., 1], 1))
    stufe = np.clip(np.ceil(np.log2(np.maximum(lang, 1) / 0.8)), 0, 10).astype(int)
    z = np.full(b * h, -1e9)
    for n in np.unique(stufe):
        k = 2 ** n
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1))
        i, j = i[i + j <= k] / k, j[i + j <= k] / k
        teil = q[stufe == n]
        menge = max(1, 4_000_000 // len(i))
        for a in range(0, len(teil), menge):
            r = teil[a:a + menge]
            g = (r[:, None, 0] + (r[:, 1] - r[:, 0])[:, None] * i[None, :, None] + (r[:, 2] - r[:, 0])[:, None] * j[None, :, None]).reshape(-1, 3)
            np.maximum.at(z, np.clip(g[:, 1].astype(int), 0, h - 1) * b + np.clip(g[:, 0].astype(int), 0, b - 1), g[:, 2])
    z[z < -1e8] = np.nan
    return z.reshape(h, b)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("modelle", type=Path)
    a.add_argument("--bogen")
    a = a.parse_args()
    ZIEL.mkdir(parents=True, exist_ok=True)
    bilder = []
    for name, (datei, grund, ab, bis, (y, x, z)) in KOEPFE.items():
        d = (gltf if datei.endswith("gltf") else stl)(a.modelle / datei) @ drehung(grund, 0, 0)
        hoehe = d[..., 1]
        lo, spanne = hoehe.min(), np.ptp(hoehe)
        d = d[((hoehe > lo + spanne * ab) & (hoehe <= lo + spanne * bis)).all(1)] @ drehung(0, y, 0) @ drehung(x, 0, 0) @ drehung(0, 0, z)
        bild = abtasten(d)
        leer = np.isnan(bild)
        bild = np.where(leer, 0, (bild - np.nanmin(bild)) * 100 + 1).astype(np.uint16)              # Hundertstel Bildpunkte, 0 = leer
        Image.fromarray(bild).save(ZIEL / f"{name}.png", optimize=True)
        bilder.append(bild)
    if a.bogen:
        w = Image.new("L", (GROSS * len(bilder), GROSS))
        for i, b in enumerate(bilder):
            gy, gx = np.gradient(b / 100.0)
            w.paste(Image.fromarray((np.clip((gy * 0.6 + gx * 0.4 + 0.7) / np.sqrt(gx ** 2 + gy ** 2 + 1), 0, 1) * 255 * (b > 0)).astype(np.uint8)), (i * GROSS, 0))
        w.save(a.bogen)


if __name__ == "__main__":
    main()
