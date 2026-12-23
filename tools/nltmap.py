#!/usr/bin/env python3
"""
nltmap.py - Karten der Nordlandtrilogie: auswerten, exportieren, bearbeiten

Setzt ein entpacktes STAR.DAT (nlt.py unpack) und die Programmdatei des Originals (PROGRAMM) voraus.

    python nltmap.py tabelle out/STAR PROGRAMM -o KACHELTABELLEN.md
    python nltmap.py export  out/STAR PROGRAMM -o godot/ [--raw out/RAW]
    python nltmap.py zeige   out/STAR PROGRAMM KVIRASIM
    python nltmap.py setze   out/STAR/MAD/KVIRASIM.MAD 12,7 0x0B [--subloc 3]
    python nltmap.py automap out/STAR PROGRAMM -o godot/assets/nlt/automap

Kette: MAD-Feld -> Kachelbyte -> CYB[Kachel] -> Modell-ID + Eingangsrichtung
       -> Modelltabelle der Programmdatei -> *.3D -> Texturname -> RAW.DAT
"""

import argparse
import json
import os
import re
import shutil
import struct
import sys
from collections import Counter

import nlt
import nlt3d

ZELLE = 172          # Kantenlaenge einer Rasterzelle in Modelleinheiten

# Reihenfolge der Modelltabellen in der Programmdatei.
# Die Tabellen werden am Muster gefunden, nicht an festen Offsets; welche
# gefundene Tabelle zu welcher Karte gehoert, steht je Fassung in
# tools/programm_tabellen.json (englische Fassung: Staedte vor den Dungeons).
KARTEN = ["FINAL1", "FINAL2", "FINAL3", "NATURE", "BINGE1", "PHEXTEMP",
          "BLUT1", "BLUT2", "BLUT3", "BINGE2", "BINGE3", "BINGE4",
          "BINGE5", "BINGE6", "BINGE7", "KVIRASIM", "GASHOK", "TJOLMAR",
          "FINSTER", "LOWANGEN", "TIEFHUS"]

# Automap-Kachelsatz je Karte (steht nicht in den Datendateien)
AUTOMAP = {
    "KVIRASIM": "CITYPART.NVF", "GASHOK": "CITYPART.NVF",
    "TJOLMAR": "CITYPART.NVF", "LOWANGEN": "LOWANGEN.NVF",
    "TIEFHUS": "LOWANGEN.NVF", "FINSTER": "FINSTER.NVF",
    "NATURE": "NATURE.NVF", "PHEXTEMP": "PHEXTEMP.NVF",
    "BLUT1": "BLUT.NVF", "BLUT2": "BLUT.NVF", "BLUT3": "BLUT.NVF",
    "FINAL1": "FINAL1.NVF", "FINAL2": "FINAL2.NVF", "FINAL3": "FINAL3.NVF",
    "BINGE2": "BINGE2.NVF", "BINGE3": "BINGE3.NVF", "BINGE4": "BINGE4.NVF",
    "BINGE5": "BINGE5.NVF", "BINGE6A": "BINGE6.NVF", "BINGE6B": "BINGE6.NVF", "BINGE7": "BINGE7.NVF",
}

# Ebene 6 der Binge gibt es im Original zweimal (Dungeon 14 BINGE6A.MAD: Becken leer, Dungeon 15 BINGE6B.MAD:
# Becken voll mit Wasserkacheln und zwei Treppen ins Becken; das Wasserrad in Ebene 5 entscheidet, welche Karte die
# Treppe betritt), mit einer gemeinsamen CYB-/Modelltabelle und Automap (BINGE6). Exportiert werden beide als
# eigene Karten; in KARTEN (Reihenfolge der Modelltabellen, load_tables()) steht nur BINGE6.
GETEILTE_KARTEN = {"BINGE6": ["BINGE6A", "BINGE6B"]}
ZUSATZ_KARTEN = {teil: basis for basis, teile in GETEILTE_KARTEN.items() for teil in teile}

RICHTUNG = ["Nord", "Ost", "Sued", "West"]

# Der CYB-Modell-Index ist durchgehend um 1 zu niedrig: Feld (6,1) in
# Kvirasim z. B. steht laut CYB auf Modell-ID 14 (SHOP.3D), im laufenden
# Original (DOSBox, Nutzerabgleich mit Koordinate+Blickrichtung) steht dort
# aber PALISADE.3D (ID 15) - ebenso TAVERN.3D(5)->TEMPLE.3D(6) und
# WATER.3D(4)->TAVERN.3D(5) an weiteren, unabhaengig bestaetigten Stellen.
# Eine erste, auf Kvirasim beschraenkte Einzelkachel-Korrekturliste wurde
# verworfen, nachdem sich herausstellte, dass es kein paar verstreute
# Ausnahmen sind, sondern ein durchgehender Versatz. Modell-ID 0 ("leer",
# kein 3D-Modell) bleibt unverschoben.
#
# Ursache ungeklaert - moeglicher Kandidat: gamedata/PATCH_02.DAT enthaelt
# ein eigenes Installer-Archiv mit einem "STAR.RTP"-Eintrag (~374 Byte,
# vermutlich ein Binaer-Patch fuer STAR.DAT), den unsere Pipeline nie
# anwendet; das Archivformat ist aber noch nicht entschluesselt.
CYB_MODELL_ID_VERSATZ = 1

# Begehbarkeit nach der Regel des Originals (Fahrplan G5.2b, docs/formate/NLT_FORMATE_3D.md): ein Feld ist
# betretbar, wenn das Pruefquadrat um den Zielpunkt ganz auf den Bodenflaechen (Flag 0x80) seines Modells
# liegt (tools/begehbarkeit.py). Geschlossene Tueren sind damit gesperrt; offene Tueren und Geheimtueren
# (CYB-Byte 2 = 1, im Original das Objektbit 0x2000) macht tools/karten_godot.py begehbar.
_3D_PFAD = os.path.join(os.path.dirname(__file__), "..", "extracted", "STAR", "3D")


