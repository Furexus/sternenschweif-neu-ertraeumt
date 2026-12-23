class_name ConditionsDSA2
extends ConditionRules
## Zustände am Helden nach DSA2, Teil `conditions` von `RulesetDSA2`:
## - Schaden und Heilung außerhalb des Kampfs: `damage`, `heal`;
##   unter 5 LE bewusstlos, bei 0 tot (`docs/regeln/KRANKHEITEN.md` §7).
## - Gifte: `poison_tick` alle 5 Spielminuten, KRANKHEITEN.md §12.
## - Krankheiten: `daily` beim Tageswechsel (KRANKHEITEN.md §5–7), mit
##   dem Tollwutanfall (`RabiesAttack`, §8).
## - Stündlich (ohne Hunger und Durst): Kettenhemd 197, Rausch bis 10 Uhr.
## - Zeiteffekte: `add_effect`/`elapse_time` (`docs/formate/CHR_GAM.md` 2a).
## Alle Funktionen haengen ihre Meldungen (Originaltexte, POISON.LTX/GLOBLTXT.LTX) an `messages` an.

## Eigenschaften in der Nummerierung des Originals: 0–6 positiv, 7–13 negativ
const ATTRIBUTES: Array[String] = ["MU", "KL", "CH", "FF", "GE", "IN", "KK",
	"AG", "HA", "RA", "GG", "TA", "NG", "JZ"]
## A102 modern: Genesung von der Shurinknolle, ein Punkt KK bzw. GE je so viele 5-Minuten-Schritte
const SHURIN_RECOVERY_STEPS := 12
## GLOBLTXT: Eigenschaftsnamen ab 308, „%s %s steigt/sinkt um %d Punkt%s“
const GLOBL_ATTRIBUTE_NAMES := 308
const GLOBL_RISES := 425
const GLOBL_SINKS := 426
## Meldung: neue Magieresistenz
const GLOBL_MR_CHANGED := 403
## Eigenschaften, nach deren Änderung das Original die MR neu rechnet
const MR_KEYS: Array[String] = ["MU", "KL", "AG"]
## Hoechster Grundwert bei dauerhaften Aenderungen
const ATTRIBUTE_CAP := 20
## Original: 20 Effektplaetze je Held
const MAX_EFFECTS := 20
## Gifte laufen in Schritten zu 5 Spielminuten (450 Ticks)
const POISON_STEP_SECONDS := 300
## Unter 5 LE ist ein Held bewusstlos, ab 5 LE wacht er wieder auf
const CONSCIOUS_LIFE := 5
## Dieses Kettenhemd am Rumpf kostet seinen Träger jede Stunde 1 LE (Platz 10 = Rumpf); im
## Kampf schützt es gegen Skelette und Zombies (KAMPF.md 11.5)
const HURTING_CHAIN_MAIL := 197
const TORSO_SLOT := "09_TorsoSlot"
## Um 10 Uhr ist jeder Rausch vorbei
const SOBER_HOUR := 10
## Tollwutanfall an jedem Krankheitstag nach dem dritten (Zähler > 2)
const RABIES_ATTACK_AFTER := 2

## POISON.LTX
const TEXT_PARALYSIS := 4
const TEXT_PARALYSIS_ENDS := 5
const TEXT_FEAR := 6
const TEXT_FEAR_ENDS := 7
const TEXT_SLEEP := 8
const TEXT_WAKES := 9
const TEXT_LOSES_AE := 10
const TEXT_AE_RETURNS := 11
const TEXT_HEALTHY := 12
const TEXT_HEAD_COTTON := 13
const TEXT_HEAD_CLEAR := 14
const TEXT_FEVER_WORSE := 15
const TEXT_PERMANENT := 16
const TEXT_PARALYSE_GROWS := 17
const TEXT_BATTLEFIELD_DEATH := 18
const TEXT_LIPS_YELLOW := 19
const TEXT_LIPS_NORMAL := 20
const TEXT_FROST_PERMANENT := 21
const TEXT_FROST_SHIVERS := 22
const TEXT_DIED := 44
## Ab so viel Schaden der laute Schmerzlaut
const HARD_HIT := 21

## Unterdrueckt die Meldungen der Eigenschaftsänderung, wenn beim Tod alles
## zurueckgenommen wird
var _quiet := false


# --- Grundbausteine ---------------------------------------------------------------------------

## Aktuellen Wert einer Eigenschaft aendern, mit Meldung
## „Yazindas Koerperkraft sinkt um 2 Punkte“.
func change_attribute(hero: Hero, key: String, delta: int, messages: Array[String]) -> void:
	if delta == 0 or hero.dead:
		return
	if key in Character.ATTRIBUTES:
		hero.attribute_mods[key] = hero.attribute_mods.get(key, 0) + delta
	else:
		hero.negative_attribute_mods[key] = hero.negative_attribute_mods.get(key, 0) + delta
	if key == "KK":
		hero.update_movement_points()   # die Last zaehlt im Verhaeltnis zur KK
	if not _quiet:
		var name := NltTexts.text("GLOBLTXT", GLOBL_ATTRIBUTE_NAMES + ATTRIBUTES.find(key))
		var text := NltTexts.text("GLOBLTXT", GLOBL_RISES if delta > 0 else GLOBL_SINKS)
		messages.append(text % [hero.genitive_name(), name, absi(delta), "e" if absi(delta) > 1 else ""])
	# MU, KL und AG: die MR neu rechnen (G15.1)
	if key in MR_KEYS:
		var before := hero.total_magic_resistance()
		GameState.rules.advancement.update_magic_resistance(hero)
		_magic_resistance_changed(hero, before, messages)


