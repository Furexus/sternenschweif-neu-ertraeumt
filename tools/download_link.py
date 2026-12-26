#!/usr/bin/env python3
"""download_link.py - „Herunterladen“ in README.md und README.en.md direkt auf die ZIP-Datei des neuesten Releases setzen

    python tools/download_link.py              # neuestes veröffentlichtes Release suchen, prüfen, Links setzen

Nach jedem Release aufrufen, sobald es auf GitHub veröffentlicht ist, danach committen. GitHub kennt keinen festen Link auf eine
Datei, deren Name die Version enthält; deshalb steht die Version im Link. Er wird nur gesetzt, wenn die Datei wirklich online ist.
"""
import re
import sys
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SEITE = "https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases"
KNOPF = re.compile(r"(\[\*\*⬇ [^\]]+\*\*\]\()[^)]+(\))")


def kopf(adresse):
    anfrage = urllib.request.Request(adresse, method="HEAD", headers={"User-Agent": "download-link"})
    return urllib.request.urlopen(anfrage, timeout=30)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    marke = kopf(SEITE + "/latest").url.rsplit("/", 1)[1]
    adresse = "%s/download/%s/Sternenschweif-%s.zip" % (SEITE, marke, marke.removeprefix("v"))
    groesse = int(kopf(adresse).headers["Content-Length"])   # wirft einen Fehler, wenn die Datei fehlt
    for name in ("README.md", "README.en.md"):
        datei = REPO / name
        text = datei.read_bytes().decode("utf-8")
        neu, anzahl = KNOPF.subn(lambda m: m[1] + adresse + m[2], text)
        if anzahl != 1:
            sys.exit("%s: Download-Knopf nicht gefunden" % name)
        datei.write_bytes(neu.encode("utf-8"))
    print("%s (%.0f MB)" % (adresse, groesse / 1048576))


if __name__ == "__main__":
    main()
