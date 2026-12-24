#!/usr/bin/env python3
"""cd_abbild.py - Dateien aus der Datenspur eines CD-Abbilds lesen (G18.11 e, Einrichtung beim Spieler)

Die Spiel-CDs liegen oft als CUE/BIN vor (Spur 1 MODE1/2352 = ISO 9660, danach die Audiospuren). Die Einrichtung
(`tools/einrichtung.py`) holt daraus die Dateien, die die Pipeline unter `CD/1/DATA` und `CD/2` erwartet, wenn der
Spieler kein ausgepacktes CD-Verzeichnis hat.

    python tools/cd_abbild.py liste CD/iso/DSA2_CD1.bin           # alle Dateien der Datenspur
    python tools/cd_abbild.py hole CD/iso/DSA2_CD1.bin DATA/STAR.DAT ziel.dat
"""
import argparse
import re
import struct
import sys
from pathlib import Path

SEKTOR_ROH = 2352
SEKTOR = 2048
KOPF = 16   # Sync (12) + Kopf (4) eines MODE1-Sektors
KOPF_MODE2 = 24   # dazu der Unterkopf (8) eines MODE2-Form-1-Sektors (z. B. die Abbilder der GOG-Ausgabe, *.gog)


class Abbild:
    """ISO 9660 in einer BIN-Datei (MODE1/2352, MODE2/2352 Form 1 oder reine 2048er-Sektoren)"""

    def __init__(self, pfad):
        self.datei = open(pfad, "rb")
        self.roh = self._erkenne_roh()
        pvd = self.sektor(16)
        if pvd[1:6] != b"CD001":
            raise ValueError("%s: keine ISO-9660-Datenspur" % pfad)
        self.wurzel = self._eintrag(pvd, 156)

    def _erkenne_roh(self):
        self.datei.seek(0)
        kopf = self.datei.read(16)
        roh = kopf[:12] == b"\x00" + b"\xff" * 10 + b"\x00"
        self.kopf = KOPF_MODE2 if roh and kopf[15] == 2 else KOPF
        return roh

    def sektor(self, nummer, anzahl=1):
        if not self.roh:
            self.datei.seek(nummer * SEKTOR)
            return self.datei.read(anzahl * SEKTOR)
        out = bytearray()
        for n in range(nummer, nummer + anzahl):
            self.datei.seek(n * SEKTOR_ROH + self.kopf)
            out += self.datei.read(SEKTOR)
        return bytes(out)

    @staticmethod
    def _eintrag(daten, pos):
        laenge = daten[pos]
        lba = struct.unpack_from("<I", daten, pos + 2)[0]
        groesse = struct.unpack_from("<I", daten, pos + 10)[0]
        flags = daten[pos + 25]
        name_laenge = daten[pos + 32]
        name = daten[pos + 33:pos + 33 + name_laenge].decode("latin1")
        return {"laenge": laenge, "lba": lba, "groesse": groesse, "ordner": bool(flags & 2),
                "name": name.split(";")[0].rstrip(".")}

    def eintraege(self, ordner):
        daten = self.sektor(ordner["lba"], (ordner["groesse"] + SEKTOR - 1) // SEKTOR)
        pos = 0
        while pos < len(daten):
            if daten[pos] == 0:   # Rest des Sektors leer
                pos = (pos // SEKTOR + 1) * SEKTOR
                continue
            e = self._eintrag(daten, pos)
            pos += e["laenge"]
            if e["name"] not in ("\x00", "\x01", ""):
                yield e

    def dateien(self, ordner=None, praefix=""):
        """(Pfad, Eintrag) aller Dateien, Pfade mit / und in Großbuchstaben"""
        for e in self.eintraege(ordner or self.wurzel):
            pfad = (praefix + e["name"]).upper()
            if e["ordner"]:
                yield from self.dateien(e, pfad + "/")
            else:
                yield pfad, e

    def lies(self, eintrag, ziel):
        """Datei in die offene Datei `ziel` schreiben"""
        rest = eintrag["groesse"]
        lba = eintrag["lba"]
        while rest > 0:
            stueck = min(rest, 256 * SEKTOR)
            anzahl = (stueck + SEKTOR - 1) // SEKTOR
            ziel.write(self.sektor(lba, anzahl)[:stueck])
            rest -= stueck
            lba += anzahl


def spurlaengen(cue):
    """(BIN-Datei, [Länge jeder Audiospur in Sektoren]) eines Abbilds mit einer BIN für alle Spuren, sonst None. Gezählt
    von INDEX 01 zu INDEX 01 wie beim Schneiden der Musik (`audio_godot.py`): Pausen in der CUE (INDEX 00, PREGAP) und
    die Länge der Datenspur spielen keine Rolle"""
    cue = Path(cue)
    dateien, starts, nummer, typ = [], [], 0, ""
    for zeile in cue.read_text(encoding="latin1").splitlines():
        zeile = zeile.strip()
        if m := re.match(r'FILE\s+"?(.+?)"?\s+BINARY$', zeile, re.I):
            dateien.append(m.group(1))
        elif m := re.match(r"TRACK (\d+) (\S+)", zeile):
            nummer, typ = int(m.group(1)), m.group(2).upper()
        elif m := re.match(r"INDEX 01 (\d+):(\d+):(\d+)", zeile):
            mm, ss, ff = map(int, m.groups())
            starts.append((nummer, typ, (mm * 60 + ss) * 75 + ff))
    if len(dateien) != 1 or not starts:
        return None
    # der Name in der CUE, sonst die gleichnamige Datei daneben (umbenannte Abbilder)
    kandidaten = [cue.parent / dateien[0].replace("\\", "/")] + [cue.with_suffix(e) for e in (".bin", ".img")]
    datei = next((p for p in kandidaten if p.is_file()), None)
    if datei is None or [s[0] for s in starts] != list(range(1, len(starts) + 1)):
        return None
    grenzen = [s[2] for s in starts] + [datei.stat().st_size // SEKTOR_ROH]
    return datei, [grenzen[i + 1] - grenzen[i] for i, s in enumerate(starts) if s[1] == "AUDIO"]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="befehl", required=True)
    p = sub.add_parser("liste")
    p.add_argument("bin")
    p = sub.add_parser("hole")
    p.add_argument("bin")
    p.add_argument("pfad")
    p.add_argument("ziel")
    a = ap.parse_args()
    abbild = Abbild(a.bin)
    if a.befehl == "liste":
        for pfad, e in abbild.dateien():
            print("%10d  %s" % (e["groesse"], pfad))
        return 0
    for pfad, e in abbild.dateien():
        if pfad == a.pfad.upper():
            with open(a.ziel, "wb") as f:
                abbild.lies(e, f)
            return 0
    print("%s nicht im Abbild" % a.pfad, file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
