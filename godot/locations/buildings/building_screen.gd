class_name BuildingScreen
extends Control
## Ein Gebäude von innen (Fahrplan G7.1, `docs/regeln/GEBAEUDE.md`,
## `docs/regeln/ORTE_UND_EREIGNISSE.md` 2): Statt der 3D-Ansicht läuft die Animation des Hauses
## (BOB, `BobPlayer`), die Icon-Sockel des HUD zeigen das Menü der Gebäudeart. Portraits und
## Rahmen bleiben.
##
## Betreten wird wie im Original, wenn die Gruppe von der Eingangsseite her in das Feld eines
## Gebäudes gehen will (`ExplorationMode._door_ahead`): Dort steht ein `BuildingEntrance` (Feldobjekt
## der Kartenszene) mit Art und Datensatz.
##
## Animation und Icons je Gebäudeart sind wie im Original: Tempel,
## Taverne, Herberge, Laden, Schmiede, Heiler, Lagerhaus,
## Bordell. „Verlassen“ ist Icon 8; die Dienste kommen mit G7.2 ff.
##
## Im Laden (G7.2) öffnen Kaufen (Icon 22) und Verkaufen (24) den `ShopScreen` über der Animation;
## Läden haben von 8 bis 19 Uhr offen (SHOP 0), ein verärgerter Händler lässt heute niemanden
## mehr hinein (SHOP 52).
##
## Die Dienste einer Gebäudeart bedient ein `BuildingService` (`_service_for`): im Tempel (G7.3)
## `TempleService` (Helden aufnehmen und entlassen, Disk-Menü, Held löschen, Opfer, Wunder), in der
## Herberge (G7.4) `InnService` (Essen, Zimmer, Schlafen, Talent, Magie), in der Taverne
## `TavernService` (Sitzplatz, Bestellen, Runde, Platz wechseln, Zeche, Sperrstunde), beim Heiler (G7.5)
## `HealerService`, im Bordell `BrothelService`, in der Schmiede `SmithService` (Reparatur als `RepairDeal`
## im Ladenbildschirm), im Lagerhaus `DepotService` (`DepositDeal`, `WithdrawDeal`). Er entscheidet auch, ob die
## Gruppe hinein- und hinausdarf und welche Icons das Menü gerade hat. Solange die Gruppe in einem
## Gebäude ist, steht seine Art in `Party.building`.
##
## Die Animation ist 208 × 135 Pixel groß (das 3D-Fenster des Originals) und läuft doppelt so groß
## mittig im Fenster; was nicht hineinpasst, schneidet das Fenster ab, der Rest ist schwarz.
##
## Speichern im Gebäude (29.11.2026, `docs/regeln/SPEICHERN_LADEN.md`): wenn das Menü des Hauses ruht (kein Dienst
## arbeitet gerade, kein Fenster offen) und im offenen Ladenbildschirm (der Korb zählt nicht, Laden stellt den Stand vor
## dem Geschäft her). Gespeichert werden Art, Datensatz, Nummer und der Besuch des Dienstes (`save_state`); Laden betritt
## das Haus wieder ohne Einlass und Begrüßung (`enter` mit `restore`). Gespräche und Ereignisse im Haus haben ihre eigenen
## Speicherpunkte; was der Dienst danach tut (Zeche, Zeit, Rest der Nacht), steht in ihrem Kennzeichen
## `EventRunner.after` und läuft nach dem Laden über `after_resumed`.

## Das Gebäude wurde verlassen
signal left

