@tool
class_name BuildingEntrance
extends Node2D
## Eingang eines Gebäudes als Feldobjekt einer Kartenszene (`MapLayout`, Knoten `Fields`), wie die
## `Door`: ein eigener Knoten statt eines Ortscodes, weil er eigene Werte trägt (Art, Datensatz,
## Eingangsseite, Markttage). Beim Ziehen im 2D-Editor rastet er auf das Feld ein; das Kürzel im
## Rahmen zeigt die Art (W/K/G = Laden für Waffen, Kräuter, Gemischtes).
##
## `tools/karten_godot.py` erzeugt die Eingänge der Originalstädte aus dem Ortscode der Karte
## (MAD-Zweitbyte → SUBLOCS.DAT: Gebäudetyp und Datensatz, `docs/regeln/ORTE_UND_EREIGNISSE.md` 2)
## und die Marktstände aus
## `HANDEL.md`. Will die Gruppe von der Eingangsseite her in das Feld gehen, öffnet
## `BuildingScreen` das Gebäude.
##
## Marktstände (`market` > 0) gibt es nur am Markttag zur Marktzeit (8 bis 19 Uhr); sonst
## steht das leere Zelt `closed_model` (im Original TENT2.3D) dort. Ihr Laden entsteht beim
## Betreten aus dem Markt (`TradeRules.market_stall`: Tagesschwelle, Verkäufer oder Verkäuferin).

## Gebäudetyp wie in SUBLOCS.DAT (`ORTE_UND_EREIGNISSE.md` 2)
enum Type { NONE, TEMPLE, TAVERN, INN, SHOP, SMITH, HEALER, DEPOT, MARKET = 11, BROTHEL = 12,
	HOUSE = 14, SIGNPOST = 15, SPECIAL = 17 }
## Seite, von der man hineingeht (Blickrichtung wie `Player.facing`); ANY = von allen Seiten
enum Side { ANY = -1, NORTH, EAST, SOUTH, WEST }
## Märkte mit Datensatz: Kvirasim, Gashok
enum Market { NONE, KVIRASIM, GASHOK }
## Wochentage wie `Clock.weekday` (GLOBLTXT 265 ff.)
enum Weekday { ROHALSTAG, FEUERTAG, WASSERTAG, WINDSTAG, ERDSTAG, MARKTTAG, PRAIOSTAG }

## Kantenlänge einer Kachel der Layout-Ebene in Pixeln
const TILE := 16
## Kürzel im Editor je Art
const LABELS := {Type.TEMPLE: "Te", Type.TAVERN: "Ta", Type.INN: "Hb", Type.SMITH: "Sm",
	Type.HEALER: "Hl", Type.DEPOT: "Lg", Type.BROTHEL: "Bo", Type.SIGNPOST: "Ww", Type.SPECIAL: "Sg",
	Type.HOUSE: "Wh", Type.MARKET: "Mk"}
const SHOP_LABELS := {ShopData.Kind.WEAPONS: "W", ShopData.Kind.HERBS: "K", ShopData.Kind.GENERAL: "G"}
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Feld des Gebäudes
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value * TILE)
		queue_redraw()
## Art des Gebäudes; sie bestimmt Animation, Menü und Dienste (`BuildingScreen`)
@export var building_type := Type.SHOP:
	set(value):
		building_type = value
		queue_redraw()
## Werte des Hauses aus den DAT-Tabellen (`assets/nlt/data/buildings/<art>/NNN - Name.tres`, z. B.
## ein `ShopData` mit Ladenart, Sortiment, Aufschlag, Geschlecht). Für eigene Werte nur dieses Hauses
## im Inspector „Einzigartig machen“. Marktstände, Lagerhäuser, Wegweiser und Sondergebäude haben
## keinen.
@export var data: BuildingData:
	set(value):
		data = value
		queue_redraw()
## Die Seite mit der Tür (die Front des Modells): Hinein geht nur, wer von dort kommt
@export var entrance := Side.NORTH:
	set(value):
		entrance = value
		queue_redraw()
