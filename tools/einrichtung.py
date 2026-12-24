#!/usr/bin/env python3
"""einrichtung.py - Originaldaten einrichten: aus dem Ordner des Spielers nlt.pck bauen (G18.11 d/e, CODE_DURCHSICHT 10.3)

Das ausgelieferte Spiel enthält keine Originaldaten. Der Spieler zeigt der Einrichtung seine Ordner (installiertes
Spiel, CD-Abbilder `.bin/.cue`, die GOG-Ausgabe mit `gamea.gog`/`gameb.gog` und der Musik als OGG, beliebig
verschachtelt) bzw. ein Laufwerk mit eingelegter CD (die Datendateien liest sie
dort direkt, die Musik-Audiospuren vorher mit `--rippen` als BIN/CUE); sie

1. sucht die Dateien aus `tools/originaldaten.json` (deutsche Fassung) bzw. `tools/originaldaten_en.json` (englische
   Fassung *Star Trail*, LOKALISIERUNG.md 5a) - Name und Größe, dann SHA-256, auch in der Datenspur von CD-Abbildern
   (`.bin`/`.iso`, `cd_abbild.py`) -, erkennt daran die Fassung und meldet, was fehlt oder eine andere Fassung ist (e),
2. legt einen Arbeitsordner mit einer Kopie des Projekts an und die Originaldaten so hinein, wie die Pipeline sie
   erwartet (`gamedata/`, `CD/1/DATA`, `CD/2`, `CD/iso`),
3. führt dort die Pipeline aus (`tools/godot_export.py`) und baut `nlt.pck` (`tools/BuildNltPack.tscn`),
4. legt das Paket in den Benutzerordner des Spiels (dort sucht `NltPack`) und löscht den Arbeitsordner.

    python tools/einrichtung.py <Ordner>… [--ziel <nlt.pck>] [--arbeit <Ordner>] [--behalten] [--nur-pruefen]
    python tools/einrichtung.py --rippen E: --ziel <Ordner>   # eingelegte CD als DSA2_CDn.bin/.cue lesen
    python tools/einrichtung.py --liste-schreiben     # Entwickler: beide Listen aus unseren Daten (gamedata_eng/)
    python tools/einrichtung.py --liste-schreiben --gog <GOG-Ordner>   # dazu die OGG-Musik der GOG-Ausgabe

Für das Spiel gibt das Skript Zeilen aus, die der Bildschirm „Originaldaten einrichten“ liest: `SCHRITT i/n Text`,
`FASSUNG Sprache Titel`, `FEHLT Datei`, `ANDERS Datei`, `FERTIG Pfad`, `FEHLER Text`; dazu `TEIL i/n Text` je
Schritt der Pipeline (Fortschritt innerhalb von Schritt 3) und `LOG Text` für alles Weitere (Protokoll). Exitcode 0 = Paket gebaut, 2 = Daten unvollständig,
1 = Fehler der Pipeline.

Als ausgelieferte EXE (PyInstaller, `tools/einrichtung_paket.py`) führt dasselbe Programm auch die Werkzeuge der
Pipeline aus: `einrichtung.exe werkzeug.py Argumente…` (die Pipeline ruft `sys.executable` mit Skriptpfad auf).
"""
import argparse
import hashlib
import json
import os
import platform
import re
import runpy
import shutil
import struct
import subprocess
import sys
import tempfile
import traceback
import zipfile
from pathlib import Path

HIER = Path(__file__).resolve().parent
## Ausgeliefert (`tools/einrichtung_paket.py`): der Ordner `einrichtung/` neben dem Spiel mit projekt.zip, godot/,
## ffmpeg/ - als EXE liegt das Programm selbst darin, als Skript in dessen Unterordner tools/
BASIS = Path(sys.executable).resolve().parent if getattr(sys, "frozen", False) else HIER.parent
AUSGELIEFERT = (BASIS / "projekt.zip").exists()
LISTEN = {s: (BASIS if getattr(sys, "frozen", False) else HIER) / n
          for s, n in (("de", "originaldaten.json"), ("en", "originaldaten_en.json"))}
## Fassungen, die die Pipeline schon ganz verarbeitet (die englische erst nach den Schritten aus LOKALISIERUNG.md 5a)
PIPELINE_FERTIG = {"de", "en"}
TITEL = {"de": "Das Schwarze Auge: Sternenschweif", "en": "Realms of Arkania: Star Trail"}
## Die Dateien, die die Pipeline aus den Originaldaten liest (gemessen 15.11.2026 mit einem Audit-Hook über einen
## ganzen Lauf, dazu die CD-Abbilder der Musik); Ziel relativ zum Arbeitsordner
BENOETIGT = ["CD/1/DATA/FX.DAT", "CD/1/DATA/RAW.DAT", "CD/1/DATA/SPEECH.DAT", "CD/1/DATA/SPEECHCD.DAT",
             "CD/1/DATA/STAR.DAT", "CD/1/DATA/STARCD.DAT", "CD/2/SPEECH.DAT", "CD/2/SPEECHCD.DAT",
             "gamedata/DATA/RAW.FN", "gamedata/GAMES/ARBOSH.CHR", "gamedata/GAMES/HJALDIS.CHR",
             "gamedata/GAMES/RHENAYA.CHR", "gamedata/GAMES/START.GAM", "gamedata/GAMES/TALIMEE.CHR",
             "gamedata/GAMES/TAMION.CHR", "gamedata/GAMES/YARANO.CHR", "gamedata/SCHWEIF.EXE",
             "CD/iso/DSA2_CD1.bin", "CD/iso/DSA2_CD2.bin", "CD/iso/DSA2_CD1.cue", "CD/iso/DSA2_CD2.cue"]