## Icons (ICONS.NVF) der Menüs: Unterhalten 21, Verlassen 8, …
const ICON_EXIT := 8
## Unterhalten: das Gespräch des Hauses (`BuildingTalk`; die Taverne entscheidet selbst nach dem Sitzplatz)
const ICON_TALK := 21
## Musik je Gebäudeart (Nummer in FX.DAT, G3.8): Tempel, Taverne, Herberge, Laden und Markt, Schmiede,
## Heiler, Lagerhaus, Bordell
const BUILDING_MUSIC := {BuildingEntrance.Type.TEMPLE: 1, BuildingEntrance.Type.TAVERN: 6,
	BuildingEntrance.Type.INN: 3, BuildingEntrance.Type.SHOP: 24, BuildingEntrance.Type.MARKET: 24,
	BuildingEntrance.Type.SMITH: 4, BuildingEntrance.Type.HEALER: 2, BuildingEntrance.Type.DEPOT: 7,
	BuildingEntrance.Type.BROTHEL: 12}
const ICONS := {
	BuildingEntrance.Type.TEMPLE: [21, 0, 1, 40, 64, 2, 7, 6, 8],
	BuildingEntrance.Type.SHOP: [21, 22, 24, 25, 8],
	BuildingEntrance.Type.SMITH: [21, 18, 8],
	BuildingEntrance.Type.DEPOT: [21, 48, 49, 8],
	BuildingEntrance.Type.BROTHEL: [60, 17, 8],
}
## Feine Tavernen (Qualität 6–13) haben ein eigenes Bild
const TAVERN_FINE := Vector2i(6, 13)
## Wegweiser: „Wollt Ihr wirklich die Stadt verlassen?“
const GLOBL_LEAVE_TOWN := 448
## Laden: Kaufen, Verkaufen; Öffnungszeit (SHOP 0) und Sperre nach einem Patzer (SHOP 52)
const ICON_BUY := 22
const ICON_SELL := 24
## Laden: Talent anwenden (SHOP 66)
const ICON_SKILL := 25
const SHOP_SKILL_HERO := 66
const SHOP_HOURS := Vector2i(8, 19)
const SHOP_CLOSED_TEXT := 0
const SHOP_CLOSING_TEXT := 55
const SHOP_BANNED_TEXT := 52
const SHOP_MERCHANT := 53
const SHOP_MERCHANT_FEMALE := 54

## So viel größer läuft die Animation (Original 208 × 135 im 320 × 200-Bild)
@export var bob_scale := 2

var type := BuildingEntrance.Type.NONE
var data: BuildingData = null
## Die Icon-Leiste, die das Gebäude belegt
var hud: Hud = null
## Die Dienste des Gebäudes, in dem die Gruppe ist (null: Art ohne eigene Dienste)
var _service: BuildingService = null
## Der Gebäudebildschirm, in dem die Gruppe gerade ist (null: draußen) – für die Engine-Funktionen der Wirtsgespräche
static var current: BuildingScreen = null
var service: BuildingService:
	get:
		return _service
## Ein Dienst arbeitet gerade (Betreten, Icon); solange nicht speicherbar
var _busy := 0
## Nummer des Hauses (Lagerhaus ohne Datensatz)
var _number := 0
## Nach dem Laden wiederhergestellt: ein Ereignis, das das Haus betreten hatte, wartet nur noch auf das Verlassen
var restored := false

@onready var _bob: BobPlayer = %Bob
@onready var _shop: ShopScreen = %ShopScreen


## Tür beim Betreten und Verlassen (eigene Klänge, nicht im Original)
const SOUND_ENTER := "explore_building_enter"
const SOUND_LEAVE := "explore_building_leave"


func _ready() -> void:
	visible = false
	resized.connect(func() -> void:
		if not _bob.bob_name.is_empty():
			_show_bob(_bob.bob_name))
	_shop.finished.connect(_on_shop_finished)


## Das Gebäude hinter `entrance` betreten. Liefert false, wenn es dort (noch) nichts zu betreten
## gibt (Wohnhaus, Sondergebäude) oder der Marktstand gerade nicht da ist.
func enter_entrance(entrance: BuildingEntrance) -> bool:
	if not entrance.is_open(World.clock):
		return false
	var building_type := entrance.building_type
	if building_type == BuildingEntrance.Type.SIGNPOST:
		await leave_by_signpost(entrance)
		return true
	if building_type not in ICONS and building_type not in [BuildingEntrance.Type.TAVERN, BuildingEntrance.Type.HEALER,
			BuildingEntrance.Type.INN]:
		return false
	return await enter(building_type, entrance.building_data(), entrance.building_number)


