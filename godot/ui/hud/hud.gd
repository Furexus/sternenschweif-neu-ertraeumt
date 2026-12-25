extends CanvasLayer
class_name Hud
## Die feststehende 3D-UI (16:9-Breitbildvariante, siehe `docs/VISION_UND_ROADMAP.md` Abschnitt 3,
## `docs/formate/3D_UI.md`): ein 640x360-Rahmenbild über dem ganzen Bildschirm, `exploration_mode.gd`
## zeichnet die 3D-Ansicht (bzw. ein Gebäude) nur in das Fenster, das der Rahmen freilässt.
##
## Aufbau in `Hud.tscn`: die Zeitanzeige `TimeDisplay` (hinter dem Rahmen, sichtbar im Bogen unter dem
## Schädel), `Frame`, neun Icon-Sockel `Sockets/Socket0..8` (je mit `Icon`, Reihenfolge
## zeilenweise wie die Icon-Liste des Originals) und die Portraits
## `Portraits/Portrait0..5` und `PortraitGuest`, je mit LE-/AE-Balken `Bars` (`EnergyBars`) rechts
## daneben. Lage und Bilder stehen in der Szene.
##
## Die Sockel sind in der 3D-Ansicht leer; ein Gebäude setzt seine Icons (`set_icons`), ein Klick
## auf ein belegtes Icon meldet `icon_pressed`. Wie in DSA2 zeigt nur ein belegter Sockel seine (schwarze)
## Sockelgrafik; ein leerer ist durchsichtig, darunter liegt der Rahmen.

## Icon `icon` (Nummer in ICONS.NVF) wurde angeklickt
signal icon_pressed(icon: int)
## Einfacher Linksklick auf das Portrait von `hero` (der Doppelklick öffnet danach das Inventar)
signal portrait_clicked(hero: Hero)

## Bilder der Icons (`tools/icons.py`, Nummer in ICONS.NVF)
const ICON_PATH := "res://assets/nlt/ui/icons/%03d.png"
## Eigene Symbole ab Nummer 900 (`tools/eigene_symbole.py`)
const OWN_ICON_PATH := "res://assets/eigen/ui/icons/%03d.png"
const OWN_ICONS_FROM := 900
## Kranke Helden (`_sneeze`): 1000 Takte zu 1/18,2 s; Niesen und Husten je Mann/Frau
const SNEEZE_SECONDS := 1000.0 / 18.2
const SNEEZE_MALE := 0x82
const SNEEZE_FEMALE := 0x83
const COUGH_MALE := 0x72
const COUGH_FEMALE := 0x73
## Rahmen um ein Portrait (`mark_portraits`), Pixel
const PORTRAIT_MARK_WIDTH := 2
## Packesel (A127): Symbol rechts in der grauen Leiste
const TEXT_DONKEY := "Ihr habt einen Packesel dabei"

## Doppelklick auf ein Heldenportrait öffnet diesen Bildschirm (`_make_portrait_clickable`)
@export var character_screen_path: NodePath
@onready var _character_screen: CharacterScreen = get_node_or_null(character_screen_path)

## Die belegten Icons je Sockel, -1 = leer
var _icons: Array[int] = []
## Tooltip je Sockel (PT59), gezeigt nur mit `Settings.icon_tooltips`
var _tooltips: Array[String] = []
## Tooltip im Stil des Inventars (9-Patch-Rahmen der Fenster, Schrift des Originals) statt des eingebauten (Nutzerwunsch
## 21.12.2026)
var _tip := HoverTooltip.new()
## Portrait-Knoten und ihr Held, für den Zustandswechsel (`_process`)
var _portraits: Dictionary[TextureRect, Hero] = {}
## Sekunden bis zum nächsten Niesen oder Husten (`_sneeze`)
var _sneeze_wait := SNEEZE_SECONDS


func _ready() -> void:
	_tip.name = "IconTooltip"
	_tip.follow_setting = false
	add_child(_tip)
	for i in _sockets().size():
		var socket := _sockets()[i]
		socket.gui_input.connect(_on_socket_input.bind(i))
		# erst beim Überfahren, damit der Schalter in den Optionen sofort gilt
		socket.mouse_entered.connect(func() -> void:
			if Settings.icon_tooltips and i < _tooltips.size():
				_tip.show_text(_tooltips[i])
			else:
				_tip.hide_text())
		socket.mouse_exited.connect(_tip.hide_text)
	set_icons([])
	%PackDonkey.mouse_entered.connect(func() -> void: _tip.show_text(I18n.t(TEXT_DONKEY)))
	%PackDonkey.mouse_exited.connect(_tip.hide_text)
	%PackDonkey.gui_input.connect(_on_donkey_input)
	for portrait in _portrait_nodes():
		portrait.gui_input.connect(_on_portrait_input.bind(portrait))
		portrait.add_to_group(ModalShield.PASS_GROUP)
		if portrait.name != "PortraitGuest":
			portrait.set_drag_forwarding(_portrait_drag.bind(portrait), _portrait_can_drop.bind(portrait),
				_portrait_drop.bind(portrait))
	GameState.groups_changed.connect(_fill_portraits)
	GameState.active_group_changed.connect(func(_index: int) -> void: _fill_portraits())
	_fill_portraits()