## Nur für Arten ohne Datensatz: welches Lagerhaus (1–3, eigene Texte je Haus) bzw. welches
## Sondergebäude (1–4 Gashok, 5–28 Lowangen, `ORTE_UND_EREIGNISSE.md`); sonst 0
@export_range(0, 28) var building_number := 0

@export_group("Marktstand")
## Der Markt, zu dem der Stand gehört (Tagesschwelle, Verkäufer); NONE = kein Marktstand
@export var market := Market.NONE:
	set(value):
		market = value
		queue_redraw()
## Was der Stand verkauft (auch die Nummer des Stands: 1 Waffen, 2 Kräuter, 3 Gemischtes)
@export var stall_kind := ShopData.Kind.WEAPONS:
	set(value):
		stall_kind = value
		queue_redraw()
## Markttag
@export var market_weekday := Weekday.FEUERTAG
## Marktzeit: von … bis … Uhr
@export_range(0, 24, 1, "suffix:Uhr") var market_opens := 8
@export_range(0, 24, 1, "suffix:Uhr") var market_closes := 19
## 3D-Modell außerhalb der Marktzeit (das leere Zelt)
@export var closed_model := "TENT2.3D"


func _init() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	# Im Editor gezogen: auf das nächste Feld einrasten
	if what == NOTIFICATION_TRANSFORM_CHANGED and position != Vector2(cell * TILE):
		cell = Vector2i((position / TILE).round())


func is_market_stall() -> bool:
	return market != Market.NONE


## Hat der Stand gerade Markt? Andere Gebäude sind hier immer „offen“ (ihre Öffnungszeiten regelt die
## Gebäudeart, `BuildingScreen`).
func is_open(clock: Clock) -> bool:
	if not is_market_stall():
		return true
	var hour := clock.hour()
	return clock.weekday == market_weekday and hour >= market_opens and hour < market_closes


## Darf man aus Blickrichtung `facing` (0=N … 3=W) hineingehen? Von der Eingangsseite her schaut man
## entgegengesetzt
func enterable_from(facing: int) -> bool:
	return entrance == Side.ANY or facing == (entrance + 2) % 4


## Das Feld vor dem Eingang (Pruefungen, Ereignisse); bei „von allen Seiten“ das eigene Feld
func front_field() -> Vector2i:
	return cell + DIRECTIONS[entrance] if entrance != Side.ANY else cell


## Der Laden eines Marktstands bzw. der Datensatz
func building_data() -> BuildingData:
	if is_market_stall():
		return GameState.rules.trade.market_stall(market, stall_kind - 1, stall_kind)
	return data


func label() -> String:
	if is_market_stall():
		return SHOP_LABELS.get(stall_kind, "?")
	if building_type == Type.SHOP:
		return SHOP_LABELS.get((data as ShopData).kind if data is ShopData else 0, "L")
	return LABELS.get(building_type, "?")


## Kennzeichen im 2D-Editor: Rahmen (blau = Gebäude, orange = Marktstand), Kürzel, gelber Strich an
## der Eingangsseite. Im Spiel liegt die Kartenszene nicht im Baum, zeichnet also nie.
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var colour := Color(1, 0.6, 0.15) if is_market_stall() else Color(0.35, 0.65, 1)
	draw_rect(Rect2(Vector2.ONE, Vector2(TILE - 2, TILE - 2)), colour, false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(2, TILE - 4), label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, colour)
	if entrance != Side.ANY:
		var edges := [[Vector2(2, 1), Vector2(TILE - 2, 1)], [Vector2(TILE - 1, 2), Vector2(TILE - 1, TILE - 2)],
			[Vector2(2, TILE - 1), Vector2(TILE - 2, TILE - 1)], [Vector2(1, 2), Vector2(1, TILE - 2)]]
		draw_line(edges[entrance][0], edges[entrance][1], Color(1, 0.9, 0.1), 2.0)