def ist_begehbar(modell_datei, root=None):
    """'FLOOR.3D' -> True/False nach den Bodenflaechen des Modells. '(leer)' -> True."""
    if modell_datei in ("(leer)", "?"):
        return True
    import begehbarkeit
    ergebnis = begehbarkeit.begehbar(modell_datei, root or _3D_PFAD)
    if ergebnis is None:
        raise FileNotFoundError("Modell %s fehlt unter %s - erst STAR.DAT entpacken" % (modell_datei, root or _3D_PFAD))
    return ergebnis


# ---------------------------------------------------------------------------
# Modelltabellen aus der Programmdatei
# ---------------------------------------------------------------------------

def find_tables(exe, names, minlen=8):
    """Saetze zu 3 Byte: u16 Containerindex, u8 laufende Nummer.
    0xFF beendet eine Tabelle. Saetze mit ungueltigem Index sind
    Fuellsaetze und werden uebersprungen."""
    out = []
    p = 0
    n = len(exe)
    while p < n - 24:
        if exe[p + 2] == 0 and struct.unpack_from("<H", exe, p)[0] < len(names):
            k = 0
            while (p + 3 * k + 2 < n and exe[p + 3 * k + 2] == k
                   and struct.unpack_from("<H", exe, p + 3 * k)[0] < len(names)):
                k += 1
            if k >= minlen:
                tbl, i = [], 0
                while p + 3 * i + 2 < n and i < 200:
                    idx = struct.unpack_from("<H", exe, p + 3 * i)[0]
                    b = exe[p + 3 * i + 2]
                    i += 1
                    if idx >= len(names):
                        continue
                    tbl.append(names[idx])
                    if b == 0xFF:
                        break
                if sum(1 for t in tbl if t.upper().endswith(".3D")) >= len(tbl) - 2:
                    out.append((p, tbl))
                    p += 3 * i
                    continue
        p += 1
    return out


def load_tables(exe_path, dat_path):
    names = [r[0] for r in nlt.read_container(dat_path)]
    exe = open(exe_path, "rb").read()
    found = find_tables(exe, names)
    if len(found) != len(KARTEN):
        print("Warnung: %d Tabellen gefunden, %d erwartet"
              % (len(found), len(KARTEN)), file=sys.stderr)
    import quellen
    plaetze = quellen.modelltabellen_plaetze(exe_path)
    return {k: {"offset": found[i][0], "modelle": found[i][1]}
            for k, i in zip(KARTEN, plaetze) if i < len(found)}


# ---------------------------------------------------------------------------
# Karten lesen
# ---------------------------------------------------------------------------

def read_mad(path):
    d = open(path, "rb").read()
    w, h = struct.unpack_from("<HH", d, 0)
    if 4 + 2 * w * h != len(d):
        raise ValueError("%s: %dx%d passt nicht zu %d Byte" % (path, w, h, len(d)))
    tiles = [d[4 + 2 * i] for i in range(w * h)]
    subs = [d[5 + 2 * i] for i in range(w * h)]
    return w, h, tiles, subs


