class_name EventClockSystem
extends Node
## Zeit- und Merkerauslöser der Ereignisse (Teil des Autoloads `World`): Ereignisse, deren Startknoten `clock` trägt, laufen
## - `{"at": "08:00"}`: jeden Tag, wenn die Uhr diese Zeit überschreitet (z. B. das 8-Uhr-Signal Lowangens;
##   `"00:00"` = Tageswechsel);
## - `{"every_minutes": n}`: alle n Spielminuten – springt die Uhr weiter (Schlafen, Rasten), so oft, wie Takte vergangen
##   sind (wie die 5-Minuten- und Stundenroutinen des Originals), höchstens `MAX_REPEATS` Mal;
## - `{"flag": Merker, "op": "==", "value": n}`: sobald sich der Merker ändert und die Bedingung gilt (z. B. der gebannte
##   Poltergeist, das Original prüft `phextempel_poltergeist_state` in jedem Takt);
## - mit `"per_hero": true` einmal je verfügbarem Helden, der dann der auslösende Held ist (Auswahl „auslösender Held“);
## - mit `"outside": true` erst, wenn die Gruppe draußen in der Erkundung ist (kein Gebäude; z. B. Gavrons Verfolgung, die das
##   Original in jedem Bild der Stadtansicht prüft).
## Fällige Ereignisse warten, bis kein Fenster offen ist, und laufen dann nacheinander; sie prüfen Ort und Voraussetzungen
## selbst (Bedingungen). Die letzte Auslösung je Ereignis steht im Spielstand (`WorldState.clock_events`), ebenso die noch
## wartenden Ereignisse (`waiting_data`, `restore_waiting`; F152).
##
## Ereignisdateien werden erst bei Bedarf geladen, den Läufer startet die Ereignisschicht (`EventBus.request`,
## `EventServices`, G18.10): ein fester Verweis zöge beim Laden von `World` über die Ereignisse wieder `World` nach
## (Ladezyklus, siehe `JailSystem`).

## Höchstens so viele Wiederholungen eines Takts auf einmal (ein Tag in 5-Minuten-Takten)
const MAX_REPEATS := 288
## Prüfläufe schalten die Zeitauslöser ab (wie die Zufallsereignisse, `LocationEvents.random_enabled`)
static var enabled := not Array(OS.get_cmdline_args()).any(
	func(arg: String) -> bool: return arg.begins_with("res://tests/"))

## [Pfad, Kennung, {at | every_minutes | flag, per_hero}] aller Ereignisse mit Auslöser (einmal gelesen)
var _events: Array = []
var _scanned := false
## Fällige Ereignisse [Pfad, Kennung, Held oder null, nur draußen]
var _queue: Array = []
var _running := false


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).advanced.connect(_on_advanced)
	GameState.world.flag_changed.connect(_on_flag_changed)


func _on_advanced(before: int, after: int, _seconds: int) -> void:
	if not enabled:
		return
	_scan()
	for event: Array in _events:
		var spec: Dictionary = event[2]
		var key := StringName(event[1])
		if spec.has("at"):
			var parts := str(spec.at).split(":")
			var at := int(parts[0]) * Clock.HOUR_SECONDS + (int(parts[1]) * 60 if parts.size() > 1 else 0)
			# Wurde ein Zeitpunkt „Tag + at“ in (before, after] überschritten?
			var day_start := before - posmod(before, Clock.DAY_SECONDS)
			var due := day_start + at
			if due <= before:
				due += Clock.DAY_SECONDS
			if due <= after:
				_enqueue(event)
		elif spec.has("every_minutes"):
			var step := maxi(int(spec.every_minutes), 1) * 60
			var last: int = GameState.world.clock_events.get(key, before)
			if after - last >= step:
				@warning_ignore("integer_division")
				var times := mini((after - last) / step, MAX_REPEATS)
				GameState.world.clock_events[key] = after - (after - last) % step
				for i in times:
					_enqueue(event)
			elif not GameState.world.clock_events.has(key):
				GameState.world.clock_events[key] = last


## Merkerauslöser: die Bedingung gilt nach der Änderung
func _on_flag_changed(flag_name: StringName, value: int) -> void:
	if not enabled:
		return
	_scan()
	for event: Array in _events:
		var spec: Dictionary = event[2]
		if spec.has("flag") and StringName(str(spec.flag)) == flag_name \
				and _compare(value, str(spec.get("op", "==")), int(spec.get("value", 1))):
			_enqueue(event)


static func _compare(a: int, op: String, b: int) -> bool:
	match op:
		"!=":
			return a != b
		"<":
			return a < b
		"<=":
			return a <= b
		">":
			return a > b
		">=":
			return a >= b
	return a == b


func _enqueue(event: Array) -> void:
	var spec: Dictionary = event[2]
	var outside: bool = spec.get("outside", false)
	if spec.get("per_hero", false):
		for hero in GameState.active_heroes():
			_queue.append([event[0], event[1], hero, outside])
	else:
		_queue.append([event[0], event[1], null, outside])


