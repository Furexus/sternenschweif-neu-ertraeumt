#!/usr/bin/env python3
"""
nlt3d.py - die 3D-Modelle der Nordlandtrilogie

Die *.3D-Eintraege aus STAR.DAT sind verschluesselte Polygonmodelle. Sie
werden von den CYB-Dateien ueber eine Modelltabelle des Originals
referenziert und bilden je eine Zelle des begehbaren Rasters.

    python nlt3d.py info   out/STAR/3D/
    python nlt3d.py dump   out/STAR/3D/FLOOR.3D
    python nlt3d.py json   out/STAR/3D/ -o modelle/
    python nlt3d.py obj    out/STAR/3D/ -o obj/ [--raw out/RAW] [--palette TOWNPAL.AIF]
    python nlt3d.py bin    modelle/FLOOR.json -o FLOOR.3D
    python nlt3d.py verify out/STAR/3D/                Roundtrip pruefen

Format siehe NLT_FORMATE_3D.md.
"""

import argparse
import json
import os
import struct
import sys

SEED = 0x57F3
MARK = 32767          # x-Wert, der einen animierten Vertex einleitet
F_TEXTURE = 0x08      # Flaechenflag: Textur statt Farbe
F_DURCHSICHTIG = 0x10  # Flaechenflag: Index 0 der Textur ist durchsichtig (NLT_FORMATE_3D.md)
# Endung des Materialnamens im OBJ/MTL fuer solche Flaechen; Godot (`MapLoader.apply_pixel_material`) macht daraus Cutout
DURCHSICHTIG_ENDUNG = "__cut"


# ---------------------------------------------------------------------------
# Verschluesselung
# ---------------------------------------------------------------------------

def keystream(n, seed=SEED):
    """XOR-Strom: 16-Bit-Register, je Byte um ein Bit nach links rotiert."""
    r = seed
    out = bytearray(n)
    for i in range(n):
        out[i] = r >> 8
        r = ((r << 1) | (r >> 15)) & 0xFFFF
    return bytes(out)


def crypt(data, seed=SEED):
    """Ver- und Entschluesselung sind dieselbe Operation."""
    k = keystream(len(data), seed)
    return bytes(b ^ k[i] for i, b in enumerate(data))


# ---------------------------------------------------------------------------
# Lesen
# ---------------------------------------------------------------------------

def is_source(raw):
    """Eine einzige Datei (F3WALL10.3D) ist unkompilierter Quelltext."""
    return raw[:6].lower().startswith(b"points")


def parse(plain):
    nvert, nface = struct.unpack_from("<HH", plain, 0)
    o = 4
    verts = []
    for _ in range(nvert):
        x, y, z = struct.unpack_from("<3h", plain, o)
        o += 6
        if x == MARK:
            frames = [struct.unpack_from("<3h", plain, o + 6 * i)
                      for i in range(y)]
            o += 6 * y
            verts.append({"animiert": True, "frames": [list(f) for f in frames],
                          "pos": list(frames[0]) if frames else [0, 0, 0]})
        else:
            verts.append({"animiert": False, "pos": [x, y, z]})

    faces = []
    for _ in range(nface):
        cnt, flag = struct.unpack_from("<HH", plain, o)
        o += 4
        f = {"flags": flag}
        if flag & F_TEXTURE:
            e = plain.index(b"\0", o)
            f["textur"] = plain[o:e].decode("latin-1")
            o = e + 1
            idx, uv = [], []
            for i in range(cnt):
                a, u, v = struct.unpack_from("<3H", plain, o + 6 * i)
                idx.append(a)
                uv.append([u, v])
            o += 6 * cnt
            f["vertices"] = idx
            f["uv"] = uv
        else:
            farbe, r1, r2 = struct.unpack_from("<3h", plain, o)
            o += 6
            f["farbe"] = farbe
            if r1 or r2:
                f["farbe_rest"] = [r1, r2]
            f["vertices"] = list(struct.unpack_from("<%dH" % cnt, plain, o))
            o += 2 * cnt
        faces.append(f)
    if o != len(plain):
        raise ValueError("%d Byte ueberzaehlig" % (len(plain) - o))
    return {"vertices": verts, "faces": faces}