def read_cyb(path):
    d = open(path, "rb").read()
    return [(d[3 * i], d[3 * i + 1] & 3, d[3 * i + 1] >> 2, d[3 * i + 2])
            for i in range(len(d) // 3)]


def read_inf(path):
    from nltext import decode
    d = open(path, "rb").read()
    out = []
    for i in range(len(d) // 256):
        r = d[i * 256:(i + 1) * 256]
        x, y = struct.unpack_from("<hh", r, 0)
        if x == -1 and y == -1:
            continue
        out.append({"x": x, "y": y, "text": decode(r[4:].split(b"\0")[0])})
    return out


TUERTABELLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "daten", "dungeons.json")


def offene_tuerkacheln(name):
    """Kacheln, die das Tuersystem beim Oeffnen setzt (Tuertabelle der Dungeons). Ein solcher CYB-Eintrag kann
    leer sein (rohe Modell-ID 0 = erstes Modell, z. B. BINGE7 0x35 = Boden hinter der Doppeltuer) und wuerde
    sonst nicht exportiert."""
    if not os.path.exists(TUERTABELLE):
        return set()
    daten = json.load(open(TUERTABELLE, encoding="utf-8"))
    ebenen = daten["binge"]["ebenen"] + daten["blutzinnen"] + daten["tempel_des_namenlosen"]
    return {int(str(t["kachel_offen"]), 0) for e in ebenen if e.get("karte") == name for t in e.get("tueren") or []}


def karte(root, tables, name, alle_kacheln=False):
    """Alles zu einer Karte einsammeln.

    alle_kacheln=True liefert nicht nur die auf der Karte platzierten
    Kachelindizes, sondern jeden belegten CYB-Eintrag (rohe Modell-ID != 0).
    Das braucht der Godot-Export: wer im Karteneditor eine Kachel setzt,
    die das Original an dieser Stelle nie benutzt hat (z. B. den Schmied in
    einer Drehung, die nur eine andere Stadt platziert), soll dafuer
    trotzdem das richtige 3D-Modell bekommen.
    """
    basis = ZUSATZ_KARTEN.get(name, name)  # siehe ZUSATZ_KARTEN-Kommentar
    mad = os.path.join(root, "MAD", name + ".MAD")
    cyb = os.path.join(root, "CYB", basis + ".CYB")
    inf = os.path.join(root, "INF", basis + ".INF")
    if not (os.path.exists(mad) and os.path.exists(cyb)):
        return None
    w, h, tiles, subs = read_mad(mad)
    cybtab = read_cyb(cyb)
    modelle = tables[basis]["modelle"]
    platziert = set(tiles)
    benutzt = sorted(platziert | {i for i, e in enumerate(cybtab) if e[0]} | offene_tuerkacheln(name)) \
        if alle_kacheln else sorted(platziert)
    kacheln = {}
    p3d = os.path.join(root, "3D")
    for t in benutzt:
        mid, ri, rest, b2 = cybtab[t]
        if mid + CYB_MODELL_ID_VERSATZ < len(modelle):
            mid = mid + CYB_MODELL_ID_VERSATZ
        datei = modelle[mid] if mid < len(modelle) else "?"
        if mid == 0:
            datei = "(leer)"      # Platz 0 ist immer ein Platzhalter
        kacheln[t] = {"modell_id": mid, "modell": datei,
                      "richtung": ri, "richtung_name": RICHTUNG[ri],
                      "cyb_rest": rest, "offen": b2 == 1, "begehbar": ist_begehbar(datei),
                      "hat_boden": mid != 0 and modell_hat_boden(p3d, datei),
                      "felder": tiles.count(t) if t in platziert else 0}
    return {"name": name, "breite": w, "hoehe": h, "zellgroesse": ZELLE,
            "automap_nvf": AUTOMAP.get(name), "mad_datei": os.path.basename(mad),
            "modelltabelle": modelle, "kacheln": kacheln,
            "kachel_je_feld": tiles, "subloc_je_feld": subs,
            "beschriftungen": read_inf(inf) if os.path.exists(inf) else []}


def texturen_von(pfad3d, datei):
    p = os.path.join(pfad3d, datei)
    if not os.path.exists(p):
        return []
    m, _ = nlt3d.load(p)
    if m is None:
        return []
    out = []
    for f in m["faces"]:
        if "textur" in f and f["textur"] not in out:
            out.append(f["textur"])
    return out


_HAT_BODEN_CACHE = {}


def modell_hat_boden(pfad3d, datei):
    """Gecachtes nlt3d.hat_bodenflaeche() - dasselbe Modell wird pro Karte
    oft an vielen Kacheln wiederverwendet."""
    if datei not in _HAT_BODEN_CACHE:
        p = os.path.join(pfad3d, datei)
        wert = False
        if os.path.exists(p):
            m, _ = nlt3d.load(p)
            if m is not None:
                wert = nlt3d.hat_bodenflaeche(m)
        _HAT_BODEN_CACHE[datei] = wert
    return _HAT_BODEN_CACHE[datei]


# ---------------------------------------------------------------------------
# Automap-Zuordnung (Meilenstein 2)
# ---------------------------------------------------------------------------
#
# Der Kachelindex adressiert gleichzeitig den Automap-Frame (Bildindex in
# der Kachel-NVF, z. B. CITYPART.NVF) UND den CYB-Eintrag (3D-Modell +
# Eingangsrichtung) - siehe MAD_BEARBEITEN.md Abschnitt 1. Wir muessen die
# Bedeutung eines Automap-Frames also nicht anderswo herzuleiten: sie steht bereits implizit in den Daten, die karte() ohnehin
# berechnet. Einzige Fallstricke: mehrere Karten koennen sich dieselbe NVF
# teilen (z. B. CITYPART.NVF fuer Kvirasim/Gashok/Tjolmar) und sich dabei
# widersprechen (selten - meist austauschbare generische Gebaeudeformen wie
# STONEH1/STONEH2/STONEH4), und manche Frames werden auf keiner Karte
# benutzt (unbekannt, keine Daten vorhanden).

def _nvf_zu_karten() -> dict:
    out = {}
    for kartenname, nvf in AUTOMAP.items():
        out.setdefault(nvf, []).append(kartenname)
    return out


# Vier Datenquellen, absteigend nach Verlaesslichkeit. Die ersten beiden
# sind der eigentliche Fund: die CYB-Tabelle hat immer 256 Eintraege, aber
# eine Karte benutzt nur einen Bruchteil davon als Kachelbyte. Die uebrigen
# Eintraege sind trotzdem gepflegte Daten - dort stehen u. a. die
# Rotationsbloecke, die auf keiner vorhandenen Karte platziert wurden
# (Beispiel CITYPART.NVF 207-210: Tjolmars CYB kennt SMITH.3D in allen vier
# Drehungen, platziert aber nur zwei davon). Ein CYB-Eintrag mit roher
# Modell-ID 0 ist dagegen ein echter Leerplatz.
QUELLE_KARTE = "karte"      # Kachel steht auf mindestens einer Karte
QUELLE_CYB = "cyb"          # CYB-Eintrag vorhanden, aber nirgends platziert
QUELLE_DBG = "dbg"          # nur in der Debug-Variante der CYB belegt
QUELLE_BILD = "bild"        # bildgleicher Frame in einer anderen NVF
QUELLE_FREI = "frei"        # in keiner Quelle belegt

RICHTUNG_KURZ = ["N", "E", "S", "W"]


def _cyb_tabelle(root, basis, endung):
    p = os.path.join(root, endung.upper(), basis + "." + endung.upper())
    return read_cyb(p) if os.path.exists(p) else None


def automap_eintraege(nvf, kartenliste, tables, root, bild_index=None):
    """{Frame-Index -> {"modelle": [...], "richtungen": [...], "quelle": str}}

    Wertet fuer eine Automap-NVF alle Karten aus, die sie benutzen - und
    zwar nicht nur die tatsaechlich platzierten Kacheln, sondern die
    kompletten CYB- und DBG-Tabellen (siehe QUELLE_*-Kommentar). Optional
    ergaenzt `bild_index` ({(NVF, Index) -> Bild-Hash}, siehe
    `bild_hash_index()`) Frames, die pixelgleich zu einem belegten Frame
    einer anderen NVF sind.
    """
    gefunden = {}   # idx -> {quelle: {(modell, richtung) -> set(Karten)}}

    def merke(idx, quelle, modell, ri, herkunft):
        gefunden.setdefault(idx, {}).setdefault(quelle, {}) \
                .setdefault((modell, ri), set()).add(herkunft)

    for kartenname in kartenliste:
        d = karte(root, tables, kartenname)
        if d is None:
            continue
        # 1) Tatsaechlich platzierte Kacheln - beste Quelle. karte() hat den
        #    Modell-ID-Versatz schon angewandt; rohe ID 0 ist hier voellig
        #    normal (das sind die Bodenkacheln, die nach dem Versatz auf
        #    FLOOR.3D zeigen und den Grossteil jeder Stadtkarte ausmachen).
        for t, k in d["kacheln"].items():
            merke(t, QUELLE_KARTE, k["modell"], k["richtung"], kartenname)
        # 2) Uebrige Tabelleneintraege. Hier zaehlt rohe ID 0 dagegen als
        #    nie belegter Platz: kein Karten-Autor hat diesem Index je etwas
        #    zugewiesen, der Standardwert der Tabellenzeile ist stehen
        #    geblieben.
        basis = ZUSATZ_KARTEN.get(kartenname, kartenname)
        modelle = tables[basis]["modelle"]
        for endung, quelle_slot in (("cyb", QUELLE_CYB), ("dbg", QUELLE_DBG)):
            tab = _cyb_tabelle(root, basis, endung)
            if tab is None:
                continue
            for idx, (mid, ri, rest, b2) in enumerate(tab):
                if mid == 0 or idx in d["kacheln"]:
                    continue
                mid2 = mid + CYB_MODELL_ID_VERSATZ
                if mid2 < len(modelle):
                    merke(idx, quelle_slot, modelle[mid2], ri, kartenname)

    # Bildgleichheit erst dort, wo gar nichts gefunden wurde
    if bild_index:
        for (nvf_i, idx), verwandte in bild_index.items():
            if nvf_i != nvf or idx in gefunden:
                continue
            for quelle_nvf, quelle_idx, modell, ri in verwandte:
                merke(idx, QUELLE_BILD, modell, ri,
                      "%s/%03d" % (os.path.splitext(quelle_nvf)[0], quelle_idx))

    aus = {}
    for idx, je_quelle in gefunden.items():
        # beste verfuegbare Quelle gewinnt, schwaechere nur als Ergaenzung
        for quelle in (QUELLE_KARTE, QUELLE_CYB, QUELLE_DBG, QUELLE_BILD):
            if quelle in je_quelle:
                paare = je_quelle[quelle]
                break
        # Modell und Richtung unabhaengig voneinander zusammenfassen, und
        # nur beim jeweils strittigen Feld dazuschreiben, welche Karte was
        # sagt - genau die Information, die zum Aufloesen von Hand noetig
        # ist, ohne die eindeutigen Zeilen aufzublaehen.
        def zusammenfassen(schluessel):
            gruppen = {}
            for (m, r), karten in paare.items():
                gruppen.setdefault(schluessel(m, r), set()).update(karten)
            if len(gruppen) == 1:
                return list(gruppen), False
            return ["%s (%s)" % (w, ",".join(sorted(k)))
                    for w, k in sorted(gruppen.items())], True

        modelle, strittig = zusammenfassen(lambda m, r: m)
        richtungen, _ = zusammenfassen(lambda m, r: RICHTUNG_KURZ[r])
        aus[idx] = {"modelle": modelle, "richtungen": richtungen,
                    "quelle": quelle, "strittig": strittig,
                    # rohe (Modell, Richtungsindex)-Paare ohne Herkunfts-
                    # zusatz, fuer bild_hash_index()
                    "paare": sorted(paare)}
    return aus


def bild_hash_index(root, tables, nvf_karten):
    """{(NVF, Frame-Index) -> [(Quell-NVF, Index, Modell, Richtung), ...]}
    fuer pixelgleiche Frames in *anderen* NVFs, die dort belegt sind.

    Identisches Bild = identische Bedeutung: mehrere Kachelsaetze teilen
    sich denselben Grafik-Grundstock (z. B. CITYPART.NVF und LOWANGEN.NVF),
    und was in der einen NVF unbelegt ist, kann in der anderen einen
    CYB-Eintrag haben. Braucht Pillow; ohne Pillow wird der Schritt
    uebersprungen (Rueckgabe {}).
    """
    try:
        from PIL import Image
    except ImportError:
        print("Hinweis: Pillow fehlt - Bildabgleich uebersprungen",
              file=sys.stderr)
        return {}
    import hashlib
    hash_zu_frames = {}
    for nvf in nvf_karten:
        p = os.path.join(root, "NVF", nvf)
        if not os.path.isdir(p):
            continue
        for fn in sorted(os.listdir(p)):
            stem = os.path.splitext(fn)[0]
            if not fn.lower().endswith(".png") or not stem.isdigit():
                continue
            h = hashlib.md5(Image.open(os.path.join(p, fn))
                            .convert("RGB").tobytes()).hexdigest()
            hash_zu_frames.setdefault(h, []).append((nvf, int(stem)))
    # Belegung je NVF einmal bestimmen (ohne Bildabgleich, sonst Rekursion)
    belegt = {nvf: automap_eintraege(nvf, kl, tables, root)
              for nvf, kl in nvf_karten.items()}
    aus = {}
    for frames in hash_zu_frames.values():
        if len(frames) < 2:
            continue
        for nvf, idx in frames:
            if idx in belegt.get(nvf, {}):
                continue     # hat schon eigene Daten
            quellen = []
            for nvf2, idx2 in frames:
                e = belegt.get(nvf2, {}).get(idx2) if nvf2 != nvf else None
                if e:
                    for m, r in e["paare"]:
                        quellen.append((nvf2, idx2, m, r))
            if quellen:
                aus[(nvf, idx)] = quellen
    return aus


# CYB liefert pro Kachel nur Modell + 4 Rotationsstufen. Das reicht nicht
# immer: mehrere Frames einer NVF koennen denselben CYB-Namen bekommen,
# obwohl sie im Bild unterschiedliche Formen zeigen (z. B. Zaun-/Palisaden-
# Icons: gerade, Ecke, Sackgasse, T-Kreuzung, ... - bestaetigt an
# CITYPART.NVF Frames 222-227, alle "PALISADE_NORD", visuell 6 verschiedene
# Formen), und manche Frames bleiben ganz ohne (UNBEKANNT, keine Karte
# benutzt diesen Kachelindex) oder mit widerspruechlichem (MEHRDEUTIG) Namen.
# Automatisch aus den Pixeln zu erkennen waere fehleranfaellig; stattdessen
# landet der komplette, aus CYB abgeleitete Name jedes einzelnen Frames in
# FORMEN_DATEI und ist dort von Hand ueberschreibbar - fuer Dopplungen,
# MEHRDEUTIG/UNBEKANNT, oder auch einfach falsch erkannte Einzelfaelle.
FORMEN_DATEI = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                            "automap_formen.json")


def lade_formen(pfad=FORMEN_DATEI):
    """{NVF-Dateiname -> {Frameindex (str, 3-stellig) -> Eintrag}}.

    Eintrag ist {"name", "modell", "rotation", "quelle"}; eine aeltere
    Fassung der Datei hatte statt dessen nur den Namen als String stehen -
    den nimmt _formen_eintrag() beim naechsten Lauf entgegen."""
    if not os.path.exists(pfad):
        return {}
    with open(pfad, encoding="utf-8") as f:
        d = json.load(f)
    d.pop("_hinweis", None)
    return d


_FORMEN_HINWEIS = (
    "Vollstaendige Liste aller Automap-Frames, eine Zeile je Frame. "
    "Nur 'name' ist zum Bearbeiten da und bestimmt den Dateinamen "
    "('<Index>_<name>.png'); 'modell', 'rotation' und 'quelle' werden bei "
    "jedem Lauf von 'nltmap.py automap' aus den Originaldaten neu "
    "geschrieben und dienen als Entscheidungsgrundlage. "
    "modell/rotation: mehrere Werte mit ' | ' getrennt (verschiedene Karten "
    "belegen denselben Frame unterschiedlich), '-' = keinem 3D-Modell "
    "zugeordnet. quelle: 'karte' = Kachel ist auf einer Karte platziert "
    "(sicherste Quelle); 'cyb' = CYB-Eintrag vorhanden, aber auf keiner "
    "vorhandenen Karte platziert (z. B. Rotationen, die nur eine andere "
    "Stadt kennt - verlaesslich, aber ungeprueft); 'dbg' = nur in der "
    "Debug-Variante der CYB belegt; 'bild' = Frame ist pixelgleich zu einem "
    "belegten Frame einer anderen NVF, Bedeutung von dort uebernommen "
    "(Vermutung); 'frei' = in keiner Quelle belegt, Name frei waehlbar - "
    "fuer eigene Karten trotzdem sinnvoll zu benennen. "
    "Von Hand gesetzte Namen ueberleben jeden weiteren Lauf; nur die "
    "Platzhalter UNBEKANNT/MEHRDEUTIG werden ersetzt, sobald die Pipeline "
    "einen echten Namen ableiten kann. Rotationen: N/E/S/W = Richtung des "
    "Eingangs laut CYB. Achtung: bei rundum symmetrischen Modellen (z. B. "
    "PALISADE.3D, Wand auf allen vier Kachelseiten) ist die Rotation "
    "bedeutungslos und steht immer auf N - die Form (gerade/Ecke) steckt "
    "dort allein im Frame-Index, siehe PROJEKTSTAND.md.")


def speichere_formen(daten, pfad=FORMEN_DATEI):
    """Schreibt die Formen-Datei mit genau einer Zeile je Frame (bewusst
    nicht json.dump(indent=...), das wuerde jedes Feld einzeln umbrechen
    und die Datei unbrauchbar zum Durchsehen machen)."""
    teile = [' "_hinweis": %s' % json.dumps(_FORMEN_HINWEIS, ensure_ascii=False)]
    for nvf in sorted(daten):
        if not daten[nvf]:
            continue
        zeilen = ['  %s: %s' % (json.dumps(idx), json.dumps(daten[nvf][idx],
                                                            ensure_ascii=False))
                  for idx in sorted(daten[nvf])]
        teile.append(' %s: {\n%s\n }' % (json.dumps(nvf), ",\n".join(zeilen)))
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join(teile) + "\n}\n")