## Gebäudeart eines Datensatzes (Ereignisknoten „Gebäude betreten“); NONE, wenn die Art keinen Datensatz hat
static func type_of(building: BuildingData) -> BuildingEntrance.Type:
	if building is TempleData:
		return BuildingEntrance.Type.TEMPLE
	if building is TavernData:
		return BuildingEntrance.Type.TAVERN
	if building is InnData:
		return BuildingEntrance.Type.INN
	if building is ShopData:
		return BuildingEntrance.Type.SHOP
	if building is SmithData:
		return BuildingEntrance.Type.SMITH
	if building is HealerData:
		return BuildingEntrance.Type.HEALER
	if building is BrothelData:
		return BuildingEntrance.Type.BROTHEL
	return BuildingEntrance.Type.NONE


## Wegweiser: „Wollt Ihr wirklich die Stadt verlassen?“; Ja → auf die Reise ab seiner Startkreuzung.
## Liefert true, wenn die Gruppe die Stadt verlässt.
static func leave_by_signpost(entrance: BuildingEntrance) -> bool:
	var junction := TravelPlaces.signpost_junction(GameState.active().map, entrance.building_number)
	if junction < 0 or not await Ui.confirm(NltTexts.text("GLOBLTXT", GLOBL_LEAVE_TOWN)):
		return false
	TravelPlaces.leave_to(junction)
	return true


## Gebäude der Art `building_type` mit dem Datensatz `building` betreten (Lagerhaus: ohne Datensatz,
## dafür seine Nummer `number`). Liefert false, wenn es geschlossen hat.
func enter(building_type: BuildingEntrance.Type, building: BuildingData, number := 0, restore: Variant = null) -> bool:
	if restore == null and await _lynch_banned(building_type):
		return true
	if restore == null and building_type == BuildingEntrance.Type.SHOP and not await _shop_open(building as ShopData):
		return true
	var entering := _service_for(building_type, building, number)
	if restore == null and entering != null and not await entering.may_enter():
		return true
	# Während der Rückfragen davor kann der Modus gewechselt haben (Bildschirm nicht mehr im Baum): dann nicht mehr
	# betreten, sonst bliebe der Eingabekontext des Gebäudes für immer liegen
	if not is_inside_tree() or is_queued_for_deletion():
		return false
	_number = number
	restored = restore != null
	type = building_type
	data = building
	_show_bob(bob_name())
	visible = true
	Music.push(MusicTrack.by_id(BUILDING_MUSIC.get(building_type, 0)))
	Ambience.set_kind(self, Ambience.building_kind(building_type, building))
	if restore == null:
		Audio.play_sound(SOUND_ENTER)
	InputManager.push_context(InputManager.Context.BUILDING)
	# Proben im Gebäude (Feilschen, Zechen, Talente …) mit Würfelfenster
	Ui.begin_shown_checks()
	GameState.active().building = type
	_service = entering
	current = self
	if restore is Dictionary and _service != null:
		_service.restore(restore)
	if hud != null:
		hud.set_icons(icons())
		hud.icon_pressed.connect(_on_icon)
	if _service != null and restore == null:
		_busy += 1
		await _service.entered()
		_busy -= 1
		if _service != null and _service.wants_leave:
			leave()
		elif visible and hud != null:
			hud.set_icons(icons())
	_idle()
	return true


## Stand des Besuchs für den Spielstand (leer = draußen)
func save_state() -> Dictionary:
	if not visible or type == BuildingEntrance.Type.NONE:
		return {}
	return {"type": int(type), "data": data.resource_path if data != null else "", "number": _number,
		"service": _service.save_state() if _service != null else {}}


