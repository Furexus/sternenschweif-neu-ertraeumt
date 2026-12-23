class_name SkillUse
extends RefCounted
## „Talent anwenden“ aus dem Charakterbildschirm, der Herberge, der Taverne
## und dem Laden. Wer nicht handeln kann, kommt nicht dran (Ergebnis −1). Das Menü „Welches
## Talent?“ (GLOBL 264) bietet immer Gift heilen, Krankheit heilen und Wunden heilen
## (`HealingSkills`), dazu je nach Ort:
## - in der Taverne ab zwei Gästen Akrobatik, Falschspielen, Taschendieb, Musizieren, Tanzen;
## - in der Herberge und im Lager Alchemie (`MagicRules.alchemy`), im Lager modern auch Musizieren (`_camp_music`, A97);
## - im Laden Taschendieb, am Marktstand vorher Akrobatik.
## (Schätzen an zwei Orten, deren Bildschirmnummer noch offen ist, fehlt.)
##
## Auftreten (Akrobatik, Tanzen, Musizieren): je Kunststück einmal in 8 Stunden (Zeitgeber), sonst
## SPELLS 34; gelingt die Probe, wirft das Publikum Geld (SPELLS 35), sonst SPELLS 36 und −1.
## Musizieren braucht eine Harfe, Laute oder Flöte (beim Helden, sonst in der Gruppe, SPELLS 262).
## Falschspielen und Taschendieb bringen 500–1000 Heller; wer erwischt wird (SPELLS 39 bzw. 41,
## beim Taschendieb ist alles Geld weg), liefert −2: Taverne bzw. Laden werfen die Gruppe hinaus.
## Alle drei Kunststücke zeigen im Original dieselben Texte (SPELLS 37 ist unbenutzt). A21: „Tanzen“
## prüft im Original das Talent Musizieren. Die Probe ist überall unerschwert, die Beträge sind an allen
## Orten gleich; A26 aus: nur ein einstellbarer Anteil davon (`RuleOptions.skill_income`).
##
##     await SkillUse.use(hero, SkillUse.Place.new())

## Wo das Talent angewandt wird
class Place:
	## Gebäudeart (`BuildingEntrance.Type`, wie `Party.building`)
	var building := 0
	## Gäste in der Taverne
	var crowd := 0
	## der Laden (Taschendieb; Marktstand: Akrobatik)
	var shop: ShopData = null
	## Herberge oder Lager für die Alchemie
	var lodging: MagicRules.Lodging = null


## Ergebnis: angewandt, nicht handlungsfähig bzw. misslungen, erwischt
const DONE := 1
const FAILED := -1
const CAUGHT := -2

const CMASK_CANNOT_USE_SKILL := 80
const GLOBL_WHICH_SKILL := 264
const GLOBL_SKILL_NAMES := 75
const SPELLS := "SPELLS"
const TEXT_AGAIN := 34
const TEXT_APPLAUSE := 35
const TEXT_FLOP := 36
const TEXT_CHEAT_WON := 38
const TEXT_CHEAT_CAUGHT := 39
const TEXT_PICKED := 40
const TEXT_THIEF_CAUGHT := 41
const TEXT_NO_INSTRUMENT := 262
## Talente der Orte
const ACROBATICS := "Akrobatik"
const DANCING := "Tanzen"
const MUSIC := "Musizieren"
const CHEATING := "Falschspielen"
const PICKPOCKET := "Taschendieb"
const ALCHEMY := "Alchimie"
const TAVERN_SKILLS: Array[String] = [ACROBATICS, CHEATING, PICKPOCKET, MUSIC, DANCING]
## Gebäudearten mit Alchemie: Herberge und die drei Lager (Gebäudecodes 8–10)
const ALCHEMY_PLACES: Array[int] = [3, 8, 9, 10]
const MARKET_STALL := 24
## Zeitgeber der Kunststücke: 8 Stunden
const PERFORMANCE_SECONDS := 8 * 3600
const TIMERS := {ACROBATICS: &"skill_acrobatics", MUSIC: &"skill_music", DANCING: &"skill_dancing"}
## Was das Publikum gibt (Heller)
const PERFORMANCE_MONEY := {ACROBATICS: Vector2i(10, 200), MUSIC: Vector2i(100, 300), DANCING: Vector2i(100, 300)}
const CROOK_MONEY := Vector2i(500, 1000)
## Instrumente in dieser Reihenfolge: Harfe, Laute, Flöte
const INSTRUMENTS: Array[int] = [37, 95, 46]


## Das zuletzt gewählte Talent ("" = abgebrochen)
static var last_skill := ""


