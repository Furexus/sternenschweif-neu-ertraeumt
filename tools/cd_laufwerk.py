#!/usr/bin/env python3
"""cd_laufwerk.py - eine eingelegte Spiel-CD als BIN/CUE lesen (G18.11, Einrichtung beim Spieler, Windows)

Die Datendateien einer eingelegten CD liest die Einrichtung wie aus einem Ordner. Die Musik liegt aber als
Audiospuren auf der CD, nicht als Dateien. Dieses Werkzeug liest sie roh vom Laufwerk (`IOCTL_CDROM_READ_TOC`,
`IOCTL_CDROM_RAW_READ` im CDDA-Modus) und schreibt `DSA2_CD<n>.bin` und `.cue` im Aufbau der CD-Abbilder, die die
Pipeline erwartet (`audio_godot.py` schneidet die Spuren nach den Zeiten der CUE): Spur 1 (Daten) als Nullen in ihrer
Länge, ab Spur 2 die Audiosektoren an ihrer Stelle. Welche CD es ist, sagt die Datenspur (CD 1 hat `BDATA/`).

Der Leseversatz des Laufwerks verschiebt die Audiodaten um einige Samples - hörbar ist das nicht, aber das Abbild ist
nicht byte-gleich mit unserem. Die Einrichtung erkennt es deshalb an der Spurtabelle (CUE) und der Größe.

    python tools/cd_laufwerk.py E: ziel_ordner
"""
import ctypes
import os
import sys
from ctypes import wintypes
from pathlib import Path

IOCTL_CDROM_READ_TOC = 0x00024000
IOCTL_CDROM_RAW_READ = 0x0002403E
CDDA = 2
SEKTOR_ROH = 2352
## Sektoren je Lesezugriff (Laufwerke erlauben meist bis zu 27)
JE_ZUGRIFF = 20
## Vorlauf der CD (2 Sekunden à 75 Sektoren) vor LBA 0
VORLAUF = 150


class TrackData(ctypes.Structure):
    _fields_ = [("Reserved", ctypes.c_ubyte), ("ControlAdr", ctypes.c_ubyte), ("TrackNumber", ctypes.c_ubyte),
                ("Reserved1", ctypes.c_ubyte), ("Address", ctypes.c_ubyte * 4)]


class CdromToc(ctypes.Structure):
    _fields_ = [("Length", ctypes.c_ubyte * 2), ("FirstTrack", ctypes.c_ubyte), ("LastTrack", ctypes.c_ubyte),
                ("TrackData", TrackData * 100)]


class RawReadInfo(ctypes.Structure):
    _fields_ = [("DiskOffset", ctypes.c_longlong), ("SectorCount", wintypes.ULONG), ("TrackMode", ctypes.c_int)]


def _lba(adresse):
    return (adresse[1] * 60 + adresse[2]) * 75 + adresse[3] - VORLAUF


