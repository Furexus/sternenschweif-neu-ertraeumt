class_name Updater
extends Node
## Updatefunktion (Nutzerwunsch 25.12.2026): sucht die neueste veröffentlichte Version, lädt nur die Teilstücke, die der
## Installation fehlen, baut daraus die neuen Dateien und tauscht sie beim Neustart. Quelle sind die Releases auf GitHub:
## `update.json` nennt je Datei ihre Stücke und deren Lage im Release-ZIP (`tools/update_paket.py`), geladen wird mit
## Teilabrufen aus diesem ZIP. Aus jeder Version geht es in einem Schritt zur neuesten. Die eingerichteten Originaldaten
## (`nlt.pck`), Spielstände und Einstellungen bleiben unberührt.
##
## Bis zum Tausch entsteht alles in `STAGE` neben dem Spiel; ein Abbruch vorher ändert nichts. Beim Tausch wandern die alten
## Dateien nach `STAGE/alt` (auch ein laufendes Programm lässt sich umbenennen), geht dabei etwas schief, kommen sie zurück. Der
## nächste Start räumt auf (`clean_up`).
##
## Ohne Zustimmung geht keine Verbindung nach außen, auch nicht, um nur nach der Version zu sehen: Abrufe gibt es nur nach einem Klick
## auf den Knopf im Hauptmenü oder wenn der Spieler die automatische Suche eingeschaltet hat (`Settings.auto_update`).
##
## Zum Ausprobieren gilt statt GitHub die Quelle aus `-- --update-source=<Ordner oder Adresse>` oder aus der Datei
## `update_quelle.txt` neben dem Spiel (`tools/testinstallation.py --update-probe`).

enum Phase { IDLE, CHECKING, COMPARING, DOWNLOADING, BUILDING, INSTALLING }

const RELEASES := "https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases/latest"
const SOURCE := RELEASES + "/download/"
const MANIFEST := "update.json"
const FILE_LIST := "dateien.json"
const SOURCE_FILE := "update_quelle.txt"
const SOURCE_ARGUMENT := "--update-source="
const STAGE := "update_neu"
const DONE_FILE := "fertig.txt"
const FORMAT := 1
## Stücke mit weniger Abstand kommen in einem Abruf, der nicht größer wird als …
const GAP := 65536
const MOST_PER_REQUEST := 4 * 1024 * 1024
const PARALLEL := 4
const TRIES := 4
const TIMEOUT := 60.0
## Ein Ordner als Quelle liefert so viele Bytes je Sekunde, damit sich der Balken beim Ausprobieren ansehen lässt
const LOCAL_SPEED := 6.0 * 1024 * 1024
const TEXT_NO_CONNECTION := "Keine Verbindung zur Update-Seite."
const TEXT_BAD_ANSWER := "Die Update-Seite hat unerwartet geantwortet."
const TEXT_NEWER_FORMAT := "Dieses Update lässt sich nur von Hand laden."
const TEXT_NO_WRITE := "In den Ordner des Spiels lässt sich nicht schreiben. Liegt es unter „Programme“, verschiebe den Ordner an einen anderen Ort."
const TEXT_NO_SPACE := "Zu wenig Platz auf dem Laufwerk (nötig: %d MB)."
const TEXT_BROKEN := "Geladene Daten sind beschädigt. Bitte versuche es noch einmal."
const TEXT_LOCKED := "Eine Datei des Spiels ist gesperrt (%s). Es wurde nichts verändert. Bitte versuche es noch einmal."

## Version, auf die der letzte Neustart aktualisiert hat (für den Hinweis im Hauptmenü), sonst leer
static var just_updated := ""
## Nur Prüfungen: anderer Spielordner
static var folder_override := ""

var phase := Phase.IDLE
var done_bytes := 0
var total_bytes := 0
## Meldung des letzten Fehlers, leer = keiner
var error := ""
var manifest: Dictionary = {}
var cancelled := false
## Quelle, z. B. für Prüfungen gesetzt
var source := ""

## Abrufe seit dem Start, für Prüfungen
static var requests_made := 0

var _archive_url := ""
var _use_curl := false
static var _curl_count := 0
## Prüfsumme → [Datei, Anfang, Größe] aller greifbaren Stücke
var _pieces := {}
var _changed: Array[String] = []
var _missing: Array[Array] = []


# --- Öffentlich ---------------------------------------------------------------------------------------------------------

