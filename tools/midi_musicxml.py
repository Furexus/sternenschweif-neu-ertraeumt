"""MusicXML (Partitur) aus den getakteten MIDI-Dateien erzeugen.

Eingabe sind die Dateien aus tools/midi_tempo.py (Division 480, Takt- und Tempo-Ereignisse,
Taktanfang bei Tick 0). Ablauf:

  1. Je Schlag (480 Ticks) wird das Raster gewaehlt, das die Einsaetze und Enden am besten trifft:
     gerade (Sechzehntel, 120), Triole (160) oder Sextole (80). Im Zweifel gerade.
  2. Alle Noten werden auf dieses Raster gesetzt (Anfang und Ende), Akkorde zusammengefasst.
  3. Je MIDI-Kanal ein Part; ueberlappende Linien werden auf Stimmen verteilt, Luecken mit Pausen
     gefuellt, Noten an Takt- und Schlaggrenzen mit Bindebogen geteilt, Triolen/Sextolen mit
     Klammer. Kanal 10 (Schluessel Schlagzeug) wird als Schlagzeug-Part mit un-getonten Noten
     geschrieben; dafuer gibt es je Schlagzeugnote ein eigenes Instrument (midi-unpitched).
  4. Tonart wird aus den Tonhoehen geschaetzt (Krumhansl-Schmuckler), Tempo je Takt als
     Metronomangabe, wenn es sich um mehr als 1 % aendert.

Aufruf:
    python tools/midi_musicxml.py extracted/audio/music_tempo/AUTOMAP.mid -o extracted/audio/musicxml
    python tools/midi_musicxml.py "extracted/audio/music_tempo/*.mid" -o extracted/audio/musicxml
Optional --pdf: ruft MuseScore auf, falls installiert (mscore/MuseScore4 im PATH).
"""
import argparse
import glob
import math
import shutil
import subprocess
import sys
from collections import defaultdict
from pathlib import Path
from xml.sax.saxutils import escape

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import midi_tempo as M  # noqa: E402

PPQ = 480
SCHRITT = {"s": 120, "t": 160, "x": 80}   # Rasterabstand je Schlagart
STRAFE = {"s": 0.0, "t": 12.0, "x": 22.0}  # Ticks je Einsatz, die ein Triolen-/Sextolenraster sparen muss
CLUSTER = 50          # Einsaetze innerhalb so vieler Ticks gelten als ein Akkord
LEGATO_MAX = 1.2      # Laenge/Abstand zum naechsten Einsatz: darueber ist es eine gehaltene Note
LEGATO_LUECKE = 0.3   # Luecke bis zu diesem Anteil des Abstands wird zugemacht (Gate-Time)
STUFEN = {"s": [0, 120, 240, 360], "t": [0, 160, 320], "x": [0, 80, 160, 240, 320, 400]}

# gerade Notenwerte: (Dauer, Typ, Punkte)
GERADE = [(1920, "whole", 0), (1440, "half", 1), (960, "half", 0), (720, "quarter", 1),
          (480, "quarter", 0), (360, "eighth", 1), (240, "eighth", 0), (180, "16th", 1),
          (120, "16th", 0), (60, "32nd", 0)]

SHARP = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
FLAT = ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]
SHARP_ORDER = "FCGDAEB"
FLAT_ORDER = "BEADGCF"
KS_DUR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
KS_MOLL = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
# Durtonart auf Quintenkreis-Vorzeichen: C=0, G=1, D=2, ... F=-1
DUR_FIFTHS = {0: 0, 7: 1, 2: 2, 9: 3, 4: 4, 11: 5, 6: 6, 5: -1, 10: -2, 3: -3, 8: -4, 1: -5}


# ---------------------------------------------------------------- Einlesen und Raster

def lade(pfad):
    div, ev = M.lies_midi(Path(pfad).read_bytes())
    if div != PPQ:
        raise ValueError("Division %d, erwartet %d (erst tools/midi_tempo.py laufen lassen)" % (div, PPQ))
    nl = M.noten(ev, 60)  # f = 1: Ticks unveraendert
    tempi = sorted((t, int.from_bytes(d[1:4], "big")) for t, st, d in ev if st == 0xFF and d[0] == 0x51)
    zeit = next(((d[1], 2 ** d[2]) for t, st, d in ev if st == 0xFF and d[0] == 0x58), (4, 4))
    prog = {}
    for t, st, d in ev:
        if st & 0xF0 == 0xC0 and (st & 15) not in prog:
            prog[st & 15] = d[0]
    return nl, tempi, zeit, prog


