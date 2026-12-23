# -*- coding: utf-8 -*-
"""reise_godot.py - Weltkarte der Ueberlandreise als Godot-Szene (T5.10, G10.1).

Nutzerentscheidung (03.10.2026, docs/VISION_UND_ROADMAP.md "M4 - Entscheidung
Wegenetz"): Wege nicht pixelgenau, sondern als Line2D-Vektoren ueber der Karte;
je Route ein Line2D, an Kreuzungen identische End-/Startpunkte. G10.1 (25.10.2026):
eigene Klassen statt Metadaten (godot/travel/).

Quellen:
  tools/daten/routes.json          Routenpunkte (ROUTES.DAT)
  tools/daten/reise.json            Kreuzungen und Kanten (SECTION.DAT, POINT.DAT)
  godot/data/dsa/events/reise_*.devt      feste Reiseereignisse (A n = Abschnitt n, P n = Kreuzung n)
  extracted/STAR/AIF/ORKLAND.png          Kartenbild (nlt.py unpack)

Ausgabe (Originaldaten, nicht committen):
  <ziel>/orkland.png                      Kartenbild
  <ziel>/world_map.tscn                   WorldMap (godot/travel/world_map.gd):
      Map        Sprite2D, so verschoben, dass Routenkoordinaten = Szenenkoordinaten
                 (Rand der Karte 16/20 wird abgezogen)
      Routes     je Abschnitt eine TravelRoute "Route_nnn" (SECTION Byte 0-9 als @export)
      Junctions  je Kreuzung eine TravelJunction "Junction_nnn" (bekannte Richtungen zu
                 Spielbeginn, Ankunft in Stadt bzw. Sumpf nach REISE.md 3)
      Places     je Ort ein TravelPlace (Staedte, Doerfer, Suempfe mit ihren Kreuzungen)
      Events     je festem Reiseereignis ein TravelEventMarker (Kreuzung bzw. Route + Anteile)

Die Szene ist reine Pipeline-Ausgabe (Nutzerentscheidung 12.11.2026, G18.7) und wird immer neu
geschrieben; Handarbeit daran ist nicht zulaessig. Die Ereignismarker unter `Events` kommen aus den
Editor-Dateien (auch die Zufallsereignisse je zugeordneter Strecke).

Die Punkte werden mit Ramer-Douglas-Peucker vereinfacht (Toleranz --toleranz,
Standard 1 Pixel); erster und letzter Punkt liegen exakt auf der Kreuzung.
Nicht exportiert: der Dummy 109, die Bootsanleger-Uebergaenge 255 (47 -> 196) und 256
(48 -> 197) - Laenge 0, Richtung N kollidiert an 196/197 mit Abschnitt 26, das Boot legt die
Reise selbst an (G10.2) - und 260 (10 -> 44, Laenge 0, Kreuzung 10 ist sonst unerreichbar).
Vertauschte Routen (257) werden umgedreht.

Aufruf: python tools/reise_godot.py [-o godot/assets/nlt/travel] [--toleranz 1.0]
"""
import argparse
import json
import math
import os
import re
import shutil
import sys

