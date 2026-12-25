extends Node
## Autoload `Audio`: Klang ueber einen Pool von Abspielern auf dem Bus "SFX" bzw. "Ambience" (je nach Eintrag im
## Klangkatalog; `docs/GODOT_FAHRPLAN.md` 2.2). Nur Geraeusche: Musik spielt das Autoload `Music` (G3.8), die
## Umgebungsschleifen `Ambience`. Pegel und Ein/Aus je Klang aus `Settings` (erweitertes Tonmenue, 19.12.2026).
## Jeder Klick auf eine Schaltflaeche, die selbst kein Geraeusch macht, spielt einen der Menueklaenge
## (`ui_menu_click_*`, nicht im Original).

const POOL_SIZE : int = 16
## Zaubernamen in SPEECH.DAT: MSP01 ist Eintrag 31, FSP01 Eintrag 116
const SPELL_SPEECH_MALE := 30
const SPELL_SPEECH_FEMALE := 115

## Name der Menueklaenge im Katalog; ein Klick bleibt still, wenn kurz davor ein anderes Geraeusch begann
const CLICK_SOUNDS := "ui_menu_click"
const CLICK_QUIET_MSEC := 120
## Eine Schaltflaeche mit diesem Meta (true) klickt nicht (z. B. die Probe-Knoepfe des Optionsbildschirms)
const NO_CLICK := &"no_click_sound"
const AMBIENCE_POOL := 4
## Computerkampf: Geräusche leiser, weil sie dort dicht aufeinander folgen – so viel im Tempo des manuellen Kampfs, dazu so viel je Verdopplung
## des Tempos, und höchstens so viele zugleich
const COMPUTER_FIGHT_DB := -4.0
const COMPUTER_FIGHT_DB_PER_SPEED := -2.0
const COMPUTER_FIGHT_VOICES := 3

var _players : Array[AudioStreamPlayer] = []
var _ambience_players: Array[AudioStreamPlayer] = []
var _ambience_index := 0
## Wann das letzte Geraeusch begann (ms), fuer den Klick
var _last_start := -100000
## Naechste Variante je Reihe (`play_variant`)
var _next_variant := {}
var _players_2d : Array[AudioStreamPlayer2D] = []
var _index : int = 0
var _index_2d : int = 0
## Startzeit je Klangname in Sekunden (`play_sound`, `min_gap`)
var _started := {}
## Sprache der CD-Fassung (`tools/audio_godot.py --nur sprache`): ein Sprecher auf dem Bus "Voice"
var _voice: AudioStreamPlayer
var _speech_names := {}
## Zuschlag im Computerkampf (dB), 0 = kein Computerkampf
var _fight_db := 0.0

func _ready() -> void:
	self.process_mode=Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)

	for i in AMBIENCE_POOL:
		var a := AudioStreamPlayer.new()
		a.bus = "Ambience"
		add_child(a)
		_ambience_players.append(a)
	get_tree().node_added.connect(_on_node_added)

	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)

	for i in POOL_SIZE:
		var p2d := AudioStreamPlayer2D.new()
		p2d.bus = "SFX"
		add_child(p2d)
		_players_2d.append(p2d)

## Läuft ein Computerkampf (mit dem Tempo `speed`, 1 = Mittel)? Dann klingen die Geräusche leiser und nicht alle übereinander
func set_computer_fight(on: bool, speed := 1.0) -> void:
	_fight_db = COMPUTER_FIGHT_DB + COMPUTER_FIGHT_DB_PER_SPEED * maxf(log(speed) / log(2.0), 0.0) if on else 0.0


## Platz für ein neues Geräusch im Computerkampf: dasselbe Geräusch beginnt neu, statt sich zu verdoppeln, und die ältesten enden
func _thin_out(stream: AudioStream) -> void:
	var playing: Array[AudioStreamPlayer] = []
	for i in POOL_SIZE:   # ältestes zuerst
		var player := _players[(_index + i) % POOL_SIZE]
		if not player.playing:
			continue
		if player.stream == stream:
			player.stop()
		else:
			playing.append(player)
	for i in playing.size() - COMPUTER_FIGHT_VOICES + 1:
		playing[i].stop()


func play(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, bus := &"SFX") -> AudioStreamPlayer:
	var player: AudioStreamPlayer
	if bus == &"Ambience":
		player = _ambience_players[_ambience_index]
		_ambience_index = (_ambience_index + 1) % AMBIENCE_POOL
	else:
		if _fight_db < 0.0:
			_thin_out(stream)
			volume_db += _fight_db
		player = _players[_index]
		_index = (_index + 1) % POOL_SIZE
		_last_start = Time.get_ticks_msec()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	return player