## Hat sich die MR samt Bonus geändert, GLOBLTXT 403 – nicht für Tote und nicht, wenn die Meldungen
## unterdrückt sind
func _magic_resistance_changed(hero: Hero, before: int, messages: Array[String]) -> void:
	var now := hero.total_magic_resistance()
	if now != before and not _quiet and not hero.dead:
		messages.append(NltTexts.text("GLOBLTXT", GLOBL_MR_CHANGED) % [hero.genitive_name(), now])


## Grundwert dauerhaft aendern: hoechstens 20, der aktuelle Wert folgt.
func change_attribute_permanent(hero: Hero, key: String, delta: int,
		messages: Array[String]) -> void:
	var base: int = hero.attributes.get(key, 0)
	delta = mini(delta, ATTRIBUTE_CAP - base)
	hero.attributes[key] = base + delta
	# der aktuelle Wert steigt mit dem Grundwert; die Meldung kommt wie im Original
	hero.attribute_mods[key] = hero.attribute_mods.get(key, 0) - delta
	change_attribute(hero, key, delta, messages)


## Schaden: nur positive Betraege; wer schlaeft, wacht auf. Faellt die LE
## von ueber 4 unter 5, wird der Held bewusstlos. Bei 0 LE ist er tot (POISON 44, ausser im Kampf),
## und alle laufenden Krankheiten und Gifte gehen in die Genesung (bleiben also bis zu einer
## Wiederbelebung stehen). Außerhalb des Kampfs schreit der Held (G3.8): Todesschrei, sonst
## Schmerzlaut nach Stärke des Schadens (unter 21 bzw. ab 21) und beim Bewusstlos-Werden,
## die beiden nur, wenn gerade kein anderes Geräusch läuft; im Kampf übernimmt das der Kampfbildschirm.
func damage(hero: Hero, amount: int, messages: Array[String]) -> void:
	if amount <= 0 or hero.dead:
		return
	var before := hero.life
	var sounds := not InputManager.is_open(InputManager.Context.FIGHT)
	var male := not hero.uses_female_forms()
	hero.asleep = false
	hero.change_life(-amount)
	if hero.dead:
		hero.unconscious = false
		for entry: Affliction in hero.diseases.values() + hero.poisons.values():
			if entry.active():
				entry.state = Affliction.State.RECOVERING
				entry.counter = 0
		if sounds:
			Audio.play_fx(Fx.DEATH_MALE if male else Fx.DEATH_FEMALE)
		if not _quiet:
			messages.append(NltTexts.text("POISON", TEXT_DIED) % hero.character_name)
			# Tagebuch nur außerhalb des Kampfs (`DiarySystem`)
			if sounds:
				EventBus.hero_died.emit(hero)
		return
	if sounds:
		var hard := amount >= HARD_HIT
		Audio.play_fx((Fx.HURT_HARD_MALE if hard else Fx.HURT_MALE) if male
			else (Fx.HURT_HARD_FEMALE if hard else Fx.HURT_FEMALE), true)
	if before >= CONSCIOUS_LIFE and hero.life < CONSCIOUS_LIFE:
		hero.unconscious = true
		if sounds:
			Audio.play_fx(Fx.FAINT_MALE if male else Fx.FAINT_FEMALE, true)


## Schaden für die Gruppe: jeder Held W(max − min + 1) + min − 1
func damage_group(heroes: Array[Hero], range_: Vector2i, messages: Array[String]) -> void:
	for hero in heroes:
		if hero != null:
			damage(hero, dice.about(I18n.t("%s: Schaden") % hero.character_name).between(range_.x, range_.y), messages)


## LE heilen, hoechstens bis zum erreichbaren Maximum; ab 5 LE wacht ein
## Bewusstloser auf
func heal(hero: Hero, amount: int) -> void:
	if amount <= 0 or hero.dead:
		return
	hero.change_life(amount)
	if hero.life >= wake_life(hero):
		hero.unconscious = false


## Ab so viel LE wacht ein Bewusstloser auf: 5 wie im Original; A79 modern (Forum B-52) höchstens die Hälfte des
## erreichbaren LE-Maximums (mindestens 1), damit ein Held, dem Hungern das Maximum unter 5 gedrückt hat, wieder aufwacht
static func wake_life(hero: Hero) -> int:
	if Settings.rules.starved_never_wake:
		return CONSCIOUS_LIFE
	@warning_ignore("integer_division")
	return clampi((hero.max_life - hero.life_loss) / 2, 1, CONSCIOUS_LIFE)


## Bleibenden Schaden einer Krankheit merken (`Hero.disease_damage`, A74)
func _note_lasting(hero: Hero, key: String, amount: int) -> void:
	if amount > 0:
		hero.disease_damage[key] = hero.disease_damage.get(key, 0) + amount


## Beschriftungen fürs Würfelprotokoll (`Dice.about`)
func _disease_label(hero: Hero, kind: Hero.Disease, text := "") -> String:
	return "%s, %s%s" % [hero.character_name, NltTexts.text("GLOBLTXT", GLOBL_DISEASE_NAMES + kind), text]


func _poison_label(hero: Hero, kind: Hero.Poison, text := "") -> String:
	return "%s, %s%s" % [hero.character_name, NltTexts.text("GLOBLTXT", GLOBL_POISON_NAMES + kind), text]


