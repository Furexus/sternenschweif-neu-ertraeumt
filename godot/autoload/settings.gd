extends Node
## Autoload `Settings`: Einstellungen, die für alle Spielstände gelten (GODOT_FAHRPLAN.md,
## Entscheidung E5), gespeichert in `user://settings.cfg`: Regelvarianten, Anzeige und Lautstärken.
## Einstellen lassen sich alle im Optionsbildschirm (`OptionsMenu`, aus dem Spiel- und dem Hauptmenü, G9.3);
## dort auch die Spieloptionen des Originals (Ton ein/aus, Sprache als Text, Textgeschwindigkeit, Kampftempo).

## Die Spielsprache hat gewechselt (`apply_language`)
signal language_changed(code: String)

const PATH := "user://settings.cfg"
const RULES_SECTION := "rules"
const DISPLAY_SECTION := "display"
const AUDIO_SECTION := "audio"
const DEBUG_SECTION := "debug"
## Tastenbelegung (PT57, `KeyBindings`)
const KEYS_SECTION := "keys"
## Stand der Voreinstellung (2: W, A, S, D bewegen auch)
const KEYS_VERSION := "version"
const KEYS_VERSION_NOW := 2
const GAME_SECTION := "game"
## Schlüssel je Abschnitt (Name der Variablen = Schlüssel in der Datei)
const DISPLAY_KEYS: PackedStringArray = ["hd_portraits", "hd_textures", "sky_style", "dungeon_light", "fire_style", "spell_style", "palette_limit", "footsteps", "check_dice",
	"check_dice_sound", "hidden_checks_open", "fullscreen", "extended_animations", "native_animation_size",
	"equip_animations", "resolution", "all_resolutions", "resizable_window", "window_mode_chosen"]
const AUDIO_KEYS: PackedStringArray = ["music_volume", "sfx_volume", "ambience_volume", "voice_volume", "music_on", "sfx_on",
	"ambience_on", "voice_on", "subtitles", "sound_levels", "sounds_off", "sound_presets"]
const GAME_KEYS: PackedStringArray = ["language", "text_speed", "fight_speed", "auto_fight_speed", "tooltips", "icon_tooltips",
	"shop_style", "dice_seed_mode", "dice_seed", "sleep_speed", "travel_speed", "auto_update", "auto_update_asked"]
## Quellsprache der eigenen Texte (msgid in `godot/locale/*.po`, G17) und Rückfall der Originaltexte
const SOURCE_LANGUAGE := "de"
const DEBUG_KEYS: PackedStringArray = ["gif_fps", "gif_frames", "travel_reveal", "travel_labels", "travel_junction_ids",
	"travel_day_ms"]
## Bus je Lautstärke; Geräusche und Umgebungsgeräusche haben je einen Regler (Nutzerwunsch 19.12.2026)
const VOLUME_BUSES := {"music_volume": &"Music", "sfx_volume": &"SFX", "ambience_volume": &"Ambience",
	"voice_volume": &"Voice"}
## Höchster Pegel eines einzelnen Klangs im erweiterten Tonmenü (Prozent)
const MAX_SOUND_LEVEL := 150

## Regelvarianten (DSA2 genau oder nach Regelwerk), siehe `RuleOptions`
var rules := RuleOptions.new()
## Anzeige: große Heldenportraits (`Character.portrait_large`, 64 × 64) statt der
## Originalbilder (32 × 32), z. B. im Kampfbildschirm
var hd_portraits := true
## 3D-Texturen in doppelter Größe mit zusätzlichen Einzelheiten (`MapLoader.sized_texture`; Nutzerwunsch 23.12.2026)
var hd_textures := true

