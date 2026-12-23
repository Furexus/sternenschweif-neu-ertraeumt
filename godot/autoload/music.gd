extends Node
## Autoload `Music`: Musik (G3.8, `docs/formate/AUDIO.md`). Getrennt von `Audio`, das nur Geräusche spielt.
## Als Autoload liegt es über allen Szenen; ein Moduswechsel (`SceneRouter`, z. B. Reise → Erkundung)
## unterbricht die Musik nicht.
##
## - `play`: Stück wechseln, mit Überblenden; dasselbe Stück läuft einfach weiter (wie im Original).
##   Mit `Sync.BAR`/`Sync.BEAT` erst auf dem nächsten Takt bzw. Schlag des laufenden Stücks (`bpm`).
## - `push`/`pop`: ein Stück vorübergehend (Gebäude, Automap, Kampf, Spielmenü); `pop` kehrt zum
##   vorigen an derselben Stelle zurück.
## - `set_layer_volume`: dynamische Musik, Lautstärke einer mitlaufenden Spur (`MusicTrack.layers`).
## - `set_duck`: Musik leiser, solange die Umgebung selbst Musik spielt (Taverne).
## - Signale `beat`/`bar` für Dinge, die im Takt passieren sollen.
## Ein Stück ohne Klang (nur MIDI-Vorlage) gilt als laufend, ist aber still.

enum Sync { NOW, BEAT, BAR }

const BUS := &"Music"
## Lautstärke für „aus“ beim Überblenden
const SILENT_DB := -60.0
## `skip_ahead` springt höchstens bis so viele Sekunden vor das Ende des Stücks
const SKIP_END_MARGIN := 0.5

signal track_changed(track: MusicTrack)
## Eine einmal gespielte Sequenz (`play_variant` mit `once`) ist zu Ende
signal variant_finished()
signal beat(index: int)
signal bar(index: int)

## Das laufende Stück (null = keins)
var current: MusicTrack
## Vorübergehend verdrängte Stücke: {track, position}
## Laufende Sequenz des Stücks (0 = das Stück selbst, sonst eine Fassung aus `MusicTrack.variant_paths`)
var variant := 0
var _stack: Array[Dictionary] = []
## Zählt jedes `clear_stack` (Laden): Wer vor dem Laden `push` gerufen hat, prüft damit vor seinem `pop`, ob sein Eintrag
## noch liegt – sonst nähme er den eines anderen herunter (das Esc-Menü nahm nach dem Laden die Kampfmusik weg, PT8)
var generation := 0
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _fades: Array[Tween] = [null, null]
## Zählt Wechselwünsche; ein auf Takt wartender Wechsel verfällt, wenn ein neuerer kommt
var _request := 0
var _last_beat := -1
## Absenkung der Musik (`set_duck`)
const DUCK_EFFECT := "duck"
var _duck_target := 0.0
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
		player.finished.connect(func() -> void:
			if player == _players[_active] and variant != 0:
				variant_finished.emit())


## Musik leiser, solange andere Musik klingt (Tavernengeräusche, PT44): `db` unter der eingestellten Lautstärke, 0 = normal.
## Ein eigener Verstärker auf dem Musik-Bus, damit die Einstellung des Spielers unberührt bleibt
func set_duck(db: float, fade := 1.5) -> void:
	if is_equal_approx(db, _duck_target):
		return
	_duck_target = db
	var amplify := _duck_effect()
	if amplify == null:
		return
	if _duck_tween != null:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(amplify, "volume_db", db, fade)


## Die gerade gewünschte Absenkung (für Prüfungen)
func duck_db() -> float:
	return _duck_target


func _duck_effect() -> AudioEffectAmplify:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		return null
	for i in AudioServer.get_bus_effect_count(bus):
		var effect := AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectAmplify and effect.resource_name == DUCK_EFFECT:
			return effect
	var amplify := AudioEffectAmplify.new()
	amplify.resource_name = DUCK_EFFECT
	AudioServer.add_bus_effect(bus, amplify)
	return amplify


func _process(_delta: float) -> void:
	if current == null or current.bpm <= 0.0 or not _players[_active].playing:
		_last_beat = -1
		return
	var index := int(position() * current.bpm / 60.0)
	if index != _last_beat:
		_last_beat = index
		beat.emit(index)
		if index % current.beats_per_bar == 0:
			@warning_ignore("integer_division")
			bar.emit(index / current.beats_per_bar)