## Der Besuch, in dem die Gruppe gerade ist (leer = keiner), für `SaveSerializer`
static func current_state() -> Dictionary:
	if current == null or not is_instance_valid(current) or not current.is_inside_tree():
		return {}
	var state := current.save_state()
	if not state.is_empty() and SceneRouter.current is BuildingMode:
		state["mode"] = "building"
		state["back"] = String((SceneRouter.current as BuildingMode).back_mode())
	return state


## Beim Laden: das gemerkte Haus vergessen (sein Modus ist schon fort)
static func forget_current() -> void:
	current = null


## Das Haus, in dem die Gruppe gerade ist (null: draußen)
static func current_screen() -> BuildingScreen:
	return current if current != null and is_instance_valid(current) and current.visible else null


## Für das Spielmenü: −1 = kein Haus betroffen, 0 = gerade nicht speicherbar, 1 = speicherbar. Läuft ein Ereignis, betrifft
## es das Haus nur, wenn es am Knoten „Gebäude betreten“ wartet
static func save_check(event_running: bool) -> int:
	var screen := current_screen()
	if screen == null:
		return -1
	if event_running:
		var active: Array = EventRunner._active
		if active.is_empty() or not (active[-1] as EventRunner).waits_in_building():
			return -1
	return 1 if screen.can_save() else 0


## Speicherbar: das Menü ruht bzw. der Ladenbildschirm wartet, kein Fenster darüber
func can_save() -> bool:
	if not visible or InputManager.context() != InputManager.Context.BUILDING:
		return false
	if _shop.visible:
		return not _shop.busy()
	return _busy == 0


## Das Haus ruht wieder: Ein Ereignis, das es betreten hat (Knoten „Gebäude betreten“), bekommt hier seinen
## Speicherpunkt (der Stand des Besuchs bis jetzt)
func _idle() -> void:
	if not visible:
		return
	EventRunner.refresh_building_save_point()


## Nach dem Laden lief ein Gespräch oder Ereignis aus dem Haus zu Ende: was der Dienst danach tut (`EventRunner.after`)
func after_resumed(tag: Dictionary, runner: EventRunner) -> void:
	_busy += 1
	if str(tag.get("kind", "")) == "talk":
		if runner is DialogRunner and (runner as DialogRunner).talked():
			World.clock.advance(BuildingTalk.MINUTES_AFTER_TALK * 60)
	elif _service != null:
		await _service.after_resumed(tag, runner)
	_busy -= 1
	if _service != null and _service.wants_leave:
		leave()
	elif visible and hud != null:
		hud.set_icons(icons())
	await Ui.flush_checks()
	_idle()


## Eine ACE-Animation einmal in der Mitte des Gebäudebilds abspielen (Götteranimation im Tempel)
func play_ace(animation: String) -> void:
	var player := AcePlayer.new()
	add_child(player)
	player.scale = Vector2.ONE * _scale()
	player.position = ((size - Vector2(130, 128) * _scale()) / 2).round()
	await player.play(animation)
	player.queue_free()


const STILL_FADE_SECONDS := 0.5


## Nur das Bild eines Gebäudes zeigen, ohne es zu betreten (Abfuhr, Unglück): Die Animation `bob` läuft,
## solange die Meldung steht (`show_picture`); `hide_picture` nimmt sie wieder weg.
func show_picture(bob: String) -> void:
	_show_bob(bob)
	visible = true


## Ein Standbild im Fenster zeigen (Kerker), `seconds` lang oder bis zum Klick
func show_still(texture: Texture2D, seconds: float) -> void:
	var still := TextureRect.new()
	still.texture = texture
	still.size = texture.get_size()
	still.scale = Vector2.ONE * _scale()
	still.position = ((size - still.size * still.scale) / 2).round()
	still.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bob.stop()
	add_child(still)
	visible = true
	still.modulate.a = 0.0
	still.create_tween().tween_property(still, ^"modulate:a", 1.0, STILL_FADE_SECONDS)
	await Ui.hold(seconds)
	still.queue_free()
	restore_picture()


