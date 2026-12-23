extends Node
## Headless-Pruefung der Heiltalente (`HealingSkills`), der Talentprobe (`GameState.rules.checks`), der Sperren
## nach Heilversuchen und des angeschlagenen Portraits (`Hero.looks_wounded`). Die Rueckfragen
## beantwortet ein Double statt `Ui`; Gelingen und Misslingen erzwingen sehr hohe bzw. sehr
## niedrige Talentwerte. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckHealing.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const SURE := 60
const HOPELESS := -60

var _errors := 0
var _dialogs := ScriptedDialogs.new()


## Beantwortet die Fenster ohne Bildschirm und merkt sich die Texte
class ScriptedDialogs extends Dialogs:
	var texts: Array[String] = []
	var answer_yes := true
	var number_answer := 1

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return answer_yes

	func choose(title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		return 0

	func number(question: String, _minimum: int, _maximum: int) -> int:
		texts.append(question)
		return number_answer


func _ready() -> void:
	GameState.rules.dice.set_seed(7)
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	Ui.dialogs = _dialogs
	_check_trio()
	await _check_wounds()
	await _check_wounds_bonus()
	await _check_disease()
	await _check_poison()
	_check_portrait()
	Ui.dialogs = Dialogs.new()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _hero(file: String) -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	for slot_name in Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	return hero


func _fail(text: String) -> void:
	_errors += 1
	push_error(text)
	print("FEHLER: ", text)


## Der zuletzt gezeigte Text muss der SPELLS-Text `index` sein (mit eingesetzten Werten)
func _expect_text(index: int, caption: String) -> void:
	var expected := NltTexts.text("SPELLS", index).split("%")[0]
	var last: String = _dialogs.texts.back() if not _dialogs.texts.is_empty() else ""
	print("  | ", last.replace("\n", " / "))
	if not last.begins_with(expected):
		_fail("%s: erwartet SPELLS %d, kam „%s“" % [caption, index, last])


func _check_trio() -> void:
	print("Talentprobe")
	if GameState.rules.checks.trio_result(30, [20, 20, 1], -50) != CheckRules.FAILED:
		_fail("zwei 20er muessen misslingen")
	if GameState.rules.checks.trio_result(36, [10, 10, 10], 0) != 7:
		_fail("36 - (30 + 0) + 1 muss 7 sein")


func _check_wounds() -> void:
	print("Wunden heilen")
	var healer := _hero("TJALF")
	var patient := _hero("YAZINDA")
	healer.skills[HealingSkills.WOUNDS] = SURE
	await HealingSkills.heal_wounds(healer, patient)
	_expect_text(HealingSkills.TEXT_NO_HEALING_NEEDED, "unverletzt")
	if patient.heal_block_seconds != 0:
		_fail("ohne Behandlung keine Sperre")

	patient.life -= 10
	await HealingSkills.heal_wounds(healer, patient)
	_expect_text(HealingSkills.TEXT_LIFE_GAINED, "Heilung")
	if patient.missing_life() != 0:
		_fail("TaW %d heilt alle 10 fehlenden LE, es fehlen noch %d" % [SURE, patient.missing_life()])
	if patient.heal_block_seconds != HealingSkills.WOUNDS_BLOCK_SECONDS:
		_fail("nach Wundenheilen 24 h Sperre, ist %d s" % patient.heal_block_seconds)

	patient.life -= 5
	await HealingSkills.heal_wounds(healer, patient)
	_expect_text(HealingSkills.TEXT_TOO_SOON, "Sperre")
	var ignored: Array[String] = []
	GameState.rules.conditions.elapse_time(patient, HealingSkills.WOUNDS_BLOCK_SECONDS, ignored)
	if patient.heal_block_seconds != 0:
		_fail("die Sperre laeuft mit der Zeit ab")

	healer.skills[HealingSkills.WOUNDS] = HOPELESS
	var life := patient.life
	await HealingSkills.heal_wounds(healer, patient)
	if patient.life != life:
		_fail("misslungene erste Probe aendert die LE nicht")
	var last: String = _dialogs.texts.back()
	if not (last.begins_with(NltTexts.text("SPELLS", HealingSkills.TEXT_WOUNDS_FAILED).split("%")[0])
			or patient.diseases.has(Hero.Disease.WOUND_FEVER)):
		_fail("misslungen: Text 124 oder Wundfieber, kam „%s“" % last)
	print("  | ", last.replace("\n", " / "))


## A89 (Forum E-10): modern heilt Wunden heilen TaW + W6, DSA2 nur den TaW. Beide Proben mit drei Einsen, dann W6 = 4
func _check_wounds_bonus() -> void:
	print("Wunden heilen mit W6 (A89)")
	var saved := Settings.rules.healing_arts_original
	for original: bool in [false, true]:
		Settings.rules.healing_arts_original = original
		var healer := _hero("TJALF")
		var patient := _hero("YAZINDA")
		healer.skills[HealingSkills.WOUNDS] = 5
		patient.heal_block_seconds = 0
		patient.life = maxi(1, patient.max_life - 20)
		var before := patient.life
		GameState.rules.dice.forced.assign([1, 1, 1, 1, 1, 1, 4])
		await HealingSkills.heal_wounds(healer, patient)
		GameState.rules.dice.forced.clear()
		var wanted := 5 if original else 9
		if patient.life - before != wanted:
			_fail("A89 %s: %d LE geheilt, erwartet %d" % ["DSA2" if original else "modern", patient.life - before, wanted])
	Settings.rules.healing_arts_original = saved


func _check_disease() -> void:
	print("Krankheit heilen")
	var healer := _hero("TJALF")
	var patient := _hero("YAZINDA")
	healer.skills[HealingSkills.DISEASE] = SURE
	await HealingSkills.heal_disease(healer, patient)
	_expect_text(HealingSkills.TEXT_NOT_ILL, "gesund")

	GameState.rules.conditions.make_ill(patient, Hero.Disease.WOUND_FEVER)
	await HealingSkills.heal_disease(healer, patient)
	_expect_text(HealingSkills.TEXT_NEEDS_HEALER, "Wundfieber")
	patient.diseases.clear()

	GameState.rules.conditions.make_ill(patient, Hero.Disease.FROSTBITE)
	await HealingSkills.heal_disease(healer, patient)
	_expect_text(HealingSkills.TEXT_NO_HERBS, "ohne Kraut")
	if not patient.diseases[Hero.Disease.FROSTBITE].diagnosed:
		_fail("die Krankheit ist erkannt, auch ohne Kraut")
	if patient.heal_block_seconds != 0:
		_fail("ohne Kraut keine Sperre")

	healer.add_to_backpack(Database.item(61), 2)   # Wirselkraut
	patient.life -= 4
	var stopped := await HealingSkills.heal_disease(healer, patient)
	_expect_text(HealingSkills.TEXT_DISEASE_STOPPED, "geheilt")
	if not stopped or patient.diseases[Hero.Disease.FROSTBITE].active():
		_fail("Frostschaeden muessen in der Genesung sein")
	if healer.count_at("InventorySlot_0") != 1:
		_fail("ein Wirselkraut verbraucht, uebrig %d" % healer.count_at("InventorySlot_0"))
	if patient.heal_block_seconds != HealingSkills.BLOCK_SECONDS:
		_fail("nach Krankheit heilen 4 h Sperre")
	var both := _hero("TJALF")
	both.add_to_backpack(Database.item(130))
	if not HealingSkills.find_herbs(both, Hero.Disease.BATTLEFIELD_FEVER).is_empty():
		_fail("Schlachtfeldfieber braucht Joruga UND Gulmond")
	both.add_to_backpack(Database.item(63))
	if HealingSkills.find_herbs(both, Hero.Disease.BATTLEFIELD_FEVER) != [130, 63]:
		_fail("Joruga und Gulmond zusammen reichen")


func _check_poison() -> void:
	print("Gift heilen")
	var healer := _hero("TJALF")
	var patient := _hero("YAZINDA")
	healer.skills[HealingSkills.POISON] = SURE
	await HealingSkills.cure_poison(healer, patient)
	_expect_text(HealingSkills.TEXT_NOT_POISONED, "nicht vergiftet")

	GameState.rules.conditions.poison(patient, Hero.Poison.ARAX)
	patient.life -= 6
	_dialogs.number_answer = 2
	await HealingSkills.cure_poison(healer, patient)
	_expect_text(HealingSkills.TEXT_LIFE_GAINED, "Gift gestoppt, 2 LE")
	if patient.poisons[Hero.Poison.ARAX].active():
		_fail("Arax muss in der Genesung sein")
	if patient.missing_life() != 4:
		_fail("2 von 6 fehlenden LE geheilt, es fehlen %d" % patient.missing_life())

	var other := _hero("DURIN")
	GameState.rules.conditions.poison(other, Hero.Poison.LOTUS)
	healer.skills[HealingSkills.POISON] = HOPELESS
	await HealingSkills.cure_poison(healer, other)
	_expect_text(HealingSkills.TEXT_POISON_UNKNOWN, "nicht erkannt")
	if other.heal_block_seconds != HealingSkills.BLOCK_SECONDS:
		_fail("Gift heilen sperrt schon vor der Probe")


func _check_portrait() -> void:
	print("Portrait")
	var hero := _hero("YAZINDA")
	if hero.looks_wounded():
		_fail("gesund und voll: normales Portrait")
	hero.life = 9
	if not hero.looks_wounded():
		_fail("9 LE: angeschlagen")
	hero.life = hero.max_life
	GameState.rules.conditions.poison(hero, Hero.Poison.SHURIN)
	if not hero.looks_wounded():
		_fail("vergiftet: angeschlagen")
	if hero.current_portrait() != hero.portrait_texture(true):
		_fail("angeschlagen zeigt portrait_wounded")
	# Verwandlungen: Harmlos als Mädchen bzw. Junge, Adler, Wolf als Hund – vor dem angeschlagenen Bild
	if ResourceLoader.exists(Hero.TRANSFORMATION_PORTRAITS % "dog"):
		hero.spell_states[TimedEffect.Kind.CHILD_FORM] = 1
		if hero.current_portrait() != load(Hero.TRANSFORMATION_PORTRAITS % "child_female"):
			_fail("Harmlos: Yazinda als Mädchen")
		var durin := _hero("DURIN")
		durin.spell_states[TimedEffect.Kind.CHILD_FORM] = 1
		if durin.current_portrait() != load(Hero.TRANSFORMATION_PORTRAITS % "child_male"):
			_fail("Harmlos: Durin als Junge")
		durin.spell_states.erase(TimedEffect.Kind.CHILD_FORM)
		hero.spell_states.erase(TimedEffect.Kind.CHILD_FORM)
		hero.spell_states[TimedEffect.Kind.DOG_FORM] = 1
		if hero.current_portrait() != load(Hero.TRANSFORMATION_PORTRAITS % "dog"):
			_fail("Adler, Wolf: Hund")
		hero.spell_states.erase(TimedEffect.Kind.DOG_FORM)
	else:
		_fail("Verwandlungsbilder fehlen (tools/chr.py export)")
