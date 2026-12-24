# -*- coding: utf-8 -*-
"""quellen.py - zentrale Pfade der Original-Spieldaten und Erkennung der Fassung (deutsch/englisch).

Fassungen (LOKALISIERUNG.md 5a):
  de  Das Schwarze Auge: Sternenschweif   Programm SCHWEIF.EXE
  en  Realms of Arkania: Star Trail       Programm STAR.EXE
Die Fassung ergibt sich aus dem Programm im Spielordner; zur Gegenprobe steht in GLOBLTXT.LTX (STAR.DAT) als Text 1
"Anfänger" bzw. "Novice".

Aufbau im Repository (und im Arbeitsordner der Einrichtung, `tools/einrichtung.py`): Spielordner `gamedata/` mit dem
Programm, `DATA/` und `GAMES/`; vollständige Container im CD-Datenverzeichnis `CD/1/DATA`. Die installierte deutsche
Fassung (gamedata/DATA/STAR.DAT, 6,5 MB) ist nur die Installationsstufe 3 (= CD/1/BDATA/STAR3.DAT): 443 Eintraege
sind dort leer, darunter 166 Gespraechsdateien (TLK), ADEPT.LTX, 96 ACE- und 50 AIF-Grafiken. Das Spiel laedt sie zur
Laufzeit von der CD (X:\\DATA\\%s). Die Container in CD/1/DATA (identisch mit CD/2) haben deshalb Vorrang; fehlt
CD/, fallen alle Pfade auf den Spielordner zurueck. Die englische Fassung installiert STAR.DAT vollstaendig.

Ein anderer Spielordner (Entwickler, z. B. die englische Fassung in `gamedata_eng/`): Umgebungsvariable
STERNENSCHWEIF_ORIGINAL=<Ordner> (relativ zum Repository oder absolut); dann gibt es kein CD-Datenverzeichnis.

Verwendung:  from quellen import STAR_DAT, EXE, SPRACHE   (bzw. quellen.datei("FX.DAT"))
Aufruf allein: python tools/quellen.py [Ordner]   (Fassung und benutzte Dateien; Exitcode 1, wenn Programm und Texte
               verschiedenen Fassungen angehoeren oder nichts erkannt wird)
"""
import os
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]


def gleichzeitig():
    """Wie viele Prozesse die Pipeline gleichzeitig laufen lässt: ein Kern bleibt frei, höchstens sechs"""
    return max(1, min(6, (os.cpu_count() or 2) - 1))


## Sprache -> Programmdatei, Titel und Text 1 aus GLOBLTXT.LTX (Gegenprobe)
FASSUNGEN = {
    "de": {"exe": "SCHWEIF.EXE", "titel": "Das Schwarze Auge: Sternenschweif", "globltxt_1": "Anfänger"},
    "en": {"exe": "STAR.EXE", "titel": "Realms of Arkania: Star Trail", "globltxt_1": "Novice"},
}


def fassung_des_ordners(spiel):
    """Sprache nach dem Programm im Spielordner, None ohne Programm. Liegen beide dort, gilt deutsch."""
    for sprache, f in FASSUNGEN.items():
        if (Path(spiel) / f["exe"]).exists():
            return sprache
    return None


def fassung_der_texte(star_dat):
    """Sprache nach Text 1 von GLOBLTXT.LTX in einer STAR.DAT, None wenn unbekannt oder nicht lesbar"""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import nlt
    try:
        blob = next(b for n, vorhanden, b in nlt.read_container(str(star_dat)) if n == "GLOBLTXT.LTX" and vorhanden)
    except (OSError, StopIteration, ValueError):
        return None
    texte = blob.split(b"\x00")
    text = texte[1].decode("cp437", errors="replace") if len(texte) > 1 else ""
    return next((s for s, f in FASSUNGEN.items() if f["globltxt_1"] == text), None)