## Wo eine Datei in der Datenspur der CDs liegt (Abbild 1 bzw. 2), wenn der Spieler kein ausgepacktes Verzeichnis hat
## Vorgefertigte CHR-Helden: nicht in jeder Ausgabe (die GOG-Ausgabe hat nur START.GAM); ohne sie hat der Heldenpool
## sechs statt zwölf Helden
OPTIONAL_DE = {"gamedata/GAMES/ARBOSH.CHR", "gamedata/GAMES/HJALDIS.CHR", "gamedata/GAMES/RHENAYA.CHR",
               "gamedata/GAMES/TALIMEE.CHR", "gamedata/GAMES/TAMION.CHR", "gamedata/GAMES/YARANO.CHR"}
## Musik: entweder die CD-Abbilder mit Audiospuren (Variante "cd") oder die Spuren als OGG wie in der GOG-Ausgabe
## (Variante "ogg", `MUSIC/TrackNN.ogg` und `MUSIC/CD2/TrackNN.ogg`, gleiche Nummern und Längen wie die CD-Spuren;
## `audio_godot.py` übernimmt sie ohne Umwandlung). Eine vollständige Variante genügt.
OGG_ZIEL = "CD/ogg/cd%d/Track%02d.ogg"
OGG_SPUREN = range(2, 23)
AUF_CD = {"CD/1/DATA/FX.DAT": "DATA/FX.DAT", "CD/1/DATA/RAW.DAT": "DATA/RAW.DAT",
          "CD/1/DATA/SPEECH.DAT": "DATA/SPEECH.DAT", "CD/1/DATA/SPEECHCD.DAT": "DATA/SPEECHCD.DAT",
          "CD/1/DATA/STAR.DAT": "DATA/STAR.DAT", "CD/1/DATA/STARCD.DAT": "DATA/STARCD.DAT",
          "CD/2/SPEECH.DAT": "DATA/SPEECH.DAT", "CD/2/SPEECHCD.DAT": "DATA/SPEECHCD.DAT",
          "gamedata/DATA/RAW.FN": "BDATA/RAW.FN", "gamedata/GAMES/START.GAM": "GAMES/START.GAM"}
## Englische Fassung: Ziel im Arbeitsordner (Aufbau wie deutsch, Programm gamedata/STAR.EXE, `tools/quellen.py`) ->
## Quelle in unserem Muster `gamedata_eng/` (installiertes Spiel der GOG-Ausgabe mit dem CD-Abbild cd/cd.iso;
## "Abbild:" = Datei im Abbild). Die CD ist ein reines Datenabbild ohne Musikspuren, vorgefertigte CHR-Helden gibt es
## nicht. Die installierte STAR.DAT ist vollständig, STARCD.DAT (Videos) liegt nur auf der CD.
ABBILD_EN = "CD/iso/STARTRAIL_CD1.iso"
BENOETIGT_EN = {"CD/1/DATA/FX.DAT": "DATA/FX.DAT", "CD/1/DATA/RAW.DAT": "DATA/RAW.DAT",
                "CD/1/DATA/SPEECH.DAT": "DATA/SPEECH.DAT", "CD/1/DATA/SPEECHCD.DAT": "DATA/SPEECHCD.DAT",
                "CD/1/DATA/STAR.DAT": "DATA/STAR.DAT", "CD/1/DATA/STARCD.DAT": "Abbild:DATA/STARCD.DAT",
                "gamedata/DATA/RAW.FN": "DATA/RAW.FN", "gamedata/GAMES/START.GAM": "GAMES/START.GAM",
                "gamedata/STAR.EXE": "Abbild:MAIN/STAR.EXE", ABBILD_EN: "cd/cd.iso"}
## Ort im Abbild (für Spieler, die nur die CD haben)
AUF_CD_EN = {z: q.split(":")[-1] for z, q in BENOETIGT_EN.items() if z != ABBILD_EN}
AUF_CD_EN["gamedata/STAR.EXE"] = "MAIN/STAR.EXE"
## Weitere zulässige Fassungen einer Datei (Ziel -> Quellen in gamedata_eng/): das installierte STAR.EXE der GOG-Ausgabe
## ist an zwei Bytes (0xF3A9, 0x12505) gegen die Dokumentenabfrage gepatcht, Aufbau und Adressen bleiben gleich
AUCH_EN = {"gamedata/STAR.EXE": ["STAR.EXE"]}