enum SkyStyle {
	## Himmel und Licht wie im Original (BLUESKY, Sterne, Dunsttabelle; `SkyState`)
	CLASSIC,
	## Modernisierter Himmel (G3.5d): Farbverlauf nach Sonnenstand, Wolken nach Wetter, Licht von Sonne
	## und Mond, Regen, Schnee und Gewitter (G3.5e)
	MODERN,
}
## Darstellung von Himmel und Licht in der 3D-Ansicht (`LocationSky`)
var sky_style := SkyStyle.MODERN

enum DungeonLight {
	## Licht wie im Original: Lichttabelle nach Entfernung, ab knapp drei Feldern die dunkelste Stufe (`SkyState`)
	CLASSIC,
	## 3D-Lichter der Gruppe (`DungeonLights`): Fackel orange und flackernd, Flim Flam bläulich-weiß, mehr Quellen etwas
	## heller; ohne Licht ganz schwarz (Nutzerwunsch 28.11.2026)
	MODERN,
}
## Licht in Dungeons (`LocationSky`, `DungeonLights`)
var dungeon_light := DungeonLight.MODERN

enum FireStyle {
	## Feuer als wechselnde Texturen wie im Original (`TextureAnimation`)
	TEXTURE,
	## Glut und Flammen aus Shadern (`fire_embers.gdshader`, `fire_flames.gdshader`; Nutzerwunsch 22.12.2026)
	SHADER,
}
## Animiertes Feuer in der 3D-Ansicht
var fire_style := FireStyle.SHADER

enum SpellStyle {
	## Zauber im Kampf wie im Original: fliegender Stern, Treffer-Animation, Glitzerregen (`FightMagicView`)
	ORIGINAL,
	## Eigene Effekte je Zauber und sichtbare Dauerzustände (`SpellVisuals`, `StatusVisuals`; Nutzerwunsch 22.12.2026)
	MODERN,
}
## Darstellung der Kampfzauber
var spell_style := SpellStyle.MODERN
## Palettenbegrenzer: die 3D-Ansicht zeigt nur Farben der Szenenpalette des Orts (G3.5d)
var palette_limit := true
## Bilder der BOB-Animationen (Gebäude, Lager) ringsum weitergezeichnet (`BobPlayer.extension`): Pixel 1:1
## im ganzen Fenster statt vergrößert (Nutzerwunsch 25.12.2026; Voreinstellung DSA aus)
var extended_animations := true
## Animationen und Videos (Intro, Zwischensequenzen, Gebäude- und Lageranimationen) in ihrer echten Pixelgröße, mittig,
## statt auf die Fläche vergrößert (Nutzerwunsch 21.11.2026; Vorgabe aus). `animation_scale` liefert den Faktor.
var native_animation_size := false
## Anlege-Animationen im Charakterbildschirm (Helm, Ring, Stiefel …, `EquipAnimation`) wie im Original; ein Klick
## bricht sie ab (Nutzerwunsch 02.12.2026; Vorgabe und Empfehlung an)
var equip_animations := true
## Schrittgeräusche in der 3D-Ansicht (`Footsteps`; im Original nicht vorhanden)
var footsteps := false
## Proben in Ereignissen (`EventUi.show_check`) und Gebäuden (`Ui.begin_shown_checks`): Würfelfenster bzw.
## Hinweis „Verdeckte Probe“ zeigen, Würfelgeräusch, verdeckte Proben offen würfeln (im Original nicht vorhanden)
var check_dice := true
var check_dice_sound := true
var hidden_checks_open := false
## Sprache für Prüfläufe (Deutsch, bzw. `-- --lang=xx`); hat Vorrang vor `language`
var _test_language := ""

