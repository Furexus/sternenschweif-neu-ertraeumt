"""Echtes Tempo und Taktraster fuer die aus XMI umgewandelten MIDI-Dateien schaetzen.

Die Stuecke liegen nach tools/audio_export.py mit festem Tempo 120 BPM / Division 60 vor
(= 120 Ticks pro Sekunde), unabhaengig vom musikalischen Takt. Die Notenzeiten stimmen aber, und
sie liegen (bis auf Rundung von +-1 Tick) auf einem musikalischen Raster. Dieses Tool

  1. schaetzt die Viertelperiode T (Ticks) aus den Noteneinsaetzen (Kamm-Suche, Raster aus
     Viertel, Achtel, Sechzehntel und Triolen),
  2. verfolgt die Schlaege ueber das ganze Stueck (Viterbi: je Schlag ein Einsatz-Raster, kleine
     Tempoabweichungen erlaubt, dadurch ist auch ein schwankendes Tempo erfasst),
  3. findet den Takt (Taktlaenge und Zaehlzeit "1" aus Betonung: tiefe Toene, lange Noten),
  4. schreibt eine neue Datei: Division 480, je Takt ein Tempo-Ereignis, Taktart-Meta, Noten an
     die Taktposition verschoben. Die Echtzeit bleibt erhalten (Noten klingen genau wie vorher),
     nur Takte und Tempo sind jetzt in jedem MIDI-Editor richtig.

Aufruf:
    python tools/midi_tempo.py extracted/audio/music/TEMPLE.mid -o extracted/audio/music_tempo
    python tools/midi_tempo.py extracted/audio/music/*.mid -o extracted/audio/music_tempo
Korrekturen je Stueck: --bpm (Tempo vorgeben, sonst Schaetzung), --bpb (Schlaege je Takt),
--down N (Zaehlzeit 1 um N Schlaege verschieben).
Bericht: <ausgabe>/report.json (Tempo je Takt, Qualitaet, Alternativen).
"""
import argparse
import glob
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve

TICKS_PRO_SEK = 120.0          # Zeitbasis der Eingabe (Division 60, Tempo 500000)
PPQ = 480                       # Division der Ausgabe
SIGMA = 1.5                     # Ungenauigkeit eines Einsatzes in Ticks (Rundung der Umrechnung)
FENSTER = 3                     # Einsaetze bis so viele Ticks vor dem Schlag gehoeren noch dazu
# Rasterstellen innerhalb eines Schlags (Bruchteil) und ihr Gewicht
STELLEN = [(0.0, 1.0), (0.5, 0.8), (0.25, 0.5), (0.75, 0.5), (1 / 3, 0.45), (2 / 3, 0.45)]
BPM_BEREICH = (48.0, 170.0)
TEMPO_STRAFE = 400.0            # Strafe fuer Abweichung des Schlagabstands vom Gesamttempo


# ---------------------------------------------------------------- MIDI lesen

def lies_midi(data: bytes):
    """-> (division, [(tick, status, bytes)]) fuer alle Spuren zusammen, ohne End-of-Track."""
    if data[:4] != b"MThd":
        raise ValueError("kein MIDI")
    _fmt, ntrk, div = struct.unpack(">HHH", data[8:14])
    if div & 0x8000:
        raise ValueError("SMPTE-Division nicht unterstuetzt")
    i = 14
    ev = []
    for _ in range(ntrk):
        if data[i:i + 4] != b"MTrk":
            raise ValueError("MTrk erwartet")
        n = struct.unpack_from(">I", data, i + 4)[0]
        p, ende, t, status = i + 8, i + 8 + n, 0, 0
        while p < ende:
            dt = 0
            while True:
                b = data[p]
                p += 1
                dt = (dt << 7) | (b & 0x7F)
                if not b & 0x80:
                    break
            t += dt
            if data[p] == 0xFF:
                typ = data[p + 1]
                l, q = 0, p + 2
                while True:
                    b = data[q]
                    q += 1
                    l = (l << 7) | (b & 0x7F)
                    if not b & 0x80:
                        break
                if typ != 0x2F:
                    ev.append((t, 0xFF, bytes([typ]) + data[q:q + l]))
                p = q + l
            elif data[p] in (0xF0, 0xF7):
                s = data[p]
                l, q = 0, p + 1
                while True:
                    b = data[q]
                    q += 1
                    l = (l << 7) | (b & 0x7F)
                    if not b & 0x80:
                        break
                ev.append((t, s, data[q:q + l]))
                p = q + l
            else:
                if data[p] & 0x80:
                    status = data[p]
                    p += 1
                n_arg = 1 if status & 0xF0 in (0xC0, 0xD0) else 2
                ev.append((t, status, data[p:p + n_arg]))
                p += n_arg
        i = ende
    return div, ev