static func use(hero: Hero, place: Place) -> int:
	last_skill = ""
	if not hero.can_act():
		return FAILED
	var skills := HealingSkills.ALWAYS_AVAILABLE.duplicate()
	if place.building == BuildingEntrance.Type.TAVERN and place.crowd >= 2:
		skills.append_array(TAVERN_SKILLS)
	if place.building in ALCHEMY_PLACES:
		skills.append(ALCHEMY)
	var camp := place.building in CAMP_PLACES and not Settings.rules.no_extra_probes
	if camp:
		skills.append(MUSIC)
	if place.building == BuildingEntrance.Type.SHOP:
		if place.shop != null and place.shop.index == MARKET_STALL:
			skills.append(ACROBATICS)
		skills.append(PICKPOCKET)
	var names: Array = skills.map(func(skill_name: String) -> String:
		return NltTexts.text("GLOBLTXT", GLOBL_SKILL_NAMES + Database.talent(skill_name).engine_index))
	var index := await Ui.choose(NltTexts.text("GLOBLTXT", GLOBL_WHICH_SKILL), names)
	if index < 0:
		return DONE
	var skill: String = skills[index]
	last_skill = skill
	if camp and skill == MUSIC:
		return await _camp_music(hero)
	match skill:
		ACROBATICS, MUSIC, DANCING:
			return await _perform(hero, skill)
		CHEATING, PICKPOCKET:
			return await _crook(hero, skill)
		ALCHEMY:
			await GameState.rules.magic.alchemy(hero, place.lodging if place.lodging != null else MagicRules.Lodging.new())
		_:
			await HealingSkills.use(hero, skill)
	return DONE


## A97 (S-03, Nutzerentscheidung 22.12.2026): Musizieren im Lager, einmal je Nacht. Gelungen: jeder Held regeneriert in dieser
## Nacht 1 LE mehr; ab 7 übrigen Punkten sinkt dazu die Chance auf einen Vorfall um ein Viertel (`CampDSA2.incident`). Der
## Merker gilt bis zum Aufwachen bzw. bis zum Ende des Lagers.
const CAMP_PLACES: Array[int] = [8, 9, 10]
const CAMP_MUSIC_FLAG := &"camp_music"
const CAMP_MUSIC_FAILED := 1
const CAMP_MUSIC_GOOD := 2
const CAMP_MUSIC_GREAT := 3
const CAMP_MUSIC_GREAT_POINTS := 7
const TEXT_CAMP_MUSIC_AGAIN := "Für heute sind alle Lieder gespielt."
const TEXT_CAMP_MUSIC_FAILED := "%s spielt sich warm, doch das Lied will heute nicht gelingen. Nach der dritten falschen Note gähnt jemand, und Ihr legt Holz nach."
const TEXT_CAMP_MUSIC_GOOD := "%s spielt leise in die Nacht hinaus. Das Feuer knistert dazu, und für eine Weile sind Orks, Blasen und nasse Stiefel vergessen. Heute werdet Ihr gut schlafen."
const TEXT_CAMP_MUSIC_GREAT := "%s spielt, und die Nacht scheint zuzuhören. Ein altes Lied aus besseren Zeiten, dann noch eines. Als der letzte Ton verklungen ist, ist es so friedlich, als wären selbst die Schatten ringsum ein Stück zurückgewichen."


static func _camp_music(hero: Hero) -> int:
	var world := GameState.world
	if world.flag(CAMP_MUSIC_FLAG) != 0:
		await Ui.message(I18n.t(TEXT_CAMP_MUSIC_AGAIN))
		return DONE
	var instrument := _instrument(hero)
	if instrument == 0:
		await Ui.message(_text(TEXT_NO_INSTRUMENT))
		return FAILED
	var checks := GameState.rules.checks
	var points := checks.skill(hero, MUSIC, 0)
	var good := checks.succeeded(points)
	var great := good and points >= CAMP_MUSIC_GREAT_POINTS
	world.set_flag(CAMP_MUSIC_FLAG, CAMP_MUSIC_GREAT if great else (CAMP_MUSIC_GOOD if good else CAMP_MUSIC_FAILED))
	await Ui.message(I18n.t(TEXT_CAMP_MUSIC_GREAT if great else (TEXT_CAMP_MUSIC_GOOD if good else TEXT_CAMP_MUSIC_FAILED))
		% hero.character_name)
	await _play_instrument(instrument, good)
	return DONE if good else FAILED


static func camp_music_bonus() -> int:
	return 1 if GameState.world.flag(CAMP_MUSIC_FLAG) >= CAMP_MUSIC_GOOD else 0


