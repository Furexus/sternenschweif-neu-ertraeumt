# Credits – Mitwirkende und fremde Inhalte

Hier steht alles, was nicht aus dem Projekt selbst und nicht aus
den Originaldaten des Spielers stammt – auch, wenn die Lizenz keine Nennung verlangt (fair und gern gesehen).

## Port

- Entwicklung: Quatschkopp Games

## Dank

- Ich danke für die Hilfe beim Playtesting meiner Community, insbesondere Herodra und Inso.

## Eigene Grafiken

| Datei | Werk |
|---|---|
| `godot/assets/eigen/title/dsa2_title.png` | Titelbild „Sternenschweif – Neu erträumt“ (Quatschkopp Games) |

## Fremde Grafiken und Schriften

| Datei | Werk | Autor | Lizenz | Quelle |
|---|---|---|---|---|
| `godot/assets/eigen/ui/diary/book.png` | „Fantasy Book“ (`spellbookForFlare.png`), Hintergrund des Tagebuchs | yd | CC0 | https://opengameart.org/content/fantasy-book |
| `godot/assets/eigen/fonts/Comfortaa.ttf` | Schrift „Comfortaa“ (Würfelfenster) | The Comfortaa Project Authors | SIL Open Font License 1.1 (`fonts/comfortaa/OFL.txt`, im Spielpaket `lizenzen/OFL.txt`) | https://github.com/alexeiva/comfortaa |
| `godot/assets/eigen/fonts/pixelrund/` | Pixelschrift „Pixelrund“ (Name und Klasse im Inventar und in der Erschaffung, Würfelfenster), aus Comfortaa abgeleitet (`tools/schrift_pixelrund.py`; der reservierte Name „Comfortaa“ darf dafür nicht verwendet werden) | The Comfortaa Project Authors; Ableitung Quatschkopp Games | SIL Open Font License 1.1 (`fonts/pixelrund/OFL.txt`) | https://github.com/alexeiva/comfortaa |
| `godot/assets/eigen/fonts/CelticTime_ger.ttf` | Schrift „Celtic Time“ (Überschriften, Knöpfe, Werte, Einrichtung) | LunarRay; zusätzliche Zeichen (`tools/schrift_celtic.py`) Quatschkopp Games | gemeinfrei, die zusätzlichen Zeichen ebenso (`fonts/CelticTime_LIZENZ.txt`, im Spielpaket `lizenzen/`) | – |

## Klänge

Die eigenen Klänge in `godot/assets/eigen/audio/` (Schritte, Türen, Truhe, Tagebuch, Menüklicks, Wetter, Orte, Gebäude)
sind gemeinfrei, überwiegend von freesound.org. Genannt werden alle Urheber in einem Block:
die Namen aus den freesound-Dateinamen (`<Nummer>__<Urheber>__…`) und Benjamin Kirk (die Dateien ohne freesound-Namen: Schritte auf Kies und Laub, Grillen, Menüklicks). Die Liste schreibt
`tools/eigene_klaenge.py` nach `godot/data/credits_sounds.json`; die Credits des Ports zeigen sie nach „Fremde Inhalte“.
Den Namen der Originaldatei trägt jede Ogg-Datei in den Metadaten (`ORIGINAL_FILENAME`).

## Werkzeuge

- Godot Engine (MIT-Lizenz): Der Lizenztext steht im Spiel am Ende der Port-Credits (`Engine.get_license_text`).
- FFmpeg (GPL-3.0, im Spielpaket unter `einrichtung/ffmpeg/`): wandelt Musik und Videos der Originaldaten beim Spieler um.
- Python, Pillow, NumPy (im Hilfsprogramm der Einrichtung): Lizenzen im Spielpaket unter `lizenzen/`.
- Bright-Eyes (Rekonstruktion von *Die Schicksalsklinge*, GPL-2.0): nur als Wissensquelle, kein Code übernommen.

## Im Spiel

Die Credits des Ports zeigt `PortCredits` (Hauptmenü, „Credits des Ports“) aus `godot/data/credits_port.json`; diese
Datei mit dieser zusammen pflegen. Die Credits des Originals (CREDITS.AIF) sind ein eigener Eintrag („Credits“).

## Marken und Original

„Das Schwarze Auge“ und die zugehörigen Namen sind eingetragene Marken der Ulisses Spiele GmbH, Waldems.
*Das Schwarze Auge: Sternenschweif* © Attic Entertainment Software, 1994. Der Port benutzt die Originaldaten nur
aus der Installation des Spielers; nichts davon liegt im Repository.
