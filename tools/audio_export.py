"""Klang- und Musikdateien aus FX/SPEECH/SPEECHCD exportieren (VOC -> WAV, XMI -> MIDI).

Aufruf:
    python tools/audio_export.py export -o extracted/audio
    python tools/audio_export.py doubletten

Quellen (alle im selben Containerformat wie STAR.DAT, siehe nlt.read_container):
  CD/1/DATA/{FX,SPEECH,SPEECHCD}.DAT   vollstaendige Dateien
  CD/1/BDATA/{FX1-3,SPEECH1-3}.DAT      Installationsstufen (Teilmengen derselben Namensliste)
  CD/2/{FX,SPEECH,SPEECHCD}.DAT         Datentraeger der zweiten CD
Eintraege sind je nach Stufe leer; je Name wird der erste nichtleere Inhalt genommen.

VOC: Creative Voice File (Standardformat); in den Spieldaten nur Block 1
(8 Bit unkomprimiert) und 8 (Erweiterung), Mono, 11111 oder 22222 Hz.
XMI: Miles-Sound-System-Format (IFF FORM XDIR/CAT XMID). Die Verzoegerungen stehen als Bytes < 0x80
vor den Ereignissen (Ticks zu 1/120 s), Noten tragen ihre Dauer statt eines Note-Off. Daraus wird
Standard-MIDI Format 0 mit Division 60 und Tempo 500000 (= 120 Ticks/s).
"""
import argparse
import hashlib
import struct
import sys
import wave
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nlt  # noqa: E402

WURZEL = Path(__file__).resolve().parent.parent

QUELLEN = {
    "fx": ["CD/1/DATA/FX.DAT", "CD/2/FX.DAT",
           "CD/1/BDATA/FX1.DAT", "CD/1/BDATA/FX2.DAT", "CD/1/BDATA/FX3.DAT"],
    "speech": ["CD/1/DATA/SPEECH.DAT", "CD/2/SPEECH.DAT",
               "CD/1/BDATA/SPEECH1.DAT", "CD/1/BDATA/SPEECH2.DAT", "CD/1/BDATA/SPEECH3.DAT"],
    "speechcd": ["CD/1/DATA/SPEECHCD.DAT", "CD/2/SPEECHCD.DAT"],
}


# ---------------------------------------------------------------- VOC