def _formen_eintrag(alt, auto_name, modelle, richtungen, quelle):
    """Baut den Eintrag eines Frames: uebernimmt einen von Hand gesetzten
    Namen, schreibt die Infofelder aber immer neu."""
    name = auto_name
    if isinstance(alt, str):                 # altes Format: nur der Name
        name = _richtung_kuerzen(alt)
    elif isinstance(alt, dict) and alt.get("name"):
        name = _richtung_kuerzen(alt["name"])
    if name in ("UNBEKANNT", "MEHRDEUTIG") and \
            auto_name not in ("UNBEKANNT", "MEHRDEUTIG"):
        name = auto_name                     # Platzhalter -> echter Name
    return {"name": name,
            "modell": " | ".join(modelle) if modelle else "-",
            "rotation": " | ".join(richtungen) if richtungen else "-",
            "quelle": quelle}


_RICHTUNG_LANG_KURZ = {"NORD": "N", "OST": "E", "SUED": "S", "WEST": "W"}


def _richtung_kuerzen(name):
    """NORD/OST/SUED/WEST am Namensende auf N/E/S/W umstellen (einmalige
    Migration des alten Schemas; von Hand vergebene Namen wie
    'GRASS_DIRT_NW' bleiben unberuehrt)."""
    for lang, kurz in _RICHTUNG_LANG_KURZ.items():
        if name.endswith("_" + lang):
            return name[:-len(lang)] + kurz
    return name