## Gibt es hier etwas zu aktualisieren? Immer im ausgelieferten Spiel, nur nicht in der Entwicklung (dort wäre `folder` der Ordner von
## Godot). Fehlt `FILE_LIST`, geht es trotzdem: Dann lädt das Update alle Dateien ganz.
static func possible() -> bool:
	return not folder_override.is_empty() or OS.has_feature("template")


static func folder() -> String:
	return folder_override if not folder_override.is_empty() else OS.get_executable_path().get_base_dir()


static func is_newer(version: String, than: String) -> bool:
	var a := version.split(".")
	var b := than.split(".")
	for i in maxi(a.size(), b.size()):
		var left := a[i].to_int() if i < a.size() else 0
		var right := b[i].to_int() if i < b.size() else 0
		if left != right:
			return left > right
	return false


## Nach dem neuesten Release sehen: true, wenn es neuer ist als `installed`. Bei Fehlern false und `error`
func check(installed := GameVersion.text()) -> bool:
	phase = Phase.CHECKING
	error = ""
	if source.is_empty():
		source = _find_source()
	var bytes: PackedByteArray = await _load_whole(MANIFEST)
	phase = Phase.IDLE
	if bytes.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not parsed is Dictionary or not (parsed as Dictionary).has_all(["format", "version", "archive", "files"]):
		error = I18n.t(TEXT_BAD_ANSWER)
		return false
	manifest = parsed
	if not is_newer(str(manifest.version), installed):
		return false
	if int(manifest.format) != FORMAT or not _paths_ok():
		error = I18n.t(TEXT_NEWER_FORMAT)
		return false
	return true


## Neue Version laut `check`
func version() -> String:
	return str(manifest.get("version", ""))


## Müssen die Originaldaten nach dem Update neu eingelesen werden?
func needs_new_data() -> bool:
	return int(manifest.get("data_version", 1)) > NltPack.DATA_VERSION


## Änderungen seit `installed`, neueste zuerst: [{version, items}]
func changes(installed := GameVersion.text()) -> Array:
	var all: Dictionary = manifest.get("changes", {})
	var language := TranslationServer.get_locale().left(2)
	return (all.get(language, all.get("en", [])) as Array).filter(func(entry: Dictionary) -> bool:
		return is_newer(str(entry.version), installed))


## Ungefähre Größe des Downloads in Bytes (nach der Liste der installierten Dateien, ohne sie zu lesen)
func download_size() -> int:
	_compare(false)
	return _missing.reduce(func(sum: int, chunk: Array) -> int: return sum + int(chunk[3]), 0)


## Laden und zusammenbauen; true, wenn danach `install` alles tauschen kann
func prepare() -> bool:
	error = ""
	cancelled = false
	done_bytes = 0
	total_bytes = 0
	_delete_stage()
	if DirAccess.make_dir_recursive_absolute(_stage()) != OK or not _can_write():
		error = I18n.t(TEXT_NO_WRITE)
		return false
	phase = Phase.COMPARING
	await _in_thread(_compare.bind(true))
	var size := 0
	for path in _changed:
		size += int(manifest.files[path].size)
	for chunk in _missing:
		size += int(chunk[1])
		total_bytes += int(chunk[3])
	var here := DirAccess.open(_stage())
	if here != null and here.get_space_left() > 0 and here.get_space_left() < size + 50 * 1024 * 1024:
		@warning_ignore("integer_division")
		error = I18n.t(TEXT_NO_SPACE) % (size / 1048576 + 50)
	if error.is_empty():
		phase = Phase.DOWNLOADING
		await _download()
	if error.is_empty() and not cancelled:
		phase = Phase.BUILDING
		await _in_thread(_build)
		if not error.is_empty():
			error = I18n.t(error)   # im Thread nicht übersetzt
	phase = Phase.IDLE
	if not error.is_empty() or cancelled:
		_delete_stage()
		return false
	return true


## Dateien tauschen. Danach muss das Spiel neu starten (`restart`)
func install() -> bool:
	phase = Phase.INSTALLING
	var moved: Array[Array] = []   # [von, nach], zum Zurücknehmen
	var installed: Dictionary = _installed().get("files", {})
	var gone := installed.keys().filter(func(path: String) -> bool: return not manifest.files.has(path) and _path_ok(path))
	for path: String in _changed + gone:
		var target := folder().path_join(path)
		if FileAccess.file_exists(target) and not await _move(target, _stage().path_join("alt").path_join(path), moved):
			error = I18n.t(TEXT_LOCKED) % path.get_file()
			break
		if manifest.files.has(path) and not await _move(_stage().path_join("neu").path_join(path), target, moved):
			error = I18n.t(TEXT_LOCKED) % path.get_file()
			break
	if error.is_empty():
		var files := {}
		for path: String in manifest.files:
			files[path] = (manifest.files[path].chunks as Array).map(func(chunk: Array) -> Array: return [chunk[0], int(chunk[1])])
		_write(folder().path_join(FILE_LIST), JSON.stringify({"format": FORMAT, "version": version(), "files": files}))
		_write(_stage().path_join(DONE_FILE), version())
	else:
		moved.reverse()
		for step in moved:
			DirAccess.rename_absolute(step[1], step[0])
		_delete_stage()
	phase = Phase.IDLE
	return error.is_empty()