## Lautstärken 0–1 (linear) der Busse Music, SFX, Ambience und Voice
var music_volume := 0.5
var sfx_volume := 0.5
var ambience_volume := 0.5
var voice_volume := 0.5
## Musik, Sound FX, Umgebungsgeräusche, Sprachausgabe ein/aus (aus = Bus stumm, die Lautstärke bleibt)
var music_on := true
var sfx_on := true
var ambience_on := true
var voice_on := true
## Erweitertes Tonmenü (Nutzerwunsch 19.12.2026): Pegel einzelner Klänge in Prozent (Name im Klangkatalog → 0–150;
## fehlt ein Name, gilt 100) und ausgeschaltete Klänge (werden im Spiel nicht gespielt)
var sound_levels := {}
var sounds_off := PackedStringArray()
## Eigene Voreinstellungen des Spielers: Name → {"levels": {…}, "off": […]}
var sound_presets := {}
## Sprache als Text: Untertitel zur Sprachausgabe (Videos der CD-Fassung)
var subtitles := true
## Vollbild statt Fenster (nicht im Original). Im Vollbild füllt das Bild den Bildschirm mit erhaltenem
## Seitenverhältnis (auch nicht ganzzahlig skaliert, schwarze Balken nur an den überzähligen Seiten); im Fenster bleibt es
## ganzzahlig (Nutzerwunsch 19.12.2026). Exklusives Vollbild: Das einfache ist unter Windows zwei Pixel kleiner als der
## Bildschirm, ganzzahlig blieb dann auf 3440 × 1440 nur das Dreifache (1920 × 1080) mittig
var fullscreen := false
## Beim allerersten Start gefragt: Vollbild oder Fenster (`Main`, einmal)
var window_mode_chosen := false
## Fenstergröße (Nutzerwunsch 13.12.2026): Vorgabe 1920 × 1080; passt sie nicht auf den Bildschirm, gilt die größte
## korrekt skalierte Größe, die passt (`fitted_resolution`). Im Vollbild ohne Wirkung.
var resolution := Vector2i(1920, 1080)
## Auch Größen, die kein ganzzahliges Vielfaches von 640 × 360 sind (`resolutions`); das Bild bleibt ganzzahlig
## skaliert, der Rest des Fensters wird schwarz
var all_resolutions := false
## Fenster mit der Maus größer und kleiner ziehen; das Bild passt sich an (wieder ganzzahlig skaliert)
var resizable_window := false
## Tooltips mit Erklärungen (Inventar: Abkürzungen und Regeln; nicht im Original)
var tooltips := true
## Tooltips der Aktionssymbole rechts in der 3D-Ansicht, im Lager und in Gebäuden (PT59; nicht im Original)
var icon_tooltips := true
## Beim Start nach einer neuen Version sehen (`Updater`); beim ersten Hauptmenü fragt das Spiel einmal danach
var auto_update := false
var auto_update_asked := false

enum ShopStyle {
	## Kaufen wie im Original: Raster mit 15 Waren je Seite, Stapel fragen nach der Zahl (`ShopScreen`)
	DSA2,
	## Liste zum Rollen, nach Gruppen, mit Werten, Beschreibung, Anzahl je Eintrag und Summe (`ShopList`,
	## Nutzerwunsch 21.12.2026)
	MODERN,
}
## Ladenbildschirm: Kaufen, Verkaufen, Reparatur beim Schmied, Einlagern und Abholen im Lagerhaus
var shop_style := ShopStyle.MODERN
## Tastenbelegung (PT57): je Befehl die Tasten, sofort in der Input Map
var key_bindings := KeyBindings.new(true)

## Spielsprache (G17, `docs/LOKALISIERUNG.md`): "" = automatisch (`default_language`, sonst die Systemsprache, sofern
## es sie gibt, sonst Deutsch); sonst ein Sprachcode ("de", "en" …). Prüfszenen laufen immer auf Deutsch (außer mit
## `-- --lang=xx`).
var language := ""

## Sprache bei „automatisch“ (Inspector von `autoload/Settings.tscn`): "" = Systemsprache, sonst ein Sprachcode wie
## "de" oder "en". Die Wahl im Optionsbildschirm geht vor.
@export var default_language := ""