def noten(ev, div):
    """-> Liste (start, dauer, kanal, note, anschlag) in Ticks der Eingabe (auf 1/120 s normiert)."""
    f = 60.0 / div
    offen, out = {}, []
    for t, st, d in ev:
        if st & 0xF0 == 0x90 and d[1] > 0:
            offen.setdefault((st & 0x0F, d[0]), []).append((t, d[1]))
        elif st & 0xF0 == 0x80 or (st & 0xF0 == 0x90):
            q = offen.get((st & 0x0F, d[0]))
            if q:
                t0, v = q.pop(0)
                out.append((t0 * f, (t - t0) * f, st & 0x0F, d[0], v))
    return out


# ---------------------------------------------------------------- Analyse

def einsatz_signal(nl):
    """Dichte der Einsaetze je Tick; lange Noten zaehlen mehr."""
    ende = int(max(s + d for s, d, *_ in nl)) + 2
    a = np.zeros(ende + 1)
    for s, d, ch, n, v in nl:
        a[int(round(s))] += 1.0 + 0.5 * min(d / 60.0, 3.0)
    return a


def gesamttakt(a, bpm_bereich=BPM_BEREICH):
    """Kamm-Suche: -> Liste (z-Wert, T) der besten Viertelperioden."""
    t_on = np.nonzero(a)[0].astype(float)
    w = a[t_on.astype(int)]
    lo, hi = 7200.0 / bpm_bereich[1], 7200.0 / bpm_bereich[0]
    res = []
    for T in np.arange(lo, hi, 0.25):
        ph = np.arange(0, int(T) + 1, 1.0)
        pos = ((t_on[:, None] - ph[None, :]) / T) % 1.0
        sc = np.zeros_like(pos)
        for L, g in STELLEN:
            d = np.minimum(np.abs(pos - L), 1 - np.abs(pos - L)) * T
            sc += g * np.exp(-0.5 * (d / SIGMA) ** 2)
        s = (w[:, None] * sc).sum(0)
        # Anteil des Einsatzgewichts, der ueber dem Zufallsniveau (Mittel ueber alle Phasen) auf dem
        # Raster liegt; anders als ein z-Wert nicht von der Spitzigkeit der Kurve abhaengig
        z = (s.max() - s.mean()) / w.sum()
        bpm = 7200.0 / T
        prior = math.exp(-0.5 * (math.log2(bpm / 100.0) / 0.8) ** 2)
        res.append((z * prior, z, T))
    res.sort(reverse=True)
    # lokale Maxima zusammenfassen: pro 4 % Tempo nur das beste
    bester, uebrig = [], []
    for r in res:
        if all(abs(r[2] / b[2] - 1) > 0.04 for b in bester):
            bester.append(r)
        if len(bester) >= 5:
            break
    return [(r[1], r[2]) for r in bester]