class Quellen:
    """Pfade einer Fassung: Spielordner (Programm, DATA/, GAMES/) und optional das CD-Datenverzeichnis"""

    def __init__(self, spiel, cd_daten=None):
        self.spiel = Path(spiel)
        self.cd_daten = Path(cd_daten) if cd_daten else None
        self.sprache = fassung_des_ordners(self.spiel) or "de"
        self.titel = FASSUNGEN[self.sprache]["titel"]
        self.exe = self.spiel / FASSUNGEN[self.sprache]["exe"]
        self.games = self.spiel / "GAMES"
        self.raw_fn = self.spiel / "DATA" / "RAW.FN"

    def datei(self, name):
        """Pfad zu einem Original-Container: CD-Fassung, sonst installierte"""
        if self.cd_daten is not None and (self.cd_daten / name).exists():
            return self.cd_daten / name
        return self.spiel / "DATA" / name


def standard():
    """Die Quellen dieses Repositorys bzw. Arbeitsordners (siehe oben)"""
    ordner = os.environ.get("STERNENSCHWEIF_ORIGINAL")
    if ordner:
        return Quellen(REPO / ordner)   # absolute Pfade setzen sich durch
    return Quellen(REPO / "gamedata", REPO / "CD" / "1" / "DATA")


def weitere_fassungen():
    """Originaldaten in weiteren Sprachen neben den Hauptdaten (G17, Nutzerentscheidung 28.11.2026): hat der Spieler
    beide Fassungen, erzeugt die Pipeline die Originaltexte und Namen auch in der anderen Sprache, und das Spiel zeigt
    sie passend zur Sprache der Oberfläche. Gesucht wird in `gamedata_eng/` bzw. `gamedata_deu/` (so legt es auch die
    Einrichtung ab, `tools/einrichtung.weiterer_pfad`) und `gamedata/` mit `CD/1/DATA` (deutsch); geliefert werden nur Fassungen mit vollständiger STAR.DAT in einer
    anderen Sprache als die Hauptdaten. Mit STERNENSCHWEIF_ORIGINAL (Probeläufe) keine."""
    if os.environ.get("STERNENSCHWEIF_ORIGINAL"):
        return []
    out = []
    for kandidat in (Quellen(REPO / "gamedata_eng"), Quellen(REPO / "gamedata_deu"),
                     Quellen(REPO / "gamedata", REPO / "CD" / "1" / "DATA")):
        if kandidat.sprache == SPRACHE or any(q.sprache == kandidat.sprache for q in out):
            continue
        star = kandidat.datei("STAR.DAT")
        if star.exists() and fassung_der_texte(star) == kandidat.sprache and fassung_des_ordners(kandidat.spiel):
            out.append(kandidat)
    return out


QUELLEN = standard()
SPRACHE = QUELLEN.sprache
CD_DATA = QUELLEN.cd_daten
GAME_DATA = QUELLEN.spiel / "DATA"
datei = QUELLEN.datei
STAR_DAT = datei("STAR.DAT")
FX_DAT = datei("FX.DAT")
SPEECH_DAT = datei("SPEECH.DAT")
RAW_DAT = datei("RAW.DAT")
EXE = QUELLEN.exe
GAMES = QUELLEN.games
RAW_FN = QUELLEN.raw_fn


# --- Feste Tabellenpositionen im Programm je Fassung (LOKALISIERUNG.md 5b) ------------------------------------------
## Zuordnungstabelle, erzeugt und geprüft von tools/programm_tabellen.py
ZUORDNUNG = Path(__file__).resolve().parent / "programm_tabellen.json"
_zuordnung = None
_fassung_der_exe = {}


def zuordnung():
    global _zuordnung
    if _zuordnung is None:
        import json
        _zuordnung = json.loads(ZUORDNUNG.read_text(encoding="utf-8"))
    return _zuordnung