## Tempo des Originals (Textdarstellung, manueller Kampf, Computerkampf): 0 Turbo,
## 1 Schnell, 2 Mittel, 3 Langsam (G9.4). Die Textdarstellung kennt zusätzlich „bis zum Klick“ (nicht im Original).
## - Textdarstellung: ein Textfenster ohne Antworten schließt nach `text_duration`; im manuellen Kampf
##   bestimmt sie, wie lange Meldungen stehen (Stufe · 20 + 20 Takte).
## - Kampftempo: Wartetakte je Animationsschritt (0, 3, 7, 15), im Computerkampf dessen eigene Stufe;
##   dort auch die Meldungen (Stufe · 20 + 40 Takte).
enum Speed { TURBO, FAST, MEDIUM, SLOW, CLICK }
## Takte des Originals je Sekunde und Wartetakte je Animationsschritt
const TICKS_PER_SECOND := 18.2
const FIGHT_WAIT_TICKS: Array[int] = [0, 3, 7, 15]
var text_speed := Speed.MEDIUM
var fight_speed := Speed.MEDIUM
var auto_fight_speed := Speed.TURBO
## Zufall der Würfel (Nutzerwunsch 19.12.2026): wechselnd = jedes neue Spiel und jedes Laden würfelt neu; mit dem
## Spielstand = jedes neue Spiel neu, nach dem Laden fallen dieselben Würfe wie beim Speichern; fest = jedes neue Spiel
## beginnt mit dem Seed `dice_seed`, nach dem Laden wie gespeichert
enum DiceSeed { CHANGING, WITH_SAVE, FIXED }
var dice_seed_mode := DiceSeed.CHANGING
var dice_seed := 1994
## Wievielmal so schnell wie bis 0.9.3.0 die Zeit beim Schlafen (Lager, Herberge) und auf der Reise abläuft (Rückmeldung eines Testspielers 25.12.2026)
var sleep_speed := 3.0
var travel_speed := 2.0
## GIF-Aufnahme der Debug-Konsole (F11, `GifRecorder`; Befehl `gif`): Bilder je Sekunde und Länge in Bildern
var gif_fps := 10
var gif_frames := 20
## Weltkarte der Reise (Befehl `travel`, G10.4): alle Wege zeigen, Orte und Ereignisse beschriften,
## Kreuzungs-IDs zeigen, Anzeigedauer eines Spieltags in ms (0 = Wert der Szene, `TravelController`)
var travel_reveal := false
var travel_labels := false
var travel_junction_ids := false
var travel_day_ms := 0
## Stumm, ohne die gespeicherten Lautstärken anzurühren: Prüfszenen (`res://tests/…`, auch aus
## `RunTests`) laufen still, damit sie nebenher nicht stören – außer mit `-- --sound`; jede andere
## Szene mit `-- --mute`
var muted := false
## Einstellungen speichern? Prüfszenen (`res://tests/…`) schreiben `settings.cfg` nie (sie dürfen Einstellungen
## umstellen, etwa der Startbildschirm „Neues Spiel“, ohne die des Spielers zu verändern)
var persist := true
## Läuft eine Prüfszene (`res://tests/…`)? Dann wartet nichts auf einen Klick des Spielers
var test_run := false


## Vor allem anderen das Paket mit den erzeugten Daten einhängen (G18.11): Godot lädt die Skripte der Autoloads der
## Reihe nach und erzeugt jedes gleich; `Settings` ist das erste, die späteren laden über `preload` schon Grafiken
## aus `assets/nlt/` (in `_ready` wäre es zu spät)
func _init() -> void:
	NltPack.mount()