def _name_bereinigen(s):
    """Macht einen (evtl. von Hand eingetragenen) Namen dateinamensicher:
    Grossbuchstaben, nur A-Z/0-9/_, keine doppelten/rand-staendigen '_'."""
    s = re.sub(r"[^A-Za-z0-9]+", "_", s.strip().upper())
    return s.strip("_") or "UNBENANNT"


# ---------------------------------------------------------------------------
# Kommandos
# ---------------------------------------------------------------------------

def alle_karten(root, tables, alle_kacheln=False):
    for basis in KARTEN:
        for k in GETEILTE_KARTEN.get(basis, [basis]):
            d = karte(root, tables, k, alle_kacheln)
            if d:
                yield d


def cmd_tabelle(a):
    tables = load_tables(a.exe, a.dat or os.path.join(a.root, "..", "STAR.DAT"))
    p3d = os.path.join(a.root, "3D")
    L = ["# Kacheltabellen der Nordlandtrilogie", "",
         "Erzeugt mit `nltmap.py tabelle`. Je Karte: welcher **Kachelindex** im",
         "MAD auf welches 3D-Modell und welche Texturen fuehrt.", "",
         "Kette: `MAD-Feld -> Kachelbyte -> CYB[Kachel] -> Modell-ID +",
         "Eingangsrichtung -> Modelltabelle -> *.3D -> Textur`",
         ""]
    for d in alle_karten(a.root, tables):
        L.append("## %s  (%d x %d Felder, Automap %s)"
                 % (d["name"], d["breite"], d["hoehe"], d["automap_nvf"] or "?"))
        L.append("")
        L.append("| Kachel | Modell-ID | 3D-Modell | Eingang | Begehbar | Bodenfläche | Felder | Texturen |")
        L.append("|---|---|---|---|---|---|---|---|")
        for t in sorted(d["kacheln"]):
            k = d["kacheln"][t]
            tex = texturen_von(p3d, k["modell"])
            L.append("| `0x%02X` (%3d) | %d | %s | %s | %s | %s | %d | %s |"
                     % (t, t, k["modell_id"], k["modell"], k["richtung_name"],
                        "ja" if k["begehbar"] else "nein",
                        "ja" if k["hat_boden"] else "nein",
                        k["felder"], ", ".join(tex) or "—"))
        L.append("")
        frei = [i for i in range(256) if i not in d["kacheln"]]
        L.append("Unbenutzte Kachelindizes dieser Karte: %d "
                 "(davon mit CYB-Eintrag belegbar, siehe MAD_BEARBEITEN.md)"
                 % len(frei))
        L.append("")
    open(a.out, "w", encoding="utf-8").write("\n".join(L))
    print("%s geschrieben" % a.out)