from PIL import Image

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def rand(im):
    """(links, oben): Breite des schwarzen Rands der Weltkarte (die Wegkoordinaten zählen ohne Rand)"""
    px = im.load()
    w, h = im.size
    dunkel = lambda c: sum(c[:3]) < 30          # noqa: E731
    links = next(x for x in range(w) if not dunkel(px[x, h // 2]))
    oben = next(y for y in range(h) if not dunkel(px[w // 2, y]))
    return links, oben


# Linienfarbe je Landschaft (nur zur Unterscheidung im Editor)
FARBEN = {
    "Steppe": (0.95, 0.85, 0.35),
    "Wald": (0.30, 0.75, 0.30),
    "Flussaue": (0.45, 0.80, 0.70),
    "Sumpf": (0.55, 0.45, 0.25),
    "Gebirge": (0.85, 0.85, 0.85),
    "Bergtal": (0.70, 0.60, 0.80),
    "Wasser (Boot)": (0.30, 0.55, 1.00),
    "Wasser (Fähre)": (0.20, 0.35, 0.90),
}
LANDSCHAFT_EN = {
    "Steppe": "steppe", "Wald": "forest", "Flussaue": "river_meadow", "Sumpf": "swamp",
    "Gebirge": "mountains", "Bergtal": "mountain_valley", "Wasser (Boot)": "water_boat",
    "Wasser (Fähre)": "water_ferry",
}


def rdp(pts, eps):
    """Ramer-Douglas-Peucker; behaelt ersten und letzten Punkt."""
    if len(pts) < 3:
        return list(pts)
    (x1, y1), (x2, y2) = pts[0], pts[-1]
    lang = math.hypot(x2 - x1, y2 - y1)
    best, idx = -1.0, 0
    for i in range(1, len(pts) - 1):
        x, y = pts[i]
        if lang == 0:
            d = math.hypot(x - x1, y - y1)
        else:
            d = abs((y2 - y1) * x - (x2 - x1) * y + x2 * y1 - y2 * x1) / lang
        if d > best:
            best, idx = d, i
    if best <= eps:
        return [pts[0], pts[-1]]
    return rdp(pts[:idx + 1], eps)[:-1] + rdp(pts[idx:], eps)


# Ankunft beim Erreichen einer Kreuzung: Karte, Feld, Blick (0 N, 1 O, 2 S, 3 W);
# Staedte und Sumpf wie im Original (REISE.md 3)
ANKUNFT = {
    1: ("KVIRASIM", 16, 16, 2),
    2: ("GASHOK", 13, 2, 0), 3: ("GASHOK", 9, 29, 2), 4: ("GASHOK", 17, 18, 3),
    5: ("FINSTER", 29, 12, 3),
    7: ("LOWANGEN", 12, 42, 3), 9: ("LOWANGEN", 6, 5, 0), 103: ("LOWANGEN", 23, 19, 0),
    12: ("TIEFHUS", 23, 35, 2), 13: ("TIEFHUS", 23, 7, 0), 14: ("TIEFHUS", 32, 7, 3),
    15: ("TIEFHUS", 10, 6, 1), 16: ("TIEFHUS", 14, 8, 2),
    19: ("TJOLMAR", 13, 20, 1), 20: ("TJOLMAR", 17, 4, 0),
    44: ("NATURE", 41, 31, 2), 45: ("NATURE", 0, 6, 0), 97: ("NATURE", 47, 6, 1),
    119: ("NATURE", 35, 0, 0), 132: ("NATURE", 24, 31, 2), 133: ("NATURE", 3, 31, 2),
    134: ("NATURE", 0, 16, 0),
}
# Orte: Name, Kuerzel, Art (TravelPlace.Kind: 0 Stadt, 1 Dorf, 2 Dungeon), Kreuzungen.
# Doerfer und Huetten (21-32, 183) haben keine eigene Karte, sie sind Punktereignisse (REISE.md 7).
ORTE = [
    ("Kvirasim", "Kv", 0, [1]), ("Gashok", "Ga", 0, [2, 3, 4]), ("Finsterkoppen", "Fi", 0, [5]),
    ("Lowangen", "Lo", 0, [7, 9, 103]), ("Tiefhusen", "Ti", 0, [12, 13, 14, 15, 16]),
    ("Tjolmar", "Tj", 0, [19, 20]), ("Rorkvell", "Ro", 1, [17, 18]),
    ("Aumond", "Au", 1, [21]), ("Hillhaus", "Hh", 1, [22]), ("Neulowangen", "Nl", 1, [23]),
    ("Reichsend", "Re", 1, [24]), ("Nordhag", "Nh", 1, [25]), ("Yrramis", "Yr", 1, [26]),
    ("Arsingen", "Ar", 1, [27]), ("Svellmia", "Sv", 1, [28]), ("Sibra", "Si", 1, [29]),
    ("Hilvalla", "Hv", 1, [30]), ("Norhus", "No", 1, [31]), ("Hiltorp", "Hi", 1, [32]),
    ("Hütte am Waldsee", "Hü", 1, [183]),
    ("Sümpfe des Vergessens", "Su", 2, [44, 45, 97, 119, 132, 133, 134]),
]
# Nicht exportierte Abschnitte (siehe Kopf)
AUSGELASSEN = {109, 255, 256, 260}
EREIGNISSE = os.path.join(REPO, "godot", "data", "dsa", "events")
SKRIPTE = {"map": "world_map", "route": "travel_route", "junction": "travel_junction",
           "place": "travel_place", "event": "travel_event_marker"}


# Abschnittsereignisse, die bei Byte 8 ab 50 zusätzlich auf halber Strecke laufen: ihre Zweige für Phase Mitte sind im
# Original nie erreichbar (Nutzerentscheidung 27.11.2026, docs/regeln/ABWEICHUNGEN_DSA2.md F71)
AUCH_MITTE = {110, 138}


def anteile(ereignis):
    """Anteile entlang der Route, an denen das Abschnittsereignis laeuft (SECTION Byte 8)."""
    if ereignis >= 50:
        return [1 / 30, 29 / 30, 1.0]
    return [0.5]


def punkt_bei(pts, anteil):
    """Punkt beim Anteil der Pixellaenge entlang der Linie (wie TravelRoute.point_at)."""
    laengen = [0.0]
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        laengen.append(laengen[-1] + math.hypot(x2 - x1, y2 - y1))
    ziel = anteil * laengen[-1]
    for i in range(1, len(pts)):
        if laengen[i] >= ziel:
            teil = laengen[i] - laengen[i - 1]
            t = 0 if teil == 0 else (ziel - laengen[i - 1]) / teil
            return (pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * t,
                    pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * t)
    return pts[-1]


def ereignis_ids(datei):
    return [e["id"] for e in json.load(open(os.path.join(EREIGNISSE, datei), encoding="utf-8"))["events"]]


def zahl(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")


def zahl_genau(v):
    return repr(v)


def szene(reise, routen, knoten, dx, dy, res, toleranz):
    """Text der world_map.tscn und eine Zusammenfassung."""
    L = ['[gd_scene load_steps=7 format=3]', '',
         '[ext_resource type="Texture2D" path="%s/orkland.png" id="1_map"]' % res]
    for schluessel, datei in SKRIPTE.items():
        L.append('[ext_resource type="Script" path="res://travel/%s.gd" id="%s"]' % (datei, schluessel))
    L += ['', '[node name="WorldMap" type="Node2D"]', 'script = ExtResource("map")', '',
          '[node name="Map" type="Sprite2D" parent="."]',
          'texture_filter = 1',
          'position = Vector2(%d, %d)' % (-dx, -dy),
          'texture = ExtResource("1_map")',
          'centered = false', '',
          '[node name="Routes" type="Node2D" parent="."]', '']
    vorher = nachher = 0
    linien = {}
    kanten = {}
    for k in sorted(reise["kanten"], key=lambda k: k["index"]):
        if k["index"] in AUSGELASSEN:
            continue
        pts = [tuple(p) for p in routen[k["index"]]]
        if k["vertauscht"]:
            pts.reverse()
        pts[0], pts[-1] = knoten[k["von"]], knoten[k["nach"]]
        einfach = rdp(pts, toleranz)
        vorher += len(pts)
        nachher += len(einfach)
        linien[k["index"]] = einfach
        kanten[k["index"]] = k
        r, g, b = FARBEN[k["landschaft"]]
        L += ['[node name="Route_%03d" type="Line2D" parent="Routes"]' % k["index"],
              'points = PackedVector2Array(%s)' % ", ".join("%s, %s" % (zahl(x), zahl(y)) for x, y in einfach),
              'width = 1.5',
              'default_color = Color(%s, %s, %s, 1)' % (zahl(r), zahl(g), zahl(b)),
              'joint_mode = 2',
              'script = ExtResource("route")',
              'section = %d' % k["index"],
              'from_junction = %d' % k["von"],
              'to_junction = %d' % k["nach"],
              'dir_from = %d' % k["richtung_von"],
              'dir_to = %d' % k["richtung_nach"],
              'landscape = %d' % list(LANDSCHAFT_EN).index(k["landschaft"]),
              'street = %d' % k["strassentyp"],
              'length = %d' % k["laenge"],
              'pursuer_step = %d' % k["kraeuter_jagd"],
              'event_trigger = %d' % k["ereignis"],
              'known_at_start = %s' % ("true" if k["bekannt"] else "false"), '']
    L += ['[node name="Junctions" type="Node2D" parent="."]', '']
    bekannt = {k["id"]: k["bekannte_richtungen"] or 0 for k in reise["knoten"]}
    for kid, (x, y) in sorted(knoten.items()):
        L += ['[node name="Junction_%03d" type="Marker2D" parent="Junctions"]' % kid,
              'position = Vector2(%d, %d)' % (x, y),
              'gizmo_extents = 3.0',
              'script = ExtResource("junction")',
              'id = %d' % kid,
              'known_directions_at_start = %d' % bekannt.get(kid, 0)]
        if kid in ANKUNFT:
            karte, fx, fy, blick = ANKUNFT[kid]
            L += ['arrival_map = "%s"' % karte, 'arrival_field = Vector2i(%d, %d)' % (fx, fy),
                  'arrival_facing = %d' % blick]
        L.append('')
    L += ['[node name="Places" type="Node2D" parent="."]', '']
    for name, kuerzel, art, kids in ORTE:
        x = sum(knoten[k][0] for k in kids) / len(kids)
        y = sum(knoten[k][1] for k in kids) / len(kids)
        L += ['[node name="%s" type="Marker2D" parent="Places"]' % name.replace(" ", ""),
              'position = Vector2(%s, %s)' % (zahl(x), zahl(y)),
              'gizmo_extents = 6.0',
              'script = ExtResource("place")',
              'display_name = "%s"' % name,
              'abbreviation = "%s"' % kuerzel,
              'kind = %d' % art,
              'junctions = PackedInt32Array(%s)' % ", ".join(str(k) for k in kids), '']
    L += ['[node name="Events" type="Node2D" parent="."]', '']
    ereignis_zeilen, marker, ausgelassen = ereignisse(linien, kanten, knoten)
    L += ereignis_zeilen
    zusammenfassung = ("%d Routen, %d -> %d Punkte (Toleranz %s), %d Kreuzungen, %d Orte, %d Ereignisse"
                       " (%d ohne Route/Kreuzung)" % (len(linien), vorher, nachher, toleranz, len(knoten),
                                                     len(ORTE), marker, ausgelassen))
    return "\n".join(L), zusammenfassung


# Lage der Marker der Lager-Nachtereignisse auf ihrer Strecke (nur Anzeige)
LAGER_ANTEIL = 0.65


def ereignisse(linien, kanten, knoten):
    """Knotentext der Ereignismarker unter `Events`: Abschnittsereignisse (A n auf Route n),
    Punktereignisse (P n an Kreuzung n), Zufallsereignisse (je zugeordneter Strecke einer, in der Mitte),
    Lager-Nachtereignisse (camp_night, je Lagerstrecke einer).

    Zufallsereignisse (Kategorie overland_random): Start-Knoten `routes` (Abschnittsnummern, leer = alle
    Strecken mit Zufallsbegegnungen, SECTION Byte 8 = 0), eingeschraenkt auf `landscapes` (leer = alle)
    und ohne `routes_not`. Liefert (Zeilen, Zahl der Marker, Zahl ohne Route/Kreuzung)."""
    L = []
    marker = ausgelassen = 0
    for eid in ereignis_ids("reise_abschnitte.devt"):
        # Varianten wie reise.A78B (Regelvariante A28) haben keinen eigenen Marker: sie laufen über A78
        if not re.fullmatch(r"\d+", eid.split(".A")[1]):
            continue
        nr = int(eid.split(".A")[1])
        if nr not in linien:
            ausgelassen += 1
            continue
        teile = anteile(kanten[nr]["ereignis"])
        x, y = punkt_bei(linien[nr], teile[0])
        L += ['[node name="A%d" type="Marker2D" parent="Events"]' % nr,
              'position = Vector2(%s, %s)' % (zahl(x), zahl(y)),
              'gizmo_extents = 2.0',
              'script = ExtResource("event")',
              'event_id = "%s"' % eid,
              'event_file = "res://data/dsa/events/reise_abschnitte.devt"',
              'section = %d' % nr,
              'fractions = PackedFloat32Array(%s)' % ", ".join(zahl_genau(t) for t in teile)]
        if nr in AUCH_MITTE:
            L.append('middle_too = true')
        L.append('')
        marker += 1
    for eid in ereignis_ids("reise_punkte.devt"):
        if not re.fullmatch(r"punkt\.P\d+", eid):
            continue  # allgemeine Ereignisse (G-Rondra) haben keinen Ort
        nr = int(eid.split(".P")[1])
        if nr not in knoten:
            ausgelassen += 1
            continue
        x, y = knoten[nr]
        L += ['[node name="P%d" type="Marker2D" parent="Events"]' % nr,
              'position = Vector2(%d, %d)' % (x, y),
              'gizmo_extents = 2.0',
              'script = ExtResource("event")',
              'event_id = "%s"' % eid,
              'event_file = "res://data/dsa/events/reise_punkte.devt"',
              'junction = %d' % nr, '']
        marker += 1
    for datei in sorted(os.listdir(EREIGNISSE)):
        if not datei.endswith(".devt"):
            continue
        daten = json.load(open(os.path.join(EREIGNISSE, datei), encoding="utf-8"))
        if daten.get("category") != "overland_random":
            continue
        for e in daten["events"]:
            start = e["nodes"]["start"] if isinstance(e["nodes"], dict) else e["nodes"][0]
            landschaften = set(start.get("landscapes") or [])
            nur = {int(r) for r in start.get("routes") or [] if str(r).strip().isdigit()}
            nie = {int(r) for r in start.get("routes_not") or [] if str(r).strip().isdigit()}
            for nr in sorted(linien):
                k = kanten[nr]
                if nur and nr not in nur:
                    continue
                # auch Strecken mit Abschnittsereignis: sobald ihr Auslöser (SECTION Byte 8) auf 0 fällt, gibt es dort
                # Zufallsbegegnungen (TravelMode prüft den laufenden Wert)
                if not nur and landschaften and LANDSCHAFT_EN[k["landschaft"]] not in landschaften:
                    continue
                if nr in nie:
                    continue
                x, y = punkt_bei(linien[nr], 0.5)
                L += ['[node name="Z_%s_%d" type="Marker2D" parent="Events"]' % (e["id"].split(".")[-1], nr),
                      'position = Vector2(%s, %s)' % (zahl(x), zahl(y)),
                      'gizmo_extents = 2.0',
                      'script = ExtResource("event")',
                      'event_id = "%s"' % e["id"],
                      'event_file = "res://data/dsa/events/%s"' % datei,
                      'section = %d' % nr,
                      'fractions = PackedFloat32Array(0.5)',
                      'random = true', '']
                marker += 1
    # Eigene feste Ereignisse (reise_eigene.devt, A97): Start-Knoten `routes` (Abschnitte) und `fraction` (Anteil, an dem
    # das Ereignis bei jedem Durchgang läuft); je Strecke ein Marker
    for datei in ("reise_eigene.devt",):
        daten = json.load(open(os.path.join(EREIGNISSE, datei), encoding="utf-8"))
        for e in daten["events"]:
            start = e["nodes"]["start"] if isinstance(e["nodes"], dict) else e["nodes"][0]
            anteil = float(start.get("fraction", 0.5))
            for nr in sorted(int(r) for r in start.get("routes") or []):
                if nr not in linien:
                    ausgelassen += 1
                    continue
                x, y = punkt_bei(linien[nr], anteil)
                L += ['[node name="F_%s_%d" type="Marker2D" parent="Events"]' % (e["id"].split(".")[-1], nr),
                      'position = Vector2(%s, %s)' % (zahl(x), zahl(y)),
                      'gizmo_extents = 2.0',
                      'script = ExtResource("event")',
                      'event_id = "%s"' % e["id"],
                      'event_file = "res://data/dsa/events/%s"' % datei,
                      'section = %d' % nr,
                      'fractions = PackedFloat32Array(%s)' % zahl_genau(anteil),
                      'fixed = true', '']
                marker += 1
    # Lager-Nachtereignisse (Kategorie camp_night, Phase night): je Lagerstrecke ein Marker etwas neben der
    # Mitte (damit er nicht auf dem Zufallsmarker liegt)
    for datei in sorted(os.listdir(EREIGNISSE)):
        if not datei.endswith(".devt"):
            continue
        daten = json.load(open(os.path.join(EREIGNISSE, datei), encoding="utf-8"))
        if daten.get("category") != "camp_night":
            continue
        for e in daten["events"]:
            start = e["nodes"]["start"] if isinstance(e["nodes"], dict) else e["nodes"][0]
            if start.get("camp_phase", "night") != "night":
                continue
            nur = {int(r) for r in start.get("routes") or [] if str(r).strip().isdigit()}
            nie = {int(r) for r in start.get("routes_not") or [] if str(r).strip().isdigit()}
            for nr in sorted(nur - nie):
                if nr not in linien:
                    continue
                x, y = punkt_bei(linien[nr], LAGER_ANTEIL)
                L += ['[node name="L_%s_%d" type="Marker2D" parent="Events"]' % (e["id"].split(".")[-1], nr),
                      'position = Vector2(%s, %s)' % (zahl(x), zahl(y)),
                      'gizmo_extents = 2.0',
                      'script = ExtResource("event")',
                      'event_id = "%s"' % e["id"],
                      'event_file = "res://data/dsa/events/%s"' % datei,
                      'section = %d' % nr,
                      'fractions = PackedFloat32Array(%s)' % zahl_genau(LAGER_ANTEIL),
                      'camp = true', '']
                marker += 1
    return L, marker, ausgelassen


def _netz(reise, routen, knoten, toleranz):
    """(linien, kanten, knoten) wie in `szene`: vereinfachte Routen und Kanten je Abschnitt."""
    linien, kanten = {}, {}
    for k in reise["kanten"]:
        if k["index"] in AUSGELASSEN:
            continue
        pts = [tuple(p) for p in routen[k["index"]]]
        if k["vertauscht"]:
            pts.reverse()
        pts[0], pts[-1] = knoten[k["von"]], knoten[k["nach"]]
        linien[k["index"]] = rdp(pts, toleranz)
        kanten[k["index"]] = k
    return linien, kanten, knoten


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("-o", "--ziel", default=os.path.join(REPO, "godot", "assets", "nlt", "travel"))
    ap.add_argument("--toleranz", type=float, default=1.0)
    ap.add_argument("--karte", default=os.path.join(REPO, "extracted", "STAR", "AIF", "ORKLAND.png"))
    args = ap.parse_args()

    routen = {r["index"]: r["punkte"] for r in json.load(
        open(os.path.join(REPO, "tools", "daten", "routes.json"), encoding="utf-8"))["routen"]}
    reise = json.load(open(os.path.join(REPO, "tools", "daten", "reise.json"), encoding="utf-8"))
    knoten = {k["id"]: (k["x"], k["y"]) for k in reise["knoten"]}

    os.makedirs(args.ziel, exist_ok=True)
    dx, dy = rand(Image.open(args.karte).convert("RGB"))
    shutil.copyfile(args.karte, os.path.join(args.ziel, "orkland.png"))
    res = "res://" + os.path.relpath(args.ziel, os.path.join(REPO, "godot")).replace(os.sep, "/")
    text, zusammenfassung = szene(reise, routen, knoten, dx, dy, res, args.toleranz)
    ziel = os.path.join(args.ziel, "world_map.tscn")
    with open(ziel, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("%s, Rand %d/%d -> %s" % (zusammenfassung, dx, dy, os.path.relpath(ziel, REPO)))


if __name__ == "__main__":
    main()