func _ready() -> void:
	var user_args := OS.get_cmdline_user_args()
	var test_scene := Array(OS.get_cmdline_args()).any(func(arg: String) -> bool: return arg.begins_with("res://tests/"))
	muted = "--mute" in user_args or (test_scene and not "--sound" in user_args)
	persist = not test_scene
	test_run = test_scene
	load_settings()
	if test_scene:
		_test_language = SOURCE_LANGUAGE
	for arg in user_args:
		if arg.begins_with("--lang="):
			_test_language = arg.trim_prefix("--lang=")
	apply_language()
	# Pseudolokalisierung (G17.7): Akzente, +40 %, « » (`PseudoTranslation`); `--pseudo=0.6` für eine andere Verlängerung
	for arg in user_args:
		if arg == "--pseudo" or arg.begins_with("--pseudo="):
			PseudoTranslation.set_enabled(true, float(arg.trim_prefix("--pseudo=")) if "=" in arg else 0.4)
	# Abnahme Englisch (G17): deutsche Anzeigetexte im laufenden Spiel aufspüren (tests/german_finder.gd)
	if "--find-german" in user_args:
		get_tree().root.add_child.call_deferred(load("res://tests/german_finder.gd").new())
	# Layout (G17.7): Texte, die nicht in ihr Fenster passen (tests/layout_finder.gd)
	if "--find-overflow" in user_args:
		get_tree().root.add_child.call_deferred(load("res://tests/layout_finder.gd").new())


## Fehlt die Datei oder ein Schlüssel (neue Regelvariante), wird er mit seiner Voreinstellung
## nachgetragen; so steht jede Einstellung in der Datei und lässt sich dort ändern
func load_settings() -> void:
	var file := ConfigFile.new()
	var complete := file.load(PATH) == OK
	for section_keys: Array in _sections():
		var section: String = section_keys[0]
		var target: Object = section_keys[1]
		if section == KEYS_SECTION and not persist:
			continue   # Prüfszenen mit der Voreinstellung der Tasten
		for key: String in section_keys[2]:
			complete = complete and file.has_section_key(section, key)
			target.set(key, file.get_value(section, key, target.get(key)))
	# A2 war bis 0.8.1.14 ein Schalter mit zwei Stellungen; „DSA2“ bleibt erhalten
	if not file.has_section_key(RULES_SECTION, "gardianum") and file.get_value(RULES_SECTION, "gardianum_without_effect", false):
		rules.gardianum = RuleOptions.Gardianum.ORIGINAL
	if persist and int(file.get_value(KEYS_SECTION, KEYS_VERSION, 1)) < KEYS_VERSION_NOW:
		key_bindings.add_letters()
		complete = false
	apply_audio()
	apply_display()
	if not complete:
		save_settings()


func save_settings() -> void:
	if not persist:
		return
	var file := ConfigFile.new()
	file.load(PATH)
	for section_keys: Array in _sections():
		for key: String in section_keys[2]:
			file.set_value(section_keys[0], key, (section_keys[1] as Object).get(key))
	file.set_value(KEYS_SECTION, KEYS_VERSION, KEYS_VERSION_NOW)
	file.save(PATH)


## Alle Werte (zum Vergleichen und Zurücksetzen im Optionsmenü)
func snapshot() -> Dictionary:
	var values := {}
	for section_keys: Array in _sections():
		for key: String in section_keys[2]:
			values["%s/%s" % [section_keys[0], key]] = (section_keys[1] as Object).get(key)
	return values


func restore(values: Dictionary) -> void:
	for section_keys: Array in _sections():
		for key: String in section_keys[2]:
			var path := "%s/%s" % [section_keys[0], key]
			if values.has(path):
				(section_keys[1] as Object).set(key, values[path])
	apply_audio()


## Lautstärken auf die Busse (`muted`: Master stumm); ein ausgeschalteter Kanal ist stumm
func apply_audio() -> void:
	AudioServer.set_bus_mute(0, muted)
	for key: String in VOLUME_BUSES:
		var bus := AudioServer.get_bus_index(VOLUME_BUSES[key])
		if bus >= 0:
			var volume: float = get(key)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
			AudioServer.set_bus_mute(bus, volume <= 0.0 or not get(key.replace("_volume", "_on")))