def cmd_zeige(a):
    tables = load_tables(a.exe, a.dat or os.path.join(a.root, "..", "STAR.DAT"))
    d = karte(a.root, tables, a.karte.upper())
    if not d:
        print("Karte nicht gefunden"); return
    print("%s  %d x %d, Automap %s" % (d["name"], d["breite"], d["hoehe"],
                                       d["automap_nvf"]))
    print("\nKachel  ModellID  Modell            Eingang  Felder")
    for t in sorted(d["kacheln"]):
        k = d["kacheln"][t]
        print("  0x%02X      %2d     %-16s  %-5s    %d"
              % (t, k["modell_id"], k["modell"], k["richtung_name"], k["felder"]))
    sym = {}
    for t, k in d["kacheln"].items():
        n = k["modell"]
        sym[t] = " " if n.startswith("DUMMY") else n[0].lower() if "FLOOR" in n \
            or "GRASS" in n else n[0]
    print()
    for y in range(d["hoehe"]):
        row = "".join(sym.get(d["kachel_je_feld"][y * d["breite"] + x], "?")
                      for x in range(d["breite"]))
        print("  |%s|" % row)


def lade_farbpalette(dat_pfad, name="TOWNPAL.AIF"):
    """Szenenpalette aus STAR.DAT (Standard TOWNPAL.AIF) fuer
    nlt3d.to_obj()s einfarbige Flaechen - empirisch bestaetigter Kandidat
    fuer PROJEKTSTAND.md Punkt 3, siehe nlt3d.to_obj()-Docstring. Unbelegte
    Slots werden zu (128,128,128), damit to_obj() nicht faelschlich auf
    "kein Eintrag" (= Ersatzgrau 0.8) schliesst."""
    try:
        recs = nlt.read_container(dat_pfad)
    except (OSError, ValueError):
        return []
    for n, present, blob in recs:
        if present and n.upper() == name.upper():
            return [c if c else (128, 128, 128) for c in nlt.parse_aif(blob)["palette"]]
    return []


def cmd_export(a):
    tables = load_tables(a.exe, a.dat or os.path.join(a.root, "..", "STAR.DAT"))
    palette = lade_farbpalette(a.dat or os.path.join(a.root, "..", "STAR.DAT"))
    p3d = os.path.join(a.root, "3D")
    os.makedirs(os.path.join(a.out, "karten"), exist_ok=True)
    os.makedirs(os.path.join(a.out, "modelle"), exist_ok=True)
    gebraucht, texturen = set(), set()
    # alle_kacheln=True: auch Kachelindizes exportieren, die das Original
    # auf dieser Karte nicht platziert - sonst fehlt im Karteneditor
    # gesetzten Kacheln die 3D-Zuordnung (siehe karte()).
    for d in alle_karten(a.root, tables, alle_kacheln=True):
        modelle = {}
        for t, k in d["kacheln"].items():
            datei = k["modell"]
            if datei.upper().endswith(".3D"):
                gebraucht.add(datei)
                tex = texturen_von(p3d, datei)
                texturen.update(tex)
                modelle[str(k["modell_id"])] = {
                    "datei": datei,
                    "obj": "modelle/%s.obj" % os.path.splitext(datei)[0],
                    "texturen": tex}
        aus = {
            "name": d["name"], "breite": d["breite"], "hoehe": d["hoehe"],
            "zellgroesse": ZELLE, "automap_nvf": d["automap_nvf"],
            "modelle": modelle,
            "kacheln": {str(t): {"modell_id": k["modell_id"],
                                 "modell": k["modell"],
                                 "richtung": k["richtung"],
                                 "begehbar": k["begehbar"],
                                 "hat_boden": k["hat_boden"],
                                 "offen": k["offen"]}
                        for t, k in d["kacheln"].items()},
            "kachel_je_feld": d["kachel_je_feld"],
            "subloc_je_feld": d["subloc_je_feld"],
            "beschriftungen": d["beschriftungen"],
        }
        with open(os.path.join(a.out, "karten", d["name"] + ".json"), "w",
                  encoding="utf-8") as f:
            json.dump(aus, f, ensure_ascii=False, indent=1)
    # Dazu jedes Modell der Modelltabellen, auch ohne Kachel: Das Spiel setzt manche nur zeitweise
    # ein (das leere Marktzelt TENT2.3D ausserhalb der Marktzeit)
    for tabelle in tables.values():
        for datei in tabelle["modelle"]:
            if datei.upper().endswith(".3D"):
                gebraucht.add(datei)
                texturen.update(texturen_von(p3d, datei))
    # OBJ der benoetigten Modelle mitkopieren
    texturgroessen = nlt3d.lade_texturgroessen(a.raw) if a.raw else {}
    if a.raw and not texturgroessen:
        print("Warnung: keine Texturen unter %s/RAW gefunden - "
              "UV-Normierung faellt auf Pro-Flaeche-Schaetzung zurueck "
              "(python nlt.py unpack RAW.DAT -o ... vorher ausfuehren?)"
              % a.raw, file=sys.stderr)
    n = 0
    for datei in sorted(gebraucht):
        p = os.path.join(p3d, datei)
        if not os.path.exists(p):
            continue
        m, _ = nlt3d.load(p)
        if m is None:
            continue
        stem = os.path.splitext(datei)[0]
        # Modelle mit animierten Vertices (Tueren, Geheimtueren) zusaetzlich im letzten Keyframe
        # als <STEM>_OPEN.obj: die Kacheln mit CYB-Byte 2 = 1 ("offen") zeigen den Fluegel oben
        # Ausserdem jeden Keyframe als modelle/frames/<STEM>_NN.obj: Godot spielt die Bewegung als
        # Bildfolge ab wie das Original (ModelAnimation, G3.6)
        varianten = [(stem, 0, "modelle")]
        animiert = [v for v in m["vertices"] if v["animiert"]]
        if animiert:
            varianten.append((stem + "_OPEN", -1, "modelle"))
            bilder = max(len(v["frames"]) for v in animiert)
            varianten += [("%s_%02d" % (stem, k), k, os.path.join("modelle", "frames")) for k in range(bilder)]
        for name, frame, ordner in varianten:
            obj, mtl = nlt3d.to_obj(m, name, texturgroessen, palette, frame)
            # to_obj() erwartet Texturen im selben Ordner wie die MTL; hier
            # liegen sie in texturen/ neben modelle/ (--raw).
            tiefe = "../" * (ordner.count(os.sep) + 1)
            mtl = mtl.replace("map_Kd ", "map_Kd %stexturen/" % tiefe)
            os.makedirs(os.path.join(a.out, ordner), exist_ok=True)
            open(os.path.join(a.out, ordner, name + ".obj"), "w").write(obj)
            open(os.path.join(a.out, ordner, name + ".mtl"), "w").write(mtl)
        n += 1
    # Texturen aus einem entpackten RAW.DAT holen
    kopiert = 0
    if a.raw:
        os.makedirs(os.path.join(a.out, "texturen"), exist_ok=True)
        import shutil
        for t in sorted(texturen):
            src = os.path.join(a.raw, "RAW",
                               os.path.splitext(t.upper())[0] + ".png")
            if os.path.exists(src):
                shutil.copy(src, os.path.join(a.out, "texturen",
                                              os.path.splitext(t)[0] + ".png"))
                kopiert += 1
    with open(os.path.join(a.out, "texturen.txt"), "w") as f:
        f.write("\n".join(sorted(texturen)) + "\n")
    print("%d Karten, %d Modelle, %d Texturen benannt, %d kopiert -> %s"
          % (len(list(alle_karten(a.root, tables))), n, len(texturen),
             kopiert, a.out))