func hide_picture() -> void:
	if _service != null:
		return   # drinnen: das Bild gehört zum Gebäude
	visible = false
	_bob.stop()
	_bob.visible = true


## Nach einem fremden Bild (Medien-Knoten eines Ereignisses): drinnen wieder die Animation des Hauses, draußen weg
func restore_picture() -> void:
	if _service == null:
		hide_picture()
	elif _bob.bob_name != bob_name():
		_show_bob(bob_name())


## Verschwindet der Bildschirm mit offenem Gebäude (Moduswechsel, Laden eines Spielstands), gibt er Eingabekontext,
## Musik und Probenanzeige wieder frei
func _exit_tree() -> void:
	if not visible:
		return
	visible = false
	Music.pop()
	Ambience.clear_source(self)
	InputManager.pop_context(InputManager.Context.BUILDING)
	Ui.end_shown_checks()
	if current == self:
		current = null


## Hinaus auf die Straße: Animation aus, Sockel leer, die 3D-Ansicht ist wieder da
func leave() -> void:
	if not visible:
		return
	_shop.close()
	visible = false
	_bob.stop()
	_bob.visible = true
	Music.pop()
	Ambience.clear_source(self)
	Audio.play_sound(SOUND_LEAVE)
	# Das Original baut den Ort danach neu auf und startet dessen Musik; eine Szenenmusik (K1
	# ELSURION, PT10 SEQUENCE) endet damit
	var map := get_node_or_null("../Screen/View3D/Map") as MapLoader
	if map != null:
		Music.play(map.music_track())
	InputManager.pop_context(InputManager.Context.BUILDING)
	Ui.end_shown_checks()
	if hud != null:
		hud.icon_pressed.disconnect(_on_icon)
		hud.set_icons([])
	type = BuildingEntrance.Type.NONE
	data = null
	_service = null
	if current == self:
		current = null
	GameState.active().building = 0
	left.emit()


## Die Dienste je Gebäudeart (`BuildingService`); null = Art ohne eigene Dienste
func _service_for(building_type: BuildingEntrance.Type, building: BuildingData, number: int) -> BuildingService:
	match building_type:
		BuildingEntrance.Type.TEMPLE:
			var temple_service := TempleService.new(building)
			temple_service.screen = self
			return temple_service
		BuildingEntrance.Type.INN:
			return InnService.new(building)
		BuildingEntrance.Type.TAVERN:
			return TavernService.new(building)
		BuildingEntrance.Type.HEALER:
			return HealerService.new(building)
		BuildingEntrance.Type.BROTHEL:
			return BrothelService.new(building)
		BuildingEntrance.Type.SMITH:
			var smith := SmithService.new(building)
			smith.screen = self
			return smith
		BuildingEntrance.Type.DEPOT:
			var depot := DepotService.new(number)
			depot.screen = self
			return depot
	return null


## Die Animation des Gebäudes: nach Art, Geschlecht des Wirts bzw. Händlers und Ladenart
func bob_name() -> String:
	return bob_name_for(type, data)


## Die Animation eines Gebäudes der Art `building_type` mit dem Datensatz `data` ("" = keine)
static func bob_name_for(building_type: BuildingEntrance.Type, building_data: BuildingData) -> String:
	var female := building_data != null and building_data.owner_gender == BuildingData.OwnerGender.FEMALE
	match building_type:
		BuildingEntrance.Type.TEMPLE:
			return "TEMPLE" if female else "TEMPLE_M"
		BuildingEntrance.Type.TAVERN:
			var quality := (building_data as TavernData).quality if building_data != null else 0
			return "TAVERN_2" if quality >= TAVERN_FINE.x and quality <= TAVERN_FINE.y else "TAVERN"
		BuildingEntrance.Type.INN:
			return "INN_F" if female else "INN"
		BuildingEntrance.Type.SHOP:
			var prefix := "GSHOP"
			match (building_data as ShopData).kind if building_data != null else ShopData.Kind.GENERAL:
				ShopData.Kind.WEAPONS:
					prefix = "WSHOP"
				ShopData.Kind.HERBS:
					prefix = "HSHOP"
			return prefix + ("_F" if female else "_M")
		BuildingEntrance.Type.SMITH:
			return "SMITH_F" if female else "SMITH"
		BuildingEntrance.Type.HEALER:
			return "HEALERES" if female else "HEALER"
		BuildingEntrance.Type.DEPOT:
			return "DEPOT1"
		BuildingEntrance.Type.BROTHEL:
			return "BROTHEL"
	return ""