## Die Sprachen, in die das Spiel übersetzt ist (Quellsprache und jede geladene Übersetzung), als Codes
func languages() -> PackedStringArray:
	var result := PackedStringArray([SOURCE_LANGUAGE])
	for code in TranslationServer.get_loaded_locales():
		var base := code.get_slice("_", 0)
		if not base in result:
			result.append(base)
	return result


## Die tatsächlich benutzte Sprache: die eingestellte, bei "" `default_language`, sonst die Systemsprache, wenn es sie
## gibt, sonst die Quellsprache
func current_language() -> String:
	if not _test_language.is_empty():
		return _test_language
	if not language.is_empty():
		return language
	if default_language in languages():
		return default_language
	var system := OS.get_locale_language()
	return system if system in languages() else SOURCE_LANGUAGE


## Sprache an Godot geben (`tr`, automatisch übersetzte Steuerelemente); meldet `language_changed`
func apply_language() -> void:
	var code := current_language()
	if TranslationServer.get_locale() != code:
		TranslationServer.set_locale(code)
		if PseudoTranslation.enabled():
			PseudoTranslation.set_enabled(true)
		language_changed.emit(code)


## Wie lange ein Textfenster ohne Antworten mit `lines` Zeilen offen bleibt (Zeilen · (Stufe · 2 + 2) · 12
## Takte); 0 = bis zum Klick
func text_duration(lines: int) -> float:
	if text_speed >= Speed.CLICK:
		return 0.0
	return maxi(lines, 1) * (int(text_speed) * 2 + 2) * 12 / TICKS_PER_SECOND


## Faktor für das Tempo der Kampfanimationen (Mittel = 1, Turbo 8, Langsam 0,5); `auto`: Computerkampf
func fight_animation_factor(auto: bool) -> float:
	var speed := clampi(int(auto_fight_speed if auto else fight_speed), 0, FIGHT_WAIT_TICKS.size() - 1)
	return float(1 + FIGHT_WAIT_TICKS[Speed.MEDIUM]) / float(1 + FIGHT_WAIT_TICKS[speed])


## Faktor für die Dauer der Kampfmeldungen (Mittel im manuellen Kampf = 1); `auto`: Computerkampf
func fight_message_factor(auto: bool) -> float:
	var base := float(Speed.MEDIUM * 20 + 20)
	if auto:
		return float(clampi(int(auto_fight_speed), 0, 3) * 20 + 40) / base
	return float(clampi(int(text_speed), 0, 3) * 20 + 20) / base


## Fenster bzw. Vollbild, Fenstergröße und Ziehen (nicht im Editor und nicht headless). Eine neue Größe setzt das
## Fenster mittig auf den Bildschirm.
func apply_display() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		return
	var wanted := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != wanted and not (not fullscreen
			and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(wanted)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, not resizable_window)
	get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if fullscreen \
		else Window.CONTENT_SCALE_STRETCH_INTEGER
	if fullscreen or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED:
		return
	var size := fitted_resolution()
	if DisplayServer.window_get_size() != size:
		DisplayServer.window_set_size(size)
		var screen := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen)
		DisplayServer.window_set_position(usable.position + ((usable.size - size) / 2).max(Vector2i.ZERO))


## Grundgröße des Bilds (640 × 360); korrekt skaliert = ein ganzzahliges Vielfaches davon
const BASE_RESOLUTION := Vector2i(640, 360)
## Übliche Bildschirmgrößen für „Alle Bildschirmauflösungen zulassen“ (Godot kennt die Modi des Bildschirms nicht;
## dazu kommt immer die des Bildschirms selbst)
const COMMON_RESOLUTIONS: Array[Vector2i] = [Vector2i(800, 600), Vector2i(1024, 768), Vector2i(1152, 864),
	Vector2i(1280, 800), Vector2i(1280, 1024), Vector2i(1366, 768), Vector2i(1440, 900), Vector2i(1600, 900),
	Vector2i(1600, 1200), Vector2i(1680, 1050), Vector2i(1920, 1200), Vector2i(2560, 1080), Vector2i(2560, 1600),
	Vector2i(3440, 1440), Vector2i(3840, 2400), Vector2i(5120, 2160), Vector2i(5120, 2880)]