def _msf(lba):
    return "%02d:%02d:%02d" % (lba // (75 * 60), lba // 75 % 60, lba % 75)


def _oeffnen(laufwerk):
    kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel32.CreateFileW.restype = wintypes.HANDLE
    griff = kernel32.CreateFileW("\\\\.\\%s:" % laufwerk.rstrip(":\\/")[:1], 0x80000000, 0x1 | 0x2, None, 3, 0,
                                 None)
    if griff in (None, wintypes.HANDLE(-1).value):
        raise OSError("Laufwerk %s lässt sich nicht öffnen (Fehler %d)" % (laufwerk, ctypes.get_last_error()))
    return kernel32, griff


def _ioctl(kernel32, griff, code, eingabe, ausgabe):
    gelesen = wintypes.DWORD()
    ok = kernel32.DeviceIoControl(griff, code, ctypes.byref(eingabe) if eingabe is not None else None,
                                  ctypes.sizeof(eingabe) if eingabe is not None else 0, ctypes.byref(ausgabe),
                                  ctypes.sizeof(ausgabe), ctypes.byref(gelesen), None)
    if not ok:
        raise OSError("DeviceIoControl %#x: Fehler %d" % (code, ctypes.get_last_error()))
    return gelesen.value


def spuren(laufwerk):
    """[(Nummer, LBA, Audio?)] und das Ende (LBA der Auslaufspur)"""
    kernel32, griff = _oeffnen(laufwerk)
    try:
        toc = CdromToc()
        _ioctl(kernel32, griff, IOCTL_CDROM_READ_TOC, None, toc)
        anzahl = toc.LastTrack - toc.FirstTrack + 1
        liste = [(toc.TrackData[i].TrackNumber, _lba(toc.TrackData[i].Address),
                  not toc.TrackData[i].ControlAdr & 0x04) for i in range(anzahl)]
        return liste, _lba(toc.TrackData[anzahl].Address)
    finally:
        kernel32.CloseHandle(griff)


def _datenspur(kernel32, griff, f, audio_start):
    """Die Datenspur (2048 Byte je Sektor, über das Gerät gelesen) als MODE1/2352 schreiben - Sync, Kopf, Daten,
    ohne Fehlerkorrektur (die liest `cd_abbild.py` nicht) -, danach Nullen bis zur ersten Audiospur (Pause)"""
    ende = audio_start - VORLAUF
    sync = b"\x00" + b"\xff" * 10 + b"\x00"
    puffer = ctypes.create_string_buffer(2048 * 32)
    gelesen = wintypes.DWORD()
    kernel32.SetFilePointerEx(griff, ctypes.c_longlong(0), None, 0)
    lba = 0
    while lba < ende:
        anzahl = min(32, ende - lba)
        if not kernel32.ReadFile(griff, puffer, 2048 * anzahl, ctypes.byref(gelesen), None) or gelesen.value == 0:
            break
        for i in range(gelesen.value // 2048):
            m, s, fr = (lba + VORLAUF) // 4500, (lba + VORLAUF) // 75 % 60, (lba + VORLAUF) % 75
            kopf = bytes(int(str(x), 16) for x in (m, s, fr)) + b"\x01"   # BCD-Adresse, Modus 1
            f.write(sync + kopf + puffer.raw[i * 2048:(i + 1) * 2048] + b"\0" * 288)
            lba += 1
    f.write(b"\0" * SEKTOR_ROH * (audio_start - lba))


def rippen(laufwerk, ziel_ordner, melde=lambda art, text: print(art, text, flush=True)):
    """Die eingelegte CD als DSA2_CD<n>.bin/.cue nach `ziel_ordner`; liefert den Exitcode"""
    if sys.platform != "win32":
        melde("FEHLER", "Lesen vom Laufwerk geht bisher nur unter Windows")
        return 1
    wurzel = Path("%s:/" % laufwerk.rstrip(":\\/")[:1])
    if not (wurzel / "DATA" / "STAR.DAT").exists():
        melde("FEHLER", "In %s liegt keine Sternenschweif-CD" % wurzel)
        return 2
    cd = 1 if (wurzel / "BDATA").is_dir() else 2
    liste, ende = spuren(laufwerk)
    name = "DSA2_CD%d" % cd
    ziel_ordner.mkdir(parents=True, exist_ok=True)
    audio = [s for s in liste if s[2]]
    if not audio:
        melde("FEHLER", "CD %d ohne Audiospuren" % cd)
        return 2
    kernel32, griff = _oeffnen(laufwerk)
    try:
        with open(ziel_ordner / (name + ".bin"), "wb") as f:
            _datenspur(kernel32, griff, f, audio[0][1])
            puffer = ctypes.create_string_buffer(SEKTOR_ROH * JE_ZUGRIFF)
            lba = audio[0][1]
            gesamt = ende - lba
            while lba < ende:
                anzahl = min(JE_ZUGRIFF, ende - lba)
                info = RawReadInfo(lba * 2048, anzahl, CDDA)
                gelesen = _ioctl(kernel32, griff, IOCTL_CDROM_RAW_READ, info, puffer)
                f.write(puffer.raw[:max(gelesen, anzahl * SEKTOR_ROH)][:anzahl * SEKTOR_ROH])
                lba += anzahl
                if (lba - audio[0][1]) % (JE_ZUGRIFF * 500) < JE_ZUGRIFF:
                    melde("SCHRITT", "CD %d lesen: %d %%" % (cd, 100 * (lba - audio[0][1]) // gesamt))
    finally:
        kernel32.CloseHandle(griff)
    zeilen = ['FILE "%s.bin" BINARY' % name]
    for nummer, start, ist_audio in liste:
        zeilen += ["  TRACK %02d %s" % (nummer, "AUDIO" if ist_audio else "MODE1/2352"), "    INDEX 01 " + _msf(start)]
    (ziel_ordner / (name + ".cue")).write_text("\n".join(zeilen) + "\n", encoding="latin1")
    melde("FERTIG", str(ziel_ordner / (name + ".bin")))
    return 0


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        return 1
    return rippen(sys.argv[1], Path(sys.argv[2]))


if __name__ == "__main__":
    sys.exit(main())