def kern(I):
    """Zeitkern fuer einen Schlag der Laenge I Ticks (mittelwertfrei)."""
    d = np.arange(-FENSTER, I - FENSTER, dtype=float)
    k = np.zeros_like(d)
    for L, g in STELLEN:
        k += g * np.exp(-0.5 * ((d - L * I) / SIGMA) ** 2)
    c = sum(g for _, g in STELLEN) * SIGMA * math.sqrt(2 * math.pi) / I
    return k - c


def schlaege_verfolgen(a, T, strafe=TEMPO_STRAFE):
    """Viterbi ueber Schlagpositionen -> Array der Schlagzeiten (Ticks, ganzzahlig)."""
    n = len(a)
    I_lo, I_hi = int(round(T * 0.75)), int(round(T * 1.3))
    Is = np.arange(I_lo, I_hi + 1)
    apad = np.concatenate([np.zeros(FENSTER), a, np.zeros(I_hi + 2)])
    E = np.zeros((len(Is), n + 1))
    for j, I in enumerate(Is):
        o = fftconvolve(apad, kern(int(I))[::-1], mode="valid")
        E[j, :min(n + 1, len(o))] = o[:n + 1]
    pen = strafe * ((Is - T) / T) ** 2
    best = np.full(n + I_hi + 2, -1e18)
    pred = np.zeros(n + I_hi + 2, dtype=np.int32)
    best[:I_hi] = 0.0
    last_note = int(np.nonzero(a)[0].max())
    for x in range(0, n + 1):
        if best[x] < -1e17:
            continue
        cand = best[x] + E[:, x] - pen
        tgt = x + Is
        m = cand > best[tgt]
        best[tgt[m]] = cand[m]
        pred[tgt[m]] = x
    # Ende: letzter Schlag nahe oder hinter der letzten Note
    zone = np.arange(max(last_note - I_hi, 0), n + I_hi + 2)
    xe = int(zone[np.argmax(best[zone])])
    beats = [xe]
    while best[beats[-1]] == 0.0 and beats[-1] < I_hi:  # Startfenster
        break
    while True:
        x = int(pred[beats[-1]])
        if x == 0 and beats[-1] < I_hi and best[beats[-1]] == 0.0:
            break
        if best[beats[-1]] == 0.0 and beats[-1] < I_hi:
            break
        beats.append(x)
        if x < I_hi and best[x] == 0.0:
            break
    return np.array(sorted(set(beats)), dtype=float)


def schlaege_ergaenzen(b, bis, ab):
    """Schlagliste nach vorn (bis Zeit <= ab) und hinten (>= bis) mit dem Nachbarabstand fortsetzen."""
    b = list(b)
    dv = max(b[1] - b[0], 20) if len(b) > 1 else 60
    while b[0] > ab:
        b.insert(0, b[0] - dv)
    dh = max(b[-1] - b[-2], 20) if len(b) > 1 else 60
    while b[-1] < bis:
        b.append(b[-1] + dh)
    return np.array(b)


def betonung(b, nl):
    """Betonung je Schlag aus Einsaetzen: tiefe Toene, lange Noten, Schlagzeug-Bassdrum."""
    s = np.zeros(len(b))
    for st, d, ch, n, v in nl:
        k = int(np.argmin(np.abs(b - st)))
        T = (b[min(k + 1, len(b) - 1)] - b[max(k - 1, 0)]) / max(min(k + 1, len(b) - 1) - max(k - 1, 0), 1)
        if abs(b[k] - st) > FENSTER + 1:
            continue
        w = 1.0 + min(d / T, 4.0)
        if ch == 9:
            w += 3.0 if n in (35, 36) else 0.0
        elif n < 48:
            w += 1.5
        s[k] += w
    return s