def load(path):
    raw = open(path, "rb").read()
    if is_source(raw):
        return None, raw
    return parse(crypt(raw)), raw


BODEN_Y = 60   # siehe NLT_FORMATE_3D.md: "Boden liegt bei y = +60"


def hat_bodenflaeche(model):
    """True, wenn mindestens eine Flaeche komplett auf Bodenhoehe (y=60)
    liegt - das Modell deckt seine Kachel dann bereits selbst mit Boden ab
    (z. B. TREE1.3D, BUSH.3D: Baum/Busch samt Bodenkreis in einem Mesh).
    Fuer solche Modelle braucht map_loader.gd keine zusaetzliche
    Platzhalter-Bodenplatte - siehe PROJEKTSTAND.md, fuenfte Fund-Runde
    (Z-Fighting bei GRASS.3D, das anfangs nur an Namen wie "FLOOR"/"GRASS"
    erkannt wurde). Animierte Vertices zaehlen nicht (ihre Ruheposition ist
    nicht zwingend die Bodenebene)."""
    for f in model["faces"]:
        ys = []
        for vi in f["vertices"]:
            v = model["vertices"][vi]
            if v.get("animiert"):
                ys = None
                break
            ys.append(v["pos"][1])
        if ys and all(y == BODEN_Y for y in ys):
            return True
    return False


# ---------------------------------------------------------------------------
# Schreiben
# ---------------------------------------------------------------------------

def build(model):
    out = bytearray()
    out += struct.pack("<HH", len(model["vertices"]), len(model["faces"]))
    for v in model["vertices"]:
        if v.get("animiert"):
            out += struct.pack("<3h", MARK, len(v["frames"]), 0)
            for fr in v["frames"]:
                out += struct.pack("<3h", *fr)
        else:
            out += struct.pack("<3h", *v["pos"])
    for f in model["faces"]:
        out += struct.pack("<HH", len(f["vertices"]), f["flags"])
        if f["flags"] & F_TEXTURE:
            out += f["textur"].encode("latin-1") + b"\0"
            for a, uv in zip(f["vertices"], f["uv"]):
                out += struct.pack("<3H", a, uv[0], uv[1])
        else:
            r1, r2 = f.get("farbe_rest", (0, 0))
            out += struct.pack("<3h", f["farbe"], r1, r2)
            out += struct.pack("<%dH" % len(f["vertices"]), *f["vertices"])
    return crypt(bytes(out))


# ---------------------------------------------------------------------------
# Ausgabeformate
# ---------------------------------------------------------------------------

## Bodenpunkte, die so knapp vor dem Feldrand (±86) enden, liegen auf dem Rand: TREE2.3D hat seine
## Bodenfläche in z nur bis ±84, dann bleibt zwischen Baumfeld und Nachbarfeld ein Spalt, durch den der
## Himmel scheint (Tjolmar, Nutzerbefund 23.10.2026). Nur für die Godot-Modelle; die Originaldatei bleibt.
FELDRAND = 86
RAND_SPIEL = 2


def _an_feldrand(wert):
    if FELDRAND - RAND_SPIEL <= abs(wert) < FELDRAND:
        return FELDRAND if wert > 0 else -FELDRAND
    return wert