## GLOBLTXT + Krankheit bzw. Gift
const GLOBL_DISEASE_NAMES := 43
const GLOBL_POISON_NAMES := 391


## LE-Maximum dauerhaft senken, mindestens 1
func reduce_max_life(hero: Hero, amount: int) -> void:
	if amount <= 0 or hero.dead:
		return
	hero.max_life = maxi(1, hero.max_life - amount)
	hero.life = mini(hero.life, hero.max_life - hero.life_loss)


func _dice(count: int, sides: int, modifier: int, what: String) -> int:
	return dice.about(what).sum(count, sides, modifier)


## Schlachtfeldfieber nach dem Kampf: angesteckt bei 1W100 unter diesem Wert (4 %)
const BATTLEFIELD_FEVER_ROLL := 5


func _roll100(what: String, up_to := -1, from := -1) -> int:
	return dice.about(what, up_to, from).roll(100)


# --- Gifte ----------------------------------------------------------------------------------

## Held vergiften: nur lebend, nur wenn dieses Gift nicht schon laeuft (auch nicht in
## der Genesung); Bannstaub wirkt nur auf Zauberkundige.
func poison(hero: Hero, kind: Hero.Poison) -> void:
	if hero.dead:
		return
	if hero.poisons.has(kind):
		# A102 modern: Shurinknolle in der Genesung erneut genommen – eine neue Vergiftung; was noch an KK und GE
		# zurückkommen soll, bleibt eingetragen. DSA2: Die Genesung läuft einfach weiter.
		var entry: Affliction = hero.poisons[kind]
		if kind == Hero.Poison.SHURIN and not entry.active() and not Settings.rules.shurin_recovery_original:
			entry.state = Affliction.State.ACTIVE
			entry.counter = 0
		return
	if kind == Hero.Poison.BANEDUST and not hero.is_spellcaster():
		return
	hero.poisons[kind] = Affliction.new()


## Erstes aktives Gift in die Genesung schicken; liefert, ob es eins gab.
func cure_poison(hero: Hero) -> bool:
	var kind := hero.active_poison()
	if kind == 0:
		return false
	hero.poisons[kind].state = Affliction.State.RECOVERING
	hero.poisons[kind].counter = 0
	return true


func _active_poison(hero: Hero, kind: Hero.Poison) -> Affliction:
	var entry: Affliction = hero.poisons.get(kind)
	return entry if entry != null and entry.active() and not hero.dead else null


func _recovering_poison(hero: Hero, kind: Hero.Poison) -> Affliction:
	var entry: Affliction = hero.poisons.get(kind)
	return entry if entry != null and not entry.active() and not hero.dead else null


func poison_step_seconds() -> int:
	return POISON_STEP_SECONDS