def takt_finden(s, kandidaten=(4, 3, 2, 6)):
    """-> (bpb, Zaehlzeit-1-Versatz, [(bpb, Kontrast, versatz)])"""
    res = []
    for bpb in kandidaten:
        if len(s) < bpb * 3:
            continue
        best = None
        for q in range(bpb):
            m = (np.arange(len(s)) % bpb) == q
            if m.sum() < 2:
                continue
            c = (s[m].mean() - s[~m].mean()) / (s.std() + 1e-9)
            if best is None or c > best[0]:
                best = (c, q)
        if best:
            res.append((bpb, best[0], best[1]))
    prior = {4: 1.0, 3: 0.8, 2: 0.7, 6: 0.7}
    res.sort(key=lambda r: -(r[1] * prior.get(r[0], 0.7)))
    return res[0][0], res[0][2], res


def rasterguete(nl, b):
    """Anteil der Einsaetze (gewichtet), die im Taktraster der verfolgten Schlaege auf einer Stelle
    aus Viertel/Achtel/Sechzehntel/Triole liegen; Zufallsniveau zum Vergleich."""
    treffer = 0.0
    for st, *_ in nl:
        k = int(np.searchsorted(b, st, side="right")) - 1
        if k < 0 or k + 1 >= len(b):
            continue
        I = b[k + 1] - b[k]
        fr = (st - b[k]) / I
        d = min(min(abs(fr * I - L * I), abs(fr * I - L * I - I), abs(fr * I - L * I + I))
                for L in (0, 1 / 4, 1 / 3, 1 / 2, 2 / 3, 3 / 4))
        treffer += d <= 2.0
    zufall = 6 * 2 * 2.0 / np.median(np.diff(b))
    return treffer / max(len(nl), 1), min(zufall, 1.0)


# ---------------------------------------------------------------- Schreiben

def vlq(n):
    if n < 0:
        raise ValueError("negative Delta-Zeit")
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


def schreibe(ev, div, b, bpb, ab_schlag, pfad):
    """Neue Datei: Zeit t (Eingabe-Ticks) -> Musikposition ueber die Schlaege b ab Schlag ab_schlag."""
    bb = b[ab_schlag:]
    musik = np.arange(len(bb)) * PPQ

    def abb(t):
        t = np.asarray(t, dtype=float)
        # linear zwischen Schlaegen, ausserhalb mit dem Randabstand fortgesetzt
        m = np.interp(t, bb, musik)
        lo, hi = t < bb[0], t > bb[-1]
        if np.any(lo):
            m = np.where(lo, (t - bb[0]) / (bb[1] - bb[0]) * PPQ, m)
        if np.any(hi):
            m = np.where(hi, musik[-1] + (t - bb[-1]) / (bb[-1] - bb[-2]) * PPQ, m)
        return np.rint(m).astype(int)

    f = 60.0 / div
    out = []
    for k, (t, st, d) in enumerate(ev):
        if st == 0xFF and d[0] in (0x51, 0x58):
            continue
        rang = 0 if (st & 0xF0 == 0x80 or (st & 0xF0 == 0x90 and len(d) > 1 and d[1] == 0)) else 1
        out.append((max(int(abb(t * f)), 0), rang, k, st, d))  # Einsaetze bis 3 Ticks vor Taktbeginn
    # Tempo je Takt (Abstand der Schlaege -> Mikrosekunden pro Viertel), Taktart
    n_takte = (len(bb) - 1) // bpb
    meta = [(0, -1, -2, 0xFF, bytes([0x58, bpb, 2, 24, 8]))]
    bpm_takt = []
    for k in range(max(n_takte, 1)):
        i0, i1 = k * bpb, min((k + 1) * bpb, len(bb) - 1)
        if i1 <= i0:
            break
        us = (bb[i1] - bb[i0]) / (i1 - i0) / TICKS_PRO_SEK * 1e6
        bpm_takt.append(60e6 / us)
        meta.append((i0 * PPQ, -1, -1, 0xFF, bytes([0x51]) + struct.pack(">I", int(round(us)))[1:]))
    spur = bytearray()
    last = 0
    ende = max(e[0] for e in out)
    for t, _r, _k, st, d in sorted(meta + out, key=lambda e: (e[0], e[1], e[2])):
        spur += vlq(t - last)
        last = t
        if st == 0xFF:
            spur += bytes([0xFF, d[0]]) + vlq(len(d) - 1) + d[1:]
        elif st in (0xF0, 0xF7):
            spur += bytes([st]) + vlq(len(d)) + d
        else:
            spur += bytes([st]) + d
    spur += vlq(max(ende - last, 0)) + b"\xff\x2f\x00"
    Path(pfad).write_bytes(b"MThd" + struct.pack(">IHHH", 6, 0, 1, PPQ)
                           + b"MTrk" + struct.pack(">I", len(spur)) + bytes(spur))
    return bpm_takt


