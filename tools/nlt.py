#!/usr/bin/env python3
"""
nlt.py - Unpacker / Repacker fuer die Grafikcontainer der Nordlandtrilogie
         (Attic Entertainment, DSA: Schicksalsklinge / Sternenschweif /
          Schatten ueber Riva, 1992-1996)

Unterstuetzt RAW.DAT, STAR.DAT und jeden weiteren Container derselben
Bauart, sowie freistehende Einzeldateien (.RAW/.NVF/.ACE/.AIF).

    python nlt.py info    STAR.DAT
    python nlt.py unpack  STAR.DAT -o out/
    python nlt.py unpack  F3T04.RAW -o out/
    python nlt.py pack    out/STAR -o STAR_NEU.DAT
    python nlt.py sheet   STAR.DAT -o sheet.png
    python nlt.py palettes STAR.DAT

Formatbeschreibung siehe NLT_FORMATE.md.
Abhaengigkeit: Pillow  (pip install pillow)
"""

import argparse
import json
import os
import math
import struct
import sys

from PIL import Image

import nltcodec as C

VERSION = "nlt.py 1.0"

# ===========================================================================
# Container
# ===========================================================================

NAME_LEN = 14
ENTRY_LEN = 20


def read_container(path):
    """-> [(name, present, blob), ...]"""
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 2:
        raise ValueError("Datei zu kurz")
    count = struct.unpack_from("<H", data, 0)[0]
    base = 2 + count * ENTRY_LEN
    if count == 0 or base > len(data):
        raise ValueError("Unplausible Eintragszahl %d - ist das ein Container?"
                         % count)
    ents = []
    for i in range(count):
        p = 2 + i * ENTRY_LEN
        present = struct.unpack_from("<H", data, p)[0]
        name = data[p + 2:p + 2 + NAME_LEN].split(b"\x00")[0].decode("latin-1")
        off = struct.unpack_from("<I", data, p + 2 + NAME_LEN)[0]
        ents.append((present, name, off))
    out = []
    for i, (present, name, off) in enumerate(ents):
        end = ents[i + 1][2] if i + 1 < count else len(data) - base
        out.append((name, present, data[base + off:base + end]))
    return out


def write_container(records, path):
    """records = [(name, present, blob), ...]"""
    count = len(records)
    payload = bytearray()
    table = bytearray(struct.pack("<H", count))
    for name, present, blob in records:
        table += struct.pack("<H", 1 if blob else 0)
        table += name.encode("latin-1")[:NAME_LEN].ljust(NAME_LEN, b"\x00")
        table += struct.pack("<I", len(payload))
        payload += blob
    blob = bytes(table) + bytes(payload)
    with open(path, "wb") as f:
        f.write(blob)
    return len(blob)


# ===========================================================================
# Paletten
# ===========================================================================

def pal6_to_rgb(raw, ncolors, ff_ist_weiss=False):
    """Rohbytes (6 Bit, teils vorzeichenerweitert) -> [(r,g,b) 0..255] / None

    Umrechnung 6 -> 8 Bit ist die VGA-Bitverdopplung: die oberen zwei Bit
    werden unten wiederholt, `(v << 2) | (v >> 4)`. Das ist NICHT dasselbe
    wie `v * 255 / 63` (weicht bei manchen Werten um 1 ab) und auch nicht
    `v * 4` (traefe 255 nie). Gegen einen pixelgenauen Screenshot aus dem
    laufenden Spiel geprueft: Bitverdopplung 111/111 Kanalwerte exakt, die
    beiden anderen Formeln 59 % bzw. 50 %.

    ff_ist_weiss: FF FF FF gilt sonst als "Slot unbelegt, aus der
    Szenenpalette nachfuellen" (so bei NVF/ROH/ACE). Bei BOB ist es
    dagegen schlicht die Farbe Weiss - in CAMP3.BOB traegt Index 63 diese
    Bytes und wird im Spiel als Weiss dargestellt (19 Pixel, gegen
    Screenshot geprueft).
    """
    out = []
    for i in range(ncolors):
        r, g, b = raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]
        if r == 0xFF and g == 0xFF and b == 0xFF and not ff_ist_weiss:
            out.append(None)                      # Slot unbelegt
        else:
            out.append(tuple(((v & 0x3F) << 2) | ((v & 0x3F) >> 4)
                             for v in (r, g, b)))
    return out


def rgb_to_pal6(cols):
    out = bytearray()
    for c in cols:
        if c is None:
            out += b"\xff\xff\xff"
        else:
            out += bytes(round(v * 63 / 255) & 0x3F for v in c)
    return bytes(out)


def flat_palette(cols, undefined=(255, 255, 255)):
    """-> 768er Liste fuer Image.putpalette

    Unbelegte Plaetze (FF FF FF in der Datei, None hier) werden weiss: die
    VGA-Palette nimmt nur 6 Bit je Wert, FF wird also zu
    63 = volle Helligkeit, sofern keine andere Palette den Platz vorher
    belegt hat (Spender-/Szenenpaletten fuellen vorher auf). Frueher stand
    hier Magenta als Platzhalter - das war unser Artefakt, nicht das Spiel.
    """
    flat = []
    for c in cols:
        flat += list(c if c is not None else undefined)
    flat += [0, 0, 0] * (256 - len(cols))
    return flat


def merge_scene(cols, scene):
    """Unbelegte Slots aus einer Szenenpalette auffuellen."""
    if not scene:
        return cols
    out = list(cols)
    for i in range(min(len(out), len(scene))):
        if out[i] is None and scene[i] is not None:
            out[i] = scene[i]
    return out


def load_scene_palette(path):
    """Laedt eine Szenenpalette aus .AIF, .json oder einem PNG."""
    ext = os.path.splitext(path)[1].lower()
    if ext == ".json":
        with open(path) as f:
            d = json.load(f)
        return [None if v is None else _hex2rgb(v) for v in d["colors"]]
    if ext in (".png", ".bmp", ".gif"):
        im = Image.open(path).convert("P")
        p = im.getpalette()[:768]
        return [tuple(p[i * 3:i * 3 + 3]) for i in range(256)]
    with open(path, "rb") as f:
        blob = f.read()
    if blob[:3] == b"AIF":
        return pal6_to_rgb(blob[-768:], 256)
    if len(blob) >= 768:
        return pal6_to_rgb(blob[-768:], 256)
    raise ValueError("Unbekanntes Palettenformat: %s" % path)


def _hex2rgb(s):
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def _rgb2hex(c):
    return "%02X%02X%02X" % c


# ===========================================================================
# Bildformate
# ===========================================================================

ROH_SIG = b"(c) 1991 by Ulrich Walther\x1a\x00"

def resolve_palette(spec, recs=None):
    """--palette aufloesen: Datei auf der Platte ODER Eintrag im Container.

    Erlaubt sind eine .AIF/.json/.png-Datei, ein Eintragsname aus dem gerade
    geoeffneten Container (z. B. "TOWNPAL.AIF" oder kurz "TOWNPAL") sowie die
    Schreibweise CONTAINER.DAT:EINTRAG.
    """
    if spec is None:
        return None
    if os.path.exists(spec):
        return load_scene_palette(spec)
    if ":" in spec[2:]:                       # Laufwerksbuchstaben schonen
        cpath, _, ename = spec.rpartition(":")
        if os.path.exists(cpath):
            return _palette_from_records(read_container(cpath), ename, spec)
    if recs is not None:
        return _palette_from_records(recs, spec, spec)
    raise SystemExit(
        "Palette '%s' nicht gefunden. Erwartet wird eine Datei oder der Name "
        "eines Eintrags im Container." % spec)


def _palette_from_records(recs, ename, spec):
    want = ename.upper()
    cand = None
    for name, present, blob in recs:
        if not blob:
            continue
        up = name.upper()
        if up == want or os.path.splitext(up)[0] == os.path.splitext(want)[0]:
            cand = (name, blob)
            break
    if cand is None:
        avail = [n for n, p, b in recs if b and sniff(n, b) == "aifpal"]
        raise SystemExit(
            "Palette '%s' nicht gefunden.\nVerfuegbare Palettendateien im "
            "Container: %s" % (spec, ", ".join(avail) or "(keine)"))
    name, blob = cand
    fmt = sniff(name, blob)
    if fmt == "ace":
        return parse_ace(blob)["palette"]
    if fmt in PARSERS:
        return PARSERS[fmt](blob)["palette"]
    raise SystemExit("'%s' enthaelt keine Palette." % name)



def sniff(name, blob):
    """Formatkennung anhand von Inhalt (nicht Endung) bestimmen."""
    if not blob:
        return "empty"
    if blob[:3] == b"(c)" and blob[28:32] == b"ROH\x00":
        return "roh"
    if blob[:4] == b"ACE\x00":
        return "ace"
    if blob[:3] == b"AIF":
        w, h = struct.unpack_from("<HH", blob, 6)
        return "aifpal" if (w == 0 and h == 0) else "aif"
    if name.upper().endswith(".NVF") and _nvf_plausible(blob):
        return "nvf"
    if _nvf_plausible(blob):
        return "nvf"
    return "bin"


def _nvf_plausible(blob):
    try:
        parse_nvf(blob, check_only=True)
        return True
    except Exception:
        return False


# --- ROH -------------------------------------------------------------------