static func camp_music_calms() -> bool:
	return GameState.world.flag(CAMP_MUSIC_FLAG) == CAMP_MUSIC_GREAT


## Für Charakterbildschirm: dort, wo die Gruppe gerade ist (`Party.building`)
static func here() -> Place:
	var place := Place.new()
	place.building = GameState.active().building
	return place


## Akrobatik, Tanzen, Musizieren
static func _perform(hero: Hero, skill: String) -> int:
	var timer: StringName = TIMERS[skill]
	if World.timers.is_running(timer):
		await Ui.message(_text(TEXT_AGAIN))
		return DONE
	if skill == MUSIC and not _has_instrument(hero):
		await Ui.message(_text(TEXT_NO_INSTRUMENT))
		return FAILED
	var probed := MUSIC if skill == DANCING and Settings.rules.dance_probes_music else skill
	var rules := GameState.rules
	var result := DONE
	var instrument := _instrument(hero) if skill == MUSIC else 0
	if rules.checks.succeeded(rules.checks.skill(hero, probed, 0)):
		var range_: Vector2i = PERFORMANCE_MONEY[skill]
		var money := Settings.rules.skill_income(rules.dice.about(I18n.t("%s: Einnahmen in Heller") % hero.character_name).between(range_.x, range_.y))
		rules.trade.receive(GameState.active(), money)
		await Ui.message(_text(TEXT_APPLAUSE) % [hero.character_name, rules.trade.money_text(money)])
		await _play_instrument(instrument, true)
	else:
		await Ui.message(_text(TEXT_FLOP))
		await _play_instrument(instrument, false)
		result = FAILED
	World.timers.start_timer(timer, Clock.ticks(PERFORMANCE_SECONDS))
	return result


## Nach der Meldung spielt das Instrument sein Stück, gelungen oder misslungen, und die Phase wartet, bis es verklungen
## ist. Nur, solange STATUS- oder TAVERN-Musik läuft (sonst bleibt es still, wie im Original). Die
## Nummer ist die Sequenz der XMI (Flöte 1/2, Harfe 3/4, Laute 5/6); die CD-Fassung spielt dafür die
## Geräusche 175–180. Gibt es eine eigene Fassung der Sequenz (`MusicTrack.variant_paths`), spielt sie einmal statt
## des Geräuschs, danach geht das Stück weiter.
static func _play_instrument(item_index: int, good: bool) -> void:
	var id := Fx.instrument(item_index, good)
	if id == 0 or not MusicTrack.instruments_playing():
		return
	var sequence := MusicTrack.instrument_sequence(item_index, good)
	if Music.play_variant(sequence, 0.3, true):
		await Music.variant_finished
		Music.play_variant(0, 0.5)
		return
	var player := Audio.play_fx(id)
	if player != null and player.playing:
		await player.finished


## Falschspielen und Taschendieb
static func _crook(hero: Hero, skill: String) -> int:
	var rules := GameState.rules
	var party := GameState.active()
	if not rules.checks.succeeded(rules.checks.skill(hero, skill, 0)):
		if skill == PICKPOCKET:
			party.money_heller = 0
			await Ui.message(_text(TEXT_THIEF_CAUGHT) % hero.character_name)
		else:
			await Ui.message(_text(TEXT_CHEAT_CAUGHT))
		return CAUGHT
	var money := Settings.rules.skill_income(rules.dice.about(I18n.t("%s: Beute in Heller") % hero.character_name).between(CROOK_MONEY.x, CROOK_MONEY.y))
	rules.trade.receive(party, money)
	if skill == PICKPOCKET:
		await Ui.message(_text(TEXT_PICKED) % [rules.trade.money_text(money), hero.character_name])
	else:
		await Ui.message(_text(TEXT_CHEAT_WON) % [rules.trade.money_text(money), hero.genitive_name()])
	return DONE


static func _has_instrument(hero: Hero) -> bool:
	return _instrument(hero) != 0


## Das Instrument, das gespielt wird: erst beim Helden, dann in der Gruppe, je in der Reihenfolge
## Harfe, Laute, Flöte; 0 = keins
static func _instrument(hero: Hero) -> int:
	for item_index in INSTRUMENTS:
		if hero.has_item(item_index):
			return item_index
	for item_index in INSTRUMENTS:
		if GameState.active().members.any(func(other: Hero) -> bool: return other.has_item(item_index)):
			return item_index
	return 0


static func _text(index: int) -> String:
	return NltTexts.text(SPELLS, index)