## Ein 5-Minuten-Schritt aller Gifte. Laeuft nur, solange der Held vergiftet ist oder
## sich davon erholt.
func poison_tick(hero: Hero, messages: Array[String]) -> void:
	if hero.dead or hero.poisons.is_empty():
		return
	var entry: Affliction
	var name := hero.character_name

	# 1 Shurinknolle: 1W6 LE je Schritt, ab Schritt 6 zusaetzlich KK und GE -1. In der Genesung
	# kommt je ein Punkt nach A102 alle 12 Schritte (eine Stunde) zurück. DSA2: nur, wenn der Zaehler 0 ist –
	# also beim ersten Schritt und danach erst nach dem Ueberlauf (128 Schritte, gut 10 Stunden).
	entry = _active_poison(hero, Hero.Poison.SHURIN)
	if entry != null:
		damage(hero, dice.about(_poison_label(hero, Hero.Poison.SHURIN, I18n.t(", LE-Verlust"))).roll(6), messages)
		if entry.counter > 5:
			_take(hero, entry, "KK", 1, messages)
			_take(hero, entry, "GE", 1, messages)
	entry = _recovering_poison(hero, Hero.Poison.SHURIN)
	if entry != null:
		if entry.taken_kk == 0 and entry.taken_ge == 0:
			hero.poisons.erase(Hero.Poison.SHURIN)
		elif entry.counter % (128 if Settings.rules.shurin_recovery_original else SHURIN_RECOVERY_STEPS) == 0:
			_give_back(hero, entry, 1, messages)

	# 2 Arax: ab Schritt 2 gelaehmt (KK und GE -2), nach 120 Schritten (10 Stunden) vorbei
	entry = _active_poison(hero, Hero.Poison.ARAX)
	if entry != null:
		if entry.counter > 1 and not entry.onset_done:
			entry.onset_done = true
			_take(hero, entry, "KK", 2, messages)
			_take(hero, entry, "GE", 2, messages)
			messages.append(NltTexts.text("POISON", TEXT_PARALYSIS) % name)
		if entry.counter > 119:
			entry.state = Affliction.State.RECOVERING
	entry = _recovering_poison(hero, Hero.Poison.ARAX)
	if entry != null:
		hero.poisons.erase(Hero.Poison.ARAX)
		if entry.onset_done:
			# das Original gibt fest je 2 zurueck, auch wenn weniger abgezogen wurde
			change_attribute(hero, "GE", 2, messages)
			change_attribute(hero, "KK", 2, messages)
			messages.append(NltTexts.text("POISON", TEXT_PARALYSIS_ENDS) % name)

	# 3 Angstgift: MU -2, alle schlechten Eigenschaften +2, nach 7 Schritten vorbei
	entry = _active_poison(hero, Hero.Poison.FEAR)
	if entry != null:
		if not entry.onset_done:
			entry.onset_done = true
			_fear(hero, 1, messages)
			messages.append(NltTexts.text("POISON", TEXT_FEAR) % name)
		if entry.counter > 6:
			entry.state = Affliction.State.RECOVERING
	entry = _recovering_poison(hero, Hero.Poison.FEAR)
	if entry != null:
		hero.poisons.erase(Hero.Poison.FEAR)
		if entry.onset_done:
			_fear(hero, -1, messages)
			messages.append(NltTexts.text("POISON", TEXT_FEAR_ENDS) % hero.genitive_name())

	# 4 Schlafgift: schlaeft sofort ein, nach 20 Schritten wach
	entry = _active_poison(hero, Hero.Poison.SLEEP)
	if entry != null:
		if not entry.onset_done:
			entry.onset_done = true
			hero.asleep = true
			messages.append(NltTexts.text("POISON", TEXT_SLEEP) % name)
		if entry.counter > 19:
			entry.state = Affliction.State.RECOVERING
	entry = _recovering_poison(hero, Hero.Poison.SLEEP)
	if entry != null:
		hero.poisons.erase(Hero.Poison.SLEEP)
		if entry.onset_done:
			hero.asleep = false
			if not InputManager.is_open(InputManager.Context.FIGHT):
				Fx.wake([hero])
			messages.append(NltTexts.text("POISON", TEXT_WAKES) % name)

	# 5 Goldleim: jede Stunde 2W6-3 LE, endet nach 2W6 Stunden (jeden Schritt neu gewuerfelt)
	entry = _active_poison(hero, Hero.Poison.GOLD_PASTE)
	if entry != null:
		if entry.counter >= _dice(2, 6, 0, _poison_label(hero, Hero.Poison.GOLD_PASTE, I18n.t(", Dauer"))) * 12:
			hero.poisons.erase(Hero.Poison.GOLD_PASTE)
		if entry.counter % 12 == 0:
			damage(hero, _dice(2, 6, -3, _poison_label(hero, Hero.Poison.GOLD_PASTE, I18n.t(", LE-Verlust"))), messages)
	_end_recovery(hero, Hero.Poison.GOLD_PASTE)

	# 6 Kroetenschemel: jede Stunde 1W6+2 LE, 4 Stunden lang
	entry = _active_poison(hero, Hero.Poison.TOADSTOOL)
	if entry != null:
		if entry.counter > 47:
			hero.poisons.erase(Hero.Poison.TOADSTOOL)
		if entry.counter % 12 == 0:
			damage(hero, _dice(1, 6, 2, _poison_label(hero, Hero.Poison.TOADSTOOL, I18n.t(", LE-Verlust"))), messages)
	_end_recovery(hero, Hero.Poison.TOADSTOOL)

	# 7 Lotos: jeden Schritt 2W6 LE, 2 Stunden lang
	entry = _active_poison(hero, Hero.Poison.LOTUS)
	if entry != null:
		if entry.counter > 23:
			hero.poisons.erase(Hero.Poison.LOTUS)
		damage(hero, _dice(2, 6, 0, _poison_label(hero, Hero.Poison.LOTUS, I18n.t(", LE-Verlust"))), messages)
	_end_recovery(hero, Hero.Poison.LOTUS)

	# 8 Kukris: jeden Schritt 50W6 LE, drei Schritte lang
	entry = _active_poison(hero, Hero.Poison.KUKRIS)
	if entry != null:
		if entry.counter > 2:
			hero.poisons.erase(Hero.Poison.KUKRIS)
		damage(hero, _dice(50, 6, 0, _poison_label(hero, Hero.Poison.KUKRIS, I18n.t(", LE-Verlust"))), messages)
	_end_recovery(hero, Hero.Poison.KUKRIS)

	# 9 Bannstaub: jeden Schritt 1W6+2 AE, bis der Zaehler 3W6 erreicht; danach jede Stunde 1 AE
	# zurueck
	entry = _active_poison(hero, Hero.Poison.BANEDUST)
	if entry != null:
		if _dice(3, 6, 0, _poison_label(hero, Hero.Poison.BANEDUST, I18n.t(", Dauer"))) <= entry.counter:
			entry.state = Affliction.State.RECOVERING
		var loss := _dice(1, 6, 2, _poison_label(hero, Hero.Poison.BANEDUST, I18n.t(", AE-Verlust")))
		if loss <= hero.astral_energy:
			entry.taken_kk += loss
			hero.change_astral(-loss)
			messages.append(NltTexts.text("POISON", TEXT_LOSES_AE) % [name, loss])
	entry = _recovering_poison(hero, Hero.Poison.BANEDUST)
	if entry != null:
		if entry.taken_kk == 0:
			hero.poisons.erase(Hero.Poison.BANEDUST)
		elif entry.counter % 12 == 0:
			entry.taken_kk -= 1
			hero.change_astral(1)
			messages.append(NltTexts.text("POISON", TEXT_AE_RETURNS) % hero.genitive_name())

	for kind in hero.poisons:
		hero.poisons[kind].advance()

	# Sinkt KK oder GE unter 1, kommen alle Abzuege zurueck und der Held stirbt
	if hero.attribute("KK") < 1 or hero.attribute("GE") < 1:
		_quiet = true
		for kind in hero.poisons:
			entry = hero.poisons[kind]
			if kind == Hero.Poison.FEAR:
				if entry.onset_done:
					_fear(hero, -1, messages)
			elif kind == Hero.Poison.BANEDUST:
				_give_back(hero, entry, 0, messages, true)
			else:
				_give_back(hero, entry, 0, messages)
		_quiet = false
		damage(hero, hero.life, messages)


