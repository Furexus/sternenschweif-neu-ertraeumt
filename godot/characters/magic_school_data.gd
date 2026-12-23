@tool
class_name MagicSchoolData
extends Resource
## Eine Magierschule (Referenzdaten). `Hero.magic_school` ist der Index (0-8). Aus SCHOOL.DAT
## (`tools/daten/magieschulen.json`) und den Tabellen des Originals
## (`tools/daten/steigerung_tabellen.json`). Erzeugt von `tools/referenz_godot.py` nach
## `rules/dsa2/magic_schools/`, abgefragt über `Database.magic_school()`.

@export var index := 0
@export var school_name := ""
## Zaubernummern des Schulgebiets: bis zu 2 Steigerungen je Stufe
@export var spell_range := Vector2i.ZERO
## Schulzauber (SCHOOL.DAT): bis zu 3 Steigerungen je Stufe; `school_bonus` ist ihr Startbonus
## bei der Erschaffung
@export var school_spells := PackedInt32Array()
@export var school_bonus := PackedInt32Array()
## Computerverteilung der Zauberversuche nach den Schulzaubern
@export var auto_spells := PackedInt32Array()
## Zauberbereich, den die Computerverteilung der Erschaffung für diese Schule nimmt: der
## Eintrag gleicher Nummer der Tabelle je Zauberfeld, ab der vierten Schule also ein
## falsches Feld (Regelvariante A12); als erster Zauber und Anzahl
@export var creation_field_range := Vector2i.ZERO