def fassung_der_exe(exe=None):
    """Sprache eines Programms: über die Prüfsumme in der Zuordnungstabelle, sonst (mit Warnung) über den
    Dateinamen. Unbekannt: ValueError"""
    import hashlib
    pfad = Path(exe or EXE).resolve()
    if pfad not in _fassung_der_exe:
        summe = hashlib.sha256(pfad.read_bytes()).hexdigest()
        sprache = next((s for s, f in zuordnung()["fassungen"].items() if summe in f["sha256"]), None)
        if sprache is None:
            sprache = next((s for s, f in FASSUNGEN.items() if f["exe"] == pfad.name.upper()), None)
            if sprache is None:
                raise ValueError("%s: unbekanntes Programm (weder SCHWEIF.EXE noch STAR.EXE)" % pfad)
            print("Warnung: %s hat eine unbekannte Prüfsumme, Positionen der Fassung %s (tools/programm_tabellen.py)"
                  % (pfad.name, sprache), file=sys.stderr)
        _fassung_der_exe[pfad] = sprache
    return _fassung_der_exe[pfad]


def tabelle(name, exe=None):
    """Position der Tabelle `name` (Schlüssel aus tools/programm_tabellen.json) im Datenbereich des Programms"""
    return int(zuordnung()["tabellen"][name][fassung_der_exe(exe)], 16)


def modelltabellen_plaetze(exe=None):
    """Platz der gefundenen Modelltabelle (nltmap.find_tables) je Karte in der Reihenfolge nltmap.KARTEN"""
    return zuordnung()["modelltabellen"][fassung_der_exe(exe)]


def datenbereich_lage(daten):
    """(Dateioffset, Größe) des Datenbereichs eines Programms: Hinter der Kennung FBOV stehen Lage und Länge der
    Segmenttabelle (je Eintrag Segment, Größe, Flags, kleinster Versatz als u16); der Datenbereich ist das größte
    Segment mit Flags 0. Dateioffset = Kopfgröße aus dem MZ-Kopf + Segment * 16."""
    import struct
    kopf = struct.unpack_from("<H", daten, 8)[0] * 16
    stelle = daten.find(b"FBOV")
    if stelle < 0:
        raise ValueError("Programm ohne Segmenttabelle (Kennung FBOV fehlt)")
    _, _, tabelle_ab, anzahl = struct.unpack_from("<4sIII", daten, stelle)
    segmente = [struct.unpack_from("<HHHH", daten, tabelle_ab + 8 * i) for i in range(anzahl)]
    segment, groesse, _, _ = max((s for s in segmente if s[2] == 0), key=lambda s: s[1])
    return kopf + segment * 16, groesse


def datenbereich(exe=None):
    """(Inhalt des Programms, Dateioffset des Datenbereichs)"""
    daten = Path(exe or EXE).read_bytes()
    return daten, datenbereich_lage(daten)[0]


def _anzeigen(q):
    def zeige(p):
        try:
            return p.relative_to(REPO).as_posix()
        except ValueError:
            return str(p)
    texte = fassung_der_texte(q.datei("STAR.DAT"))
    print("Fassung      %s (%s), Programm %s" % (q.sprache, q.titel, q.exe.name if q.exe.exists() else "FEHLT"))
    print("Gegenprobe   GLOBLTXT.LTX: %s" % (texte or "unbekannt"))
    for n in ("STAR.DAT", "FX.DAT", "SPEECH.DAT", "SPEECHCD.DAT", "STARCD.DAT", "RAW.DAT"):
        p = q.datei(n)
        print("%-12s %s%s" % (n, zeige(p), " (%d Byte)" % p.stat().st_size if p.exists() else " FEHLT"))
    for p in (q.exe, q.raw_fn, q.games):
        print("%-12s %s%s" % (p.name, zeige(p), "" if p.exists() else " FEHLT"))
    stimmt = q.exe.exists() and texte == q.sprache
    if not stimmt:
        print("WARNUNG: Programm und Texte passen nicht zusammen bzw. Fassung nicht erkannt")
    return 0 if stimmt else 1


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(_anzeigen(Quellen(Path(sys.argv[1]).resolve()) if len(sys.argv) > 1 else QUELLEN))