def raster_waehlen(nl, n_schlaege):
    """-> Liste 's'/'t'/'x' je Schlag."""
    zeiten = [[] for _ in range(n_schlaege + 1)]
    for s, d, *_ in nl:
        for t in (s, s + d):
            k = int(t // PPQ)
            if 0 <= k < n_schlaege:
                zeiten[k].append(t - k * PPQ)
    art = []
    for z in zeiten[:n_schlaege]:
        if not z:
            art.append("s")
            continue
        z = np.array(z)
        best = None
        for g in "sxt":
            pts = np.array(STUFEN[g] + [PPQ], float)
            kost = np.abs(z[:, None] - pts[None, :]).min(1).sum() + STRAFE[g] * len(z)
            if best is None or kost < best[0] - 1e-9:
                best = (kost, g)
        art.append(best[1])
    return art


def schnappen(t, art):
    k = min(max(int(t // PPQ), 0), len(art) - 1)
    pts = [k * PPQ + p for p in STUFEN[art[k]]] + [(k + 1) * PPQ]
    return min(pts, key=lambda p: abs(p - t))


def naechster_punkt(p, art):
    k = min(int(p // PPQ), len(art) - 1)
    pts = [k * PPQ + q for q in STUFEN[art[k]]] + [(k + 1) * PPQ]
    return next((q for q in pts if q > p), p + SCHRITT[art[k]])


# ---------------------------------------------------------------- Tonart und Schreibweise

def tonart(nl):
    pc = np.zeros(12)
    for s, d, ch, n, v in nl:
        if ch != 9:
            pc[n % 12] += d
    if pc.sum() == 0:
        return 0
    best = None
    for tonic in range(12):
        for prof, dur in ((KS_DUR, True), (KS_MOLL, False)):
            r = np.corrcoef(np.roll(prof, tonic), pc)[0, 1]
            if best is None or r > best[0]:
                best = (r, tonic, dur)
    _, tonic, dur = best
    major = tonic if dur else (tonic + 3) % 12  # paralleles Dur der Molltonart
    return DUR_FIFTHS[major]


def vorzeichen(fifths):
    ordnung = SHARP_ORDER if fifths >= 0 else FLAT_ORDER
    alt = 1 if fifths >= 0 else -1
    return {st: alt for st in ordnung[:abs(fifths)]}


def tonhoehe(n, fifths):
    name = (SHARP if fifths >= 0 else FLAT)[n % 12]
    return name[0], {"#": 1, "b": -1}.get(name[1:], 0), n // 12 - 1


# ---------------------------------------------------------------- Noten quantisieren und Stimmen bilden

def gruppen_bilden(noten_kanal, art):
    """Quantisierte Noten -> Akkordgruppen (a, b, [tonhoehen])."""
    # 1. Einsaetze innerhalb von CLUSTER Ticks zu einem Akkord (Flams, gespreizte Akkorde)
    ns_ = sorted(noten_kanal, key=lambda n: n[0])
    cluster, cur = [], []
    for n in ns_:
        if cur and n[0] - cur[0][0] > CLUSTER:
            cluster.append(cur)
            cur = []
        cur.append(n)
    if cur:
        cluster.append(cur)
    # 2. Einsatz auf Raster setzen, gleiche Einsaetze vereinigen
    nach_start = defaultdict(list)
    for c in cluster:
        a = schnappen(float(np.median([n[0] for n in c])), art)
        for s, d, ch, n, v in c:
            nach_start[a].append((s - c[0][0] + (c[0][0]), d, n, s))
    starts = sorted(nach_start)
    gruppen = []
    for i, a in enumerate(starts):
        nxt = starts[i + 1] if i + 1 < len(starts) else None
        ioi = nxt - a if nxt else None
        enden = []  # (ende, staccato, tonhoehe)
        for s, d, n, s_orig in nach_start[a]:
            if ioi is not None:
                luecke = ioi - d
                if d <= ioi * LEGATO_MAX and luecke <= max(PPQ // 4, LEGATO_LUECKE * ioi):
                    enden.append((nxt, False, n))
                    continue
                if d <= ioi * LEGATO_MAX and ioi < 360:
                    enden.append((nxt, False, n))
                    continue
                if d < 0.5 * ioi and ioi >= 360 and d < 180:
                    enden.append((a + PPQ // 4, True, n))
                    continue
            b = max(schnappen(a + d, art), a + PPQ // 4)
            if ioi is not None and d > ioi * LEGATO_MAX:   # gehaltene Note: grobes Raster
                b = max(round((a + d) / (PPQ // 2)) * (PPQ // 2), nxt + PPQ // 4)
            enden.append((b, False, n))
        # Enden zuletzt auf das Raster ihres Schlags setzen (Triolenschlaege haben kein 120er-Raster)
        enden = [(max(schnappen(b, art), naechster_punkt(a, art)), stc, n) for b, stc, n in enden]
        cl = []
        for b, stc, n in sorted(enden):
            if cl and b - cl[-1]["b"] <= PPQ // 4:
                cl[-1]["n"].append(n)
                cl[-1]["stc"].append(stc)
            else:
                cl.append({"b": b, "n": [n], "stc": [stc]})
        for c in cl:
            gruppen.append({"a": a, "b": c["b"], "n": sorted(set(c["n"])), "stacc": all(c["stc"])})
    return gruppen


def stimmen_bilden(gruppen):
    stimmen = []
    for g in sorted(gruppen, key=lambda g: (g["a"], g["b"])):
        wahl = None
        for st in stimmen:
            if st[-1]["b"] <= g["a"] and (wahl is None or st[-1]["b"] > wahl[-1]["b"]):
                wahl = st
        if wahl is None:  # kurze Ueberlappung (Legato) abschneiden
            for st in stimmen:
                if st[-1]["b"] - g["a"] <= PPQ // 4 and st[-1]["a"] < g["a"]:
                    st[-1]["b"] = g["a"]
                    wahl = st
                    break
        if wahl is None:
            wahl = []
            stimmen.append(wahl)
        wahl.append(g)
    return stimmen


# ---------------------------------------------------------------- Zerlegen in Notenwerte

def stueck_waehlen(p, b, art, takt_ticks, im_takt):
    """Naechstes Stueck ab p (bis hoechstens b, Taktgrenze nicht ueberschreiten) -> (dur, typ, punkte, tm)."""
    k = p // PPQ
    kind = art[k] if k < len(art) else "s"
    off = p - k * PPQ
    rest = b - p
    if kind == "s":
        for dur, typ, pt in GERADE:
            if dur > rest:
                continue
            if dur >= PPQ or (dur == 960 or dur == 1440):
                # ueber Schlaggrenzen: nur ab Schlagbeginn, nur ueber gerade Schlaege
                if off != 0:
                    continue
                n = math.ceil(dur / PPQ)
                if any(art[min(k + i, len(art) - 1)] != "s" for i in range(n)):
                    continue
                if p + dur > (p // takt_ticks + 1) * takt_ticks:
                    continue
                if dur == 960 and im_takt % 960 != 0:
                    continue
                if dur == 1440 and not (im_takt == 0 and takt_ticks == 1440) and im_takt % 1920 != 0:
                    continue
                if dur == 1920 and im_takt != 0:
                    continue
                if dur == 720 and im_takt % 960 != 0:
                    continue
                if dur == 360 and off != 0:
                    continue
                return dur, typ, pt, None
            if off + dur > PPQ:
                continue
            if pt == 0 and off % dur != 0:
                continue
            if pt == 1 and off % (dur * 2 // 3 * 2) != 0:
                continue
            return dur, typ, pt, None
    elif kind == "t":
        if off == 0 and rest >= 480:
            return 480, "quarter", 0, None
        if off == 0 and rest >= 320:
            return 320, "quarter", 0, (3, 2)
        return 160, "eighth", 0, (3, 2)
    else:  # Sextole
        if off == 0 and rest >= 480:
            return 480, "quarter", 0, None
        if off == 0 and rest >= 320:
            return 320, "quarter", 0, (6, 4)
        if off % 240 == 0 and rest >= 240:
            return 240, "eighth", 1, (6, 4)
        if off % 80 == 0 and rest >= 160 and off % 160 == 0:
            return 160, "eighth", 0, (6, 4)
        return 80, "16th", 0, (6, 4)
    return 60, "32nd", 0, None


def stimme_zerlegen(elemente, ende, art, takt_ticks, hilfsstimme):
    """Elemente (a, b, tonhoehen oder None) lueckenlos bis ende -> Takte -> Stuecke."""
    takte = defaultdict(list)
    for a, b, ns, stc in elemente:
        p = a
        while p < b:
            tk = p // takt_ticks
            gr = min(b, (tk + 1) * takt_ticks)
            if ns is None and p == tk * takt_ticks and gr - p == takt_ticks:
                takte[tk].append({"start": 0, "dur": takt_ticks, "rest": True, "ganz": True})
                p = gr
                continue
            q = p
            while q < gr:
                dur, typ, pt, tm = stueck_waehlen(q, gr, art, takt_ticks, q - tk * takt_ticks)
                takte[tk].append({"start": q - tk * takt_ticks, "dur": dur, "typ": typ, "dots": pt,
                                  "tm": tm, "rest": ns is None, "n": ns,
                                  "tie_stop": ns is not None and q > a,
                                  "tie_start": ns is not None and q + dur < b,
                                  "stacc": bool(stc) and q == a})
                q += dur
            p = gr
    for tk, st in takte.items():  # Triolenklammern je Schlag
        gruppe = defaultdict(list)
        for pc in st:
            if pc.get("tm"):
                gruppe[pc["start"] // PPQ].append(pc)
        for lst in gruppe.values():
            lst[0]["tup"] = "start"
            lst[-1]["tup"] = "stop"
    for st in takte.values():
        for pc in st:
            pc["versteckt"] = hilfsstimme and pc["rest"]
    return takte


def stimme_fuellen(stimme, ende):
    el, p = [], 0
    for g in stimme:
        if g["a"] > p:
            el.append((p, g["a"], None, False))
        el.append((g["a"], g["b"], g["n"], g.get("stacc", False)))
        p = g["b"]
    if p < ende:
        el.append((p, ende, None, False))
    return el


# ---------------------------------------------------------------- XML

def note_xml(pc, voice, fifths, zustand, drum_map=None, drum_instr=None):
    """Noten eines Stuecks (Akkord = mehrere <note>); Elementreihenfolge nach MusicXML-Schema."""
    if pc["rest"]:
        if pc.get("ganz"):
            return ['<note><rest measure="yes"/><duration>%d</duration><voice>%d</voice></note>'
                    % (pc["dur"], voice)]
        attr = ' print-object="no"' if pc.get("versteckt") else ""
        return ["<note%s><rest/><duration>%d</duration><voice>%d</voice>%s</note>"
                % (attr, pc["dur"], voice, _wert(pc, ""))]
    x = []
    for i, n in enumerate(pc["n"]):
        s = ["<note>"]
        if i:
            s.append("<chord/>")
        acc = ""
        if drum_map is not None:
            step, okt = drum_map[n]
            s.append("<unpitched><display-step>%s</display-step><display-octave>%d</display-octave></unpitched>"
                     % (step, okt))
        else:
            step, alt, okt = tonhoehe(n, fifths)
            s.append("<pitch><step>%s</step>%s<octave>%d</octave></pitch>"
                     % (step, "<alter>%d</alter>" % alt if alt else "", okt))
            if not pc["tie_stop"]:
                ist = zustand.get((step, okt), vorzeichen(fifths).get(step, 0))
                if alt != ist:
                    acc = "<accidental>%s</accidental>" % {1: "sharp", -1: "flat", 0: "natural"}[alt]
                zustand[(step, okt)] = alt
        s.append("<duration>%d</duration>" % pc["dur"])
        if pc["tie_stop"]:
            s.append('<tie type="stop"/>')
        if pc["tie_start"]:
            s.append('<tie type="start"/>')
        if drum_instr is not None:
            s.append('<instrument id="%s"/>' % drum_instr[n])
        s.append("<voice>%d</voice>" % voice)
        s.append(_wert(pc, acc))
        nota = ""
        if pc["tie_stop"]:
            nota += '<tied type="stop"/>'
        if pc["tie_start"]:
            nota += '<tied type="start"/>'
        if pc.get("stacc"):
            nota += "<articulations><staccato/></articulations>"
        if i == 0 and pc.get("tup"):
            nota += '<tuplet type="%s" bracket="yes"/>' % pc["tup"]
        if nota:
            s.append("<notations>%s</notations>" % nota)
        s.append("</note>")
        x.append("".join(s))
    return x


def _wert(pc, acc):
    """type, dot, accidental, time-modification."""
    s = "<type>%s</type>" % pc["typ"] + "<dot/>" * pc["dots"] + acc
    if pc.get("tm"):
        s += "<time-modification><actual-notes>%d</actual-notes><normal-notes>%d</normal-notes></time-modification>" % pc["tm"]
    return s


def schluessel(noten_med):
    return ("F", 4) if noten_med < 54 else ("G", 2)


def part_xml(pid, name, kanal, nl_k, art, takt_ticks, n_takte, fifths, zeit, tempi_takt, prog, ist_drum):
    ende = n_takte * takt_ticks
    drum_map = drum_instr = None
    if ist_drum:
        notes = sorted({n for _, _, _, n, _ in nl_k})
        pos = [("E", 4), ("F", 4), ("G", 4), ("A", 4), ("B", 4), ("C", 5), ("D", 5), ("E", 5),
               ("F", 5), ("G", 5), ("A", 5), ("B", 5)]
        drum_map = {n: pos[i % len(pos)] for i, n in enumerate(notes)}
        drum_instr = {n: "%s-I%d" % (pid, n + 1) for n in notes}
        # Schlagzeug: jeder Treffer dauert hoechstens ein Rasterschritt (alles andere sind Pausen)
        zeit_g = defaultdict(set)
        for s, d, ch, n, v in nl_k:
            zeit_g[schnappen(s, art)].add(n)
        starts = sorted(zeit_g)
        gruppen = []
        for i, a in enumerate(starts):
            nxt = starts[i + 1] if i + 1 < len(starts) else ende
            k = min(a // PPQ, len(art) - 1)
            b = min(nxt, a + (240 if art[k] == "s" else 160))
            if b <= a:
                b = nxt
            gruppen.append({"a": a, "b": b, "n": sorted(zeit_g[a])})
        stimmen = [gruppen] if gruppen else []
    else:
        stimmen = stimmen_bilden(gruppen_bilden(nl_k, art))
        stimmen = [st for st in stimmen if st]
    if not stimmen:
        stimmen = [[]]
    voice_takte = []
    for vi, st in enumerate(stimmen):
        voice_takte.append(stimme_zerlegen(stimme_fuellen(st, ende), ende, art, takt_ticks, vi > 0))
    med = float(np.median([n for _, _, _, n, _ in nl_k])) if nl_k else 60
    clef = ("percussion", 0) if ist_drum else schluessel(med)
    x = ['<part id="%s">' % pid]
    zustand_global = {}
    for tk in range(n_takte):
        x.append('<measure number="%d">' % (tk + 1))
        if tk == 0:
            x.append("<attributes><divisions>%d</divisions>" % PPQ)
            x.append("<key><fifths>%d</fifths></key>" % fifths)
            x.append("<time><beats>%d</beats><beat-type>%d</beat-type></time><staves>1</staves>" % zeit)
            if ist_drum:
                x.append("<clef><sign>percussion</sign><line>2</line></clef>")
            else:
                x.append("<clef><sign>%s</sign><line>%d</line></clef>" % clef)
            x.append("</attributes>")
        if pid == "P1" and tk in tempi_takt:
            bpm = tempi_takt[tk]
            x.append('<direction placement="above"><direction-type><metronome><beat-unit>quarter</beat-unit>'
                     "<per-minute>%d</per-minute></metronome></direction-type>"
                     '<sound tempo="%.2f"/></direction>' % (round(bpm), bpm))
        zustand = {}
        for vi, vt in enumerate(voice_takte):
            if vi:
                x.append("<backup><duration>%d</duration></backup>" % takt_ticks)
            for pc in sorted(vt.get(tk, []), key=lambda c: c["start"]):
                x.extend(note_xml(pc, vi + 1, fifths, zustand, drum_map, drum_instr))
        x.append("</measure>")
    x.append("</part>")
    ident = ['<score-part id="%s"><part-name>%s</part-name>' % (pid, escape(name))]
    if ist_drum:
        for n in sorted(drum_instr):
            ident.append('<score-instrument id="%s"><instrument-name>Schlagzeug %d</instrument-name></score-instrument>'
                         % (drum_instr[n], n))
        for n in sorted(drum_instr):
            ident.append('<midi-instrument id="%s"><midi-channel>10</midi-channel><midi-unpitched>%d</midi-unpitched></midi-instrument>'
                         % (drum_instr[n], n + 1))
    else:
        iid = "%s-I1" % pid
        ident.append('<score-instrument id="%s"><instrument-name>%s</instrument-name></score-instrument>' % (iid, escape(name)))
        ident.append('<midi-instrument id="%s"><midi-channel>%d</midi-channel><midi-program>%d</midi-program></midi-instrument>'
                     % (iid, kanal + 1, prog.get(kanal, 0) + 1))
    ident.append("</score-part>")
    return "\n".join(ident), "\n".join(x)


def konvertiere(pfad, aus, pdf=False):
    nl, tempi, zeit, prog = lade(pfad)
    name = Path(pfad).stem
    schlag_je_takt = zeit[0] * 4 // zeit[1]
    takt_ticks = schlag_je_takt * PPQ
    ende = max(s + d for s, d, *_ in nl)
    n_takte = max(1, math.ceil((ende - 1) / takt_ticks))
    art = raster_waehlen(nl, n_takte * schlag_je_takt)
    fifths = tonart(nl)
    tempi_takt, letzt = {}, None
    for tk in range(n_takte):
        t0 = tk * takt_ticks
        us = next((u for t, u in reversed(tempi) if t <= t0), tempi[0][1] if tempi else 500000)
        bpm = 60e6 / us
        if letzt is None or abs(bpm / letzt - 1) > 0.01:
            tempi_takt[tk] = bpm
            letzt = bpm
    kanaele = sorted({ch for _, _, ch, _, _ in nl})
    teile, parts = [], []
    for i, ch in enumerate(kanaele):
        nl_k = [n for n in nl if n[2] == ch]
        pid = "P%d" % (i + 1)
        pname = "Schlagzeug" if ch == 9 else "Kanal %d" % (ch + 1)
        a, b = part_xml(pid, pname, ch, nl_k, art, takt_ticks, n_takte, fifths, zeit, tempi_takt,
                        prog, ch == 9)
        teile.append(a)
        parts.append(b)
    xml = ['<?xml version="1.0" encoding="UTF-8"?>',
           '<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 4.0 Partwise//EN" '
           '"http://www.musicxml.org/dtds/partwise.dtd">',
           '<score-partwise version="4.0"><work><work-title>%s</work-title></work>' % escape(name),
           "<identification><encoding><software>tools/midi_musicxml.py</software></encoding></identification>",
           "<part-list>", *teile, "</part-list>", *parts, "</score-partwise>"]
    ziel = Path(aus) / (name + ".musicxml")
    ziel.write_text("\n".join(xml), encoding="utf-8")
    if pdf:
        programm = next((shutil.which(n) for n in ("mscore", "mscore4", "MuseScore4", "musescore") if shutil.which(n)), None)
        if programm:
            subprocess.run([programm, "-o", str(ziel.with_suffix(".pdf")), str(ziel)], check=False)
        else:
            print("  (kein MuseScore gefunden, kein PDF)")
    return {"name": name, "takte": n_takte, "takt": "%d/%d" % zeit, "tonart": fifths,
            "kanaele": len(kanaele), "raster": {g: art.count(g) for g in "sxt"}}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("dateien", nargs="+")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--pdf", action="store_true")
    a = ap.parse_args()
    Path(a.out).mkdir(parents=True, exist_ok=True)
    for f in [f for p in a.dateien for f in (sorted(glob.glob(p)) or [p])]:
        r = konvertiere(f, a.out, a.pdf)
        print("%-12s %3d Takte %s  Vorzeichen %+d  %d Kanaele  Raster gerade/Sextole/Triole: %d/%d/%d"
              % (r["name"], r["takte"], r["takt"], r["tonart"], r["kanaele"],
                 r["raster"]["s"], r["raster"]["x"], r["raster"]["t"]))


if __name__ == "__main__":
    main()