## Die Icons des Menüs (zeilenweise in die Sockel)
func icons() -> Array[int]:
	var result: Array[int] = []
	if _service != null and not _service.icons().is_empty():
		return _service.icons()
	result.assign(ICONS.get(type, [ICON_EXIT]))
	# A97 (T-08): ein Hehler ohne Angebot hat kein „Kaufen“
	if data is ShopData and (data as ShopData).fence != ShopData.Fence.NONE and (data as ShopData).extra_items.is_empty():
		result.erase(ICON_BUY)
	if DonkeyTrade.offered(data as ShopData):
		result.insert(result.size() - 1, DonkeyTrade.ICON)
	return result


func _on_icon(icon: int) -> void:
	if _shop.visible or _busy > 0:
		return
	_busy += 1
	await _handle_icon(icon)
	_busy -= 1
	_idle()


func _handle_icon(icon: int) -> void:
	if icon == ICON_EXIT:
		if _service == null or await _service.can_leave():
			leave()
	elif _service != null and await _service.on_icon(icon):
		if _service != null and _service.wants_leave:
			leave()
		elif visible and hud != null:
			hud.set_icons(icons())
	elif icon == ICON_TALK:
		await BuildingTalk.talk_in(type, data, (_service as DepotService).number if _service is DepotService else 0)
		# Hausverbot aus dem Gespräch (Tempel, Schmiede) schickt hinaus; ein Zimmer ändert die Icons
		if _service != null and _service.wants_leave:
			leave()
		elif visible and hud != null:
			hud.set_icons(icons())
	elif type == BuildingEntrance.Type.SHOP and icon == ICON_SKILL:
		await _shop_skill()
	elif type == BuildingEntrance.Type.SHOP and icon in [ICON_BUY, ICON_SELL]:
		await open_deal(ShopBuyDeal.new(data as ShopData) as ShopDeal if icon == ICON_BUY
				else ShopSellDeal.new(data as ShopData) as ShopDeal)
	elif icon == DonkeyTrade.ICON:
		await DonkeyTrade.run()
	else:
		# Jedes Icon der Menüs hat einen Dienst (G18.4: die Meldung „kommt mit …“ ist entfallen)
		push_warning("BuildingScreen: Icon %d in Gebäudeart %d ohne Handler" % [icon, type])
	# Proben ohne Meldung danach (z. B. eine Runde, die alle vertragen) noch würfeln
	await Ui.flush_checks()
	await _shop_closing()


## G7.7: Ist es nach einer Handlung im Laden (Feilschen, Talent, Gespräch) Ladenschluss, schiebt der Händler die Gruppe
## hinaus (SHOP 55). Sonderläden haben keine Öffnungszeiten.
func _shop_closing() -> void:
	var shop := data as ShopData
	if type != BuildingEntrance.Type.SHOP or shop == null or shop.special or not visible or _service != null:
		return
	if _shop_hours_open():
		return
	await Ui.message(NltTexts.text("SHOP", SHOP_CLOSING_TEXT) % _merchant(shop))
	leave()


func _shop_hours_open() -> bool:
	var hour := World.clock.hour()
	return hour >= SHOP_HOURS.x and hour < SHOP_HOURS.y


func _merchant(shop: ShopData) -> String:
	return NltTexts.text("SHOP", SHOP_MERCHANT_FEMALE
		if shop.owner_gender == BuildingData.OwnerGender.FEMALE else SHOP_MERCHANT)


