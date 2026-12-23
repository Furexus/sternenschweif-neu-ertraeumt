class_name FireDemon
extends RefCounted
## Sonderkampf 0x495 im Zaubererturm der Sümpfe (SU-8,
## KAMPF.md 16.5): kein Kampf auf dem Brett, sondern eine Szene. Der Sumpfmagier beschwört ein Feuerelementar und
## verliert die Gewalt darüber; die Gruppe muss ihm dreimal mit einem Wort antworten (`FireDemonQuiz`). Mit milden
## Worten wendet es sich gegen den Magier (Sieg, 300 AP und die Kristallkugel), sonst gegen die Gruppe (Niederlage,
## alle Helden verlieren ihre LE). Bilder und Ablauf: FG.ACE, FDEMON1/2.AIF, FDEMON.LTX; Sprache SPEECHCD 11–27.

const ANIMATIONS := "res://assets/nlt/fight/special/fire_demon/animations.json"
const ASSETS := "res://assets/nlt/fight/"
const SPEECH_FIRST := 11
## Die Sprecher (FDEMON.LTX): der Magier steht oben links in der Tür, das Feuerelementar spricht unten
const MAGE := 0
const DEMON := 1
## Ablauf: [Zeile in FDEMON.LTX, Sprecher] bis zur ersten Frage, danach je Frage Antwort des Elementars und
## die nächste Zeile des Magiers
const INTRO := [[0, MAGE], [1, MAGE], [2, MAGE], [3, MAGE]]
const AFTER_SUMMON := [[8, DEMON], [9, DEMON], [4, MAGE], [10, DEMON], [5, MAGE]]
## Fragetexte der drei Runden, Antwort bei milder Wahl / sonst, danach die Zeile des Magiers
const ROUNDS := [
	{"prompt": 17, "good": 11, "bad": 12, "next": [6, MAGE]},
	{"prompt": 18, "good": 13, "bad": 14, "next": [7, MAGE]},
	{"prompt": 19},
]
const MAGE_BETRAYED := 15
const GRANT_WISH := 16
const MAX_ANSWER_LENGTH := 15

var screen: FightScreen
var quiz := FireDemonQuiz.new()
## Zeigt eine Zeile (Text); Prüfläufe ersetzen es
var say: Callable = _say
## Fragt ein Wort; null bei Abbruch (die Frage kommt dann erneut, wie im Original)
var ask: Callable = _ask

## Faktor für die Bildrate der Animationen (Prüfläufe laufen schneller)
var time_scale := 1.0
## Speichern (29.11.2026): Jedes Fenster (Zeile oder Frage) ist ein Schritt; gespeichert wird im wartenden Fenster
## `step` mit den bisherigen Antworten. Laden spielt die Schritte davor still nach (dieselben Antworten, keine Fenster)
## und zeigt das Fenster `step` erneut.
var step := -1
var answers: Array[String] = []
var waiting := false
var _resume_step := -1
var _resume_answers: Array[String] = []
var _sprite := Sprite2D.new()
var _animations := {}
var _idle := 0


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen
	_animations = JSON.parse_string(FileAccess.get_file_as_string(ANIMATIONS))
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.battlefield.add_child(_sprite)
	screen.battlefield.move_child(_sprite, 1)


## Stand für den Spielstand (`FightSave`)
func save_state() -> Dictionary:
	return {"step": step, "answers": answers.duplicate()}


## Gespeicherten Stand übernehmen (vor `run`)
func restore(state: Dictionary) -> void:
	_resume_step = int(state.get("step", -1))
	_resume_answers.assign(state.get("answers", []).map(func(word: Variant) -> String: return str(word)))


## Liegt der laufende Schritt vor dem gespeicherten (still nachspielen)?
func _replaying() -> bool:
	return step < _resume_step


## Szene abspielen; Ergebnis des Kampfes
func run() -> FightScreen.Result:
	for entry: Array in INTRO:
		await line(entry[0], entry[1])
	await _play("summon")
	_start_idle()
	for entry: Array in AFTER_SUMMON:
		await line(entry[0], entry[1])
	for round_data: Dictionary in ROUNDS:
		step += 1
		var word: Variant = null
		if _replaying() and answers.size() < _resume_answers.size():
			word = _resume_answers[answers.size()]
		while word == null:
			waiting = true
			word = await ask.call(NltTexts.text(FireDemonQuiz.FILE, round_data.prompt))
			waiting = false
		answers.append(str(word))
		var good := quiz.answer(word)
		if round_data.has("good"):
			await line(round_data.good if good else round_data.bad, DEMON)
			await line(round_data.next[0], round_data.next[1])
	_stop_idle()
	if quiz.passed():
		await line(MAGE_BETRAYED, DEMON)
		await _play("victory")
		return FightScreen.Result.VICTORY
	await line(GRANT_WISH, DEMON)
	await _play("defeat")
	_lose_all_life()
	return FightScreen.Result.DEFEAT


## Zeile `index` aus FDEMON.LTX sprechen und zeigen
func line(index: int, _speaker: int) -> void:
	step += 1
	if _replaying():
		return
	var voice := Audio.play_speech(SPEECH_FIRST + index, true)
	waiting = true
	await say.call(NltTexts.text(FireDemonQuiz.FILE, index))
	waiting = false
	if voice != null and voice.playing and not Settings.muted:
		await voice.finished


func _say(text: String) -> void:
	await Ui.event_window("", text, {}, [], false)


func _ask(text: String) -> Variant:
	return await Ui.event_window("", text, {}, [], true, MAX_ANSWER_LENGTH)


## Eine Animation bis zum letzten Bild abspielen; das letzte Bild bleibt stehen
func _play(name: String) -> void:
	_idle += 1
	var animation: Dictionary = _animations[name]
	if _replaying():   # nachgespielt: nur das letzte Bild
		_show(animation.frames[-1])
		return
	var delay := 1.0 / float(animation.fps) / time_scale
	for frame: Dictionary in animation.frames:
		_show(frame)
		await screen.get_tree().create_timer(delay).timeout


func _show(frame: Dictionary) -> void:
	_sprite.texture = load(ASSETS + str(frame.file))
	_sprite.position = Vector2(frame.offset[0], frame.offset[1])
	Fx.special_marker(Fx.FIRE_DEMON_MARKS, int(frame.get("marker", 0)))   # Figur 0x42 (G15.10)


## Das Feuerelementar steht und flackert, bis die nächste Animation beginnt
func _start_idle() -> void:
	_idle += 1
	var token := _idle
	var animation: Dictionary = _animations.idle
	var delay := 1.0 / float(animation.fps) / time_scale
	var index := 0
	while token == _idle and is_instance_valid(_sprite) and _sprite.is_inside_tree():
		_show(animation.frames[index % animation.frames.size()])
		index += 1
		await screen.get_tree().create_timer(delay).timeout


func _stop_idle() -> void:
	_idle += 1


## Niederlage: Alle Helden auf dem Brett verlieren ihre ganze LE
func _lose_all_life() -> void:
	var messages: Array[String] = []
	for node in screen.battlefield.get_node("%Heroes").get_children():
		var hero := (node as FightHeroSlot).hero
		if hero != null:
			GameState.rules.conditions.damage(hero, hero.life, messages)