## Das Spiel neu starten (aus dem gerade getauschten Programm)
func restart() -> void:
	OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
	get_tree().quit()


## Beim Start: Reste des letzten Updates entfernen (das alte Programm braucht dafür erst ganz beendet zu sein)
static func clean_up(tree: SceneTree) -> void:
	var stage := folder().path_join(STAGE)
	if not DirAccess.dir_exists_absolute(stage):
		return
	just_updated = FileAccess.get_file_as_string(stage.path_join(DONE_FILE)).strip_edges() \
		if FileAccess.file_exists(stage.path_join(DONE_FILE)) else ""
	for i in 20:
		_delete(stage)
		if not DirAccess.dir_exists_absolute(stage):
			return
		await tree.create_timer(1.0).timeout


# --- Vergleichen und zusammenbauen --------------------------------------------------------------------------------------

static func _installed() -> Dictionary:
	var path := folder().path_join(FILE_LIST)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


## Welche Dateien sich ändern (`_changed`) und welche Stücke dafür fehlen (`_missing`). `verify`: vorhandene Stücke lesen und prüfen
func _compare(verify: bool) -> void:
	_pieces.clear()
	_changed.clear()
	_missing.clear()
	var installed: Dictionary = _installed().get("files", {})
	var local := {}
	for path: String in installed:
		if not _path_ok(path):
			continue
		var at := 0
		for chunk: Array in installed[path]:
			local[chunk[0]] = [folder().path_join(path), at, int(chunk[1])]
			at += int(chunk[1])
	var wanted := {}
	for path: String in manifest.files:
		var chunks: Array = manifest.files[path].chunks
		var before: Array = installed.get(path, [])
		var same := chunks.size() == before.size() and _size_of(folder().path_join(path)) == int(manifest.files[path].size)
		for i in chunks.size():
			same = same and chunks[i][0] == before[i][0]
		if not same:
			_changed.append(path)
			for chunk: Array in chunks:
				wanted[chunk[0]] = chunk
	var open := {}
	for key: String in wanted:
		if local.has(key) and (not verify or _digest(_read_piece(local[key], open)) == key):
			_pieces[key] = local[key]
		else:
			_missing.append(wanted[key])
	_missing.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])