## KK bzw. GE um `amount` senken und merken, sofern der aktuelle Wert nicht 0 ist
func _take(hero: Hero, entry: Affliction, key: String, amount: int,
		messages: Array[String]) -> void:
	if hero.dead or hero.attribute(key) == 0:
		return
	if key == "KK":
		entry.taken_kk += amount
	else:
		entry.taken_ge += amount
	change_attribute(hero, key, -amount, messages)


## Gemerkte Abzuege zurueckgeben: `step` Punkte je Wert, 0 = alles. `only_ge` laesst `taken_kk`
## aus (Bannstaub merkt dort AE).
func _give_back(hero: Hero, entry: Affliction, step: int, messages: Array[String],
		only_ge := false) -> void:
	if entry.taken_kk > 0 and not only_ge:
		var amount := entry.taken_kk if step == 0 else mini(step, entry.taken_kk)
		entry.taken_kk -= amount
		change_attribute(hero, "KK", amount, messages)
	if entry.taken_ge > 0:
		var amount := entry.taken_ge if step == 0 else mini(step, entry.taken_ge)
		entry.taken_ge -= amount
		change_attribute(hero, "GE", amount, messages)


## Angstgift: MU -2 und alle schlechten Eigenschaften +2 (`sign` = 1), bzw. zurueck (-1)
func _fear(hero: Hero, direction: int, messages: Array[String]) -> void:
	change_attribute(hero, "MU", -2 * direction, messages)
	for key in Hero.NEGATIVE_ATTRIBUTES:
		change_attribute(hero, key, 2 * direction, messages)


## Gifte ohne eigene Genesung: wer in der Genesung steht (Gegengift), ist sofort gesund
func _end_recovery(hero: Hero, kind: Hero.Poison) -> void:
	if _recovering_poison(hero, kind) != null:
		hero.poisons.erase(kind)


# --- Krankheiten ----------------------------------------------------------------------------

## Held erkrankt: nur lebend, nur wenn diese Krankheit nicht schon
## laeuft (auch nicht in der Genesung); waehrend der Blauen Keuche kein Dumpfschaedel.
func make_ill(hero: Hero, kind: Hero.Disease) -> void:
	if hero.dead or hero.diseases.has(kind):
		return
	if kind == Hero.Disease.NUMBSKULL and hero.diseases.has(Hero.Disease.BLUE_COUGH):
		return
	hero.diseases[kind] = Affliction.new()


## Nach jedem Kampf (`KRANKHEITEN.md` §5): der lebende Held mit den wenigsten LE, sofern
## er nicht auf voller LE ist, bekommt bei 1W100 < 5 (4 %) Schlachtfeldfieber. Liefert ihn, sonst null.
func after_fight(heroes: Array[Hero]) -> Hero:
	var weakest: Hero = null
	for hero in heroes:
		if hero == null or hero.dead:
			continue
		if weakest == null or hero.life < weakest.life:
			weakest = hero
	if weakest == null or weakest.life >= weakest.max_life:
		return null
	var limit := Difficulty.scaled(BATTLEFIELD_FEVER_ROLL - 1, GameState.difficulty.disease_percent)
	if _roll100(_disease_label(weakest, Hero.Disease.BATTLEFIELD_FEVER, I18n.t(", Ansteckung nach dem Kampf")), limit) > limit:
		return null
	var before := weakest.diseases.has(Hero.Disease.BATTLEFIELD_FEVER)
	make_ill(weakest, Hero.Disease.BATTLEFIELD_FEVER)
	return weakest if not before and weakest.diseases.has(Hero.Disease.BATTLEFIELD_FEVER) else null


## Ansteckungswurf: `percent` % (mit dem Schwierigkeitsgrad umgerechnet, G13.1d)
func disease_test(hero: Hero, kind: Hero.Disease, percent: int) -> void:
	var limit := Difficulty.scaled(percent, GameState.difficulty.disease_percent)
	if _roll100(_disease_label(hero, kind, I18n.t(", Ansteckung")), limit) <= limit:
		make_ill(hero, kind)


## Erste aktive Krankheit in die Genesung schicken; liefert, ob es eine gab. Das
## Original verlangt zusaetzlich, dass der Held in der aktiven Gruppe steht.
func heal_disease(hero: Hero) -> bool:
	var kind := hero.active_disease()
	if kind == 0:
		return false
	hero.diseases[kind].state = Affliction.State.RECOVERING
	hero.diseases[kind].counter = 0
	return true


func _active_disease(hero: Hero, kind: Hero.Disease) -> Affliction:
	var entry: Affliction = hero.diseases.get(kind)
	return entry if entry != null and entry.active() and not hero.dead else null


func _recovering_disease(hero: Hero, kind: Hero.Disease) -> Affliction:
	var entry: Affliction = hero.diseases.get(kind)
	return entry if entry != null and not entry.active() and not hero.dead else null


## Ansteckung der Gruppe: jeder andere Held mit `percent` %
func _spread(companions: Array[Hero], source: Hero, kind: Hero.Disease,
		percent: int) -> void:
	for other in companions:
		if other != null and other != source:
			disease_test(other, kind, percent)


