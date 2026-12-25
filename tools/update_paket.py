#!/usr/bin/env python3
"""update_paket.py - Release-ZIP mit einzeln ladbaren Teilstücken und die Beschreibung `update.json` (Updatefunktion im Spiel)

Das ZIP bleibt eine ganz normale Datei zum Entpacken. Sein Inhalt ist aber in Teilstücke geschnitten, deren Grenzen am Inhalt
hängen (gleitende Prüfsumme): Ändert sich in einer Datei etwas, bleiben die Stücke davor und dahinter gleich. Nach jedem
Stück setzt der Packer neu auf, dadurch lässt sich jedes für sich entpacken. `update.json` nennt je Datei ihre Stücke mit
Prüfsumme und Lage im ZIP; das Spiel (`godot/core/updater.gd`) lädt nur die Stücke, die ihm fehlen, mit Teilabrufen
aus genau dem ZIP, das auch neue Spieler laden. Von welcher Version aus aktualisiert wird, ist gleich.

`dateien.json` im Spielordner ist die Liste der installierten Dateien mit ihren Stücken (ohne Lage).

    python tools/update_paket.py --pruefen build/release     # jedes Stück des ZIPs nach update.json entpacken und vergleichen
    python tools/update_paket.py --ersparnis <alter Ordner> build/release    # wie viel ein Update von dort laden würde
"""
import argparse
import hashlib
import json
import re
import sys
import zipfile
import zlib
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parent.parent
LISTE = "dateien.json"
BESCHREIBUNG = "update.json"
FORMAT = 1
KLEINSTES, GROESSTES = 16 * 1024, 256 * 1024
MASKE = np.uint32(0xFFFF0000)   # im Mittel 64 KB zwischen zwei Grenzen
BLOCK = 8 * 1024 * 1024
# feste Zufallstabelle der gleitenden Prüfsumme: nie ändern, sonst passt kein Stück mehr zu alten Installationen
TABELLE = np.array([int.from_bytes(hashlib.sha256(b"sternenschweif %d" % i).digest()[:4], "little") for i in range(256)],
                   dtype=np.uint32)


def grenzen(daten):
    """Enden der Teilstücke; die Prüfsumme an jeder Stelle hängt nur an den 32 Bytes davor"""
    n = len(daten)
    bytes_ = np.frombuffer(daten, dtype=np.uint8)
    stellen = []
    for anfang in range(0, n, BLOCK):
        von = max(0, anfang - 31)
        h = TABELLE[bytes_[von:anfang + BLOCK]]
        for schritt in (1, 2, 4, 8, 16):
            verschoben = np.zeros_like(h)
            verschoben[schritt:] = h[:-schritt] << np.uint32(schritt)
            h = h + verschoben
        treffer = np.flatnonzero((h & MASKE) == 0) + von + 1
        stellen.append(treffer[treffer > anfang])
    enden, letztes = [], 0
    for s in (np.concatenate(stellen).tolist() if stellen else []) + [n]:
        while s - letztes > GROESSTES:
            letztes += GROESSTES
            enden.append(letztes)
        if s - letztes >= KLEINSTES or s == n and s > letztes:
            enden.append(s)
            letztes = s
    return enden


def stuecke(daten):
    """[(Anfang, Ende, Prüfsumme)]"""
    anfang, out = 0, []
    for ende in grenzen(daten):
        out.append((anfang, ende, hashlib.sha256(daten[anfang:ende]).hexdigest()[:32]))
        anfang = ende
    return out


class _Stueckweise:
    """Packer für zipfile: nach jedem Schreiben ein vollständiger Neuansatz"""

    def __init__(self):
        self.z = zlib.compressobj(9, zlib.DEFLATED, -15)

    def compress(self, daten):
        return self.z.compress(daten) + self.z.flush(zlib.Z_FULL_FLUSH)

    def flush(self):
        return self.z.flush()


def dateien_in(ordner):
    return {p.relative_to(ordner).as_posix(): p for p in sorted(Path(ordner).rglob("*")) if p.is_file()}


def liste_schreiben(ordner, version):
    """dateien.json für einen Spielordner"""
    eintraege = {}
    for name, pfad in dateien_in(ordner).items():
        if name not in (LISTE, "nlt.pck", "update_quelle.txt"):
            daten = pfad.read_bytes()
            eintraege[name] = [[h, e - a] for a, e, h in stuecke(daten)]
    (Path(ordner) / LISTE).write_text(json.dumps({"format": FORMAT, "version": version, "files": eintraege}, separators=(",", ":")),
                                      encoding="utf-8")