def sha256(pfad):
    h = hashlib.sha256()
    with open(pfad, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def cue_normalisiert(text):
    """Eine CUE-Datei ohne die FILE-Zeile (ihr Dateiname hängt am Spieler) und ohne Leerraum am Rand"""
    return "\n".join(z.strip() for z in text.replace("\r\n", "\n").split("\n")
                     if z.strip() and not z.strip().upper().startswith("FILE "))


## Protokolldatei für den Bildschirm des Spiels (`--protokoll`), sonst nur die Konsole
PROTOKOLL = None


def melde(art, text):
    zeile = "%s %s" % (art, text)
    print(zeile, flush=True)
    if PROTOKOLL:
        with open(PROTOKOLL, "a", encoding="utf-8") as f:
            f.write(zeile + "\n")


# --- Liste der Originaldateien ------------------------------------------------------------------------------------

def _liste_speichern(sprache, eintraege):
    hinweis = ("Originaldateien, die die Pipeline braucht (G18.11 e; nur Größen und Prüfsummen), Fassung %s (%s). "
               "Erzeugt von tools/einrichtung.py --liste-schreiben." % (sprache, TITEL[sprache]))
    LISTEN[sprache].write_text(json.dumps({"hinweis": hinweis, "sprache": sprache, "dateien": eintraege},
                                          ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("%s: %d Einträge -> %s" % (sprache, len(eintraege), LISTEN[sprache]))


class _Pruefsumme:
    """Schreibziel für `Abbild.lies`, das nur die SHA-256 bildet"""

    def __init__(self):
        self.h = hashlib.sha256()

    def write(self, daten):
        self.h.update(daten)


def _ogg_eintraege(gog):
    """Einträge der Musik als OGG (Variante "ogg"): aus dem GOG-Ordner `gog`, sonst die der vorhandenen Liste"""
    if gog is None:
        alt = json.loads(LISTEN["de"].read_text(encoding="utf-8"))["dateien"] if LISTEN["de"].exists() else []
        return [e for e in alt if e.get("variante") == "ogg"]
    eintraege = []
    for cd, ordner in ((1, Path(gog) / "MUSIC"), (2, Path(gog) / "MUSIC" / "CD2")):
        for nr in OGG_SPUREN:
            pfad = ordner / ("Track%02d.ogg" % nr)
            eintraege.append({"ziel": OGG_ZIEL % (cd, nr), "bytes": pfad.stat().st_size, "sha256": sha256(pfad),
                              "variante": "ogg"})
    return eintraege


def liste_schreiben(gog=None):
    from cd_abbild import spurlaengen
    repo = HIER.parent
    eintraege = []
    for ziel in BENOETIGT:
        pfad = repo / ziel
        eintrag = {"ziel": ziel, "bytes": pfad.stat().st_size}
        if ziel.endswith(".cue"):
            eintrag["spuren"] = spurlaengen(pfad)[1]
            eintrag["cue"] = hashlib.sha256(cue_normalisiert(pfad.read_text(encoding="latin1")).encode()).hexdigest()
        else:
            eintrag["sha256"] = sha256(pfad)
        if ziel.endswith(".bin"):
            eintrag["abbild"] = 1 if "CD1" in ziel else 2
        if ziel in AUF_CD:
            eintrag["auf_cd"] = [1 if ziel.startswith("CD/1/") or ziel.startswith("gamedata/") else 2, AUF_CD[ziel]]
        if ziel in OPTIONAL_DE:
            eintrag["optional"] = True
        if ziel.startswith("CD/iso/"):
            eintrag["variante"] = "cd"
        eintraege.append(eintrag)
    eintraege += _ogg_eintraege(gog)
    _liste_speichern("de", eintraege)
    muster = repo / "gamedata_eng"
    if not muster.is_dir():
        print("en: %s fehlt, die englische Liste bleibt, wie sie ist" % muster)
        return
    from cd_abbild import Abbild
    abbild = Abbild(muster / BENOETIGT_EN[ABBILD_EN])
    inhalt = dict(abbild.dateien())
    eintraege = []
    for ziel, quelle in BENOETIGT_EN.items():
        if quelle.startswith("Abbild:"):
            e, summe = inhalt[quelle.split(":", 1)[1]], _Pruefsumme()
            abbild.lies(e, summe)
            eintrag = {"ziel": ziel, "bytes": e["groesse"], "sha256": summe.h.hexdigest()}
        else:
            pfad = muster / quelle
            eintrag = {"ziel": ziel, "bytes": pfad.stat().st_size, "sha256": sha256(pfad)}
        if ziel == ABBILD_EN:
            # nur Quelle für Spieler ohne ausgepackte Dateien (STARCD.DAT); die Pipeline selbst braucht es nicht
            eintrag["abbild"], eintrag["optional"] = 1, True
        auch = [{"bytes": (muster / q).stat().st_size, "sha256": sha256(muster / q)} for q in AUCH_EN.get(ziel, [])]
        if auch:
            eintrag["auch"] = auch
        if ziel in AUF_CD_EN:
            eintrag["auf_cd"] = [1, AUF_CD_EN[ziel]]
        eintraege.append(eintrag)
    _liste_speichern("en", eintraege)


# --- Suche ---------------------------------------------------------------------------------------------------------

class Quelle:
    """Eine gefundene Originaldatei: Pfad auf dem Datenträger oder Datei in der Datenspur eines Abbilds"""

    def __init__(self, pfad=None, abbild=None, eintrag=None):
        self.pfad, self.abbild, self.eintrag = pfad, abbild, eintrag

    def ablegen(self, ziel):
        ziel.parent.mkdir(parents=True, exist_ok=True)
        if self.pfad is not None and ziel.suffix.lower() == ".cue":
            # die FILE-Zeile auf den Namen, den die Pipeline erwartet
            zeilen = self.pfad.read_text(encoding="latin1").replace("\r\n", "\n").split("\n")
            zeilen = ['FILE "%s" BINARY' % ziel.with_suffix(".bin").name if z.strip().upper().startswith("FILE ")
                      else z for z in zeilen]
            ziel.write_text("\n".join(zeilen), encoding="latin1")
        elif self.pfad is not None:
            # immer eine Kopie, nie ein harter Link: die Originale des Spielers bleiben unberührt, was auch immer im
            # Arbeitsordner geschieht
            shutil.copyfile(self.pfad, ziel)
        else:
            with open(ziel, "wb") as f:
                self.abbild.lies(self.eintrag, f)


def _cue_passt(pfad, e):
    text = pfad.read_text(encoding="latin1", errors="replace")
    return hashlib.sha256(cue_normalisiert(text).encode()).hexdigest() == e["cue"]


## Abweichung je Audiospur (Sektoren, 75 = 1 s), bis zu der ein anderes Abbild derselben CD als gleich gilt
SPUR_TOLERANZ = 75


def _abbilder_nach_spuren(nach_groesse, liste, gefunden, abbilder):
    """CD-Abbilder, die weder byte-gleich noch in der CUE gleich sind (z. B. die Steam-Ausgabe: Pause vor der ersten
    Musikspur nur in der CUE, andere Leseversätze), an den Längen ihrer Audiospuren erkennen. BIN und CUE gehören
    zusammen und werden nur gemeinsam übernommen"""
    from cd_abbild import spurlaengen
    offen = [e for e in liste if e.get("spuren")]
    for pfad in sorted(p for ps in nach_groesse.values() for p in ps if p.suffix.lower() == ".cue"):
        try:
            ergebnis = spurlaengen(pfad)
        except OSError:
            continue
        if ergebnis is None:
            continue
        datei, laengen = ergebnis
        for e in offen:
            if e["ziel"] not in gefunden and len(laengen) == len(e["spuren"]) and all(
                    abs(a - b) <= SPUR_TOLERANZ for a, b in zip(laengen, e["spuren"])):
                ziel_bin = e["ziel"][:-4] + ".bin"
                if ziel_bin not in gefunden:
                    melde("LOG", "CD-Abbild an den Musikspuren erkannt: %s" % datei)
                gefunden[e["ziel"]], gefunden[ziel_bin] = Quelle(pfad), Quelle(datei)
                abbilder.setdefault(1 if "CD1" in e["ziel"] else 2, datei)
                break


def suchen(ordner_liste, liste):
    """{Ziel: Quelle} der gefundenen Dateien, dazu Listen fehlend und andere Fassung. `ordner_liste`: Ordner bzw.
    Laufwerke (eine eingelegte CD liefert ihre Datendateien wie ein Ordner)"""
    from cd_abbild import Abbild
    nach_groesse = {}
    for ordner in ordner_liste:
        for wurzel, _ordner, dateien in os.walk(ordner):
            for name in dateien:
                pfad = Path(wurzel) / name
                try:
                    nach_groesse.setdefault(pfad.stat().st_size, []).append(pfad)
                except OSError:
                    pass
    gefunden, fehlend, anders = {}, [], []
    abbilder = {}
    _abbilder_nach_inhalt(nach_groesse, liste, abbilder)
    cue_eintraege = {Path(e["ziel"]).stem: e for e in liste if e["ziel"].endswith(".cue")}
    for e in liste:
        # CD-Abbilder (Nummer 1 bzw. 2); Listen vor dem Schlüssel "abbild" kennen nur die BIN der deutschen CDs
        nummer = e.get("abbild") or ((1 if "CD1" in e["ziel"] else 2) if e["ziel"].endswith(".bin") else None)
        if nummer is None:
            continue
        for pfad in nach_groesse.get(e["bytes"], []):
            if pfad.suffix.lower() not in ABBILD_ENDUNGEN:
                continue
            # byte-gleich mit unserem Abbild, oder vom Laufwerk gelesen (`cd_laufwerk.py`): gleiche Größe und eine
            # CUE daneben mit derselben Spurtabelle (gelesene Abbilder weichen wegen des Leseversatzes der Laufwerke
            # in den Bytes ab; die Datendateien prüft die Suche ohnehin einzeln)
            cue, cue_eintrag = pfad.with_suffix(".cue"), cue_eintraege.get(Path(e["ziel"]).stem)
            gelesen = cue_eintrag is not None and cue.exists() and _cue_passt(cue, cue_eintrag)
            if gelesen or sha256(pfad) == e["sha256"]:
                gefunden[e["ziel"]] = Quelle(pfad)
                abbilder[nummer] = pfad
                break
    _abbilder_nach_spuren(nach_groesse, liste, gefunden, abbilder)
    offene = {1: None, 2: None}
    for e in liste:
        ziel = e["ziel"]
        if ziel in gefunden:
            continue
        name = Path(ziel).name.upper()
        if ziel.endswith(".cue"):
            for pfad in [p for ps in nach_groesse.values() for p in ps if p.suffix.lower() == ".cue"]:
                if _cue_passt(pfad, e):
                    gefunden[ziel] = Quelle(pfad)
                    break
        else:
            # die Datei selbst, dann weitere zulässige Fassungen ("auch", z. B. gepatchtes Programm)
            for groesse, pruefsumme in [(e["bytes"], e["sha256"])] + [(f["bytes"], f["sha256"])
                                                                       for f in e.get("auch", [])]:
                for pfad in [p for p in nach_groesse.get(groesse, []) if p.name.upper() == name]:
                    if sha256(pfad) == pruefsumme:
                        gefunden[ziel] = Quelle(pfad)
                        break
                if ziel in gefunden:
                    break
            if ziel not in gefunden and "auf_cd" in e:
                cd, cd_pfad = e["auf_cd"]
                if cd in abbilder:
                    if offene[cd] is None:
                        offene[cd] = Abbild(abbilder[cd])
                        offene[cd] = (offene[cd], dict(offene[cd].dateien()))
                    abbild, inhalt = offene[cd]
                    if cd_pfad in inhalt and inhalt[cd_pfad]["groesse"] == e["bytes"]:
                        gefunden[ziel] = Quelle(abbild=abbild, eintrag=inhalt[cd_pfad])
            # optionale Dateien (CHR-Helden) dürfen verändert sein: dann fehlen sie nur, die Einrichtung geht weiter
            if ziel not in gefunden and not e.get("optional") and any(p.name.upper() == name for ps in nach_groesse.values() for p in ps):
                anders.append(ziel)
                continue
        if ziel not in gefunden and not e.get("optional"):
            fehlend.append(ziel)
    # Musik: eine vollständige Variante genügt (CD-Abbilder oder OGG); sonst fehlt die der CD-Abbilder
    varianten = {}
    for e in liste:
        if "variante" in e:
            varianten.setdefault(e["variante"], []).append(e["ziel"])
    vollstaendig = [v for v, ziele in varianten.items() if all(z in gefunden for z in ziele)]
    for v, ziele in varianten.items():
        if vollstaendig or v != "cd":
            fehlend = [z for z in fehlend if z not in ziele]
            anders = [z for z in anders if z not in ziele]
    return gefunden, fehlend, anders


## Endungen von CD-Abbildern (".gog": Rohabbild MODE2/2352 der GOG-Ausgabe, CUE-Datei dazu ".ins")
ABBILD_ENDUNGEN = (".bin", ".img", ".iso", ".gog")


def _abbilder_nach_inhalt(nach_groesse, liste, abbilder):
    """CD-Abbilder, die nicht byte-gleich mit unseren sind (z. B. die GOG-Ausgabe), am Inhalt erkennen: die Datenspur
    enthält die erwarteten Dateien der Liste (`auf_cd`) in der erwarteten Größe. CD 1 ist das Abbild mit dem Programm
    (MAIN/); fehlt eine zweite CD, liefert die erste deren Dateien mit (gleiche Datendateien)."""
    from cd_abbild import Abbild
    erwartet = {tuple(e["auf_cd"]): e["bytes"] for e in liste if "auf_cd" in e}
    kandidaten = []
    for pfade in nach_groesse.values():
        for pfad in pfade:
            if pfad.suffix.lower() not in ABBILD_ENDUNGEN or pfad.stat().st_size < 10 * 1024 * 1024:
                continue
            try:
                inhalt = {p: e["groesse"] for p, e in Abbild(pfad).dateien()}
            except (ValueError, OSError, IndexError, struct.error):
                continue
            treffer = [cd for (cd, cd_pfad), groesse in erwartet.items() if inhalt.get(cd_pfad) == groesse]
            if treffer:
                kandidaten.append((any(p.startswith("MAIN/") for p in inhalt), pfad))
    for programm, pfad in sorted(kandidaten, key=lambda k: (not k[0], str(k[1]))):
        nummer = 1 if programm and 1 not in abbilder else 2 if 2 not in abbilder else None
        if nummer is not None:
            abbilder[nummer] = pfad
    if 1 in abbilder and 2 not in abbilder:
        abbilder[2] = abbilder[1]
    elif 2 in abbilder and 1 not in abbilder:
        abbilder[1] = abbilder[2]


# --- Ablauf --------------------------------------------------------------------------------------------------------

def projekt_kopieren(arbeit, projekt):
    """Das Projekt ohne Erzeugtes in den Arbeitsordner: aus einem mitgelieferten Ordner bzw. ZIP, sonst `git archive`"""
    if projekt and Path(projekt).is_dir():
        shutil.copytree(projekt, arbeit, dirs_exist_ok=True)
    elif projekt and str(projekt).lower().endswith(".zip"):
        shutil.unpack_archive(projekt, arbeit)
    else:
        archiv = Path(arbeit) / "projekt.tar"
        subprocess.run(["git", "archive", "--format=tar", "-o", str(archiv), "HEAD"], cwd=HIER.parent, check=True)
        shutil.unpack_archive(archiv, arbeit)
        archiv.unlink()


def benutzerordner():
    """Benutzerordner des Spiels (`user://` von Godot unter Windows bzw. Linux)"""
    if sys.platform == "win32":
        return Path(os.environ.get("APPDATA", Path.home())) / "Sternenschweif"
    return Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "Sternenschweif"


def schritt(nummer, gesamt, text):
    melde("SCHRITT", "%d/%d %s" % (nummer, gesamt, text))


def fassung_waehlen(ergebnisse, vorgabe=None):
    """Sprache aus {Sprache: (gefunden, fehlend, anders)}: die Vorgabe, sonst die Fassung, deren Programm gefunden
    wurde (beide: deutsch), sonst die mit den meisten gefundenen Dateien (gleich viele: deutsch)"""
    if vorgabe:
        return vorgabe
    mit_programm = [s for s, (gefunden, _f, _a) in ergebnisse.items() if any(z.endswith(".EXE") for z in gefunden)]
    if mit_programm:
        return "de" if "de" in mit_programm else mit_programm[0]
    return max(ergebnisse, key=lambda s: (len(ergebnisse[s][0]), s == "de"))


## Ordner der weiteren Fassung im Arbeitsordner (wie tools/quellen.weitere_fassungen sie sucht)
WEITERER_ORDNER = {"en": "gamedata_eng", "de": "gamedata_deu"}


def weiterer_pfad(ziel, sprache):
    """Ablageort einer Datei der weiteren Fassung: gamedata/… und CD/1/DATA/… in deren eigenen Spielordner (die
    vollständige STAR.DAT nach DATA/), alles andere (zweite CD, Abbilder) braucht sie nicht -> None"""
    ordner = WEITERER_ORDNER[sprache]
    if ziel.startswith("gamedata/"):
        return ordner + ziel[len("gamedata"):]
    if ziel.startswith("CD/1/DATA/"):
        return ordner + "/DATA/" + ziel[len("CD/1/DATA/"):]
    return None


def pipeline(arbeit, umgebung):
    """Die Pipeline im Arbeitsordner, ihre Ausgabe Zeile für Zeile weitergemeldet: jeder ihrer Schritte als
    `TEIL i/n Text` (Fortschrittsbalken des Bildschirms), alles andere als `LOG`; vollständig auch in
    `einrichtung_pipeline.log`. Liefert Exitcode und letzte nicht leere Zeile"""
    liste = subprocess.run([sys.executable, "tools/godot_export.py", "--liste"], cwd=arbeit, env=umgebung,
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
    gesamt = max(1, len([z for z in liste.stdout.splitlines() if z.strip()]))
    nummer = 0
    letzte = "?"
    with open(arbeit / "einrichtung_pipeline.log", "w", encoding="utf-8") as log:
        prozess = subprocess.Popen([sys.executable, "tools/godot_export.py"], cwd=arbeit, env=umgebung,
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                                   errors="replace")
        for zeile in prozess.stdout:
            log.write(zeile)
            zeile = zeile.rstrip()
            if not zeile.strip():
                continue
            letzte = zeile.strip()
            if zeile.startswith("== "):
                nummer += 1
                melde("TEIL", "%d/%d %s" % (min(nummer, gesamt), gesamt, zeile[3:].split(": ", 1)[-1]))
            else:
                melde("LOG", zeile.strip())
        return prozess.wait(), letzte


def helden_melden(liste, gefunden):
    """Woher die vorgefertigten Helden kommen, für das Protokoll"""
    for e in liste:
        name = e["ziel"].rsplit("/", 1)[-1]
        if not name.upper().endswith((".CHR", ".GAM")):
            continue
        q = gefunden.get(e["ziel"])
        if q is None:
            lage = "nicht unverändert gefunden (nicht in jeder Ausgabe, die GOG-Ausgabe hat keine .CHR)"
        elif q.pfad is not None:
            lage = "gefunden: %s" % q.pfad
        else:
            lage = "gefunden im CD-Abbild"
        melde("LOG", "Helden, %s: %s" % (name, lage))


def helden_ergebnis(arbeit):
    ordner = arbeit / "godot" / "assets" / "nlt" / "characters" / "pre-made"
    for unter, endung in (("heroes", ".tres"), ("d2c", ".d2c")):
        namen = sorted(p.stem for p in (ordner / unter).glob("*" + endung))
        melde("LOG", "Helden erzeugt, %s: %d (%s)" % (endung, len(namen), ", ".join(namen)))


def umgebung_melde(a):
    """Angaben zum Rechner für Fehlermeldungen (nur ins Protokoll beim Spieler, nichts wird verschickt)"""
    version = "?"
    try:
        with zipfile.ZipFile(BASIS / "projekt.zip") as z:
            m = re.search(r'config/version="([^"]+)"', z.read("godot/project.godot").decode("utf-8"))
            version = m.group(1) if m else "?"
    except (OSError, KeyError, zipfile.BadZipFile):
        pass
    melde("LOG", "Version %s, %s, Python %s" % (version, platform.platform(), platform.python_version()))
    for name, ordner in (("Arbeitsordner", Path(a.arbeit) if a.arbeit else Path(tempfile.gettempdir())),
                         ("Benutzerordner", benutzerordner())):
        while not ordner.exists() and ordner != ordner.parent:
            ordner = ordner.parent
        melde("LOG", "%s: %s, %.1f GB frei" % (name, ordner, shutil.disk_usage(ordner).free / 1e9))
    melde("LOG", "Godot: %s" % (a.godot or "Standard"))
    programme = [(n, shutil.which(n)) for n in ("git", "ffmpeg", "python")]
    if (BASIS / "ffmpeg" / "ffmpeg.exe").exists():
        programme[1] = ("ffmpeg", "mitgeliefert")
    melde("LOG", "Programme: " + ", ".join("%s %s" % (n, p or "nicht installiert") for n, p in programme))


def einrichten(a):
    gesamt = 5
    if AUSGELIEFERT:
        try:
            umgebung_melde(a)
        except Exception as f:   # nur Zusatzangaben, die Einrichtung läuft ohne sie weiter
            melde("LOG", "Angaben zum Rechner: %s" % f)
    schritt(1, gesamt, "Originaldaten suchen und prüfen")
    listen = {s: json.loads(pfad.read_text(encoding="utf-8"))["dateien"]
              for s, pfad in LISTEN.items() if pfad.exists() and a.sprache in (None, s)}
    ergebnisse = {s: suchen(a.ordner, liste) for s, liste in listen.items()}
    sprache = fassung_waehlen(ergebnisse, a.sprache)
    melde("FASSUNG", "%s %s" % (sprache, TITEL[sprache]))
    gefunden, fehlend, anders = ergebnisse[sprache]
    for ziel in fehlend:
        melde("FEHLT", ziel)
    for ziel in anders:
        melde("ANDERS", ziel)
    helden_melden(listen[sprache], gefunden)
    if fehlend or anders:
        melde("FEHLER", "Originaldaten unvollständig: %d fehlen, %d in einer anderen Fassung" % (len(fehlend), len(anders)))
        return 2
    if a.nur_pruefen:
        melde("FERTIG", "alle %d Dateien gefunden" % len(gefunden))
        return 0
    if sprache not in PIPELINE_FERTIG:
        melde("FEHLER", "Die Pipeline verarbeitet die Fassung „%s“ noch nicht (LOKALISIERUNG.md 5a)" % TITEL[sprache])
        return 1
    arbeit = Path(a.arbeit) if a.arbeit else Path(tempfile.mkdtemp(prefix="sternenschweif_einrichtung_"))
    arbeit.mkdir(parents=True, exist_ok=True)
    try:
        schritt(2, gesamt, "Projekt und Originaldaten in den Arbeitsordner")
        projekt_kopieren(arbeit, a.projekt)
        nur_quelle = {e["ziel"] for e in listen[sprache] if e.get("optional") and "abbild" in e}
        for ziel, quelle in gefunden.items():
            if ziel not in nur_quelle:
                melde("LOG", "kopiert: %s" % ziel)
                quelle.ablegen(arbeit / ziel)
        # die andere Fassung, wenn sie ebenfalls vollständig da ist: ihre Originaltexte zeigt das Spiel dann zur
        # Sprache der Oberfläche (quellen.weitere_fassungen, LOKALISIERUNG.md 5j)
        for andere, (gefunden2, fehlend2, anders2) in ergebnisse.items():
            if andere == sprache or fehlend2 or anders2:
                continue
            melde("WEITERE", "%s %s" % (andere, TITEL[andere]))
            nur_quelle2 = {e["ziel"] for e in listen[andere] if e.get("optional") and "abbild" in e}
            # die vollständigen Container der CD zuletzt: sie ersetzen die der Installation (quellen.py)
            for ziel, quelle in sorted(gefunden2.items(), key=lambda z: z[0].startswith("CD/")):
                pfad = weiterer_pfad(ziel, andere)
                if ziel not in nur_quelle2 and pfad:
                    quelle.ablegen(arbeit / pfad)
        schritt(3, gesamt, "Pipeline (einige Minuten)")
        umgebung = dict(os.environ)
        if a.godot:
            umgebung["GODOT"] = a.godot
        if (BASIS / "ffmpeg").is_dir():   # mitgeliefertes ffmpeg vor dem des Systems
            umgebung["PATH"] = str(BASIS / "ffmpeg") + os.pathsep + umgebung.get("PATH", "")
        code, letzte = pipeline(arbeit, umgebung)
        if code != 0:
            melde("FEHLER", "Pipeline: %s" % letzte)
            return 1
        helden_ergebnis(arbeit)
        schritt(4, gesamt, "Paket nlt.pck bauen")
        ziel = Path(a.ziel).resolve() if a.ziel else benutzerordner() / "nlt.pck"
        ziel.parent.mkdir(parents=True, exist_ok=True)
        godot = a.godot or umgebung.get("GODOT") or _godot_standard()
        r = subprocess.run([godot, "--headless", "--path", str(arbeit / "godot"), "res://tools/BuildNltPack.tscn",
                            "--", "--out=" + str(ziel)], capture_output=True, text=True, encoding="utf-8",
                           errors="replace")
        for zeile in (r.stdout + r.stderr).splitlines():
            if "Dateien," in zeile:
                melde("LOG", zeile.strip())
        if r.returncode != 0 or not ziel.exists():
            for zeile in [z for z in (r.stdout + r.stderr).splitlines() if z.strip()][-20:]:
                melde("LOG", zeile.strip())
            melde("FEHLER", "nlt.pck: Exitcode %d" % r.returncode)
            return 1
        schritt(5, gesamt, "Aufräumen")
        melde("FERTIG", str(ziel))
        return 0
    finally:
        if not a.behalten and not a.arbeit:
            shutil.rmtree(arbeit, ignore_errors=True)


def _godot_standard():
    sys.path.insert(0, str(HIER))
    from godot_export import GODOT
    return GODOT


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    # Als EXE (PyInstaller) auch der Python-Ersatz für die Werkzeuge der Pipeline: `einrichtung.exe skript.py …`
    if len(sys.argv) > 1 and sys.argv[1].endswith(".py") and Path(sys.argv[1]).is_file():
        skript = sys.argv[1]
        sys.argv = sys.argv[1:]
        sys.path.insert(0, str(Path(skript).resolve().parent))
        runpy.run_path(skript, run_name="__main__")
        return 0
    sys.path.insert(0, str(HIER))
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ordner", nargs="*", help="Ordner bzw. Laufwerke: installiertes Spiel, CD-Abbilder, eingelegte CD")
    ap.add_argument("--rippen", metavar="LAUFWERK", help="Audiospuren und Daten einer eingelegten CD als BIN/CUE lesen "
                    "(`cd_laufwerk.py`), Ausgabe nach --ziel (Ordner)")
    ap.add_argument("--ziel", help="Pfad von nlt.pck (Standard: Benutzerordner des Spiels)")
    ap.add_argument("--arbeit", help="Arbeitsordner (bleibt stehen); Standard: ein temporärer Ordner")
    ap.add_argument("--projekt", help="Kopie des Projekts (Ordner oder ZIP); Standard: git archive dieses Repositorys")
    ap.add_argument("--godot", help="Godot-Editor (Konsolenfassung); Standard: Umgebungsvariable GODOT bzw. CLAUDE.md")
    ap.add_argument("--behalten", action="store_true", help="temporären Arbeitsordner nicht löschen")
    ap.add_argument("--nur-pruefen", action="store_true", help="nur suchen und prüfen")
    ap.add_argument("--protokoll", help="die Zeilen zusätzlich in diese Datei (der Bildschirm des Spiels liest sie)")
    ap.add_argument("--sprache", choices=sorted(LISTEN), help="Fassung vorgeben (de, en) statt sie zu erkennen")
    ap.add_argument("--liste-schreiben", action="store_true",
                    help="tools/originaldaten.json und originaldaten_en.json aus unseren Daten (gamedata_eng/)")
    ap.add_argument("--gog", help="mit --liste-schreiben: GOG-Ordner, aus dem die OGG-Musik in die Liste kommt")
    a = ap.parse_args()
    global PROTOKOLL
    PROTOKOLL = a.protokoll
    if AUSGELIEFERT:
        a.projekt = a.projekt or str(BASIS / "projekt.zip")
        mitgeliefert = sorted((BASIS / "godot").glob("*_console.exe"))
        if not a.godot and mitgeliefert:
            a.godot = str(mitgeliefert[0])
    if a.liste_schreiben:
        liste_schreiben(a.gog)
        return 0
    if a.rippen:
        from cd_laufwerk import rippen
        return rippen(a.rippen, Path(a.ziel or "."), melde)
    if not a.ordner:
        ap.error("Ordner fehlt")
    try:
        return einrichten(a)
    except Exception as f:   # auch unerwartete Fehler gehören ins Protokoll, das der Spieler schicken kann
        for zeile in traceback.format_exc().splitlines():
            melde("LOG", zeile)
        melde("FEHLER", "%s: %s" % (type(f).__name__, f))
        return 1


if __name__ == "__main__":
    sys.exit(main())