## Tagesabrechnung aller Krankheiten eines Helden. `companions`: seine Gruppe, fuer
## die Ansteckung.
func daily(hero: Hero, companions: Array[Hero], messages: Array[String]) -> void:
	# Ecliptifactus nach Regelwerk: ein Tag weniger ohne Schatten
	hero.days_without_shadow = maxi(0, hero.days_without_shadow - 1)
	if hero.dead or hero.diseases.is_empty():
		return
	var entry: Affliction
	var name := hero.character_name
	var genitive := hero.genitive_name()
	var elf := hero.hero_class >= Hero.HeroClass.MEADOW_ELF

	# 1 Wundfieber: 14 Tage LE 2W6+1-t und KK -1 (solange KK > 1), dann je Tag 1 KK zurueck
	entry = _active_disease(hero, Hero.Disease.WOUND_FEVER)
	if entry != null:
		if entry.counter < 14:
			damage(hero, _dice(2, 6, 1 - entry.counter, _disease_label(hero, Hero.Disease.WOUND_FEVER, I18n.t(", LE-Verlust"))), messages)
			if not hero.dead and hero.attribute("KK") > 1:
				entry.taken_kk += 1
				change_attribute(hero, "KK", -1, messages)
		else:
			entry.counter = 0
			entry.state = Affliction.State.RECOVERING
			messages.append(NltTexts.text("POISON", TEXT_HEALTHY) % name)
	entry = _recovering_disease(hero, Hero.Disease.WOUND_FEVER)
	if entry != null:
		if entry.taken_kk == 0:
			hero.diseases.erase(Hero.Disease.WOUND_FEVER)
		else:
			_give_back(hero, entry, 1, messages)

	# 2 Dumpfschaedel: einmalig GE -2, KK -5; ab Tag 4 ansteckend; 5 % je Tag Blaue Keuche (A103; DSA2: 4 %)
	entry = _active_disease(hero, Hero.Disease.NUMBSKULL)
	if entry != null:
		if not entry.onset_done:
			messages.append(NltTexts.text("POISON", TEXT_HEAD_COTTON) % genitive)
			entry.onset_done = true
			change_attribute(hero, "GE", -2, messages)
			change_attribute(hero, "KK", -5, messages)
		if entry.counter > 2:
			_spread(companions, hero, Hero.Disease.NUMBSKULL, 20)
		var worse := 4 if Settings.rules.disease_spread_original else 5
		if _roll100(_disease_label(hero, Hero.Disease.NUMBSKULL, I18n.t(", wird zu Blauer Keuche")), worse) <= worse:
			hero.diseases.erase(Hero.Disease.NUMBSKULL)
			_quiet = true
			change_attribute(hero, "GE", 2, messages)
			change_attribute(hero, "KK", 5, messages)
			_quiet = false
			make_ill(hero, Hero.Disease.BLUE_COUGH)
		elif _dice(1, 3, 4, _disease_label(hero, Hero.Disease.NUMBSKULL, I18n.t(", Dauer"))) < entry.counter:
			entry.state = Affliction.State.RECOVERING
		else:
			damage(hero, _dice(1, 6, -1, _disease_label(hero, Hero.Disease.NUMBSKULL, I18n.t(", LE-Verlust"))), messages)
	entry = _recovering_disease(hero, Hero.Disease.NUMBSKULL)
	if entry != null:
		hero.diseases.erase(Hero.Disease.NUMBSKULL)
		if entry.onset_done:
			change_attribute(hero, "GE", 2, messages)
			change_attribute(hero, "KK", 5, messages)
		messages.append(NltTexts.text("POISON", TEXT_HEAD_CLEAR) % genitive)

	# 3 Blaue Keuche: einmalig GE und KK halbiert; ab Tag 5 mit 25 % Ende mit bleibendem Schaden,
	# sonst LE 1W6+2 und Ansteckung mit Blauer Keuche (A103; DSA2: mit Dumpfschaedel)
	entry = _active_disease(hero, Hero.Disease.BLUE_COUGH)
	if entry != null:
		if not entry.onset_done:
			entry.onset_done = true
			messages.append(NltTexts.text("POISON", TEXT_FEVER_WORSE) % genitive)
			entry.taken_ge = _half(hero.attribute("GE"))
			change_attribute(hero, "GE", -entry.taken_ge, messages)
			entry.taken_kk = _half(hero.attribute("KK"))
			change_attribute(hero, "KK", -entry.taken_kk, messages)
		@warning_ignore("integer_division")
		var lasting := entry.counter / 3
		if entry.counter > 3 and _roll100(_disease_label(hero, Hero.Disease.BLUE_COUGH, I18n.t(", bleibender Schaden")), 25) < 26:
			change_attribute_permanent(hero, "KK", -1, messages)
			reduce_max_life(hero, lasting)
			_note_lasting(hero, "KK", 1)
			_note_lasting(hero, "LE", lasting)
			damage(hero, lasting, messages)
			entry.state = Affliction.State.RECOVERING
		else:
			var spread := Hero.Disease.NUMBSKULL if Settings.rules.disease_spread_original else Hero.Disease.BLUE_COUGH
			_spread(companions, hero, spread, 20)
			damage(hero, _dice(1, 6, 2, _disease_label(hero, Hero.Disease.BLUE_COUGH, I18n.t(", LE-Verlust"))), messages)
	entry = _recovering_disease(hero, Hero.Disease.BLUE_COUGH)
	if entry != null:
		messages.append(NltTexts.text("POISON", TEXT_PERMANENT) % name)
		hero.diseases.erase(Hero.Disease.BLUE_COUGH)
		if entry.onset_done:
			_give_back(hero, entry, 0, messages)

	# 4 Paralyse: je Tag GE und KK -1W6, bis 1W3+4 < t; danach je Tag 1 zurueck
	entry = _active_disease(hero, Hero.Disease.PARALYSIS)
	if entry != null:
		if _dice(1, 3, 4, _disease_label(hero, Hero.Disease.PARALYSIS, I18n.t(", Dauer"))) < entry.counter:
			entry.counter = 0
			entry.state = Affliction.State.RECOVERING
		else:
			messages.append(NltTexts.text("POISON", TEXT_PARALYSE_GROWS) % name)
			var ge := dice.about(_disease_label(hero, Hero.Disease.PARALYSIS, I18n.t(", GE-Verlust"))).roll(6)
			entry.taken_ge += ge
			change_attribute(hero, "GE", -ge, messages)
			var kk := dice.about(_disease_label(hero, Hero.Disease.PARALYSIS, I18n.t(", KK-Verlust"))).roll(6)
			entry.taken_kk += kk
			change_attribute(hero, "KK", -kk, messages)
	entry = _recovering_disease(hero, Hero.Disease.PARALYSIS)
	if entry != null:
		if entry.taken_kk == 0 and entry.taken_ge == 0:
			hero.diseases.erase(Hero.Disease.PARALYSIS)
		else:
			_give_back(hero, entry, 1, messages)

	# 5 Schlachtfeldfieber: Tag 5–8 einmalig KK -5, Ansteckung, LE 1W6 (Elfen 2W6) + t-1; ab
	# Tag 9 je Tag Tod (20 %, Elfen 30 %) oder Genesung
	entry = _active_disease(hero, Hero.Disease.BATTLEFIELD_FEVER)
	if entry != null:
		if entry.counter < 8:
			if entry.counter > 3:
				if not entry.onset_done:
					messages.append(NltTexts.text("POISON", TEXT_LIPS_YELLOW) % genitive)
					entry.onset_done = true
					change_attribute(hero, "KK", -5, messages)
				_spread(companions, hero, Hero.Disease.BATTLEFIELD_FEVER, 5)
				damage(hero, _dice(2 if elf else 1, 6, entry.counter - 1, _disease_label(hero, Hero.Disease.BATTLEFIELD_FEVER, I18n.t(", LE-Verlust"))), messages)
		elif _roll100(_disease_label(hero, Hero.Disease.BATTLEFIELD_FEVER, I18n.t(", Überstehen")), -1, 31 if elf else 21) > (30 if elf else 20):
			if entry.onset_done:
				entry.state = Affliction.State.RECOVERING
		else:
			messages.append(NltTexts.text("POISON", TEXT_BATTLEFIELD_DEATH) % name)
			damage(hero, hero.life, messages)
	entry = _recovering_disease(hero, Hero.Disease.BATTLEFIELD_FEVER)
	if entry != null:
		hero.diseases.erase(Hero.Disease.BATTLEFIELD_FEVER)
		if entry.onset_done:
			change_attribute(hero, "KK", 5, messages)
			messages.append(NltTexts.text("POISON", TEXT_LIPS_NORMAL) % genitive)

	# 6 Frostschaeden: mit t*5 % GE dauerhaft -1, je Tag LE 1W6, KK und GE -1; heilt nicht von selbst
	entry = _active_disease(hero, Hero.Disease.FROSTBITE)
	if entry != null:
		if entry.counter * 5 < _roll100(_disease_label(hero, Hero.Disease.FROSTBITE, I18n.t(", GE dauerhaft −1")), entry.counter * 5):
			messages.append(NltTexts.text("POISON", TEXT_FROST_SHIVERS) % name)
		else:
			messages.append(NltTexts.text("POISON", TEXT_FROST_PERMANENT) % name)
			change_attribute_permanent(hero, "GE", -1, messages)
			_note_lasting(hero, "GE", 1)
		damage(hero, dice.about(_disease_label(hero, Hero.Disease.FROSTBITE, I18n.t(", LE-Verlust"))).roll(6), messages)
		_take(hero, entry, "KK", 1, messages)
		_take(hero, entry, "GE", 1, messages)
	entry = _recovering_disease(hero, Hero.Disease.FROSTBITE)
	if entry != null:
		if entry.taken_kk == 0 and entry.taken_ge == 0:
			hero.diseases.erase(Hero.Disease.FROSTBITE)
		else:
			_give_back(hero, entry, 1, messages)

	# 7 Tollwut: bis 1W6+6 < t je Tag Ansteckung, LE min(t,3)W6, KK -2; danach je Tag 1 KK zurueck.
	# Ab t > 2 jeden Tag ein Tollwutanfall: die Gruppe muss eingreifen; das
	# Fenster dazu oeffnet `RabiesAttack` ueber `EventBus.rabies_attack`.
	entry = _active_disease(hero, Hero.Disease.RABIES)
	if entry != null:
		if _dice(1, 6, 6, _disease_label(hero, Hero.Disease.RABIES, I18n.t(", Dauer"))) < entry.counter:
			entry.counter = 0
			entry.state = Affliction.State.RECOVERING
		else:
			_spread(companions, hero, Hero.Disease.RABIES, 10)
			damage(hero, _dice(mini(entry.counter, 3), 6, 0, _disease_label(hero, Hero.Disease.RABIES, I18n.t(", LE-Verlust"))), messages)
			if not hero.dead:
				entry.taken_kk += 2
				change_attribute(hero, "KK", -2, messages)
				if entry.counter > RABIES_ATTACK_AFTER:
					EventBus.rabies_attack.emit(hero)
	entry = _recovering_disease(hero, Hero.Disease.RABIES)
	if entry != null:
		if entry.taken_kk == 0:
			hero.diseases.erase(Hero.Disease.RABIES)
		else:
			_give_back(hero, entry, 1, messages)

	for kind in hero.diseases:
		hero.diseases[kind].advance()

	# Sinkt KK oder GE unter 1, kommen alle Abzuege zurueck und der Held stirbt
	if hero.attribute("KK") < 1 or hero.attribute("GE") < 1:
		_quiet = true
		for kind in hero.diseases:
			_give_back(hero, hero.diseases[kind], 0, messages)
		_quiet = false
		damage(hero, hero.life, messages)