## Größe des Bildschirms, auf dem das Fenster steht (headless: 4K, damit die Liste vollständig ist)
func screen_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(3840, 2160)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## Die angebotenen Fenstergrößen, aufsteigend, keine größer als `screen`: die korrekt skalierten (640 × 360,
## 1280 × 720 …) und mit `all` dazu die üblichen und die des Bildschirms
func resolutions(all := all_resolutions, screen := screen_size()) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var factor := 1
	while BASE_RESOLUTION.x * factor <= screen.x and BASE_RESOLUTION.y * factor <= screen.y:
		result.append(BASE_RESOLUTION * factor)
		factor += 1
	if result.is_empty():
		result.append(BASE_RESOLUTION)
	if all:
		for size: Vector2i in COMMON_RESOLUTIONS + [screen]:
			if size.x <= screen.x and size.y <= screen.y and size.x >= BASE_RESOLUTION.x \
					and size.y >= BASE_RESOLUTION.y and not size in result:
				result.append(size)
		result.sort_custom(_smaller_resolution)
	return result


## Sortierung nach Fläche, bei gleicher Fläche nach Breite
static func _smaller_resolution(a: Vector2i, b: Vector2i) -> bool:
	return a.x * a.y < b.x * b.y or (a.x * a.y == b.x * b.y and a.x < b.x)


## Ist `size` korrekt skaliert (ganzzahliges Vielfaches von 640 × 360)?
func is_scaled(size: Vector2i) -> bool:
	return size.x % BASE_RESOLUTION.x == 0 and size.y % BASE_RESOLUTION.y == 0 \
		and size.x * BASE_RESOLUTION.y == size.y * BASE_RESOLUTION.x


## Die Fenstergröße, die tatsächlich gilt: `resolution`, wenn sie angeboten wird (passt auf den Bildschirm, bei
## ausgeschaltetem `all_resolutions` korrekt skaliert), sonst die größte korrekt skalierte, die nicht größer ist –
## so startet das Fenster nie größer als der Bildschirm
func fitted_resolution(screen := screen_size()) -> Vector2i:
	if resolution in resolutions(all_resolutions, screen):
		return resolution
	var best := BASE_RESOLUTION
	for size in resolutions(false, screen):
		if size.x <= resolution.x and size.y <= resolution.y:
			best = size
	return best


## Die Voreinstellungen der Schlüssel `keys` ("abschnitt/name" wie `snapshot`)
func defaults(keys: PackedStringArray) -> Dictionary:
	var fresh: Object = get_script().new()
	var result := {}
	for path in keys:
		var key := path.get_slice("/", 1)
		var source: Object = fresh.rules if path.begins_with(RULES_SECTION + "/") \
			else fresh.key_bindings if path.begins_with(KEYS_SECTION + "/") else fresh
		result[path] = source.get(key)
	fresh.free()
	return result


## [Abschnitt, Objekt, Schlüssel]
func _sections() -> Array:
	return [[RULES_SECTION, rules, PackedStringArray(rules.option_names() + RuleOptions.VALUE_NAMES)],
		[DISPLAY_SECTION, self, DISPLAY_KEYS],
		[AUDIO_SECTION, self, AUDIO_KEYS], [GAME_SECTION, self, GAME_KEYS], [DEBUG_SECTION, self, DEBUG_KEYS],
		[KEYS_SECTION, key_bindings, KeyBindings.actions()]]


## Vergrößerung einer Animation: `filled` (der Faktor, der die Fläche füllt) oder 1 bei `native_animation_size`
func animation_scale(filled: float) -> float:
	return 1.0 if native_animation_size else filled