def parse_roh(blob):
    w, h, ncol = struct.unpack_from("<HHH", blob, 32)
    w += 1
    h += 1
    pal_end = 38 + 3 * ncol
    px = blob[pal_end:pal_end + w * h]
    if len(px) != w * h:
        raise ValueError("ROH: Pixelzahl passt nicht")
    return {"frames": [(w, h, px)],
            "palette": pal6_to_rgb(blob[38:pal_end], ncol),
            "meta": {}}


def build_roh(frames, palette, meta):
    w, h, px = frames[0]
    ncol = len(palette)
    out = bytearray(ROH_SIG + b"ROH\x00")
    out += struct.pack("<HHH", w - 1, h - 1, ncol)
    out += rgb_to_pal6(palette)
    out += bytes(px)
    return bytes(out)


# --- NVF -------------------------------------------------------------------

NVF_COMP = {0: C.RAW, 1: C.LZ, 2: C.RLE7F}


def parse_nvf(blob, check_only=False):
    t = blob[0]
    if t > 5:
        raise ValueError("NVF: Typ %d" % t)
    cnt = struct.unpack_from("<H", blob, 1)[0]
    if cnt == 0 or cnt > 4096:
        raise ValueError("NVF: count %d" % cnt)
    comp = t >> 1
    p = 3
    if t % 2 == 0:
        W, H = struct.unpack_from("<HH", blob, p)
        p += 4
        dims = [(W, H)] * cnt
        sizes = None
        if comp:
            sizes = list(struct.unpack_from("<%dI" % cnt, blob, p))
            p += 4 * cnt
    else:
        dims, sizes = [], ([] if comp else None)
        for _ in range(cnt):
            if comp:
                w, h, s = struct.unpack_from("<HHI", blob, p)
                p += 8
                sizes.append(s)
            else:
                w, h = struct.unpack_from("<HH", blob, p)
                p += 4
            dims.append((w, h))
    total = sum(sizes) if sizes else sum(w * h for w, h in dims)
    end = p + total
    if end + 2 > len(blob):
        raise ValueError("NVF: Daten laufen ueber das Dateiende")
    ncol = struct.unpack_from("<H", blob, end)[0]
    if end + 2 + 3 * ncol != len(blob):
        raise ValueError("NVF: Groesse passt nicht (%d statt %d)"
                         % (end + 2 + 3 * ncol, len(blob)))
    if check_only:
        return True
    frames = []
    for i, (w, h) in enumerate(dims):
        if comp == 0:
            px = blob[p:p + w * h]
            p += w * h
        else:
            s = sizes[i]
            chunk = blob[p:p + s]
            if comp == 1:                     # LZ: fuehrende u32-Groesse
                px = C.lz_decode(chunk[4:], w * h)
            else:
                px = C.decompress(NVF_COMP[comp], chunk, w * h)
            p += s
        frames.append((w, h, px))
    return {"frames": frames,
            "palette": pal6_to_rgb(blob[end + 2:], ncol),
            "meta": {"type": t, "ncolors": ncol}}


def build_nvf(frames, palette, meta):
    t = meta["type"]
    comp = t >> 1
    cnt = len(frames)
    body = bytearray()
    sizes = []
    for w, h, px in frames:
        if len(px) != w * h:
            raise ValueError("NVF: Pixelzahl passt nicht zu %dx%d" % (w, h))
        if comp == 0:
            body += bytes(px)
        else:
            c = C.compress(NVF_COMP[comp], bytes(px))
            chunk = (struct.pack("<I", len(c) - 4) + c) if comp == 1 else c
            sizes.append(len(chunk))
            body += chunk
    out = bytearray()
    out.append(t)
    out += struct.pack("<H", cnt)
    if t % 2 == 0:
        W, H = frames[0][0], frames[0][1]
        if any((w, h) != (W, H) for w, h, _ in frames):
            raise ValueError("NVF-Typ %d verlangt einheitliche Bildgroesse" % t)
        out += struct.pack("<HH", W, H)
        if comp:
            out += struct.pack("<%dI" % cnt, *sizes)
    else:
        for i, (w, h, _) in enumerate(frames):
            if comp:
                out += struct.pack("<HHI", w, h, sizes[i])
            else:
                out += struct.pack("<HH", w, h)
    out += body
    ncol = meta.get("ncolors", len(palette))
    out += struct.pack("<H", ncol)
    out += rgb_to_pal6(palette)
    return bytes(out)


# --- BOB -------------------------------------------------------------------
#
# Vollbild plus kleine Teilanimationen, die an fester Position darueber
# laufen (Kaminfeuer, blinzelnde Augen, ...). Aufbau des alten Formats
# (siehe NLT_FORMATE_ERGAENZUNG.md Abschnitt 9):
#
#     u32   Offset Hauptbild-Pixel      (ab Strukturbeginn)
#     u32   Offset Palette
#     u16   Breite Hauptbild
#     u8    Hoehe Hauptbild
#     u8    Anzahl Sequenzen a
#     u32[a] Offsets der Sequenzdefinitionen
#
# Sequenzdefinition:
#
#     char[4] Name ("FIRE", "EYES", ...)
#     u16   x, u8 y                     Position im Hauptbild
#     u8    Hoehe, u8 Breite            je Einzelbild
#     u16   ?
#     u8    Anzahl Einzelbilder b
#     u32[b] Offsets                    alle gleich = ein LZ-Block fuer alle
#     u16   Anzahl Abspielschritte s
#     (u16 Bildnummer, u16 Dauer)[s]    Bildnummer 1-basiert
#
# Die letzten beiden Felder ergaenzen die bisherige Dokumentation: die
# Laenge jeder Sequenzdefinition geht damit exakt auf (z. B. TEMPLE.BOB
# "FIRE" 4+8+16+2+16 = 46 Byte).
#
# Pixelbloecke sind LZ: u32 Gesamtlaenge (inklusive des Feldes selbst),
# danach der Block, den lz_decode() erwartet.
#
# Das neuere Format (Datei beginnt mit "BOB") hat davor einen Vorspann mit
# Teilanimationsdaten, dessen Aufbau noch nicht entschluesselt ist - diese
# Dateien werden weiterhin nur roh durchgereicht.

BOB_PAL_VORSPANN = 6    # Bytes zwischen Palettenzeiger und erstem Farbtripel


def _bob_lz(blob, off):
    """LZ-Block ab off lesen; u32 davor ist die Gesamtlaenge."""
    n = struct.unpack_from("<I", blob, off)[0]
    return C.lz_decode(blob[off + 4:off + n])


def _bob_pixel(blob, off, erwartet):
    """Pixeldaten ab off holen - LZ-Block oder unkomprimiert.

    Beide Formatvarianten benutzen denselben Aufbau, legen die Bilder aber
    unterschiedlich ab: die aelteren Dateien LZ-gepackt, die neueren roh
    (daher sind sie deutlich groesser). Erst LZ versuchen; liefert das
    nicht genau die erwartete Pixelzahl, sind es rohe Bytes.
    """
    try:
        px = _bob_lz(blob, off)
        if len(px) == erwartet:
            return px
    except Exception:
        pass
    return blob[off:off + erwartet]


def bob_basis(blob):
    """Offset, ab dem die Bildstruktur beginnt - oder None (siehe bob_vorspann)."""
    return bob_vorspann(blob)[0]


def bob_vorspann(blob):
    """-> (Offset der Bildstruktur oder None, Abspiellisten des Vorspanns).

    Die aelteren Dateien fangen direkt mit der Bildstruktur an (keine Listen).
    Die neueren (Datei beginnt mit "BOB") haben davor einen Vorspann:

        0x00  char[3]  "BOB"
        0x03  uint8    0x01
        0x04  uint8    Anzahl Abspiellisten je Teilanimation k (nur SMAGIER.BOB: 3, sonst 1)
        0x05  uint8    Anzahl Teilanimationen n
        0x06  uint16   0x010A
        0x08  uint8[8] 0 (SMAGIER.BOB: 01 01 01, je Liste eine 1)
        0x10  uint8    0
        0x11  uint8[n] Anzahl Abspielschritte der ersten Liste je Teilanimation
        danach k * n Listen:
              uint8    0 (Trenner)
              uint16   Anzahl Abspielschritte s
              (uint16 Bildnummer, uint16 Standzeit)[s]

    Die Listen kommen als [[Liste 0, Liste 1, ...] je Teilanimation] zurueck
    (bei k > 1 Vermutung: Listen einer Teilanimation hintereinander; nur
    SMAGIER.BOB mit n = 1 hat mehrere, die Schwarzmagier-Szene waehlt
    eine davon). Direkt dahinter steht derselbe Kopf wie im alten
    Format. Geprueft wird das Ergebnis daran, dass Breite/Hoehe stimmen und
    der Palettenzeiger genau auf die letzten 771 Byte der Datei zeigt.
    """
    if blob[:3] != b"BOB":
        return (0 if _bob_kopf_plausibel(blob, 0) else None), []
    k, n = max(1, blob[4]), blob[5]
    p = 16 + 1 + n
    listen = []
    for _ in range(k * n):
        if p >= len(blob) or blob[p] != 0:
            return None, []
        p += 1
        if p + 2 > len(blob):
            return None, []
        s = struct.unpack_from("<H", blob, p)[0]
        if s > 512:
            return None, []
        listen.append([struct.unpack_from("<HH", blob, p + 2 + 4 * i) for i in range(s)])
        p += 2 + 4 * s
    if not _bob_kopf_plausibel(blob, p):
        return None, []
    return p, [listen[t * k:(t + 1) * k] for t in range(n)]