def cmd_setze(a):
    x, y = (int(v) for v in a.feld.split(","))
    d = bytearray(open(a.mad, "rb").read())
    w, h = struct.unpack_from("<HH", d, 0)
    if not (0 <= x < w and 0 <= y < h):
        print("Feld ausserhalb der Karte (%dx%d)" % (w, h)); return
    o = 4 + 2 * (y * w + x)
    alt = (d[o], d[o + 1])
    d[o] = int(a.kachel, 0)
    if a.subloc is not None:
        d[o + 1] = a.subloc
    open(a.aus or a.mad, "wb").write(bytes(d))
    print("Feld (%d,%d): Kachel 0x%02X->0x%02X, Subloc %d->%d  -> %s"
          % (x, y, alt[0], d[o], alt[1], d[o + 1], a.aus or a.mad))


ATLAS_SPALTEN = 16      # Frame-Index -> Atlaskoordinate (idx%16, idx//16)


def _res_pfad(pfad):
    """Dateipfad -> Godot-'res://'-Pfad, indem von der Datei aus nach oben
    der Ordner mit project.godot gesucht wird. Faellt auf den Dateinamen
    zurueck, wenn das Ziel ausserhalb eines Godot-Projekts liegt."""
    p = os.path.abspath(pfad)
    ordner = os.path.dirname(p)
    while True:
        if os.path.exists(os.path.join(ordner, "project.godot")):
            return "res://" + os.path.relpath(p, ordner).replace(os.sep, "/")
        eltern = os.path.dirname(ordner)
        if eltern == ordner:
            return "res://" + os.path.basename(p)
        ordner = eltern