def voc_zu_pcm(blob: bytes):
    """-> (rate, bytes 8 Bit unsigniert mono)"""
    if blob[:19] != b"Creative Voice File":
        raise ValueError("kein VOC")
    off = struct.unpack_from("<H", blob, 20)[0]
    rate, teile = None, []
    ext_rate = None
    while off < len(blob):
        typ = blob[off]
        if typ == 0:
            break
        n = int.from_bytes(blob[off + 1:off + 4], "little")
        d = blob[off + 4:off + 4 + n]
        off += 4 + n
        if typ == 8:
            tc, _pack, modus = struct.unpack("<HBB", d[:4])
            if modus:
                raise ValueError("Stereo-VOC")
            ext_rate = 256000000 // (65536 - tc)
        elif typ == 1:
            r = 1000000 // (256 - d[0])
            r = ext_rate or r
            ext_rate = None
            if d[1] != 0:
                raise ValueError("komprimiertes VOC (Codec %d)" % d[1])
            if rate is None:
                rate = r
            data = d[2:]
            if r != rate:  # andere Rate: einfach auf die erste umrechnen (Nearest)
                m = len(data) * rate // r
                data = bytes(data[i * r // rate] for i in range(m))
            teile.append(data)
        elif typ == 2:
            teile.append(d)
        elif typ == 3:
            teile.append(b"\x80" * (struct.unpack_from("<H", d)[0] + 1))
        elif typ in (4, 5, 6, 7):
            pass
        else:
            raise ValueError("unbekannter VOC-Block %d" % typ)
    return rate or 11111, b"".join(teile)


def voc_zu_wav(blob: bytes, ziel: Path) -> None:
    rate, pcm = voc_zu_pcm(blob)
    with wave.open(str(ziel), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(1)
        w.setframerate(rate)
        w.writeframes(pcm)


# ---------------------------------------------------------------- XMI

def _vlq(n: int) -> bytes:
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


def _lies_vlq(d: bytes, i: int):
    v = 0
    while True:
        b = d[i]
        i += 1
        v = (v << 7) | (b & 0x7F)
        if not b & 0x80:
            return v, i


def _iff(d: bytes, i: int, ende: int):
    """Teilbloecke von i bis ende: (kennung, daten, ab)."""
    while i + 8 <= ende:
        k = d[i:i + 4]
        n = struct.unpack_from(">I", d, i + 4)[0]
        yield k, i + 8, n
        i += 8 + n + (n & 1)


def xmi_sequenzen(blob: bytes):
    """-> Liste der EVNT-Blobs (eine je Sequenz)."""
    if blob[:4] != b"FORM" or blob[8:12] != b"XDIR":
        raise ValueError("kein XMI")
    seqs = []
    for k, p, n in _iff(blob, 12, len(blob)):
        if k == b"CAT ":
            for k2, p2, n2 in _iff(blob, p + 4, p + n):  # nach "XMID"
                if k2 == b"FORM":
                    for k3, p3, n3 in _iff(blob, p2 + 4, p2 + n2):
                        if k3 == b"EVNT":
                            seqs.append(blob[p3:p3 + n3])
    return seqs


def evnt_zu_midi(e: bytes) -> bytes:
    ereignisse = []  # (zeit, rang, lfd, bytes)
    t = 0
    i = 0
    while i < len(e):
        b = e[i]
        if b < 0x80:
            t += b
            i += 1
            continue
        lfd = len(ereignisse)
        if b == 0xFF:
            typ = e[i + 1]
            n, j = _lies_vlq(e, i + 2)
            daten = e[j:j + n]
            i = j + n
            if typ == 0x2F:
                break
            if typ != 0x51:  # Tempo ersetzen wir durch ein festes
                ereignisse.append((t, 1, lfd, bytes([0xFF, typ]) + _vlq(n) + daten))
        elif b in (0xF0, 0xF7):
            n, j = _lies_vlq(e, i + 1)
            ereignisse.append((t, 1, lfd, bytes([b]) + _vlq(n) + e[j:j + n]))
            i = j + n
        else:
            art = b & 0xF0
            if art == 0x90:
                dauer, j = _lies_vlq(e, i + 3)
                ereignisse.append((t, 1, lfd, e[i:i + 3]))
                ereignisse.append((t + dauer, 0, lfd, bytes([0x80 | (b & 0x0F), e[i + 1], 0])))
                i = j
            elif art in (0xC0, 0xD0):
                ereignisse.append((t, 1, lfd, e[i:i + 2]))
                i += 2
            else:
                ereignisse.append((t, 1, lfd, e[i:i + 3]))
                i += 3
    ereignisse.sort(key=lambda x: (x[0], x[1], x[2]))
    spur = bytearray(b"\x00\xff\x51\x03\x07\xa1\x20")
    letzt = 0
    for zeit, _r, _l, d in ereignisse:
        spur += _vlq(zeit - letzt) + d
        letzt = zeit
    spur += b"\x00\xff\x2f\x00"
    return (b"MThd" + struct.pack(">IHHH", 6, 0, 1, 60)
            + b"MTrk" + struct.pack(">I", len(spur)) + bytes(spur))


def xmi_zu_midi(blob: bytes):
    return [evnt_zu_midi(s) for s in xmi_sequenzen(blob)]


# ---------------------------------------------------------------- Zusammenfuehren

def sammle(gruppe: str):
    """-> {name: [(quelle, blob), ...]} (nur nichtleere Eintraege), Reihenfolge der Namen."""
    namen, inhalt = [], {}
    for q in QUELLEN[gruppe]:
        pfad = WURZEL / q
        if not pfad.exists():
            continue
        for name, _p, blob in nlt.read_container(str(pfad)):
            if name == "DUMMY":
                continue
            if name not in inhalt:
                inhalt[name] = []
                namen.append(name)
            if blob:
                inhalt[name].append((q, blob))
    return namen, inhalt


def cmd_export(a) -> None:
    aus = Path(a.out)
    zaehl = {"wav": 0, "mid": 0, "leer": [], "fehler": [], "sonst": []}
    for gruppe in QUELLEN:
        namen, inhalt = sammle(gruppe)
        for name in namen:
            if not inhalt[name]:
                zaehl["leer"].append("%s/%s" % (gruppe, name))
                continue
            blob = inhalt[name][0][1]
            stamm, _, endung = name.rpartition(".")
            endung = endung.upper()
            try:
                if endung == "VOC":
                    ziel = aus / ("sfx" if gruppe == "fx" else gruppe) / (stamm + ".wav")
                    ziel.parent.mkdir(parents=True, exist_ok=True)
                    voc_zu_wav(blob, ziel)
                    zaehl["wav"] += 1
                elif endung == "XMI":
                    seqs = xmi_zu_midi(blob)
                    ziel0 = aus / "music"
                    ziel0.mkdir(parents=True, exist_ok=True)
                    for k, m in enumerate(seqs):
                        n = stamm + (".mid" if len(seqs) == 1 else "_%d.mid" % k)
                        (ziel0 / n).write_bytes(m)
                        zaehl["mid"] += 1
                else:
                    zaehl["sonst"].append("%s/%s (%d Bytes, nicht umgewandelt)"
                                          % (gruppe, name, len(blob)))
            except Exception as ex:  # noqa: BLE001
                zaehl["fehler"].append("%s/%s: %s" % (gruppe, name, ex))
    print("WAV: %d, MIDI: %d" % (zaehl["wav"], zaehl["mid"]))
    for k in ("sonst", "fehler"):
        for z in zaehl[k]:
            print(k.upper(), z)
    print("In keiner Quelle vorhanden (leer): %d" % len(zaehl["leer"]))
    for z in zaehl["leer"]:
        print("  ", z)


def cmd_doubletten(a) -> None:
    """Abweichungen zwischen Quellen (gleicher Name, anderer Inhalt) und inhaltsgleiche
    Dateien unter verschiedenen Namen."""
    nach_hash = {}
    for gruppe in QUELLEN:
        namen, inhalt = sammle(gruppe)
        for name in namen:
            hashes = {hashlib.md5(b).hexdigest() for _q, b in inhalt[name]}
            if len(hashes) > 1:
                print("ABWEICHEND zwischen Quellen: %s/%s" % (gruppe, name))
                for q, b in inhalt[name]:
                    print("    %s  %d Bytes  %s" % (q, len(b), hashlib.md5(b).hexdigest()[:8]))
            if inhalt[name]:
                b = inhalt[name][0][1]
                nach_hash.setdefault(hashlib.md5(b).hexdigest(), []).append(
                    ("%s/%s" % (gruppe, name), len(b)))
    gleich = [v for v in nach_hash.values() if len(v) > 1]
    print("\nInhaltsgleiche Dateien unter verschiedenen Namen: %d Gruppen" % len(gleich))
    for v in gleich:
        print("  %d Bytes: %s" % (v[0][1], ", ".join(n for n, _ in v)))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    e = sp.add_parser("export")
    e.add_argument("-o", "--out", required=True)
    e.set_defaults(f=cmd_export)
    d = sp.add_parser("doubletten")
    d.set_defaults(f=cmd_doubletten)
    a = ap.parse_args()
    a.f(a)


if __name__ == "__main__":
    main()
