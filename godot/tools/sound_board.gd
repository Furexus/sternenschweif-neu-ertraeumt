extends Control
## Klangtest (G3.8, `docs/formate/AUDIO.md`): alle Klänge des Klangkatalogs (`SoundLibrary`,
## `audio/sounds.tres`) nach Kategorien in Reitern, dazu die Musikstücke. Je Zeile Name, Datei,
## „Hören“ zum Abspielen und die Lautstärke in dB – genau der Wert `SoundEntry.volume_db` bzw.
## `MusicTrack.volume_db`, mit dem das Spiel den Klang spielt. „Speichern“ schreibt den Katalog und die
## geänderten Musikstücke. Im Editor mit F6 starten.

const MUSIC_TAB := "Musik"
## Reihenfolge der Reiter; Kategorien, die hier fehlen, kommen danach
const ORDER: PackedStringArray = ["Held", "Kampf", "Zauber", "Erkundung", "Ereignisse", "Reise", "Taverne",
	"Oberfläche", "Wetter", "Schritte", "Unbekannt"]
const ROW_HEIGHT := 18

var _library := SoundLibrary.get_default()
var _changed_tracks: Array[MusicTrack] = []

@onready var _tabs: TabContainer = %Tabs
@onready var _status: Label = %Status


func _ready() -> void:
	%Save.pressed.connect(_save)
	%StopMusic.pressed.connect(func() -> void: Music.stop(0.3))
	var categories := ORDER.duplicate()
	for category in _library.categories():
		if not category in categories:
			categories.append(category)
	for category in categories:
		var list := _tab(category)
		for entry in _library.entries:
			if entry.category == category:
				_sound_row(list, entry)
	var music := _tab(MUSIC_TAB)
	for id in range(1, 48):
		var track := MusicTrack.by_id(id)
		if track != null:
			_music_row(music, track)
	_status.text = "%d Klänge, Lautstärke in dB (0 = wie die Datei)" % _library.entries.size()


func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_tabs.add_child(scroll)
	return list


func _sound_row(list: VBoxContainer, entry: SoundEntry) -> void:
	var exists := entry.stream() != null
	_row(list, entry.name, entry.path.get_file() if exists else "(Datei fehlt)", entry.volume_db,
		func() -> void: Audio.play_sound(entry.name),
		func(value: float) -> void: entry.volume_db = value)


func _music_row(list: VBoxContainer, track: MusicTrack) -> void:
	var file := track.stream_path.get_file() if ResourceLoader.exists(track.stream_path) else track.cd_path().get_file()
	_row(list, "%03d %s" % [track.id, track.title], file if not file.is_empty() else "(nur MIDI)", track.volume_db,
		func() -> void:
			Music.stop(0.0)
			Music.play(track, 0.0),
		func(value: float) -> void:
			track.volume_db = value
			if not track in _changed_tracks:
				_changed_tracks.append(track))


func _row(list: VBoxContainer, title: String, file: String, volume_db: float, play: Callable,
		set_volume: Callable) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	var play_button := Button.new()
	play_button.text = "Hören"
	play_button.pressed.connect(play)
	row.add_child(play_button)
	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size.x = 220
	row.add_child(name_label)
	var file_label := Label.new()
	file_label.text = file
	file_label.modulate = Color(1, 1, 1, 0.6)
	file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	file_label.clip_text = true
	row.add_child(file_label)
	var volume := LineEdit.new()
	volume.text = str(volume_db)
	volume.custom_minimum_size.x = 56
	volume.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var apply := func(text: String) -> void:
		if text.is_valid_float():
			set_volume.call(text.to_float())
			_status.text = "%s: %s dB (noch nicht gespeichert)" % [title, text]
	volume.text_submitted.connect(func(text: String) -> void:
		apply.call(text)
		play.call())
	volume.focus_exited.connect(func() -> void: apply.call(volume.text))
	row.add_child(volume)
	var unit := Label.new()
	unit.text = "dB"
	row.add_child(unit)
	list.add_child(row)


func _save() -> void:
	var error := _library.save()
	for track in _changed_tracks:
		error = maxi(error, ResourceSaver.save(track, track.resource_path)) as Error
	_changed_tracks.clear()
	_status.text = "Gespeichert." if error == OK else "Fehler beim Speichern (%d)" % error