## Ist die Gruppe draußen in der Erkundung (für Auslöser mit `outside`)?
static func _outside() -> bool:
	return SceneRouter.current_mode == &"exploration" and GameState.active().building == 0


## Höchstens so lange je Bild Ereignisse abarbeiten (ms): nach Zeitsprüngen (Schlafen, Rasten) stehen Tausende Takte an
const FRAME_BUDGET_MS := 8


## Arbeitet fällige Ereignisse ab: alle, die sofort fertig werden (ohne Fenster), noch im selben Bild, damit z. B. der
## Tageswechsel nach einer Nacht nicht hinter den Takten der Nacht wartet
func _process(_delta: float) -> void:
	var start := Time.get_ticks_msec()
	while not _queue.is_empty() and not _running and Ui.open_windows == 0 \
			and Time.get_ticks_msec() - start < FRAME_BUDGET_MS:
		var index := 0
		while index < _queue.size() and _queue[index][3] and not _outside():
			index += 1
		if index >= _queue.size():
			return
		_run(_queue.pop_at(index))


## Alle fälligen Ereignisse jetzt abarbeiten (ohne Zeitgrenze, wartet auf Ereignisse mit Fenstern), z. B. bevor die
## Herberge um Mitternacht prüft, was der Tageswechsel geändert hat; Ereignisse „nur draußen“ bleiben stehen
func flush() -> void:
	if not enabled:
		return
	while _running:
		await get_tree().process_frame
	var waiting: Array = []
	while not _queue.is_empty():
		var next: Array = _queue.pop_front()
		if next[3] and not _outside():
			waiting.append(next)
			continue
		_run(next)
		while _running:
			await get_tree().process_frame
	_queue = waiting + _queue


func _run(next: Array) -> void:
	_running = true
	var file: Variant = load(next[0])
	if file != null:
		var hero: Hero = next[2]
		if hero == null:
			var heroes := GameState.active_heroes()
			hero = heroes[0] if not heroes.is_empty() else null
		await EventBus.request(&"run_event", [file, next[1], hero])
	_running = false


## Für Prüfungen: fällige Ereignisse [Pfad, Kennung, Held] (ohne sie auszuführen) und die Warteschlange leeren
func take_queue() -> Array:
	var queued := _queue.duplicate()
	_queue.clear()
	return queued


## Wartende Ereignisse für den Spielstand: [Kennung, Nummer des Helden in seiner Gruppe oder −1, nur draußen, Anzahl]; gleiche
## Einträge hintereinander (viele Takte nach einer Rast) als einer mit Anzahl
func waiting_data() -> Array:
	var result: Array = []
	for entry: Array in _queue:
		var hero: Hero = entry[2]
		var index := GameState.active().members.find(hero) if hero != null else -1
		var last: Array = result[-1] if not result.is_empty() else []
		if not last.is_empty() and last[0] == String(entry[1]) and last[1] == index and last[2] == entry[3]:
			last[3] += 1
		else:
			result.append([String(entry[1]), index, entry[3], 1])
	return result


## Nach dem Laden: Was vorher wartete, gehört zum alten Stand; dafür warten wieder die Ereignisse des geladenen (`data` aus
## `waiting_data`). Ältere Stände haben keine Liste: dann warten die Merkerauslöser „nur draußen“, deren Bedingung gilt
## (sie prüfen selbst, ob sie schon gelaufen sind)
func restore_waiting(data: Variant) -> void:
	_queue.clear()
	if not enabled:
		return
	_scan()
	var by_id := {}
	for event: Array in _events:
		by_id[String(event[1])] = event
		var spec: Dictionary = event[2]
		if data == null and spec.has("flag") and spec.get("outside", false) and _compare(
				GameState.world.flag(StringName(str(spec.flag))), str(spec.get("op", "==")), int(spec.get("value", 1))):
			_enqueue(event)
	if not data is Array:
		return
	var members := GameState.active().members
	for entry: Array in data:
		if not by_id.has(str(entry[0])):
			continue
		var event: Array = by_id[str(entry[0])]
		var index := int(entry[1])
		var hero: Hero = members[index] if index >= 0 and index < members.size() else null
		for i in mini(int(entry[3]), MAX_REPEATS):
			_queue.append([event[0], event[1], hero, bool(entry[2])])


func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	# die festgehaltenen Dateien (`EventCatalog.files`, beim Start im Hintergrund geladen) statt jede neu einzulesen
	var loaded := EventCatalog.event_files()
	for file_name: String in loaded:
		if file_name.get_extension() != "devt":
			continue
		var file: Resource = loaded[file_name]
		for flow: Object in file.get("flows").values():
			var start: Dictionary = flow.call("start")
			if start.get("clock") is Dictionary:
				_events.append([GameContent.active().events_dir + file_name, flow.get("id"), start.clock])