def packen(ordner, archiv):
    """ZIP schreiben; liefert die Dateien für update.json: {Name: {size, sha256, chunks: [[Prüfsumme, Größe, Lage, gepackt, Adler]]}}"""
    ordner, archiv = Path(ordner), Path(archiv)
    beschreibung = {}
    with zipfile.ZipFile(archiv, "w", zipfile.ZIP_DEFLATED) as z:
        for name, pfad in dateien_in(ordner).items():
            daten = pfad.read_bytes()
            info = zipfile.ZipInfo.from_file(pfad, "%s/%s" % (ordner.name, name))
            info.compress_type = zipfile.ZIP_DEFLATED
            liste = []
            with z.open(info, "w") as ziel:
                ziel._compressor = _Stueckweise()
                for a, e, h in stuecke(daten):
                    vorher = z.fp.tell()
                    ziel.write(daten[a:e])
                    liste.append([h, e - a, vorher, z.fp.tell() - vorher, zlib.adler32(daten[a:e])])
            if name != LISTE:
                beschreibung[name] = {"size": len(daten), "sha256": hashlib.sha256(daten).hexdigest(), "chunks": liste}
    return beschreibung


def aenderungen():
    """Je Sprache [{version, items}] aus CHANGELOG.md / CHANGELOG.en.md, neueste zuerst"""
    out = {}
    for sprache, datei in (("de", "CHANGELOG.md"), ("en", "CHANGELOG.en.md")):
        versionen = []
        for zeile in (REPO / datei).read_text(encoding="utf-8").splitlines():
            m = re.match(r"## \[?([\d.]+)\]?", zeile)
            if m:
                versionen.append({"version": m.group(1), "items": []})
            elif versionen and zeile.startswith("- "):
                versionen[-1]["items"].append(zeile[2:].strip())
            elif versionen and zeile.startswith("  ") and zeile.strip() and versionen[-1]["items"]:
                versionen[-1]["items"][-1] += " " + zeile.strip()
        for v in versionen:   # im Spiel ohne Auszeichnung
            v["items"] = [re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", re.sub(r"[*`]", "", i)) for i in v["items"]]
        out[sprache] = versionen
    return out


def datenversion():
    text = (REPO / "godot" / "core" / "nlt_pack.gd").read_text(encoding="utf-8")
    return int(re.search(r"^const DATA_VERSION := (\d+)", text, re.M).group(1))


def beschreiben(ordner, archiv, version):
    """ZIP packen und update.json daneben schreiben"""
    liste_schreiben(ordner, version)
    dateien = packen(ordner, archiv)
    neu = aenderungen()
    for sprache, versionen in neu.items():
        if not versionen or versionen[0]["version"] != version:
            sys.exit("CHANGELOG (%s): oben steht nicht %s" % (sprache, version))
    ziel = Path(archiv).with_name(BESCHREIBUNG)
    ziel.write_text(json.dumps({"format": FORMAT, "version": version, "data_version": datenversion(), "archive": Path(archiv).name,
                                "archive_size": Path(archiv).stat().st_size, "changes": neu, "files": dateien},
                               ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    return ziel


def pruefen(release):
    """Jedes Stück wie das Spiel lesen: aus dem ZIP an der genannten Stelle, für sich entpackt"""
    release = Path(release)
    d = json.loads((release / BESCHREIBUNG).read_text(encoding="utf-8"))
    fehler = 0
    with open(release / d["archive"], "rb") as f, zipfile.ZipFile(release / d["archive"]) as z:
        if z.testzip():
            fehler += 1
        for name, eintrag in d["files"].items():
            ganz = hashlib.sha256()
            for h, groesse, lage, gepackt, adler in eintrag["chunks"]:
                f.seek(lage)
                daten = zlib.decompress(b"\x78\x01" + f.read(gepackt) + b"\x03\x00" + adler.to_bytes(4, "big"))
                fehler += len(daten) != groesse or hashlib.sha256(daten).hexdigest()[:32] != h
                ganz.update(daten)
            fehler += ganz.hexdigest() != eintrag["sha256"]
    return fehler


def ersparnis(alt, release):
    d = json.loads((Path(release) / BESCHREIBUNG).read_text(encoding="utf-8"))
    da = set()
    for name, pfad in dateien_in(alt).items():
        if name != "nlt.pck":
            da |= {h for _, _, h in stuecke(pfad.read_bytes())}
    summe, gesamt = 0, 0
    for name, eintrag in d["files"].items():
        fehlt = {c[0]: c[3] for c in eintrag["chunks"] if c[0] not in da}
        summe += sum(fehlt.values())
        gesamt += eintrag["size"]
        if fehlt:
            print("  %8.2f MB von %8.2f MB  %s" % (sum(fehlt.values()) / 1e6, eintrag["size"] / 1e6, name))
        da |= set(fehlt)
    print("zu laden: %.1f MB statt %.0f MB" % (summe / 1e6, d["archive_size"] / 1e6))


def probe(ordner):
    """Kleine Installation „alt“ und Release „neu“ für tests/CheckUpdater.tscn"""
    import random
    import shutil
    zufall, ordner = random.Random(7), Path(ordner)
    if ordner.exists():
        shutil.rmtree(ordner)
    alt, neu = ordner / "spiel", ordner / "release" / "Probe-9.9.9.9"
    gross = bytearray(zufall.randbytes(3_000_000) + b"Text " * 200_000)
    gleich, weg = zufall.randbytes(400_000), b"veraltet"
    for wo in (alt, neu):
        (wo / "unter").mkdir(parents=True)
        (wo / "gleich.bin").write_bytes(gleich)
    (alt / "gross.bin").write_bytes(gross)
    (alt / "unter" / "weg.txt").write_bytes(weg)
    (alt / "nlt.pck").write_bytes(b"bleibt")
    liste_schreiben(alt, "0.0.0.1")
    gross[1_000_000:1_000_010] = b"eingefuegt und verschoben"
    (neu / "gross.bin").write_bytes(gross + zufall.randbytes(200_000))
    (neu / "unter" / "neu.txt").write_bytes(b"neu")
    (neu / "leer.txt").write_bytes(b"")
    liste_schreiben(neu, "9.9.9.9")
    archiv = ordner / "release" / "Probe-9.9.9.9.zip"
    d = {"format": FORMAT, "version": "9.9.9.9", "data_version": 1, "archive": archiv.name, "files": packen(neu, archiv),
         "changes": {s: [{"version": "9.9.9.9", "items": ["Neu"]}, {"version": "0.0.0.1", "items": ["Alt"]}] for s in ("de", "en")}}
    (ordner / "release" / BESCHREIBUNG).write_text(json.dumps(d), encoding="utf-8")


def server(ordner, port):
    """Kleiner Server mit Weiterleitung und Teilabrufen, wie GitHub sie liefert (nur für die Prüfung, nur dieser Rechner)"""
    import http.server

    class Antwort(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            if not self.path.startswith("/fern/"):
                self.send_response(302)
                self.send_header("Location", "http://127.0.0.1:%d/fern/%s" % (port, Path(self.path).name))
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            pfad = Path(ordner) / Path(self.path).name
            if not pfad.is_file():
                self.send_error(404)
                return
            daten, status = pfad.read_bytes(), 200
            m = re.match(r"bytes=(\d+)-(\d+)", self.headers.get("Range", ""))
            if m:
                daten, status = daten[int(m.group(1)):int(m.group(2)) + 1], 206
            self.send_response(status)
            self.send_header("Content-Length", str(len(daten)))
            self.end_headers()
            self.wfile.write(daten)

        def log_message(self, *_):
            pass

    http.server.ThreadingHTTPServer(("127.0.0.1", port), Antwort).serve_forever()


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--pruefen", metavar="ORDNER")
    ap.add_argument("--ersparnis", nargs=2, metavar=("ALT", "ORDNER"))
    ap.add_argument("--probe", metavar="ORDNER", help="Testdaten für tests/CheckUpdater.tscn")
    ap.add_argument("--server", nargs=2, metavar=("ORDNER", "PORT"), help="Testserver für tests/CheckUpdater.tscn")
    a = ap.parse_args()
    if a.probe:
        probe(a.probe)
    if a.server:
        server(a.server[0], int(a.server[1]))
    if a.ersparnis:
        ersparnis(*a.ersparnis)
    if a.pruefen:
        n = pruefen(a.pruefen)
        print("%d Fehler" % n)
        sys.exit(int(n > 0))