## Stück spielen (null = Stille); `fade` Sekunden Überblenden, `from` Startstelle in Sekunden
func play(track: MusicTrack, fade := 1.0, sync := Sync.NOW, from := 0.0) -> void:
	if track == current and variant == 0:
		return
	_request += 1
	var request := _request
	var wait := _time_to(sync)
	if wait > 0.0:
		await get_tree().create_timer(wait, true, false, true).timeout
		if request != _request:
			return
	_switch(track, fade, from)


## Stück des Originals nach Nummer
func play_id(track_id: int, fade := 1.0, sync := Sync.NOW) -> void:
	play(MusicTrack.by_id(track_id), fade, sync)


## Andere Sequenz des laufenden Stücks (XMI mit mehreren Stücken, z. B. TAVERN): spielt deren eigene Fassung
## (`MusicTrack.variant_paths`); fehlt sie, bleibt alles, wie es ist (false). Wie im Original beginnt die Sequenz von
## vorn. `once`: nur einmal spielen, danach meldet `variant_finished` (Musizieren).
func play_variant(sequence: int, fade := 0.5, once := false) -> bool:
	if current == null or (sequence == variant and not once) or not current.has_variant(sequence):
		return false
	_request += 1
	_switch(current, fade, 0.0, sequence, not once)
	return true


## Vorübergehend ein anderes Stück; `pop` kehrt zurück
func push(track: MusicTrack, fade := 0.5) -> void:
	_stack.append({"track": current, "position": position(), "variant": variant})
	play(track, fade)


## Beim Laden eines Spielstands: was Fenster und Gebäude vorübergehend spielten, ist vorbei
func clear_stack() -> void:
	_stack.clear()
	generation += 1


## Zurück zum Stück vor dem letzten `push`, an derselben Stelle
func pop(fade := 0.5) -> void:
	if _stack.is_empty():
		return
	var previous: Dictionary = _stack.pop_back()
	if previous.track == current and previous.get("variant", 0) == variant:
		return
	_request += 1
	_switch(previous.track, fade, previous.position, previous.get("variant", 0))


func stop(fade := 1.0) -> void:
	_request += 1
	_switch(null, fade, 0.0)


## Stelle im laufenden Stück in Sekunden
func position() -> float:
	var player := _players[_active]
	return player.get_playback_position() if player.playing else 0.0


## Im laufenden Stück `seconds` weiterspringen (Zwischensequenzen: übersprungene Sprache und Bilder, damit die Musik
## wieder zum Bild passt; eine Erweiterung des Ports, das Original spult nicht). Am Ende des Stücks bleibt es knapp davor.
func skip_ahead(seconds: float) -> void:
	var player := _players[_active]
	if seconds <= 0.0 or not player.playing or player.stream == null:
		return
	var length := player.stream.get_length()
	var target := player.get_playback_position() + seconds
	if length > 0.0:
		target = minf(target, maxf(0.0, length - SKIP_END_MARGIN))
	player.seek(target)


## Dynamische Musik: Lautstärke der mitlaufenden Spur `layer` (0 = erste der `layers`)
func set_layer_volume(layer: int, volume_db: float, fade := 0.5) -> void:
	var stream := _players[_active].stream as AudioStreamSynchronized
	if stream == null or layer + 1 >= stream.stream_count:
		return
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: stream.set_sync_stream_volume(layer + 1, value),
		stream.get_sync_stream_volume(layer + 1), volume_db, fade)


## Sekunden bis zum nächsten Schlag bzw. Takt des laufenden Stücks (0 = sofort)
func _time_to(sync: Sync) -> float:
	if sync == Sync.NOW or current == null or current.bpm <= 0.0 or not _players[_active].playing:
		return 0.0
	var length := 60.0 / current.bpm * (current.beats_per_bar if sync == Sync.BAR else 1)
	return length - fmod(position(), length)


func _switch(track: MusicTrack, fade: float, from: float, sequence := 0, looping := true) -> void:
	current = track
	variant = sequence
	_fade(_active, SILENT_DB, fade, true)
	var stream := track.make_stream(sequence, looping) if track != null else null
	if stream != null:
		_active = 1 - _active
		var player := _players[_active]
		player.stream = stream
		player.volume_db = SILENT_DB
		player.play(from)
		_fade(_active, track.volume_db, fade, false)
	track_changed.emit(track)


func _fade(index: int, volume_db: float, duration: float, stop_after: bool) -> void:
	var player := _players[index]
	if _fades[index] != null:
		_fades[index].kill()
	if not player.playing:
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", volume_db, maxf(duration, 0.01))
	if stop_after:
		tween.tween_callback(player.stop)
	_fades[index] = tween