def to_obj(model, name, texturgroessen=None, palette=None, frame=0):
    """Wavefront OBJ + MTL. Die Engine zaehlt Y nach unten und X (Modellfront
    bei -z = Norden) nach Westen; beide werden umgekehrt. Nur Y umzukehren
    ergibt ein spiegelverkehrtes Modell: Schrift laeuft rueckwaerts, Tueren
    sitzen auf der falschen Seite, Eckstuecke passen nicht aneinander. Animierte Vertices stehen auf Keyframe `frame` (0 = Ruhelage,
    -1 = letzter; bei Tueren: geschlossen bzw. ganz offen).

    UV-Werte in der Datei sind Pixelkoordinaten INNERHALB DER JEWEILIGEN
    FLAECHENTEXTUR (0..Breite-1 bzw. 0..Hoehe-1), nicht 0..1. Frueher wurde
    ueber den hoechsten UV-Wert IM GANZEN MODELL normiert - das geht bei
    Modellen mit nur einer Textur zufaellig gut, ist aber falsch, sobald ein
    Modell mehrere unterschiedlich grosse Texturen benutzt (z. B. ein Haus
    mit Wand-, Dach- und Giebeltextur): die kleineren Texturen wurden dann
    faelschlich zusammengestaucht bzw. in die falsche Ecke gemappt (siehe
    PROJEKTSTAND.md). `texturgroessen` ist ein optionales
    {NAME_OHNE_ENDUNG_GROSS -> (Breite, Hoehe)}-Dict (siehe
    `nltmap.lade_texturgroessen()`, baut es aus RAW.DAT); fehlt ein Eintrag,
    faellt die Funktion auf den hoechsten UV-Wert NUR dieser Flaeche zurueck
    (immnoch pro Achse getrennt - eine weitere fruehere Ungenauigkeit, u und
    v wurden durch denselben Wert geteilt, obwohl Texturen selten quadratisch
    sind).

    `palette` ist optional eine 256er Liste von (r,g,b)-0..255-Tupeln fuer
    einfarbige Flaechen (kein `textur`, stattdessen `farbe` = Palettenindex,
    meist Tueren). Ohne Palette (oder bei fehlendem Index) bleibt es beim
    alten Ersatzwert 0.8/0.8/0.8 Grau. Empirisch bestaetigt: `TOWNPAL.AIF`
    aus STAR.DAT liefert fuer alle geprueften Indizes (1, 100-120, ueber
    Stadt- UND Dungeon-Modelle hinweg) einen glatten, plausiblen Grün-/
    Brauntonverlauf - vorher offene Frage in PROJEKTSTAND.md Punkt 3."""
    texturgroessen = texturgroessen or {}
    palette = palette or []

    def _teiler(f):
        if "textur" in f:
            groesse = texturgroessen.get(os.path.splitext(f["textur"])[0].upper())
            if groesse:
                return max(groesse[0] - 1, 1), max(groesse[1] - 1, 1)
        # Fallback: groesster UV-Wert dieser einen Flaeche, je Achse getrennt.
        us = [uv[0] for uv in f["uv"]]
        vs = [uv[1] for uv in f["uv"]]
        return max(max(us), 1), max(max(vs), 1)

    o = ["# %s - Nordlandtrilogie" % name, "mtllib %s.mtl" % name]
    for v in model["vertices"]:
        # Bahnen koennen verschieden lang sein (BUOY1/2): kuerzere bleiben auf ihrem letzten Punkt
        x, y, z = (v["frames"][frame if frame < 0 else min(frame, len(v["frames"]) - 1)]
                   if v.get("animiert") and v["frames"] else v["pos"])
        if y == BODEN_Y and not v.get("animiert"):
            x, z = _an_feldrand(x), _an_feldrand(z)
        o.append("v %d %d %d" % (-x, -y, z))
    for f in model["faces"]:
        if len(f["vertices"]) < 3 or "uv" not in f:
            continue
        udiv, vdiv = _teiler(f)
        for uv in f["uv"]:
            o.append("vt %.6f %.6f" % (uv[0] / udiv, 1.0 - uv[1] / vdiv))
    mats, vt = {}, 1
    body = []
    for f in model["faces"]:
        if len(f["vertices"]) < 3:
            # Vereinzelt (2 von 368 Dateien: SMITH, Z3FIRE3, beides
            # Feuer/Rauch-Modelle) hat eine "Flaeche" nur 1 Vertex - vermutlich
            # ein Partikel-Punktmarker der Originalengine, kein Polygon. OBJ
            # kennt keine Ein-Punkt-Flaechen; ohne diesen Sprung produziert
            # der Importer eine ungueltige Datei (v.size() < 4 in Godots
            # ResourceImporterOBJ).
            continue
        m = f.get("textur", "farbe_%d" % f.get("farbe", 0))
        key = m.replace(".", "_")
        if "textur" in f and f["flags"] & F_DURCHSICHTIG:
            key += DURCHSICHTIG_ENDUNG   # eigenes Material: Index 0 der Textur ist hier durchsichtig
        if key not in mats:
            mats[key] = (f.get("textur"), f.get("farbe"))
            body.append("usemtl %s" % key)
        elif body and body[-1] != "usemtl %s" % key:
            body.append("usemtl %s" % key)
        # eine Umkehr mehr dreht den Umlaufsinn: Ecken rueckwaerts, die erste bleibt vorn (gleiche Zerlegung in Dreiecke)
        ecken = list(enumerate(f["vertices"]))
        ecken = ecken[:1] + ecken[:0:-1]
        if "uv" in f:
            body.append("f " + " ".join("%d/%d" % (a + 1, vt + i) for i, a in ecken))
            vt += len(f["vertices"])
        else:
            body.append("f " + " ".join(str(a + 1) for _, a in ecken))
    mtl = []
    for key, (tex, farbe) in mats.items():
        mtl.append("newmtl %s" % key)
        rgb = palette[farbe] if farbe is not None and farbe < len(palette) else None
        if rgb:
            mtl.append("Kd %.4f %.4f %.4f" % tuple(c / 255 for c in rgb))
        else:
            mtl.append("Kd 0.8 0.8 0.8")
        if tex:
            mtl.append("map_Kd %s.png" % os.path.splitext(tex)[0])
        mtl.append("")
    return "\n".join(o + body) + "\n", "\n".join(mtl)