# ---------------------------------------------------------------- Hauptablauf

def zeichne(pfad, name, nl, b, ab, bpb, bpm_takt):
    """Pianoroll (Echtzeit) mit Schlag- und Taktlinien, darunter das Tempo je Takt."""
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, (ax, bx) = plt.subplots(2, 1, figsize=(18, 8), sharex=True,
                                 gridspec_kw={"height_ratios": [3, 1]})
    for st, d, ch, n, v in nl:
        ax.plot([st / TICKS_PRO_SEK, (st + d) / TICKS_PRO_SEK], [n, n],
                color="C3" if ch == 9 else "C0", lw=2, solid_capstyle="butt")
    for i in range(ab, len(b)):
        zeit = b[i] / TICKS_PRO_SEK
        takt = (i - ab) % bpb == 0
        for a_ in (ax, bx):
            a_.axvline(zeit, color="k" if takt else "0.8", lw=0.9 if takt else 0.5, zorder=0)
        if takt:
            ax.text(zeit, 1.0, str((i - ab) // bpb + 1), transform=ax.get_xaxis_transform(),
                    fontsize=6, va="bottom")
    ax.set_title("%s  (%d/4)" % (name, bpb))
    ax.set_ylabel("MIDI-Note (rot = Schlagzeug)")
    zt = [b[ab + k * bpb] / TICKS_PRO_SEK for k in range(len(bpm_takt))]
    bx.step(zt, bpm_takt, where="post", color="C2")
    bx.set_ylabel("BPM")
    bx.set_xlabel("Sekunden (Originalzeit)")
    fig.tight_layout()
    fig.savefig(pfad, dpi=90)
    plt.close(fig)


def bearbeite(pfad, aus, bpm=None, bpb=None, down=0, bild=False, strafe=TEMPO_STRAFE):
    div, ev = lies_midi(Path(pfad).read_bytes())
    nl = noten(ev, div)
    if not nl:
        return {"name": Path(pfad).stem, "fehler": "keine Noten"}
    a = einsatz_signal(nl)
    if bpm:
        T = 7200.0 / bpm
        kand = []
    else:
        kand = gesamttakt(a)
        # jeden Kandidaten verfolgen und nach Rasterguete ueber Zufall (mit leichter Tempo-Vorliebe) waehlen
        besten = None
        for z, Tk in kand:
            bk = schlaege_verfolgen(a, Tk, strafe)
            g, zu = rasterguete(nl, bk)
            gew = (g - zu) * math.exp(-0.5 * (math.log2(7200.0 / Tk / 100.0) / 1.2) ** 2)
            if besten is None or gew > besten[0]:
                besten = (gew, Tk, bk)
        T = besten[1]
    b = besten[2] if (not bpm and besten) else schlaege_verfolgen(a, T, strafe)
    erste = min(s for s, *_ in nl)
    letzte = max(s + d for s, d, *_ in nl)
    b = schlaege_ergaenzen(b, letzte, erste)
    s = betonung(b, nl)
    if bpb:
        _, q, takte = bpb, None, []
        m = [(np.arange(len(s)) % bpb == q2) for q2 in range(bpb)]
        q = int(np.argmax([(s[x].mean() - s[~x].mean()) for x in m]))
        takte = [(bpb, 0.0, q)]
    else:
        bpb, q, takte = takt_finden(s)
    q = (q + down) % bpb
    # Ursprung: spaetester Taktanfang, der nicht nach der ersten Note liegt
    erlaubt = [i for i in range(len(b)) if i % bpb == q and b[i] <= erste + FENSTER]
    ab = erlaubt[-1] if erlaubt else q
    bpm_takt = schreibe(ev, div, b, bpb, ab, Path(aus) / (Path(pfad).stem + ".mid"))
    gz, zz = rasterguete(nl, b)
    bm = np.median(bpm_takt)
    if bild:
        zeichne(Path(aus) / (Path(pfad).stem + ".png"), Path(pfad).stem, nl, b, ab, bpb, bpm_takt)
    return {
        "name": Path(pfad).stem,
        "bpm_median": round(float(bm), 1),
        "bpm_min": round(float(min(bpm_takt)), 1),
        "bpm_max": round(float(max(bpm_takt)), 1),
        "takte": len(bpm_takt),
        "bpb": int(bpb),
        "takt_alternativen": [(int(x), round(float(c), 2)) for x, c, _ in takte],
        "taktzeit_1_ticks": round(float(b[ab]), 1),
        "erste_note_ticks": round(float(erste), 1),
        "rasterguete": round(gz, 3),
        "zufallsniveau": round(zz, 3),
        "tempo_alternativen_bpm": [(round(7200 / t, 1), round(float(z), 1)) for z, t in kand],
        "anteil_takte_innerhalb_2pct": round(float(np.mean(np.abs(np.array(bpm_takt) / bm - 1) < 0.02)), 2),
        "bpm_je_takt": [round(float(x), 1) for x in bpm_takt],
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("dateien", nargs="+")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--bpm", type=float, help="Tempo vorgeben (statt Schaetzung)")
    ap.add_argument("--bpb", type=int, help="Schlaege je Takt vorgeben")
    ap.add_argument("--down", type=int, default=0, help="Zaehlzeit 1 um N Schlaege verschieben")
    ap.add_argument("--bild", action="store_true", help="je Stueck ein PNG (Pianoroll, Takte, Tempo)")
    ap.add_argument("--steif", type=float, default=2000.0,
                    help="Strafe fuer Tempoabweichung (hoeher = gleichmaessigeres Tempo)")
    ap.add_argument("--korrekturen", default=str(Path(__file__).with_name("midi_tempo_korrekturen.json")),
                    help='JSON {"TEMPLE": {"bpm": 120, "bpb": 4, "down": 0, "steif": 4000}, ...}')
    a = ap.parse_args()
    kf = Path(a.korrekturen)
    korrekturen = json.loads(kf.read_text(encoding="utf-8")) if kf.exists() else {}
    Path(a.out).mkdir(parents=True, exist_ok=True)
    dateien = [f for p in a.dateien for f in (sorted(glob.glob(p)) or [p])]
    rep = []
    for f in dateien:
        ue = korrekturen.get(Path(f).stem, {})
        r = bearbeite(f, a.out, a.bpm or ue.get("bpm"), a.bpb or ue.get("bpb"),
                      a.down or ue.get("down", 0), a.bild, ue.get("steif", a.steif))
        rep.append(r)
        if "fehler" in r:
            print(r["name"], r["fehler"])
            continue
        print("%-12s %6.1f BPM (%.0f-%.0f)  %2d Takte %d/4  Raster %.0f%% (Zufall %.0f%%)  "
              "Takte +-2%%: %.0f%%  Alt: %s"
              % (r["name"], r["bpm_median"], r["bpm_min"], r["bpm_max"], r["takte"], r["bpb"],
                 100 * r["rasterguete"], 100 * r["zufallsniveau"],
                 100 * r["anteil_takte_innerhalb_2pct"],
                 ", ".join("%g" % x[0] for x in r["tempo_alternativen_bpm"][1:4])))
    Path(a.out, "report.json").write_text(json.dumps(rep, indent=1, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