def schreibe_atlas(out, nvf, frames):
    """Packt die Frames einer Automap-NVF zu einem Atlas-PNG plus fertiger
    Godot-TileSet-Ressource (.tres).

    Bewusst ein fester 16er-Raster in Frame-Reihenfolge: damit ist die
    Atlaskoordinate eines Frames schlicht (index % 16, index // 16), der
    Kartenlader muss keine Zuordnungstabelle mitschleppen, und im
    TileSet-Editor liegen die Kacheln in derselben Reihenfolge wie in der
    Namensliste. Rueckgabe: Infos fuer den Bericht (None ohne Pillow).
    """
    try:
        from PIL import Image
    except ImportError:
        print("Hinweis: Pillow fehlt - kein Atlas erzeugt", file=sys.stderr)
        return None
    if not frames:
        return None
    stem_nvf = os.path.splitext(nvf)[0]
    kachel = Image.open(frames[0][1]).size
    hoechster = max(idx for idx, _, _ in frames)
    zeilen = hoechster // ATLAS_SPALTEN + 1
    atlas = Image.new("RGBA", (ATLAS_SPALTEN * kachel[0], zeilen * kachel[1]),
                      (0, 0, 0, 0))
    for idx, pfad, _ in frames:
        atlas.paste(Image.open(pfad).convert("RGBA"),
                    ((idx % ATLAS_SPALTEN) * kachel[0],
                     (idx // ATLAS_SPALTEN) * kachel[1]))
    png = os.path.join(out, stem_nvf + "_atlas.png")
    atlas.save(png)

    # TileSet: eine Atlas-Quelle, je Frame ein angelegtes Tile. Godot legt
    # Tiles nicht automatisch an - ohne die "<x>:<y>/0 = 0"-Zeilen bleibt
    # der Atlas im Editor leer.
    tres = os.path.join(out, stem_nvf + "_tileset.tres")
    tile_zeilen = []
    for idx, _, name in frames:
        x, y = idx % ATLAS_SPALTEN, idx // ATLAS_SPALTEN
        tile_zeilen.append("%d:%d/0 = 0" % (x, y))
    inhalt = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        '[ext_resource type="Texture2D" path="%s" id="1_atlas"]'
        % _res_pfad(png),
        '',
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_1"]',
        'texture = ExtResource("1_atlas")',
        'texture_region_size = Vector2i(%d, %d)' % kachel,
        "\n".join(tile_zeilen),
        '',
        '[resource]',
        'tile_size = Vector2i(%d, %d)' % kachel,
        'sources/0 = SubResource("TileSetAtlasSource_1")',
        '',
    ]
    with open(tres, "w", encoding="utf-8") as f:
        f.write("\n".join(inhalt))
    return {"png": os.path.basename(png), "tileset": os.path.basename(tres),
            "kachel": list(kachel), "spalten": ATLAS_SPALTEN,
            "zeilen": zeilen, "frames": len(frames)}


def cmd_automap(a):
    tables = load_tables(a.exe, a.dat or os.path.join(a.root, "..", "STAR.DAT"))
    formen = lade_formen()
    bericht = {}
    nvf_karten = _nvf_zu_karten()
    bild_index = bild_hash_index(a.root, tables, nvf_karten)
    for nvf, kartenliste in sorted(nvf_karten.items()):
        quelle = os.path.join(a.root, "NVF", nvf)
        if not os.path.isdir(quelle):
            print("Warnung: %s nicht gefunden unter %s - uebersprungen"
                  % (nvf, quelle), file=sys.stderr)
            continue
        eintraege = automap_eintraege(nvf, kartenliste, tables, a.root, bild_index)
        nvf_formen = formen.setdefault(nvf, {})
        ziel = os.path.join(a.out, os.path.splitext(nvf)[0])
        if os.path.isdir(ziel):
            shutil.rmtree(ziel)  # alte Dateinamen sollen nicht liegen bleiben
        os.makedirs(ziel)
        n_kopiert = 0
        je_quelle = Counter()
        finale_namen = []
        frames = []
        for fn in sorted(os.listdir(quelle)):
            stem = os.path.splitext(fn)[0]
            if not fn.lower().endswith(".png") or not stem.isdigit():
                continue   # z. B. sheet.png (Kontaktbogen), kein Frame
            idx = int(stem)
            e = eintraege.get(idx)
            modelle = e["modelle"] if e else []
            richtungen = e["richtungen"] if e else []
            q = e["quelle"] if e else QUELLE_FREI
            je_quelle[q] += 1
            if not modelle:
                auto_name = "FREI"
            elif e["strittig"]:
                auto_name = "MEHRDEUTIG"
            else:
                # eindeutiges Modell; mehrere Richtungen kommen vor, wenn
                # dieselbe Kachel in zwei Karten anders gedreht ist
                auto_name = "%s_%s" % (os.path.splitext(modelle[0])[0].upper(),
                                       "_".join(richtungen))
            nvf_formen[stem] = _formen_eintrag(nvf_formen.get(stem), auto_name,
                                               modelle, richtungen, q)
            name = _name_bereinigen(nvf_formen[stem]["name"] or auto_name)
            finale_namen.append(name)
            shutil.copy(os.path.join(quelle, fn),
                       os.path.join(ziel, "%03d_%s.png" % (idx, name)))
            frames.append((idx, os.path.join(quelle, fn), name))
            n_kopiert += 1
        atlas_info = schreibe_atlas(a.out, nvf, frames)
        # Platzhalter sind keine echten Namensdopplungen - ausgeklammert.
        zaehlbar = [n for n in finale_namen
                    if n not in ("FREI", "UNBEKANNT", "MEHRDEUTIG")]
        n_doppelt = sum(n - 1 for n in Counter(zaehlbar).values() if n > 1)
        bericht[nvf] = {"karten": kartenliste, "kopiert": n_kopiert,
                        "je_quelle": dict(je_quelle),
                        "namen_mehrfach_vergeben": n_doppelt,
                        "atlas": atlas_info}
        print("%-14s %3d Frames -> %s" % (nvf, n_kopiert, ziel))
        print("%14s   %s, %d Namen mehrfach vergeben"
              % ("", ", ".join("%s: %d" % (q, je_quelle[q])
                               for q in (QUELLE_KARTE, QUELLE_CYB, QUELLE_DBG,
                                         QUELLE_BILD, QUELLE_FREI)
                               if je_quelle[q]), n_doppelt))
    speichere_formen(formen)
    print("Namensliste: %s" % FORMEN_DATEI)
    with open(os.path.join(a.out, "bericht.json"), "w", encoding="utf-8") as f:
        json.dump(bericht, f, indent=1, ensure_ascii=False)
    print("Bericht: %s" % os.path.join(a.out, "bericht.json"))


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dat", help="STAR.DAT (fuer die Namensliste)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name, fn in (("tabelle", cmd_tabelle), ("export", cmd_export)):
        p = sub.add_parser(name)
        p.add_argument("root"); p.add_argument("exe")
        p.add_argument("-o", "--out", required=True)
        if name == "export":
            p.add_argument("--raw", help="entpacktes RAW.DAT fuer die Texturen")
        p.set_defaults(fn=fn)
    p = sub.add_parser("zeige")
    p.add_argument("root"); p.add_argument("exe"); p.add_argument("karte")
    p.set_defaults(fn=cmd_zeige)
    p = sub.add_parser("setze")
    p.add_argument("mad"); p.add_argument("feld", help="x,y")
    p.add_argument("kachel"); p.add_argument("--subloc", type=int)
    p.add_argument("--aus", help="Zieldatei (sonst in place)")
    p.set_defaults(fn=cmd_setze)
    p = sub.add_parser("automap", help="Automap-Frames benannt exportieren "
                       "(Kopien, Originale in root/NVF/ bleiben unberuehrt)")
    p.add_argument("root"); p.add_argument("exe")
    p.add_argument("-o", "--out", required=True)
    p.set_defaults(fn=cmd_automap)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