## Den Ladenbildschirm mit einem Geschäft über die Animation legen (Laden, Schmiede, Lagerhaus); kehrt
## zurück, wenn er wieder zu ist
func open_deal(deal: ShopDeal) -> void:
	_bob.visible = false
	_shop.hud = hud
	if await _shop.open(deal):
		await _shop.finished


## Zurück aus dem Ladenbildschirm: die Animation und das Menü des Hauses, nach einem Patzer hinaus
func _on_shop_finished(thrown_out: bool) -> void:
	_bob.visible = true
	if thrown_out:
		leave()
	elif hud != null:
		hud.set_icons(icons())


## Talent anwenden im Laden: Taschendieb (am Marktstand auch Akrobatik); wer erwischt wird, fliegt,
## und der Laden handelt heute nicht mehr
func _shop_skill() -> void:
	var members := GameState.active().members
	var index := await Ui.choose(NltTexts.text("SHOP", SHOP_SKILL_HERO),
		members.map(func(hero: Hero) -> String: return hero.character_name))
	if index < 0:
		return
	var place := SkillUse.Place.new()
	place.building = BuildingEntrance.Type.SHOP
	place.shop = data as ShopData
	if await SkillUse.use(members[index], place) == SkillUse.CAUGHT:
		GameState.rules.trade.ban(data as ShopData)
		leave()


## Läden: 8 bis 19 Uhr (Marktstände stehen ohnehin nur zur Marktzeit), nach einem Patzer heute zu
## A64 (G20.3, Forum C-15): nach dem Lynchmob ohne Dokument (Ereignis gashok.G17, modern) lassen Gashoks Herbergen und Läden
## die Gruppe nicht hinein, bis sie das Dokument (297) vorzeigt – dann ist das Hausverbot aufgehoben. Liefert, ob sie draußen
## bleibt.
const LYNCH_BAN := &"gashok_lynch_banned"
const LYNCH_TOWN := "GASHOK"
const LYNCH_DOCUMENT := 297
const TEXT_LYNCH_BAN := "»Euch Mörderpack bedienen wir hier nicht! Hinaus, bevor ich die Büttel rufe!«"
const TEXT_LYNCH_PROOF := "Ihr legt das Dokument vor, das Eure Unschuld beweist. Nach einem langen Blick darauf brummt Euer Gegenüber eine Entschuldigung: »Nun gut … dann seid Ihr hier wieder willkommen.«"


func _lynch_banned(building_type: BuildingEntrance.Type) -> bool:
	var world := GameState.world
	if not world.is_set(LYNCH_BAN) or not building_type in [BuildingEntrance.Type.INN, BuildingEntrance.Type.SHOP] \
			or MapLoader.place_of(GameState.active().map) != LYNCH_TOWN:
		return false
	if GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.has_item(LYNCH_DOCUMENT)):
		world.set_flag(LYNCH_BAN, 0)
		await Ui.message(I18n.t(TEXT_LYNCH_PROOF))
		return false
	await Ui.message(I18n.t(TEXT_LYNCH_BAN))
	return true


func _shop_open(shop: ShopData) -> bool:
	if shop == null:
		return false
	if GameState.rules.trade.is_banned(shop):
		await Ui.message(NltTexts.text("SHOP", SHOP_BANNED_TEXT) % _merchant(shop))
		return false
	if not shop.special and not _shop_hours_open():
		await Ui.message(NltTexts.text("SHOP", SHOP_CLOSED_TEXT))
		return false
	return true


## Die Animation `bob` mittig im Fenster, mit erweiterter Bildfläche oder vergrößert (`BobPlayer.show_in`)
func _show_bob(bob: String) -> void:
	_bob.show_in(size, bob, bob_scale)


## Vergrößerung der Animationen (`bob_scale`, in Originalgröße 1: `Settings.native_animation_size`)
func _scale() -> float:
	return Settings.animation_scale(bob_scale)