## Die Icons der Sockel der Reihe nach (zeilenweise); fehlende bzw. -1 bleiben leer. `texts`: Tooltips in derselben
## Reihenfolge (PT59); ohne bzw. leer gilt der kurze Text des Symbols (`IconTooltips`)
func set_icons(new_icons: Array[int], texts: Array[String] = []) -> void:
	_icons.clear()
	_tooltips.clear()
	for i in _sockets().size():
		var icon: int = new_icons[i] if i < new_icons.size() else -1
		_icons.append(icon)
		var text: String = texts[i] if i < texts.size() else ""
		_tooltips.append(text if not text.is_empty() or icon < 0 else IconTooltips.text(icon))
		var image: TextureRect = _sockets()[i].get_node("Icon")
		image.texture = load((ICON_PATH if icon < OWN_ICONS_FROM else OWN_ICON_PATH) % icon) if icon >= 0 else null
		_sockets()[i].self_modulate.a = 1.0 if icon >= 0 else 0.0
		_sockets()[i].mouse_filter = Control.MOUSE_FILTER_STOP if icon >= 0 else Control.MOUSE_FILTER_IGNORE
	_tip.hide_text()


## Tooltip des belegten Symbols `icon` ("" ohne)
func tooltip_of(icon: int) -> String:
	var index := _icons.find(icon)
	return _tooltips[index] if index >= 0 else ""


func icons() -> Array[int]:
	var result: Array[int] = []
	result.assign(_icons.filter(func(icon: int) -> bool: return icon >= 0))
	return result


## Fläche der integrierten Automap (Bildschirmkoordinaten) (`Automap.start_integrated`): der Knoten `AutomapArea` (im Editor aufziehen; deckt
## die neun Sockel und die leeren Platten darunter), ohne ihn die Sockel
func icon_area() -> Rect2:
	var custom := get_node_or_null("AutomapArea") as Control
	if custom != null and custom.size != Vector2.ZERO:
		return custom.get_global_rect()
	var area := Rect2()
	for socket in _sockets():
		area = socket.get_global_rect() if area.size == Vector2.ZERO else area.merge(socket.get_global_rect())
	return area


func _sockets() -> Array[TextureRect]:
	var result: Array[TextureRect] = []
	for child in get_node("Sockets").get_children():
		result.append(child as TextureRect)
	return result


func _on_socket_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and _icons[index] >= 0 and not InputManager.pointer_blocked():
		_tip.hide_text()
		icon_pressed.emit(_icons[index])


## Die Portraits der aktiven Gruppe und des Gasts; neu, sobald Helden dazukommen oder gehen (Tempel)
func _fill_portraits() -> void:
	_portraits.clear()
	var group := GameState.active()
	for i in 6:
		var hero: Hero = group.members[i] if i < group.members.size() else null
		_set_portrait(get_node("Portraits/Portrait%d" % i), hero)
	_set_portrait(get_node("Portraits/PortraitGuest"), GameState.guest)


## Portraits und ihre LE-/AE-Balken (`EnergyBars` rechts daneben) folgen dem Zustand (angeschlagen,
## tot, `Hero.current_portrait`). LE, AE, Gifte und Krankheiten ändern sich an vielen Stellen; ein
## Abgleich je Bild ist billiger als ein Signal an jeder davon.
func _process(delta: float) -> void:
	_update_place_name()
	var donkey := PackDonkey.of()
	%PackDonkey.visible = donkey != null
	%DonkeyLife.visible = donkey != null
	if donkey != null:
		(%DonkeyLife as LifeBar).show_value(donkey.life, PackDonkey.MAX_LIFE)
	var sick: Hero = null
	for portrait in _portrait_nodes():
		var hero: Hero = _portraits.get(portrait)
		(portrait.get_node("Bars") as EnergyBars).show_hero(hero)
		if hero == null:
			continue
		var texture := hero.current_portrait()
		if portrait.texture != texture:
			portrait.texture = texture
		if sick == null and _sick_sound(hero) != 0:
			sick = hero
	_sneeze(delta, sick)


## Ortsname auf der grauen Leiste über den Portraits (wie im Original, PT26; linksbündig, Playtest 21.12.2026): die
## Stadt der aktiven Gruppe (GLOBLTXT 356–361, wie das Tagebuch), leer in Dungeons und unterwegs
func _update_place_name() -> void:
	var label := get_node_or_null(^"%PlaceName") as Label
	if label == null:
		return
	var text := Diary.town_name(Diary.current_town())
	if label.text != text:
		label.text = text