func play_at(stream: AudioStream, pos: Vector2, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer2D:
	var player := _players_2d[_index_2d]
	_index_2d = (_index_2d + 1) % POOL_SIZE
	player.global_position = pos
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	return player


## Sprachprobe der CD-Fassung nach Eintragsnummer in SPEECH.DAT (`cd` = false) bzw. SPEECHCD.DAT; ersetzt die
## laufende. Ohne exportierte Sprache bleibt es still (null).
## Namen der Sprachproben einmal lesen (Programmstart, `Startup.warm_up`); false ohne exportierte Sprache
func preload_speech_names() -> bool:
	if _speech_names.is_empty():
		var path := "res://assets/nlt/speech/index.json"
		if not FileAccess.file_exists(path):
			return false
		_speech_names = JSON.parse_string(FileAccess.get_file_as_string(path))
	return not _speech_names.is_empty()


func play_speech(index: int, cd := false) -> AudioStreamPlayer:
	if not preload_speech_names():
		return null
	var sample_name: String = _speech_names.get("speechcd" if cd else "speech", {}).get(str(index), "")
	var file := "res://assets/nlt/speech/%s.wav" % sample_name
	if sample_name.is_empty() or not ResourceLoader.exists(file):
		return null
	_voice.stream = load(file)
	_voice.play()
	return _voice


## Länge einer Sprachprobe in Sekunden, 0 = gibt es nicht
func speech_length(index: int, cd := false) -> float:
	if not preload_speech_names():
		return 0.0
	var file := "res://assets/nlt/speech/%s.wav" % _speech_names.get("speechcd" if cd else "speech", {}).get(str(index), "")
	return (load(file) as AudioStream).get_length() if ResourceLoader.exists(file) else 0.0


## Läuft gerade eine Sprachprobe?
func is_speaking() -> bool:
	return _voice.playing


func stop_speech() -> void:
	_voice.stop()


## Der Zaubername, den ein Held beim Sprechen des Spruchs nennt: Eintrag Spruchnummer + 30 in
## SPEECH.DAT (MSP01–85, Mann) bzw. + 115 (FSP01–85, Frau). Kehrt zurück, wenn er verklungen ist; in den Prüfläufen
## (stumm) ohne zu warten.
func say_spell(spell_number: int, female: bool) -> void:
	var voice := play_speech(spell_number + (SPELL_SPEECH_FEMALE if female else SPELL_SPEECH_MALE))
	if voice != null and not Settings.muted:
		await voice.finished


## Geraeusch des Originals nach Nummer in FX.DAT (`Fx`) mit seiner Lautstaerke aus dem Klangkatalog;
## `only_if_quiet`: nur, wenn gerade kein anderes Geraeusch laeuft (das Original prueft das z. B. bei
## Schadensschreien)
func play_fx(id: int, only_if_quiet := false) -> AudioStreamPlayer:
	if only_if_quiet and is_playing():
		return null
	return _play_entry(SoundLibrary.get_default().by_id(id), 1.0)


## Klang aus dem Klangkatalog nach Namen (`SoundEntry.name`) mit seiner Lautstaerke. `min_gap`: Sekunden,
## die seit dem letzten Start dieses Klangs vergangen sein muessen, sonst bleibt es bei dem einen (z. B.
## mehrere Wuerfelfenster, die gleichzeitig rollen)
func play_sound(sound_name: String, pitch := 1.0, min_gap := 0.0) -> AudioStreamPlayer:
	var entry := SoundLibrary.get_default().by_name(sound_name)
	if entry == null:
		return null
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_started.get(sound_name, -1000.0)) < min_gap:
		return null
	_started[sound_name] = now
	return _play_entry(entry, pitch)


## Laeuft gerade ein Geraeusch?
func is_playing() -> bool:
	return _players.any(func(player: AudioStreamPlayer) -> bool: return player.playing)


## Die naechste eingeschaltete Variante der Reihe `prefix` (`prefix_1`, `prefix_2` …) reihum; null = keine
func next_variant(prefix: String) -> SoundEntry:
	var all := SoundLibrary.get_default().variants(prefix)
	for i in all.size():
		var index: int = (int(_next_variant.get(prefix, 0)) + i) % all.size()
		if all[index].is_enabled() and all[index].stream() != null:
			_next_variant[prefix] = index + 1
			return all[index]
	return null


## Die naechste Variante der Reihe `prefix` spielen (Schritte, Klicks, Donner …)
func play_variant(prefix: String, pitch := 1.0) -> AudioStreamPlayer:
	return _play_entry(next_variant(prefix), pitch)


func _play_entry(entry: SoundEntry, pitch: float) -> AudioStreamPlayer:
	if entry == null or not entry.is_enabled():
		return null
	var stream := entry.stream()
	return play(stream, entry.play_volume_db(), pitch, entry.bus) if stream != null else null


## Neue Schaltflaechen bekommen den Menueklang
func _on_node_added(node: Node) -> void:
	# Knoten, die umgehängt oder erneut eingefügt werden, sind schon verbunden
	if node is BaseButton:
		var button := node as BaseButton
		if not button.pressed.is_connected(_on_button_pressed.bind(button)):
			button.pressed.connect(_on_button_pressed.bind(button))


func _on_button_pressed(button: BaseButton) -> void:
	if is_instance_valid(button) and not button.get_meta(NO_CLICK, false):
		_click.call_deferred(Time.get_ticks_msec())


## Erst nach den Aufgaben des Klicks: macht die Schaltflaeche selbst ein Geraeusch, bleibt der Klick still
func _click(pressed_at: int) -> void:
	if _last_start >= pressed_at - CLICK_QUIET_MSEC:
		return
	play_variant(CLICK_SOUNDS)