## Haelfte, nach C gerundet (gegen 0)
func _half(value: int) -> int:
	@warning_ignore("integer_division")
	return value / 2


# --- Stuendlich -----------------------------------------------------------------------------

## Volle Stunde: das Kettenhemd 197 am Rumpf kostet 1 LE, wenn der Held handeln
## kann; um 10 Uhr ist der Rausch vorbei
func hourly(hero: Hero, hour: int, messages: Array[String]) -> void:
	var torso := hero.item_at(TORSO_SLOT)
	if torso != null and torso.item_index == HURTING_CHAIN_MAIL and hero.can_act():
		damage(hero, 1, messages)
	if hour == SOBER_HOUR:
		sober_up(hero)


# --- Zeiteffekte ----------------------------------------------------------------------------

## Zeiteffekt eintragen und sofort anwenden. Sind alle 20 Plaetze belegt, verfaellt er
## (Vermutung; das Original prueft den freien Platz nicht erkennbar).
func add_effect(hero: Hero, kind: TimedEffect.Kind, key: String, value: int,
		seconds: int, messages: Array[String]) -> void:
	if hero.timed_effects.size() >= MAX_EFFECTS:
		return
	var effect := TimedEffect.new()
	effect.kind = kind
	effect.key = key
	effect.value = value
	effect.seconds_left = seconds
	hero.timed_effects.append(effect)
	_apply(hero, effect, value, messages)