## Niesen und Husten (beim Auffrischen der Portraits): höchstens alle 1000 Takte
## (18,2 je Sekunde) der erste Held mit Dumpfschädel (Niesen 0x82/0x83) bzw. Blauer Keuche (Husten, CD-Fassung 0x72/0x73;
## Mann/Frau) in Portraitreihenfolge
func _sneeze(delta: float, hero: Hero) -> void:
	_sneeze_wait -= delta
	if hero == null or _sneeze_wait > 0.0 or get_tree().paused:
		return
	_sneeze_wait = SNEEZE_SECONDS
	Audio.play_fx(_sick_sound(hero))


## Geräusch eines kranken Helden (0 = keins): Platz 2 (Dumpfschädel) vor Platz 3 (Blaue Keuche), nur während der Krankheit,
## nicht in der Genesung (Byte 0 = 0xFF)
static func _sick_sound(hero: Hero) -> int:
	var female := hero.uses_female_forms()
	for disease: int in [Hero.Disease.NUMBSKULL, Hero.Disease.BLUE_COUGH]:
		var entry: Affliction = hero.diseases.get(disease)
		if entry != null and entry.state == Affliction.State.ACTIVE and not hero.dead:
			if disease == Hero.Disease.NUMBSKULL:
				return SNEEZE_FEMALE if female else SNEEZE_MALE
			return COUGH_FEMALE if female else COUGH_MALE
	return 0


## Portraits ziehen ordnet die Gruppe um: Der gezogene Held rückt auf den Platz, auf dem er
## losgelassen wird (ein leerer Platz heißt ans Ende), die anderen rutschen nach. Der Gast bleibt.
func _portrait_drag(_at: Vector2, portrait: TextureRect) -> Variant:
	var hero: Hero = _portraits.get(portrait)
	if hero == null or InputManager.pointer_blocked():
		return null
	var preview := TextureRect.new()
	preview.texture = portrait.texture
	preview.size = portrait.size
	preview.modulate.a = 0.7
	preview.position = -portrait.size / 2
	var holder := Control.new()
	holder.add_child(preview)
	portrait.set_drag_preview(holder)
	return {"hero": hero}


func _portrait_can_drop(_at: Vector2, data: Variant, portrait: TextureRect) -> bool:
	return data is Dictionary and data.has("hero") and portrait.name != "PortraitGuest" \
		and GameState.active().members.has(data.hero)


func _portrait_drop(_at: Vector2, data: Variant, portrait: TextureRect) -> void:
	GameState.move_within_group(data.hero, _portrait_nodes().find(portrait))


## Portraits farbig umranden: Held → Farbe (z. B. im Laden blau = darf den Gegenstand benutzen, rot = darf nicht, PT19);
## Helden ohne Eintrag und ein leeres Wörterbuch: ohne Rahmen
func mark_portraits(colors: Dictionary) -> void:
	for portrait in _portrait_nodes():
		var mark := portrait.get_node_or_null(^"Mark") as Panel
		var hero: Hero = _portraits.get(portrait)
		if hero == null or not colors.has(hero):
			if mark != null:
				mark.visible = false
			continue
		if mark == null:
			mark = Panel.new()
			mark.name = "Mark"
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.set_anchors_preset(Control.PRESET_FULL_RECT)
			var style := StyleBoxFlat.new()
			style.draw_center = false
			style.set_border_width_all(PORTRAIT_MARK_WIDTH)
			mark.add_theme_stylebox_override("panel", style)
			portrait.add_child(mark)
		(mark.get_theme_stylebox("panel") as StyleBoxFlat).border_color = colors[hero]
		mark.visible = true


func _portrait_nodes() -> Array[TextureRect]:
	var result: Array[TextureRect] = []
	# nur die Portraits selbst (beim Ziehen kann dort noch anderes hängen)
	for child in get_node("Portraits").get_children():
		if child is TextureRect:
			result.append(child)
	return result


func _set_portrait(portrait: TextureRect, hero: Hero) -> void:
	portrait.texture = hero.current_portrait() if hero != null else null
	# leere Plätze nehmen ein gezogenes Portrait an (ans Ende), sind sonst nicht klickbar
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP if hero != null else Control.MOUSE_FILTER_PASS
	if hero != null:
		_portraits[portrait] = hero


## Doppelklick auf ein Portrait öffnet den Charakterbildschirm für den zugehörigen Helden (siehe
## `character_screen.gd`). Ohne Helden (leerer Platz) bleibt das Portrait leer und unklickbar.
## Klick auf den Esel in der Leiste: Inventar des ersten Helden mit ausgeklapptem Fach
func _on_donkey_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or InputManager.pointer_blocked():
		return
	var heroes := GameState.active_heroes()
	if _character_screen != null and not heroes.is_empty():
		_tip.hide_text()
		Ui.dismiss_menus()
		_character_screen.open_for(heroes[0])
		_character_screen.unfold_donkey()


func _on_portrait_input(event: InputEvent, portrait: TextureRect) -> void:
	var hero: Hero = _portraits.get(portrait)
	if hero != null and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and not event.double_click:
		portrait_clicked.emit(hero)
	if hero != null and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and event.double_click and _character_screen != null:
		Ui.dismiss_menus()
		_character_screen.open_for(hero)