# ---------------------------------------------------------------------------
# Kommandos
# ---------------------------------------------------------------------------

def files(src):
    if os.path.isdir(src):
        return sorted(os.path.join(src, f) for f in os.listdir(src)
                      if f.upper().endswith(".3D"))
    return [src]


def cmd_info(a):
    tex, n, anim, quellen = {}, 0, 0, []
    for p in files(a.src):
        m, raw = load(p)
        if m is None:
            quellen.append(os.path.basename(p))
            continue
        n += 1
        if any(v["animiert"] for v in m["vertices"]):
            anim += 1
        for f in m["faces"]:
            if "textur" in f:
                tex[f["textur"]] = tex.get(f["textur"], 0) + 1
    print("%d Modelle, davon %d animiert" % (n, anim))
    if quellen:
        print("unkompilierter Quelltext: %s" % ", ".join(quellen))
    print("%d verschiedene Texturen" % len(tex))
    for t, c in sorted(tex.items(), key=lambda kv: -kv[1])[:a.top]:
        print("  %-16s %4dx" % (t, c))


def cmd_dump(a):
    m, raw = load(a.src)
    if m is None:
        sys.stdout.write(raw.decode("latin-1"))
        return
    print("%s: %d Vertices, %d Flaechen"
          % (os.path.basename(a.src), len(m["vertices"]), len(m["faces"])))
    for i, v in enumerate(m["vertices"]):
        if v["animiert"]:
            print("  V%-3d animiert, %d Frames: %s ... %s"
                  % (i, len(v["frames"]), v["frames"][0], v["frames"][-1]))
        else:
            print("  V%-3d %6d %6d %6d" % (i, *v["pos"]))
    for i, f in enumerate(m["faces"]):
        was = ('"%s"' % f["textur"]) if "textur" in f else ("Farbe %d" % f["farbe"])
        print("  F%-3d flags=0x%04X %-16s %s" % (i, f["flags"], was, f["vertices"]))
        if "uv" in f:
            print("        UV %s" % f["uv"])


def cmd_json(a):
    os.makedirs(a.out, exist_ok=True)
    for p in files(a.src):
        m, raw = load(p)
        if m is None:
            continue
        stem = os.path.splitext(os.path.basename(p))[0]
        with open(os.path.join(a.out, stem + ".json"), "w") as f:
            json.dump(m, f, indent=1)
    print("-> %s" % a.out)


def _png_groesse(pfad):
    """(Breite, Hoehe) aus dem IHDR-Chunk - kein Pillow noetig fuer diese
    eine Zahl, nlt3d.py bleibt dependenzfrei."""
    with open(pfad, "rb") as f:
        head = f.read(24)
    if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", head[16:24])


