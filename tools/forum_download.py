"""Laedt das Subforum DSA2 (fid=9) der Crystals-DSA-Foren als Roh-HTML nach extracted/forum/html.

Hoeflich: 1 Anfrage/s, setzt abgebrochene Laeufe fort (vorhandene Dateien werden uebersprungen).
Aufruf: python tools/forum_download.py [--fid 9] [--delay 1.0]
"""
import argparse, re, sys, time, urllib.request
from pathlib import Path

BASE = "https://www.crystals-dsa-foren.de/"
UA = "Mozilla/5.0 (privates Recherche-Skript, Sternenschweif-Port)"

def get(url, delay):
    for versuch in range(4):
        try:
            time.sleep(delay)
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            return urllib.request.urlopen(req, timeout=30).read().decode("utf-8", "replace")
        except Exception as e:
            print("  Fehler", url, e, file=sys.stderr)
            time.sleep(5 * (versuch + 1))
    raise SystemExit("Abbruch: " + url)

def seitenzahl(html):
    m = re.search(r"Seiten \((\d+)\)", html)
    return int(m.group(1)) if m else 1

def holen(url, datei, delay):
    if datei.exists():
        return datei.read_text(encoding="utf-8")
    html = get(url, delay)
    datei.write_text(html, encoding="utf-8")
    return html

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fid", type=int, default=9)
    ap.add_argument("--delay", type=float, default=1.0)
    a = ap.parse_args()
    out = Path(__file__).resolve().parent.parent / "extracted" / "forum" / "html"
    out.mkdir(parents=True, exist_ok=True)
    first = holen(f"{BASE}forumdisplay.php?fid={a.fid}", out / f"forum_{a.fid}_p1.html", a.delay)
    tids = []
    for p in range(1, seitenzahl(first) + 1):
        html = holen(f"{BASE}forumdisplay.php?fid={a.fid}&page={p}", out / f"forum_{a.fid}_p{p}.html", a.delay)
        for t in re.findall(r"showthread\.php\?tid=(\d+)", html):
            if t not in tids:
                tids.append(t)
        print(f"Liste Seite {p}: {len(tids)} Threads", flush=True)
    for i, t in enumerate(tids, 1):
        h = holen(f"{BASE}showthread.php?tid={t}", out / f"t{t}_p1.html", a.delay)
        for p in range(2, seitenzahl(h) + 1):
            holen(f"{BASE}showthread.php?tid={t}&page={p}", out / f"t{t}_p{p}.html", a.delay)
        print(f"Thread {i}/{len(tids)} (tid={t}) fertig", flush=True)

main()