static func _size_of(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_length() if file != null else -1


static func _read_piece(piece: Array, open: Dictionary) -> PackedByteArray:
	if not open.has(piece[0]):
		open[piece[0]] = FileAccess.open(piece[0], FileAccess.READ)
	var file: FileAccess = open[piece[0]]
	if file == null:
		return PackedByteArray()
	file.seek(piece[1])
	return file.get_buffer(piece[2])


static func _digest(bytes: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		hashing.update(bytes)
	return hashing.finish().hex_encode().left(32)


func _build() -> void:
	var open := {}
	for path in _changed:
		var target := _stage().path_join("neu").path_join(path)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var file := FileAccess.open(target, FileAccess.WRITE)
		if file == null:
			error = TEXT_NO_WRITE
			return
		var hashing := HashingContext.new()
		hashing.start(HashingContext.HASH_SHA256)
		for chunk: Array in manifest.files[path].chunks:
			var bytes := _read_piece(_pieces[chunk[0]], open)
			if not bytes.is_empty():
				hashing.update(bytes)
				file.store_buffer(bytes)
			if cancelled:
				return
		file.close()
		if hashing.finish().hex_encode() != manifest.files[path].sha256 or _size_of(target) != int(manifest.files[path].size):
			error = TEXT_BROKEN
			return


# --- Laden --------------------------------------------------------------------------------------------------------------

## Fehlende Stücke in möglichst wenigen Abrufen, `PARALLEL` zugleich
func _download() -> void:
	if _missing.is_empty():
		return
	var requests: Array[Array] = []
	for chunk in _missing:
		var last: Array = requests.back() if not requests.is_empty() else []
		if not last.is_empty():
			var first: Array = last[0]
			var previous: Array = last.back()
			if int(chunk[2]) - int(previous[2]) - int(previous[3]) < GAP and int(chunk[2]) + int(chunk[3]) - int(first[2]) <= MOST_PER_REQUEST:
				last.append(chunk)
				continue
		requests.append([chunk])
	var store := FileAccess.open(_stage().path_join("teile.bin"), FileAccess.WRITE_READ)
	if store == null:
		error = I18n.t(TEXT_NO_WRITE)
		return
	var running := [0]
	for i in mini(PARALLEL, requests.size()):
		running[0] += 1
		_worker(requests, store, running)
	while running[0] > 0:
		await get_tree().process_frame
	store.close()


func _worker(requests: Array[Array], store: FileAccess, running: Array) -> void:
	while not requests.is_empty() and error.is_empty() and not cancelled:
		var chunks: Array = requests.pop_front()
		var start := int(chunks[0][2])
		var end := int(chunks.back()[2]) + int(chunks.back()[3])
		var ok := false
		for attempt in TRIES:
			var bytes: PackedByteArray = await _load_part(str(manifest.archive), start, end)
			if cancelled:
				break
			if bytes.size() == end - start and _keep(chunks, bytes, start, store):
				ok = true
				break
			_archive_url = ""   # die Adresse gilt nur eine Weile
			await get_tree().create_timer(1.0 + attempt).timeout
		if not ok and not cancelled and error.is_empty():
			error = I18n.t(TEXT_NO_CONNECTION)
	running[0] -= 1


## Stücke eines Abrufs entpacken, prüfen und ablegen
func _keep(chunks: Array, bytes: PackedByteArray, start: int, store: FileAccess) -> bool:
	var plain: Array[PackedByteArray] = []
	for chunk: Array in chunks:
		var at := int(chunk[2]) - start
		var packed := PackedByteArray([0x78, 0x01])
		packed.append_array(bytes.slice(at, at + int(chunk[3])))
		packed.append_array(PackedByteArray([0x03, 0x00]))
		var sum := int(chunk[4])
		packed.append_array(PackedByteArray([sum >> 24 & 255, sum >> 16 & 255, sum >> 8 & 255, sum & 255]))
		var piece := packed.decompress(int(chunk[1]), FileAccess.COMPRESSION_DEFLATE)
		if _digest(piece) != chunk[0]:
			return false
		plain.append(piece)
	for i in chunks.size():
		store.seek_end()
		_pieces[chunks[i][0]] = [_stage().path_join("teile.bin"), store.get_position(), plain[i].size()]
		store.store_buffer(plain[i])
		done_bytes += int(chunks[i][3])
	return true


static func _find_source() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(SOURCE_ARGUMENT):
			return arg.trim_prefix(SOURCE_ARGUMENT)
	var file := folder().path_join(SOURCE_FILE)
	if FileAccess.file_exists(file):
		return FileAccess.get_file_as_string(file).get_slice("\n", 0).strip_edges()
	return SOURCE


func _is_folder() -> bool:
	return not source.begins_with("http")


func _load_whole(file_name: String) -> PackedByteArray:
	requests_made += 1
	if _is_folder():
		var path := source.path_join(file_name)
		await get_tree().process_frame
		if not FileAccess.file_exists(path):
			error = I18n.t(TEXT_NO_CONNECTION)
			return PackedByteArray()
		return FileAccess.get_file_as_bytes(path)
	var answer := await _request(source.path_join(file_name), PackedStringArray(), 8)
	if answer[0] != HTTPRequest.RESULT_SUCCESS:
		error = I18n.t(TEXT_NO_CONNECTION)
	elif answer[1] != 200:
		error = I18n.t(TEXT_BAD_ANSWER)
	return answer[3] if error.is_empty() else PackedByteArray()


## Bytes `start` bis vor `end` des ZIPs
func _load_part(file_name: String, start: int, end: int) -> PackedByteArray:
	if _is_folder():
		var file := FileAccess.open(source.path_join(file_name), FileAccess.READ)
		if file == null:
			return PackedByteArray()
		await get_tree().create_timer((end - start) * PARALLEL / LOCAL_SPEED).timeout
		file.seek(start)
		return file.get_buffer(end - start)
	if _archive_url.is_empty():
		_archive_url = await _resolve(source.path_join(file_name))
	var answer := await _request(_archive_url, PackedStringArray(["Range: bytes=%d-%d" % [start, end - 1]]), 8)
	return answer[3] if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 206 else PackedByteArray()


## Weiterleitungen einmal auflösen, damit nicht jeder Abruf sie wieder geht
func _resolve(url: String) -> String:
	for i in 6:
		var answer := await _request(url, PackedStringArray(["Range: bytes=0-0"]), 0)
		if answer[1] < 300 or answer[1] >= 400:
			break
		var next := ""
		for header: String in answer[2]:
			if header.to_lower().begins_with("location:"):
				next = header.substr(9).strip_edges()
		if not next.begins_with("http"):
			break
		url = next
	return url


## [Ergebnis, Status, Kopfzeilen, Inhalt]
func _request(url: String, headers: PackedStringArray, redirects: int) -> Array:
	requests_made += 1
	if _use_curl:
		return await _request_curl(url, headers, redirects)
	var http := HTTPRequest.new()
	http.max_redirects = redirects
	http.accept_gzip = false
	http.use_threads = true
	http.timeout = TIMEOUT
	http.download_chunk_size = 262144
	add_child(http)
	var answer := [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	if http.request(url, headers) == OK:
		answer = await http.request_completed
	http.queue_free()
	if answer[0] == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR and FileAccess.file_exists(_curl()):
		_use_curl = true
		return await _request_curl(url, headers, redirects)
	return answer


## curl von Windows (ab Windows 10 dabei)
static func _curl() -> String:
	return OS.get_environment("SystemRoot").path_join("System32/curl.exe") if OS.get_name() == "Windows" else ""


## Derselbe Abruf mit dem curl von Windows. Virenscanner wie Avast prüfen verschlüsselte Verbindungen mit einem eigenen
## Zertifikat, das Windows kennt, Godots Verschlüsselung aber ablehnt. Auch hier wird das Zertifikat geprüft.
func _request_curl(url: String, headers: PackedStringArray, redirects: int) -> Array:
	_curl_count += 1
	var file := ProjectSettings.globalize_path("user://update_teil_%d.tmp" % _curl_count)
	var arguments := PackedStringArray(["-sS", "--ssl-revoke-best-effort", "--max-time", "%d" % (TIMEOUT * 3), "-o", file,
		"-w", "%{http_code} %{redirect_url}"])
	if redirects > 0:
		arguments.append_array(["-L", "--max-redirs", str(redirects)])
	for header in headers:
		arguments.append_array(["-H", header])
	arguments.append_array(["--url", url])
	var output := []
	var code := [-1]
	await _in_thread(func() -> void: code[0] = OS.execute(_curl(), arguments, output))
	var bytes := FileAccess.get_file_as_bytes(file) if FileAccess.file_exists(file) else PackedByteArray()
	DirAccess.remove_absolute(file)
	if code[0] != 0 or output.is_empty():
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	var words := str(output[0]).strip_edges().split(" ")
	return [HTTPRequest.RESULT_SUCCESS, words[0].to_int(),
		PackedStringArray(["Location: " + words[1]]) if words.size() > 1 else PackedStringArray(), bytes]


# --- Dateien ------------------------------------------------------------------------------------------------------------

static func _stage() -> String:
	return folder().path_join(STAGE)


static func _can_write() -> bool:
	var path := _stage().path_join("probe")
	_write(path, "x")
	return FileAccess.file_exists(path) and DirAccess.remove_absolute(path) == OK


static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)


## Nur Dateien im Spielordner, nie die eingerichteten Daten
static func _path_ok(path: String) -> bool:
	return path.is_relative_path() and not path.contains("..") and not path.contains(":") and not path.contains("\\") \
		and path.get_file() != NltPack.FILE and not path.begins_with(STAGE)


func _paths_ok() -> bool:
	return manifest.files is Dictionary and (manifest.files as Dictionary).keys().all(_path_ok) \
		and str(manifest.archive).is_valid_filename()


## Umbenennen, bei gesperrten Dateien (Virenscanner) ein paar Sekunden lang immer wieder
func _move(from: String, to: String, moved: Array[Array]) -> bool:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	for i in 20:
		if DirAccess.rename_absolute(from, to) == OK:
			moved.append([from, to])
			return true
		await get_tree().create_timer(0.25).timeout
	return false


static func _delete_stage() -> void:
	_delete(folder().path_join(STAGE))


static func _delete(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for file in dir.get_files():
		dir.remove(file)
	for sub in dir.get_directories():
		_delete(path.path_join(sub))
	DirAccess.remove_absolute(path)


func _in_thread(work: Callable) -> void:
	var thread := Thread.new()
	thread.start(work)
	while thread.is_alive():
		await get_tree().process_frame
	thread.wait_to_finish()