def lade_texturgroessen(raw_ordner):
    """{NAME_OHNE_ENDUNG_GROSS -> (Breite, Hoehe)} aus einem mit
    `nlt.py unpack RAW.DAT` entpackten Ordner - fuer to_obj()s
    UV-Normierung (siehe dort)."""
    groessen = {}
    d = os.path.join(raw_ordner, "RAW")
    if not os.path.isdir(d):
        return groessen
    for fn in os.listdir(d):
        if not fn.lower().endswith(".png"):
            continue
        try:
            g = _png_groesse(os.path.join(d, fn))
        except OSError:
            g = None
        if g:
            groessen[os.path.splitext(fn)[0].upper()] = g
    return groessen


def lade_aif_palette(pfad):
    """768-Byte-VGA-Palette (6 Bit/Kanal) aus einer AIF-Szenenpalette wie
    TOWNPAL.AIF, fuer to_obj()s einfarbige Flaechen. Absichtlich ohne
    nlt.py-Import dupliziert (dort pal6_to_rgb) - nlt3d.py soll ohne
    Pillow auskommen, das nlt.py aber braucht."""
    with open(pfad, "rb") as f:
        raw = f.read()[-768:]
    out = []
    for i in range(256):
        r, g, b = raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]
        if r == 0xFF and g == 0xFF and b == 0xFF:
            out.append((128, 128, 128))          # Slot unbelegt
        else:
            out.append(tuple((v & 0x3F) * 255 // 63 for v in (r, g, b)))
    return out


def cmd_obj(a):
    os.makedirs(a.out, exist_ok=True)
    texturgroessen = lade_texturgroessen(a.raw) if a.raw else {}
    palette = lade_aif_palette(a.palette) if a.palette else None
    n = 0
    for p in files(a.src):
        m, raw = load(p)
        if m is None:
            continue
        stem = os.path.splitext(os.path.basename(p))[0]
        obj, mtl = to_obj(m, stem, texturgroessen, palette)
        open(os.path.join(a.out, stem + ".obj"), "w").write(obj)
        open(os.path.join(a.out, stem + ".mtl"), "w").write(mtl)
        n += 1
    print("%d OBJ-Dateien -> %s" % (n, a.out))


def cmd_bin(a):
    m = json.load(open(a.src))
    open(a.out, "wb").write(build(m))
    print("%s geschrieben" % a.out)


def cmd_verify(a):
    ok = diff = src = 0
    for p in files(a.src):
        raw = open(p, "rb").read()
        if is_source(raw):
            src += 1
            continue
        m = parse(crypt(raw))
        if build(m) == raw:
            ok += 1
        else:
            diff += 1
            print("  ! %s" % os.path.basename(p))
    print("byte-identisch: %d, abweichend: %d, Quelltext uebersprungen: %d"
          % (ok, diff, src))


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("info"); p.add_argument("src")
    p.add_argument("--top", type=int, default=15); p.set_defaults(fn=cmd_info)
    p = sub.add_parser("dump"); p.add_argument("src"); p.set_defaults(fn=cmd_dump)
    p = sub.add_parser("json"); p.add_argument("src")
    p.add_argument("-o", "--out", default="modelle"); p.set_defaults(fn=cmd_json)
    p = sub.add_parser("obj"); p.add_argument("src")
    p.add_argument("-o", "--out", default="obj")
    p.add_argument("--raw", help="entpacktes RAW.DAT (nlt.py unpack) fuer "
                   "korrekte UV-Normierung je Textur; ohne wird pro Flaeche "
                   "geschaetzt")
    p.add_argument("--palette", help="AIF-Szenenpalette (z. B. entpackte "
                   "TOWNPAL.AIF) fuer einfarbige Flaechen (meist Tueren); "
                   "ohne bleibt es beim Ersatzgrau")
    p.set_defaults(fn=cmd_obj)
    p = sub.add_parser("bin"); p.add_argument("src")
    p.add_argument("-o", "--out", required=True); p.set_defaults(fn=cmd_bin)
    p = sub.add_parser("verify"); p.add_argument("src"); p.set_defaults(fn=cmd_verify)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