def _bob_kopf_plausibel(blob, basis):
    if basis + 12 > len(blob):
        return False
    off_px, off_pal = struct.unpack_from("<II", blob, basis)
    w, h, na = struct.unpack_from("<HBB", blob, basis + 8)
    if not (0 < w <= 320 and 0 < h <= 200 and na <= 64):
        return False
    if not 0 < off_px < off_pal:
        return False
    # Die Palette schliesst die Datei ab: 6 Byte Vorspann + 255 Farbtripel.
    return basis + off_pal + BOB_PAL_VORSPANN + 765 == len(blob)


def parse_bob(blob):
    """-> dict oder None, wenn der Aufbau nicht erkannt wird."""
    basis, listen = bob_vorspann(blob)
    if basis is None:
        return None
    off_px, off_pal = struct.unpack_from("<II", blob, basis)
    w, h, na = struct.unpack_from("<HBB", blob, basis + 8)
    # Der Palettenzeiger zeigt auf einen 6-Byte-Vorspann, erst danach
    # beginnen die Farbtripel. Ohne diesen Versatz ist die ganze Palette um
    # zwei Slots verschoben - jedes Bild bekommt durchgehend die Farbe des
    # uebernaechsten Eintrags, und die beiden Vorspannfelder erscheinen als
    # Farben 0 und 1 (in CAMP3.BOB das auffaellige Gruen #00FF04, das
    # zunaechst wie ein Dekodierfehler in Gesichtern aussah). Gegen einen
    # pixelgenauen Screenshot aus dem Spiel verifiziert.
    # Die drei Felder des Vorspanns (u16) sind noch unklar; das dritte ist
    # in allen geprueften Dateien 0x01FF.
    pal0 = basis + off_pal + BOB_PAL_VORSPANN
    palette = pal6_to_rgb(blob[pal0:pal0 + 768],
                          min(256, (len(blob) - pal0) // 3), ff_ist_weiss=True)
    # Gespeichert sind 255 Farbtripel; Index 255 kommt in den Daten nur in
    # FK_GETOF.BOB vor (eine Teilanimation, nicht im Hauptbild) und wird
    # hier auf Schwarz gesetzt, damit der Index ueberhaupt aufloesbar ist.
    while len(palette) < 256:
        palette.append((0, 0, 0))
    haupt = (w, h, _bob_pixel(blob, basis + off_px, w * h))
    sequenzen = []
    for so in struct.unpack_from("<%dI" % na, blob, basis + 12):
        p = basis + so
        name = blob[p:p + 4].decode("latin-1").strip("\0 ")
        x, y, sh, sw, _unk, nb = struct.unpack_from("<HBBBHB", blob, p + 4)
        offs = struct.unpack_from("<%dI" % nb, blob, p + 12)
        q = p + 12 + 4 * nb
        ns = struct.unpack_from("<H", blob, q)[0]
        schritte = [struct.unpack_from("<HH", blob, q + 2 + 4 * i)
                    for i in range(ns)]
        # Alle Offsets gleich -> ein Block mit allen Einzelbildern
        # hintereinander; sonst je Bild ein eigener Block.
        bilder = []
        if nb and len(set(offs)) == 1:
            gr = sw * sh
            roh = _bob_pixel(blob, basis + offs[0], gr * nb)
            bilder = [roh[i * gr:(i + 1) * gr] for i in range(nb)]
        else:
            for o in offs:
                bilder.append(_bob_pixel(blob, basis + o, sw * sh))
        sequenzen.append({"name": name, "x": x, "y": y, "w": sw, "h": sh,
                          "bilder": bilder, "schritte": schritte,
                          # alle Abspiellisten des Vorspanns (mehrere nur in SMAGIER.BOB)
                          "listen": listen[len(sequenzen)] if len(sequenzen) < len(listen) else [schritte]})
    return {"palette": palette, "haupt": haupt, "sequenzen": sequenzen,
            "meta": {"basis": basis, "w": w, "h": h, "sequenzen": na}}


BOB_TICK_MS = 14        # Annahme: Standzeiten in 1/70 s (VGA-Bildwechsel)
BOB_MAX_EINHEITEN = 3600   # laengste abgetastete Dauer (~50 s)


def bob_vollbild(bob, max_frames=300):
    """Hauptbild mit allen laufenden Teilanimationen zu einer Bildfolge
    zusammenrechnen -> ([(w,h,px), ...], Dauer je Bild in ms).

    Die Sequenzen laufen mit eigenen Standzeiten; abgetastet wird auf
    ihrem groessten gemeinsamen Teiler, damit kein Bildwechsel verloren
    geht und gleichzeitig keine unnoetigen Frames entstehen. Die
    Gesamtlaenge ist das kleinste gemeinsame Vielfache der Zyklen, gedeckelt
    - bei mehreren Sequenzen mit teilerfremden Dauern wird das sonst
    riesig (CAMP3.BOB: 78300 Einheiten).

    Frueher lief das auf einem festen Raster von 50 Einheiten. Sequenzen,
    deren ganzer Zyklus kuerzer war, ergaben dabei ueberhaupt nur ein Bild -
    BSTR_FIR.BOB (Zyklus 25) bekam so gar kein vollbild.gif.
    """
    w, h, grund = bob["haupt"]
    aktive = [s for s in bob["sequenzen"] if s["bilder"] and s["schritte"]]
    if not aktive:
        return [(w, h, grund)], BOB_TICK_MS
    dauern = [sum(max(1, d) for _, d in s["schritte"]) for s in aktive]
    schrittweite = 0
    for s in aktive:
        for _, d in s["schritte"]:
            schrittweite = math.gcd(schrittweite, max(1, d))
    schrittweite = max(1, schrittweite)
    gesamt = 1
    for d in dauern:
        gesamt = gesamt * d // math.gcd(gesamt, d)
    gesamt = min(gesamt, BOB_MAX_EINHEITEN)
    anzahl = max(1, min(max_frames, gesamt // schrittweite))
    frames = []
    for i in range(anzahl):
        t = i * schrittweite
        bild = bytearray(grund)
        for s, zyklus in zip(aktive, dauern):
            rest = t % zyklus
            nummer = s["schritte"][-1][0]
            for bn, d in s["schritte"]:
                if rest < max(1, d):
                    nummer = bn
                    break
                rest -= max(1, d)
            # Bildnummern sind 1-basiert; in einigen Dateien steht im
            # oberen Byte zusaetzlich etwas (CAMP2.BOB: 257, 258 bei nur
            # drei Bildern), daher maskieren.
            idx = min(max(0, (nummer & 0xFF) - 1), len(s["bilder"]) - 1)
            quelle = s["bilder"][idx]
            for zy in range(s["h"]):
                zz = s["y"] + zy
                if not (0 <= zz < h):
                    continue
                for zx in range(s["w"]):
                    # Kein Maskenindex: eine Teilanimation ueberschreibt ihr
                    # Rechteck vollstaendig. Gegen den Spiel-Screenshot
                    # geprueft - mit Index 0 als durchsichtig behandelt
                    # fehlen Pixel (z. B. MOUT 96,6 % statt 100 %).
                    xx = s["x"] + zx
                    if 0 <= xx < w:
                        bild[zz * w + xx] = quelle[zy * s["w"] + zx]
        frames.append((w, h, bytes(bild)))
    return frames, schrittweite * BOB_TICK_MS


# --- ACE -------------------------------------------------------------------

ACE_COMP = {0: C.RAW, 1: C.RLE7F, 2: C.PACKBITS, 50: C.LZ}


def parse_ace(blob):
    ver = struct.unpack_from("<H", blob, 4)[0]
    ng = blob[6]
    unk7 = blob[7]
    groups = []
    if ng == 1:
        W, H = struct.unpack_from("<HH", blob, 8)
        groups.append({"off": 14, "id": 0, "W": W, "H": H,
                       "dx": 0, "dy": 0, "n": blob[12], "unk": blob[13]})
        single = True
    else:
        single = False
        for i in range(ng):
            off, gid, W, H, dx, dy = struct.unpack_from("<IHHHhh", blob, 8 + i * 16)
            groups.append({"off": off, "id": gid, "W": W, "H": H,
                           "dx": dx, "dy": dy,
                           "n": blob[8 + i * 16 + 14],
                           "unk": blob[8 + i * 16 + 15]})
    out_groups = []
    for g in groups:
        p = g["off"]
        frames = []
        for _ in range(g["n"]):
            size, fdx, fdy, w, h = struct.unpack_from("<IhhHH", blob, p)
            comp = blob[p + 12]
            funk = blob[p + 13]
            body = blob[p + 14:p + 14 + size]
            if comp == 50:
                px = C.lz_decode(body[4:], w * h)
            else:
                px = C.decompress(ACE_COMP[comp], body, w * h)
            fr = {"w": w, "h": h, "dx": fdx, "dy": fdy,
                  "comp": comp, "unk": funk, "px": px}
            # Einige Kleinstbilder (z. B. GARDIST.ACE, 8x3) liefern weniger
            # Pixel als w*h: mit 0 (durchsichtig) auffuellen und die Zahl
            # merken, damit build_ace byte-genau zurueckpacken kann.
            if len(px) < w * h:
                fr["kurz"] = w * h - len(px)
                fr["px"] = bytes(px) + bytes(fr["kurz"])
            frames.append(fr)
            p += 14 + size
        gg = dict(g)
        gg["frames"] = frames
        out_groups.append(gg)
    return {"groups": out_groups,
            "palette": pal6_to_rgb(blob[-768:], 256),
            "meta": {"version": ver, "unk7": unk7, "single": single}}


def build_ace(groups, palette, meta):
    single = meta["single"] and len(groups) == 1
    ng = len(groups)
    head_len = 14 if single else 8 + ng * 16
    bodies = []
    for g in groups:
        gb = bytearray()
        for fr in g["frames"]:
            px = fr["px"]
            if fr.get("kurz"):
                px = bytes(px)[:len(px) - fr["kurz"]]
            comp = fr["comp"]
            if comp == 50:
                c = C.lz_encode(bytes(px))
                chunk = struct.pack("<I", len(c) + 4) + c
            else:
                chunk = C.compress(ACE_COMP[comp], bytes(px))
            gb += struct.pack("<IhhHH", len(chunk), fr["dx"], fr["dy"],
                              fr["w"], fr["h"])
            gb += bytes((comp, fr["unk"]))
            gb += chunk
        bodies.append(bytes(gb))
    out = bytearray(b"ACE\x00")
    out += struct.pack("<H", meta["version"])
    out += bytes((ng, meta["unk7"]))
    if single:
        g = groups[0]
        out += struct.pack("<HH", g["W"], g["H"])
        out += bytes((len(g["frames"]), g["unk"]))
    else:
        off = head_len
        for g, b in zip(groups, bodies):
            out += struct.pack("<IHHHhh", off, g["id"], g["W"], g["H"],
                               g["dx"], g["dy"])
            out += bytes((len(g["frames"]), g["unk"]))
            off += len(b)
    for b in bodies:
        out += b
    out += rgb_to_pal6(palette)
    return bytes(out)


# --- AIF -------------------------------------------------------------------

AIF_COMP = {0: C.RAW, 1: C.RLE7F, 2: C.PACKBITS, 3: C.LZ}  # 1: nur DRAGON_1.AIF (volle STAR.DAT)


def parse_aif(blob):
    ver = blob[3]
    comp = struct.unpack_from("<H", blob, 4)[0]
    w, h, ncol = struct.unpack_from("<HHH", blob, 6)
    pad = blob[12:30]
    data = blob[30:len(blob) - 3 * ncol]
    if w == 0 and h == 0:
        return {"frames": [], "palette": pal6_to_rgb(blob[-3 * ncol:], ncol),
                "meta": {"version": ver, "comp": comp, "ncolors": ncol,
                         "pad": pad.hex(), "palette_only": True}}
    if comp == 3:
        px = C.lz_decode(data[4:], w * h)
    else:
        px = C.decompress(AIF_COMP[comp], data, w * h)
    return {"frames": [(w, h, px)],
            "palette": pal6_to_rgb(blob[-3 * ncol:], ncol),
            "meta": {"version": ver, "comp": comp, "ncolors": ncol,
                     "pad": pad.hex(), "palette_only": False}}


def build_aif(frames, palette, meta):
    ncol = meta.get("ncolors", len(palette))
    out = bytearray(b"AIF")
    out.append(meta["version"])
    if meta.get("palette_only"):
        out += struct.pack("<HHHH", meta["comp"], 0, 0, ncol)
        out += bytes.fromhex(meta["pad"])
        out += rgb_to_pal6(palette)
        return bytes(out)
    w, h, px = frames[0]
    comp = meta["comp"]
    if comp == 3:
        c = C.lz_encode(bytes(px))
        data = struct.pack("<I", len(c) - 4) + c
    else:
        data = C.compress(AIF_COMP[comp], bytes(px))
    out += struct.pack("<HHHH", comp, w, h, ncol)
    out += bytes.fromhex(meta["pad"])
    out += data
    out += rgb_to_pal6(palette)
    return bytes(out)


PARSERS = {"roh": parse_roh, "nvf": parse_nvf, "aif": parse_aif,
           "aifpal": parse_aif}
BUILDERS = {"roh": build_roh, "nvf": build_nvf, "aif": build_aif,
            "aifpal": build_aif}


# ===========================================================================
# Bild-Ein-/Ausgabe
# ===========================================================================

def _alpha(transparent):
    """Menge transparenter Indizes -> PNG-tRNS-Bytes (oder None)."""
    t = set(transparent or ())
    if not t:
        return None
    return bytes(0 if k in t else 255 for k in range(max(t) + 1))


def to_image(w, h, px, cols, transparent0=False, transparent=()):
    im = Image.frombytes("P", (w, h), bytes(px))
    im.putpalette(flat_palette(cols))
    a = _alpha(set(transparent) | ({0} if transparent0 else set()))
    if a is not None:
        im.info["transparency"] = a
    return im


def save_png(path, w, h, px, cols, transparent0=False, transparent=()):
    im = to_image(w, h, px, cols, transparent0, transparent)
    a = im.info.get("transparency")
    im.save(path, transparency=a) if a is not None else im.save(path)


# ---------------------------------------------------------------------------
# Palettenspender: manche Bildsammlungen tragen nur einen Teil ihrer Palette
# selbst; die uebrigen Plaetze stehen im Spiel schon in der Arbeitspalette,
# geladen aus einer anderen Datei.
#   fuellen   - nur unbelegte Plaetze aus dem Spender uebernehmen
#   ersetzen  - die ganze Palette des Spenders verwenden (Vordergrund-ACE
#               der Zwischensequenzen haben vollstaendige Paletten)
# Bei mehreren Kandidaten je Bild gewinnt der mit dem geringsten
# Bildrauschen (Vermutung).
# Befunde: docs/formate/NLT_FORMATE.md Abschnitt "Paletten".
# ---------------------------------------------------------------------------
_AD = ["AD%d_FORE.ACE" % k for k in range(10)]
# Fensterbilder 2/5/8/9 lila (AD1-Gruppe), bestaetigt durch einen
# Let's-play-Screenshot der Szene (Nutzer, 04.10.2026)
_ACEBACK_AD = ["AD0_FORE.ACE", "AD0_FORE.ACE", "AD1_FORE.ACE", "AD2_FORE.ACE",
               "AD4_FORE.ACE", "AD1_FORE.ACE", "AD0_FORE.ACE", "AD0_FORE.ACE",
               "AD1_FORE.ACE", "AD1_FORE.ACE"]
_GASHOK = [["GASHOK1.ACE"], ["GASHOK2A.ACE"], ["GASHOK3.ACE"], ["GASHOK4.ACE"],
           ["GASHOK5.ACE"], ["GASHOK6.ACE"], ["GASHOK7.ACE"], ["GASHOK8.ACE"],
           ["GASHOK9.ACE"], ["GASHOK10.ACE", "GASHOK2C.ACE"]]
PALETTEN_SPENDER = {
    "FEATS64.NVF": ("fuellen", lambda k: ["FEATR64.NVF"]),
    "FEAT80.NVF": ("fuellen", lambda k: ["FEATR64.NVF"]),
    "HEADS.NVF": ("fuellen", lambda k: ["FEATR64.NVF"]),
    "MONPICS.NVF": ("fuellen", lambda k: ["FEATR64.NVF"]),
    # Traumszene (erste Herbergsnacht): Hintergruende, Palette aus einer der
    # AD*_FORE.ACE. Zuordnung visuell bestimmt (Matrix aller 10x10
    # Kombinationen, 04.10.2026) - das Rauschmass waehlt hier falsch, weil
    # die Platzhalter-Lilatoene glatt sind.
    "ACEBACK.NVF": ("ersetzen", lambda k: [_ACEBACK_AD[k]] if k < len(_ACEBACK_AD) else _AD),
    # Gashoker Szenen: ACE-Datei -> Hintergrundbild
    "GASBACK.NVF": ("ersetzen", lambda k: _GASHOK[k] if k < len(_GASHOK) else []),
    # Drachenhoehle (Sonderkampf 0x493): DRAGON_2.AIF traegt die VGA-Standardpalette des Malprogramms
    # (0000AA, 00AA00, Graustufen ...), das Bild ist ein Ausschnitt der Hoehle DRAGON_1.AIF und gehoert
    # auf deren Palette (Nutzerbefund 08.11.2026). Platz 35 belegt DRAGON_1 nicht -> weiss wie im Spiel.
    "DRAGON_2.AIF": ("ersetzen", lambda k: ["DRAGON_1.AIF"]),
    # Ganzkoerperbilder der Heldentypen (+ Startbild 0): die NVF traegt eine fremde 256er-Palette, die
    # 13 Bilder nutzen nur Index 0..31. Je Bild k gilt Palette k aus DUALPALS.DAT (13 x 32 Farben, 6-Bit-
    # DAC-Werte, teils mit gesetzten oberen Bits wie E0 = 0x20) - Nutzerbefund Falschfarben 12.11.2026.
    "DUALPICS.NVF": ("ersetzen", lambda k: ["DUALPALS.DAT#%d" % k]),
}
# Palettentabellen in .DAT-Dateien: Name -> (Farben je Palette, Anzahl Paletten); als Spender
# "NAME#k" = Palette k
PALETTEN_TABELLEN = {"DUALPALS.DAT": (32, 13)}
# Bildsammlungen ohne Maskenfarbe: vollflaechige Bilder, Index 0 ist gewoehnliches Schwarz (Umrisse,
# Schatten, Hintergrund) und darf nicht durchsichtig werden
OHNE_MASKE = {"DUALPICS.NVF"}
ALLE_EINTRAEGE = {}      # name -> blob, von cmd_unpack gesetzt
_SPENDER_CACHE = {}


def _spender_pal(name):
    if name not in _SPENDER_CACHE:
        datei, _, nr = name.partition("#")
        b = ALLE_EINTRAEGE.get(datei)
        if b and datei in PALETTEN_TABELLEN:
            ncol, anzahl = PALETTEN_TABELLEN[datei]
            k = int(nr or 0)
            groesse = 3 * ncol
            if k < anzahl and len(b) >= (k + 1) * groesse:
                _SPENDER_CACHE[name] = pal6_to_rgb(b[k * groesse:(k + 1) * groesse], ncol)
            else:
                _SPENDER_CACHE[name] = None
        elif not b:
            _SPENDER_CACHE[name] = None
        else:
            f = sniff(name, b)
            i = parse_ace(b) if f == "ace" else PARSERS[f](b)
            _SPENDER_CACHE[name] = i["palette"]
    return _SPENDER_CACHE[name]


def _rauschen(frame, cols):
    w, h, px = frame
    s = 0
    for y in range(0, h, 2):
        r = px[y * w:(y + 1) * w]
        for x in range(w - 1):
            a, b = cols[r[x]], cols[r[x + 1]]
            if a is None or b is None:
                s += 300
            else:
                s += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
    return s


def spender_cols(name, k, frame, cols):
    """(Palette, Spendername) fuer Bild k; ohne Spender (cols, None)."""
    if name not in PALETTEN_SPENDER:
        return cols, None
    art, kand = PALETTEN_SPENDER[name]
    best = None
    for sp in kand(k):
        sp_cols = _spender_pal(sp)
        if sp_cols is None:
            continue
        if art == "fuellen":
            c = [x if x is not None else sp_cols[i] for i, x in enumerate(cols)]
        else:
            c = list(sp_cols)
        r = _rauschen(frame, c)
        if best is None or r < best[0]:
            best = (r, c, sp)
    return (best[1], best[2]) if best else (cols, None)


def _srgb_to_lab(c):
    def f(u):
        u /= 255.0
        return u / 12.92 if u <= 0.04045 else ((u + 0.055) / 1.055) ** 2.4
    r, g, b = (f(x) for x in c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = (0.2126 * r + 0.7152 * g + 0.0722 * b)
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def g_(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = g_(x), g_(y), g_(z)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))


def image_to_indices(im, cols):
    """PNG -> Indexliste. 1:1 wenn die Palette passt, sonst CIELAB-Nachbar."""
    if im.mode == "P":
        src = (im.getpalette() or [])[:768]
        data = im.tobytes()
        used = sorted(set(data))
        exact = True
        for i in used:
            c = cols[i] if i < len(cols) else None
            if c is None:
                continue
            if tuple(src[i * 3:i * 3 + 3]) != c:
                exact = False
                break
        if exact:
            return data
    rgb = im.convert("RGB")
    lab = [(_srgb_to_lab(c) if c is not None else None) for c in cols]
    cache = {}
    res = bytearray()
    for c in rgb.getdata():
        v = cache.get(c)
        if v is None:
            best, bi = 1e18, 0
            l0, a0, b0 = _srgb_to_lab(c)
            for i, L in enumerate(lab):
                if L is None:
                    continue
                d = (L[0] - l0) ** 2 + (L[1] - a0) ** 2 + (L[2] - b0) ** 2
                if d < best:
                    best, bi = d, i
            v = cache[c] = bi
        res.append(v)
    return bytes(res)


def save_gif(path, frames, cols, ms=100, transparent0=True):
    """Alle Frames teilen sich eine Palette (dasselbe 'cols').

    transparent0: Index 0 als Maskenfarbe eintragen. Richtig fuer
    freistehende Objekte (ACE-Sprites), FALSCH fuer BOB: dort ist Index 0
    eine gewoehnliche Farbe - in CAMP3.BOB schwarz und fast die halbe
    Bildflaeche. Gegen den Spiel-Screenshot geprueft: "Index 0 ist echte
    Farbe" trifft in allen vier Sequenzen 100 % der Pixel, als Maske
    behandelt gehen Pixel verloren.

    WICHTIG: optimize=False ist hier kein Kosmetikschalter, sondern noetig
    fuer korrekte Farben. Pillow's GIF-Encoder komprimiert die Palette
    standardmaessig auf die im jeweils ersten Frame tatsaechlich benutzten
    Farben und verschiebt dabei alle Indizes - "transparency=0" traf danach
    im Zweifel eine voellig andere (echte) Farbe als Index 0, sichtbar z. B.
    als faelschlich durchsichtige Pixel in BOB-Animationen. Mit
    optimize=False bleibt die uebergebene Palette (und damit Index 0)
    unangetastet.
    """
    ims = [to_image(w, h, px, cols) for w, h, px in frames]
    if not ims:
        return
    zusatz = {"transparency": 0} if transparent0 else {}
    ims[0].save(path, save_all=True, append_images=ims[1:],
                duration=ms, loop=0, disposal=2, optimize=False, **zusatz)


def contact_sheet(frames, cols, path, maxcols=16, scale=1):
    """cols: eine Palette fuer alle Bilder oder eine Liste von Paletten je Bild"""
    if not frames:
        return
    mw = max(f[0] for f in frames)
    mh = max(f[1] for f in frames)
    ncols = min(maxcols, len(frames))
    rows = (len(frames) + ncols - 1) // ncols
    sh = Image.new("RGB", (ncols * mw, rows * mh), (18, 18, 22))
    je_bild = bool(cols) and isinstance(cols[0], list)
    for i, (w, h, px) in enumerate(frames):
        sh.paste(to_image(w, h, px, cols[i] if je_bild else cols).convert("RGB"),
                 ((i % ncols) * mw, (i // ncols) * mh))
    if scale > 1:
        sh = sh.resize((sh.width * scale, sh.height * scale), Image.NEAREST)
    sh.save(path)


# ===========================================================================
# unpack
# ===========================================================================

def _pal_json(cols):
    return {"colors": [None if c is None else _rgb2hex(c) for c in cols],
            "hinweis": "null = Slot unbelegt, wird im Spiel aus einer "
                       "Szenenpalette gefuellt. Werte sind 8-Bit-RGB und "
                       "werden beim Packen auf 6 Bit (VGA-DAC) gerundet."}


def _read_pal_json(path):
    with open(path) as f:
        d = json.load(f)
    return [None if v is None else _hex2rgb(v) for v in d["colors"]]


def type_dir(name):
    """Unterordner nach Dateiendung: CHEST.LTX -> 'LTX'."""
    ext = os.path.splitext(name)[1].lstrip(".").upper()
    return ext if ext else "_OHNE_ENDUNG"


def rel_path(name, seen=None):
    """Pfad des Eintrags relativ zum Ausgabeverzeichnis, kollisionsfrei."""
    p = "%s/%s" % (type_dir(name), name)
    if seen is None:
        return p
    if p in seen:
        seen[p] += 1
        p = "%s/%s~%d" % (type_dir(name), name, seen[p])
        seen[p] = 0
    else:
        seen[p] = 0
    return p


def unpack_bob_bilder(blob, outdir, rel, scene, gif_ms, quiet=False):
    """BOB-Animation als Bilder ablegen -> Zusatzfelder fuers Manifest.

    Legt neben die Rohdatei einen Ordner mit Hauptbild, je Teilanimation
    Einzelbildern samt anim.gif/sheet.png und - als eigentlichem Zweck der
    Datei - vollbild.gif, in dem alle Teilanimationen zusammen ueber dem
    Hauptbild laufen. Gibt {} zurueck, wenn der Aufbau nicht erkannt wird
    (das neuere "BOB"-Format, siehe parse_bob()).
    """
    try:
        info = parse_bob(blob)
    except Exception as ex:
        if not quiet:
            print("  %s: BOB nicht lesbar (%s) - nur Rohdatei"
                  % (rel, str(ex)[:60]), file=sys.stderr)
        return {}
    if info is None:
        if not quiet:
            print("  %s: BOB-Aufbau unbekannt - nur Rohdatei" % rel,
                  file=sys.stderr)
        return {}
    d = os.path.join(outdir, os.path.splitext(rel)[0])
    os.makedirs(d, exist_ok=True)
    cols = merge_scene(info["palette"], scene)
    w, h, px = info["haupt"]
    # Kein transparent0: BOB kennt keine Maskenfarbe. Index 0 ist eine
    # gewoehnliche Farbe und in CAMP3.BOB schwarz - fast die halbe
    # Bildflaeche waere sonst durchsichtig. (Das frueher hier sichtbare
    # "Stoerpixel"-Magenta war kein Maskenmarker, sondern die Folge des
    # Palettenversatzes, siehe parse_bob.)
    save_png(os.path.join(d, "haupt.png"), w, h, px, cols)
    aus = {"bob_dir": os.path.splitext(rel)[0].replace(os.sep, "/"),
           "bob_meta": info["meta"], "bob_sequenzen": []}
    for s in info["sequenzen"]:
        sd = os.path.join(d, s["name"] or "seq")
        os.makedirs(sd, exist_ok=True)
        frames = [(s["w"], s["h"], b) for b in s["bilder"]]
        for i, (fw, fh, fpx) in enumerate(frames):
            # kein transparent0: BOB kennt keine Maskenfarbe (siehe
            # save_gif und bob_vollbild)
            save_png(os.path.join(sd, "%03d.png" % i), fw, fh, fpx, cols)
        if len(frames) > 1:
            # Abspielliste der Sequenz statt fester Framedauer: sie nennt
            # Bildnummer und Standzeit, Bilder koennen sich wiederholen
            # (Augen: offen-offen-zu-offen).
            folge, dauern = [], []
            for nummer, standzeit in s["schritte"]:
                i = min(max(0, (nummer & 0xFF) - 1), len(frames) - 1)
                folge.append(frames[i])
                dauern.append(max(1, standzeit) * BOB_TICK_MS)
            if not folge:
                folge, dauern = frames, gif_ms
            save_gif(os.path.join(sd, "anim.gif"), folge, cols, dauern,
                     transparent0=False)
        contact_sheet(frames, cols, os.path.join(sd, "sheet.png"))
        aus["bob_sequenzen"].append(
            {"name": s["name"], "x": s["x"], "y": s["y"],
             "w": s["w"], "h": s["h"], "bilder": len(frames),
             "schritte": s["schritte"]})
    voll, ms = bob_vollbild(info)
    if len(voll) > 1:
        save_gif(os.path.join(d, "vollbild.gif"), voll, cols, ms,
                 transparent0=False)
    contact_sheet(voll, cols, os.path.join(d, "vollbild_sheet.png"), maxcols=6)
    with open(os.path.join(d, "palette.json"), "w") as f:
        json.dump(_pal_json(info["palette"]), f, indent=1)
    return aus


def unpack_entry(name, blob, outdir, rel, scene, gif_ms, quiet=False):
    """-> Manifest-Eintrag. 'rel' ist der Pfad unterhalb von outdir."""
    fmt = sniff(name, blob)
    e = {"name": name, "format": fmt}
    if fmt == "bin":
        p = os.path.join(outdir, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f:
            f.write(blob)
        e["file"] = rel
        e["size"] = len(blob)
        # Textarchive (LTX/TLK) sind CP437 ohne BOM, Texte durch 0-Bytes
        # getrennt - Windows-Editoren raten dabei oft UTF-16 ("chinesische
        # Zeichen"). Daneben eine lesbare UTF-8-Fassung, eine Zeile je Text
        # mit Nummer; Zeilenumbrueche im Text (\r) werden als " | " gezeigt.
        # Nur zum Lesen, Quelle fuers Zurueckpacken bleibt die Rohdatei.
        if name.upper().endswith(".TLK") and b"\x00" not in blob.rstrip(b"\x00\x1a"):
            # Klartext-Gespraechsskript (PIC/NAME/TOPIC ..., z. B. GASH09.TLK):
            # als Ganzes, CRLF -> LF
            with open(p + ".utf8.txt", "w", encoding="utf-8", newline="\n") as f:
                f.write(blob.rstrip(b"\x00\x1a").decode("cp437").replace("\r\n", "\n"))
        elif name.upper().endswith((".LTX", ".TLK")):
            texte = blob.split(b"\x00")
            if texte and texte[-1] == b"":
                texte.pop()
            with open(p + ".utf8.txt", "w", encoding="utf-8", newline="\n") as f:
                for i, t in enumerate(texte):
                    s = t.decode("cp437").replace("\r\n", " | ").replace("\r", " | ")
                    f.write("[%d] %s\n" % (i, s.replace("\n", " | ")))
        # BOB-Vollbildanimationen zusaetzlich als Bilder ablegen. Die
        # Rohdatei bleibt daneben liegen und ist weiterhin die Quelle fuers
        # Zurueckpacken - deshalb bleibt der Roundtrip byte-identisch, auch
        # wenn hier etwas fehlinterpretiert wuerde.
        if name.upper().endswith(".BOB"):
            bilder = unpack_bob_bilder(blob, outdir, rel, scene, gif_ms, quiet)
            if bilder:
                e.update(bilder)
        return e

    d = os.path.join(outdir, rel)

    if fmt == "ace":
        os.makedirs(d, exist_ok=True)
        e["dir"] = rel
        info = parse_ace(blob)
        cols = merge_scene(info["palette"], scene)
        # Plaetze in reinem Magenta (6 Bit 63/0/63) sind bei den Kampf-ACE
        # der Helden (M_/W_*.ACE, THURAZZ.ACE) Fuellfarbe; Index 254 umrahmt
        # dort die Figur -> zusaetzlich transparent (Befund 04.10.2026)
        magenta = {k for k, c in enumerate(info["palette"]) if c == (255, 0, 255)}
        e["meta"] = info["meta"]
        e["groups"] = []
        for gi, g in enumerate(info["groups"]):
            gd = "g%02d_id%d" % (gi, g["id"]) if not info["meta"]["single"] \
                 else "g00"
            os.makedirs(os.path.join(d, gd), exist_ok=True)
            gent = {"dir": gd, "id": g["id"], "W": g["W"], "H": g["H"],
                    "dx": g["dx"], "dy": g["dy"], "unk": g["unk"],
                    "frames": []}
            frames = []
            for fi, fr in enumerate(g["frames"]):
                fn = "%s/%03d.png" % (gd, fi)
                save_png(os.path.join(d, fn), fr["w"], fr["h"], fr["px"],
                         cols, transparent0=True, transparent=magenta)
                fe = {"file": fn, "w": fr["w"], "h": fr["h"],
                      "dx": fr["dx"], "dy": fr["dy"],
                      "comp": fr["comp"], "unk": fr["unk"]}
                if fr.get("kurz"):
                    fe["kurz"] = fr["kurz"]
                gent["frames"].append(fe)
                fpx = fr["px"]
                if magenta:   # Vorschau-GIF kennt nur eine Maskenfarbe (0)
                    fpx = bytes(0 if v in magenta else v for v in fpx)
                frames.append((fr["w"], fr["h"], fpx))
            if len(frames) > 1:
                save_gif(os.path.join(d, gd, "anim.gif"), frames, cols, gif_ms)
            contact_sheet(frames, cols, os.path.join(d, gd, "sheet.png"))
            e["groups"].append(gent)
        e["palette"] = "palette.json"
        with open(os.path.join(d, "palette.json"), "w") as f:
            json.dump(_pal_json(info["palette"]), f, indent=1)
        return e

    info = PARSERS[fmt](blob)
    cols = merge_scene(info["palette"], scene)
    e["meta"] = info["meta"]
    frames = info["frames"]

    if len(frames) <= 1:
        # Einzelbild (oder reine Palette, z. B. AIF-Szenenpalette): flach
        # ablegen als TYP/NAME.png + TYP/NAME_palette.json, kein Unterordner.
        stem = os.path.splitext(rel)[0]
        e["frames"] = []
        if frames:
            w, h, px = frames[0]
            fn = stem + ".png"
            p = os.path.join(outdir, fn)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            # Index 0 ist Maskenfarbe nur, wenn Platz 0 schwarz ist: 197 von
            # 429 RAW-Texturen tragen dort eine echte Farbe und nutzen Index 0
            # als gewoehnliche Farbe (BLUESKY weiss, B1PORT1, Waende, Boeden,
            # Wasser). Ein Flag im ROH-Kopf gibt es nicht; endgueltig
            # entscheidet vermutlich der Flaechentyp im .3D-Modell.
            fcols, spender = spender_cols(name, 0, (w, h, px), cols)
            save_png(p, w, h, px, fcols,
                     transparent0=(fcols[0] in (None, (0, 0, 0))))
            e["file"] = fn
            fe = {"file": fn, "w": w, "h": h}
            if spender:
                e["palette_spender"] = fe["palette_spender"] = spender
            e["frames"].append(fe)
        pal_fn = stem + "_palette.json"
        p = os.path.join(outdir, pal_fn)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            json.dump(_pal_json(info["palette"]), f, indent=1)
        e["palette"] = pal_fn
        return e

    # Mehrere Bilder (z. B. NVF-Sheet): weiterhin ein Ordner mit
    # nummerierten Frames und Kontaktbogen.
    os.makedirs(d, exist_ok=True)
    e["dir"] = rel
    e["frames"] = []
    sheet_cols = []
    for i, (w, h, px) in enumerate(frames):
        fn = "%03d.png" % i
        fcols, spender = spender_cols(name, i, (w, h, px), cols)
        sheet_cols.append(list(fcols))
        save_png(os.path.join(d, fn), w, h, px, fcols,
                 transparent0=name.upper() not in OHNE_MASKE)
        fe = {"file": fn, "w": w, "h": h}
        if spender:
            fe["palette_spender"] = spender
        e["frames"].append(fe)
    contact_sheet(frames, sheet_cols, os.path.join(d, "sheet.png"))
    with open(os.path.join(d, "palette.json"), "w") as f:
        json.dump(_pal_json(info["palette"]), f, indent=1)
    e["palette"] = "palette.json"
    return e


def cmd_unpack(a):
    scene = None
    if os.path.isdir(a.src):
        raise SystemExit("unpack erwartet eine Datei, kein Verzeichnis")
    with open(a.src, "rb") as f:
        head = f.read(4)
    stem = os.path.splitext(os.path.basename(a.src))[0]
    try:
        recs = read_container(a.src)
        is_container = head[:3] not in (b"(c)", b"ACE", b"AIF")
    except Exception:
        is_container = False
    if not is_container:
        scene = resolve_palette(a.palette)
        with open(a.src, "rb") as f:
            blob = f.read()
        outdir = os.path.join(a.out, "einzeldateien")
        os.makedirs(outdir, exist_ok=True)
        bn = os.path.basename(a.src)
        ent = unpack_entry(bn, blob, outdir, rel_path(bn), scene, a.gif_ms)
        man = {"tool": VERSION, "container": None,
               "source": os.path.basename(a.src), "entries": [ent]}
        with open(os.path.join(outdir, "manifest.json"), "w") as f:
            json.dump(man, f, indent=1)
        print("%s -> %s/ (%s)" % (a.src, outdir, ent["format"]))
        return

    scene = resolve_palette(a.palette, recs)
    ALLE_EINTRAEGE.clear()
    ALLE_EINTRAEGE.update({n: b for n, _, b in recs if b})
    _SPENDER_CACHE.clear()
    outdir = os.path.join(a.out, stem)
    os.makedirs(outdir, exist_ok=True)
    man = {"tool": VERSION, "container": os.path.basename(a.src),
           "entries": []}
    stats = {}
    seen = {}
    for name, present, blob in recs:
        if not blob:
            man["entries"].append({"name": name, "format": "empty"})
            stats["empty"] = stats.get("empty", 0) + 1
            continue
        rel = rel_path(name, seen)
        try:
            ent = unpack_entry(name, blob, outdir, rel, scene, a.gif_ms)
        except Exception as ex:
            p = os.path.join(outdir, rel)
            if os.path.isdir(p):
                p += ".bin"
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "wb") as f:
                f.write(blob)
            ent = {"name": name, "format": "bin",
                   "file": os.path.relpath(p, outdir).replace(os.sep, "/"),
                   "size": len(blob), "fehler": str(ex)[:120]}
            print("  ! %s: %s" % (name, ex), file=sys.stderr)
        man["entries"].append(ent)
        stats[ent["format"]] = stats.get(ent["format"], 0) + 1
    with open(os.path.join(outdir, "manifest.json"), "w") as f:
        json.dump(man, f, indent=1)
    n_img = sum(len(e.get("frames", [])) +
                sum(len(g["frames"]) for g in e.get("groups", []))
                for e in man["entries"])
    print("%s -> %s/" % (a.src, outdir))
    print("  %d Eintraege, %d Einzelbilder" % (len(recs), n_img))
    print("  " + ", ".join("%s: %d" % kv for kv in sorted(stats.items())))


# ===========================================================================
# pack
# ===========================================================================

def _frames_from(dirpath, entries, cols):
    out = []
    for fr in entries:
        im = Image.open(os.path.join(dirpath, fr["file"]))
        w, h = im.size
        if (w, h) != (fr["w"], fr["h"]):
            raise SystemExit("%s: %dx%d statt %dx%d - Groesse muss stimmen"
                             % (fr["file"], w, h, fr["w"], fr["h"]))
        if fr.get("palette_spender") and im.mode == "P":
            # mit Spenderpalette exportiert: die PNG-Palette weicht bewusst
            # von palette.json ab, die Indizes sind aber unveraendert
            out.append((w, h, im.tobytes()))
        else:
            out.append((w, h, image_to_indices(im, cols)))
    return out


def pack_entry(d, e):
    fmt = e["format"]
    if fmt == "empty":
        return b""
    if fmt == "bin":
        with open(os.path.join(d, e["file"]), "rb") as f:
            return f.read()
    # Grafiken mit mehreren Bildern/Gruppen liegen in einem Unterordner
    # (`dir`); ihr `palette`/Frame-`file` ist relativ dazu. Einzelbilder
    # liegen flach im Ausgabeverzeichnis, ihr `file`/`palette` ist bereits
    # der vollstaendige relative Pfad.
    base = os.path.join(d, e["dir"]) if "dir" in e else d
    cols = _read_pal_json(os.path.join(base, e["palette"]))
    if fmt == "ace":
        groups = []
        for g in e["groups"]:
            frames = []
            for fr in g["frames"]:
                im = Image.open(os.path.join(base, fr["file"]))
                if im.size != (fr["w"], fr["h"]):
                    raise SystemExit("%s: Groesse weicht ab" % fr["file"])
                frames.append({"w": fr["w"], "h": fr["h"], "dx": fr["dx"],
                               "dy": fr["dy"], "comp": fr["comp"],
                               "unk": fr["unk"], "kurz": fr.get("kurz", 0),
                               "px": image_to_indices(im, cols)})
            gg = dict(g)
            gg["frames"] = frames
            groups.append(gg)
        return build_ace(groups, cols, e["meta"])
    if fmt == "aifpal":
        return build_aif([], cols, e["meta"])
    frames = _frames_from(base, e["frames"], cols)
    return BUILDERS[fmt](frames, cols, e["meta"])


def cmd_pack(a):
    with open(os.path.join(a.dir, "manifest.json")) as f:
        man = json.load(f)
    recs = []
    for e in man["entries"]:
        blob = pack_entry(a.dir, e)
        recs.append((e["name"], 1 if blob else 0, blob))
    if man.get("container") is None:
        name, _, blob = recs[0]
        with open(a.out, "wb") as f:
            f.write(blob)
        print("%s geschrieben (%d Bytes)" % (a.out, len(blob)))
        return
    size = write_container(recs, a.out)
    print("%s geschrieben (%d Bytes, %d Eintraege)" % (a.out, size, len(recs)))


# ===========================================================================
# info / sheet / palettes
# ===========================================================================

def cmd_info(a):
    recs = read_container(a.dat)
    counts = {}
    print("%-14s %8s  %s" % ("NAME", "BYTES", "FORMAT"))
    for name, present, blob in recs:
        fmt = sniff(name, blob)
        counts[fmt] = counts.get(fmt, 0) + 1
        if a.verbose or fmt not in ("empty",):
            extra = ""
            if fmt in ("nvf", "ace", "aif", "roh"):
                try:
                    if fmt == "ace":
                        i = parse_ace(blob)
                        extra = "%d Gruppen, %d Frames" % (
                            len(i["groups"]),
                            sum(len(g["frames"]) for g in i["groups"]))
                    else:
                        i = PARSERS[fmt](blob)
                        if i["frames"]:
                            extra = "%d Bild(er), %dx%d" % (
                                len(i["frames"]), i["frames"][0][0],
                                i["frames"][0][1])
                        else:
                            extra = "nur Palette"
                except Exception as ex:
                    extra = "FEHLER: %s" % str(ex)[:50]
            if a.verbose:
                print("%-14s %8d  %-7s %s" % (name, len(blob), fmt, extra))
    print()
    for k in sorted(counts):
        print("  %-8s %d" % (k, counts[k]))
    print("  %d Eintraege gesamt" % len(recs))


def cmd_palettes(a):
    """Listet Szenenpaletten und zeigt, welche Dateien eine brauchen."""
    recs = read_container(a.dat)
    pals, needy = [], []
    for name, present, blob in recs:
        fmt = sniff(name, blob)
        if fmt == "aifpal":
            pals.append(name)
            continue
        if fmt not in ("nvf", "ace", "aif", "roh"):
            continue
        try:
            info = parse_ace(blob) if fmt == "ace" else PARSERS[fmt](blob)
        except Exception:
            continue
        cols = info["palette"]
        undef = {i for i, c in enumerate(cols) if c is None}
        if not undef:
            continue
        used = set()
        if fmt == "ace":
            for g in info["groups"]:
                for fr in g["frames"]:
                    used |= set(fr["px"])
        else:
            for _, _, px in info["frames"]:
                used |= set(px)
        miss = used & undef
        if miss:
            needy.append((name, len(miss), min(miss), max(miss)))
    print("Szenenpaletten im Container (768 Byte, w=h=0):")
    for p in pals:
        print("   ", p)
    print("\nDateien mit unbelegten, aber benutzten Palettenslots:")
    print("%-14s %6s  %s" % ("NAME", "SLOTS", "BEREICH"))
    for n, c, lo, hi in sorted(needy, key=lambda x: -x[1]):
        print("%-14s %6d  %d-%d" % (n, c, lo, hi))
    print("\n%d von %d Grafikdateien brauchen eine Szenenpalette."
          % (len(needy), sum(1 for _, _, b in recs
                             if sniff("", b) in ("nvf", "ace", "aif", "roh"))))


def cmd_sheet(a):
    recs = read_container(a.dat)
    scene = resolve_palette(a.palette, recs)
    tiles = []
    for name, present, blob in recs:
        fmt = sniff(name, blob)
        if fmt not in ("roh", "nvf", "aif", "ace"):
            continue
        try:
            info = parse_ace(blob) if fmt == "ace" else PARSERS[fmt](blob)
        except Exception:
            continue
        cols = merge_scene(info["palette"], scene)
        if fmt == "ace":
            fr = info["groups"][0]["frames"][0]
            first = (fr["w"], fr["h"], fr["px"])
        else:
            if not info["frames"]:
                continue
            first = info["frames"][0]
        tiles.append((name, first, cols))
    cell = a.cell
    cols_n = a.cols
    rows = (len(tiles) + cols_n - 1) // cols_n
    sh = Image.new("RGB", (cols_n * cell, rows * (cell + 12)), (24, 24, 28))
    from PIL import ImageDraw
    dr = ImageDraw.Draw(sh)
    for i, (name, (w, h, px), cols) in enumerate(tiles):
        im = to_image(w, h, px, cols).convert("RGB")
        im.thumbnail((cell - 6, cell - 6), Image.NEAREST)
        x = (i % cols_n) * cell
        y = (i // cols_n) * (cell + 12)
        sh.paste(im, (x + 3, y + 3))
        dr.text((x + 3, y + cell), os.path.splitext(name)[0],
                fill=(170, 170, 175))
    sh.save(a.out)
    print("%s geschrieben (%d Dateien)" % (a.out, len(tiles)))


def cmd_bobpaletten(a):
    """Fuer jede lesbare BOB-Datei: Hauptbild einmal je verfuegbarer
    Szenenpalette rendern, als beschrifteten Kontaktbogen ablegen.

    Grund: die BOB-eigene Palette deckt nur einen Teil der 256 Slots ab
    (typischerweise 60-70), der Rest kommt aus einer Szenenpalette - aber
    welche der zehn im Container passt, ist der Datei selbst nicht
    anzusehen. Statt zu raten (z. B. pauschal TOWNPAL.AIF), hier alle
    durchprobieren und das Ergebnis visuell vergleichen lassen.
    """
    from PIL import ImageDraw
    recs = read_container(a.dat)
    d = dict((n, b) for n, p, b in recs if p)
    paletten = [(n, parse_aif(b)["palette"]) for n, b in d.items()
                if sniff(n, b) == "aifpal"]
    if not paletten:
        raise SystemExit("Keine Szenenpaletten im Container gefunden.")
    print("%d Szenenpaletten: %s" % (len(paletten), ", ".join(n for n, _ in paletten)))
    os.makedirs(a.out, exist_ok=True)
    zeile_h, spalt = 14, 4
    n_bob = n_ok = n_braucht = 0
    for name, blob in sorted(d.items()):
        if not name.upper().endswith(".BOB"):
            continue
        n_bob += 1
        try:
            info = parse_bob(blob)
        except Exception as ex:
            print("  %-14s BOB nicht lesbar (%s)" % (name, str(ex)[:60]))
            continue
        if info is None:
            print("  %-14s Aufbau unbekannt (neues BOB-Format)" % name)
            continue
        n_ok += 1
        w, h, px = info["haupt"]
        eigen = sum(1 for c in info["palette"] if c is not None)
        benutzt = set(px)
        for s in info["sequenzen"]:
            for bild in s["bilder"]:
                benutzt |= set(bild)
        fehlt = [i for i in sorted(benutzt)
                 if i >= len(info["palette"]) or info["palette"][i] is None]
        if fehlt:
            n_braucht += 1
        sh = Image.new("RGB", (w * len(paletten) + spalt * (len(paletten) - 1),
                               h + zeile_h), (18, 18, 22))
        dr = ImageDraw.Draw(sh)
        for i, (pname, scene) in enumerate(paletten):
            cols = merge_scene(info["palette"], scene)
            unbelegt = sum(1 for c in cols if c is None)
            im = to_image(w, h, px, cols).convert("RGB")
            x = i * (w + spalt)
            sh.paste(im, (x, 0))
            dr.text((x + 2, h + 1), "%s (%d)" % (os.path.splitext(pname)[0], unbelegt),
                    fill=(200, 200, 205))
        stem = os.path.splitext(name)[0]
        sh.save(os.path.join(a.out, stem + "_paletten.png"))
        print("  %-14s eigene Palette: %3d/256 Slots, Bild braucht %3d davon%s"
              % (name, eigen, len(benutzt),
                 " - FEHLEN: %s" % fehlt if fehlt else " (vollstaendig)"))
    print("\n%d BOB-Dateien, %d lesbar, Kontaktboegen in %s"
          % (n_bob, n_ok, a.out))
    if n_braucht:
        print("%d Datei(en) brauchen eine Szenenpalette - Kontaktboegen "
              "vergleichen." % n_braucht)
    else:
        print("Keine einzige Datei braucht eine Szenenpalette: jede BOB "
              "bringt alle von ihr benutzten Farben selbst mit. Die "
              "Kontaktboegen sind daher spaltenweise identisch - sie "
              "belegen nur noch genau das.")


def cmd_newpal(a):
    """Erzeugt eine Szenenpalette (.AIF, 798 Byte) aus PNG oder JSON."""
    cols = load_scene_palette(a.src)
    meta = {"version": 1, "comp": 0, "ncolors": 256,
            "pad": "00" * 18, "palette_only": True}
    blob = build_aif([], cols[:256], meta)
    with open(a.out, "wb") as f:
        f.write(blob)
    print("%s geschrieben (%d Bytes)" % (a.out, len(blob)))


# ===========================================================================

def _content_digest(name, blob):
    """Inhaltsvergleich unabhaengig von der Bitfolge des Kompressors."""
    import hashlib
    fmt = sniff(name, blob)
    h = hashlib.md5()
    if fmt in ("bin", "empty"):
        h.update(blob)
        return fmt, h.hexdigest()
    if fmt == "ace":
        i = parse_ace(blob)
        for g in i["groups"]:
            h.update(repr((g["id"], g["W"], g["H"], g["dx"], g["dy"],
                           g["unk"])).encode())
            for fr in g["frames"]:
                h.update(repr((fr["w"], fr["h"], fr["dx"], fr["dy"],
                               fr["comp"], fr["unk"])).encode())
                h.update(fr["px"])
    else:
        i = PARSERS[fmt](blob)
        for w, hh, px in i["frames"]:
            h.update(repr((w, hh)).encode())
            h.update(px)
    h.update(repr(i["palette"]).encode())
    h.update(repr(i["meta"]).encode())
    return fmt, h.hexdigest()


def cmd_verify(a):
    """Prueft, ob zwei Container inhaltlich identisch sind."""
    A = read_container(a.a)
    B = read_container(a.b)
    if len(A) != len(B):
        raise SystemExit("Unterschiedliche Eintragszahl: %d vs %d"
                         % (len(A), len(B)))
    bad, ident = [], 0
    for (n1, p1, b1), (n2, p2, b2) in zip(A, B):
        if n1 != n2 or bool(b1) != bool(b2):
            bad.append((n1, "Name/Praesenz"))
            continue
        if b1 == b2:
            ident += 1
            continue  # byte-identisch: Inhaltsvergleich unnoetig (und bei
            # nicht parsbaren Eintraegen wie DRAGON_1.AIF sonst ein Fehlalarm)
        try:
            if _content_digest(n1, b1) != _content_digest(n2, b2):
                bad.append((n1, "Inhalt"))
        except Exception as ex:
            bad.append((n1, str(ex)[:60]))
    print("%d Eintraege, %d byte-identisch" % (len(A), ident))
    if bad:
        print("%d Abweichungen:" % len(bad))
        for n, why in bad[:40]:
            print("   %-14s %s" % (n, why))
        raise SystemExit(1)
    print("Inhaltlich identisch - Roundtrip in Ordnung.")


def main():
    ap = argparse.ArgumentParser(
        description="Unpacker/Repacker fuer Attic-Grafikcontainer (DSA)")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("info", help="Inhalt auflisten")
    p.add_argument("dat")
    p.add_argument("-v", "--verbose", action="store_true")
    p.set_defaults(f=cmd_info)

    p = sub.add_parser("unpack", help="alles nach PNG/GIF exportieren")
    p.add_argument("src")
    p.add_argument("-o", "--out", default="out")
    p.add_argument("--palette", help="Szenenpalette: Datei ODER Name eines Eintrags im Container, z. B. TOWNPAL.AIF")
    p.add_argument("--gif-ms", type=int, default=100,
                   help="Frame-Dauer der GIFs in ms (Standard 100)")
    p.set_defaults(f=cmd_unpack)

    p = sub.add_parser("pack", help="Verzeichnis zurueck in den Container")
    p.add_argument("dir")
    p.add_argument("-o", "--out", required=True)
    p.set_defaults(f=cmd_pack)

    p = sub.add_parser("sheet", help="Kontaktbogen aller Dateien")
    p.add_argument("dat")
    p.add_argument("-o", "--out", default="sheet.png")
    p.add_argument("--cols", type=int, default=12)
    p.add_argument("--cell", type=int, default=110)
    p.add_argument("--palette")
    p.set_defaults(f=cmd_sheet)

    p = sub.add_parser("palettes", help="Szenenpaletten-Bedarf analysieren")
    p.add_argument("dat")
    p.set_defaults(f=cmd_palettes)

    p = sub.add_parser("bob-paletten",
                       help="BOB-Hauptbilder gegen alle Szenenpaletten rendern (Kontaktboegen)")
    p.add_argument("dat")
    p.add_argument("-o", "--out", required=True)
    p.set_defaults(f=cmd_bobpaletten)

    p = sub.add_parser("verify", help="zwei Container inhaltlich vergleichen")
    p.add_argument("a")
    p.add_argument("b")
    p.set_defaults(f=cmd_verify)

    p = sub.add_parser("newpal", help="neue Szenenpalette schreiben")
    p.add_argument("src", help="PNG mit Palette oder palette.json")
    p.add_argument("-o", "--out", required=True)
    p.set_defaults(f=cmd_newpal)

    a = ap.parse_args()
    a.f(a)


if __name__ == "__main__":
    main()