## Zeit fuer die Zeiteffekte vergehen lassen; abgelaufene werden zurueckgenommen.
## Die Sperren fuer Talentheilung und Regeneration laufen mit ab.
func elapse_time(hero: Hero, seconds: int, messages: Array[String]) -> void:
	hero.heal_block_seconds = maxi(0, hero.heal_block_seconds - seconds)
	hero.regeneration_block_seconds = maxi(0, hero.regeneration_block_seconds - seconds)
	for effect in hero.timed_effects.duplicate():
		effect.seconds_left -= seconds
		if effect.seconds_left <= 0:
			hero.timed_effects.erase(effect)
			_apply(hero, effect, -effect.value, messages)


func _apply(hero: Hero, effect: TimedEffect, value: int, messages: Array[String]) -> void:
	match effect.kind:
		TimedEffect.Kind.ATTRIBUTE:
			change_attribute(hero, effect.key, value, messages)
		TimedEffect.Kind.TALENT:
			hero.skill_mods[effect.key] = hero.skill_mods.get(effect.key, 0) + value
		TimedEffect.Kind.ATTACK:
			hero.attack_values[effect.key] = hero.attack_values.get(effect.key, 0) + value
		TimedEffect.Kind.SPELL:
			hero.spells[effect.key] = hero.spells.get(effect.key, 0) + value
		TimedEffect.Kind.SATIATION:
			hero.satiation += value
		TimedEffect.Kind.MAGIC_RESISTANCE:
			var before := hero.total_magic_resistance()
			hero.magic_resistance_bonus += value
			_magic_resistance_changed(hero, before, messages)
		_ when effect.kind in TimedEffect.STATES:
			var count: int = hero.spell_states.get(effect.kind, 0) + signi(value)
			if count > 0:
				hero.spell_states[effect.kind] = count
			else:
				hero.spell_states.erase(effect.kind)
				# Über Eis läuft ab (Port, D4): das Ereignis `gemein.UeberEis-Ende` meldet es und bietet die Erneuerung an
				if effect.kind == TimedEffect.Kind.ICE_WALK and value < 0:
					GameState.world.set_flag(MagicDSA2.ICE_WALK_FADING, 1)


# --- Trunkenheit ------------------------------------------------------------------------------

## Betrunken (nur wenn noch nicht): MU +1, KL/CH/FF/GE -1, IN/KK +1,
## AG +1, HA/RA -1, GG +1, TA -1, NG/JZ +1. Ohne Meldungen, mit Geräusch (`Fx.DRUNK`).
const DRUNK_CHANGES := {"MU": 1, "KL": -1, "CH": -1, "FF": -1, "GE": -1, "IN": 1, "KK": 1,
	"AG": 1, "HA": -1, "RA": -1, "GG": 1, "TA": -1, "NG": 1, "JZ": 1}


func get_drunk(hero: Hero) -> void:
	if hero.drunk:
		return
	hero.drunk = true
	_drunk_changes(hero, 1)
	Audio.play_fx(Fx.DRUNK)


## Rausch vorbei (`hourly` um 10 Uhr)
func sober_up(hero: Hero) -> void:
	if not hero.drunk:
		return
	hero.drunk = false
	_drunk_changes(hero, -1)


func _drunk_changes(hero: Hero, direction: int) -> void:
	var messages: Array[String] = []
	_quiet = true
	for key in DRUNK_CHANGES:
		change_attribute(hero, key, DRUNK_CHANGES[key] * direction, messages)
	_quiet = false
