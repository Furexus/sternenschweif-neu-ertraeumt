class_name EngineTablesDSA
extends RefCounted
## Tabellen einzelner Orte und Ereignisse von *Sternenschweif*, die die Engine-Funktionen (`EventEngine`) benutzen
## (G18.9, CODE_DURCHSICHT S2): Sie bleiben Engine-Funktionen des Originals (Nutzerentscheidung 03.11.2026), stehen
## aber hier, damit sichtbar ist, was allgemein und was DSA ist.

## Der späte Gast isst vom ersten Essbaren: von Lakritze 5, von Bonbons 10, sonst 1
const GUEST_PORTIONS := {89: 5, 90: 10}
## Pelz an den Händen (DUNGEONS.md BA-3): brennend 1–5, je Stunde FF −1 und 1 LE, Stufe +1
const FUR_LAST := 5
## Spinnennetze BLUT2 (BZ2-17): Zeit 50 − (KK₁ + KK₂ + 1) Minuten; danach Kachel 0x74 (zerschnittenes Netz
## Z2WEB2), wenn vorher 0x55 (Z2WEB1) stand, sonst 0x75 (dasselbe gedreht)
const WEB_MINUTES := 50
const WEB_INTACT := 0x55
const WEB_TORN := 0x74
const WEB_TORN_TURNED := 0x75
## Geröll und verschüttete Gänge BINGE4 (B4-13): Kachel K4FLOOR2 je Feld (Automap-Bild),
## (−1, −1) = alle übrigen Felder
const RUBBLE_MODEL := "K4RUBBLE.3D"
const RUBBLE_TILES := {Vector2i(3, 2): 7, Vector2i(13, 5): 7, Vector2i(1, 6): 7, Vector2i(13, 3): 7,
	Vector2i(15, 4): 10, Vector2i(-1, -1): 8}
const BURIED_TILES := {Vector2i(1, 4): 7, Vector2i(1, 5): 7, Vector2i(13, 4): 7, Vector2i(14, 4): 8,
	Vector2i(12, 1): 8, Vector2i(11, 1): 8, Vector2i(10, 1): 8, Vector2i(2, 3): 8, Vector2i(9, 5): 8,
	Vector2i(1, 3): 9, Vector2i(-1, -1): 10}
