class_name TavernBrawl
extends RefCounted
## A126 (Nutzerwunsch 22.12.2026): Raufereien in Tavernen – ohne Anlass (sehr selten), nach einem verpatzten Auftritt, nach entdecktem
## Falschspiel oder weil die Helden selbst Streit suchen. Wer es ist und wie viele, wechselt; ihre Stärke richtet sich ein wenig nach den
## Helden. Den Kampf selbst regelt `Brawl` (nur Hände, keine Toten, sich ergeben). Danach steht die Gruppe auf der Straße, und der Wirt lässt sie
## einen Tag lang nicht mehr hinein.
##
## Regeln der Wahrscheinlichkeiten: `RANDOM_PERCENT` je Handlung in einer Taverne mit mindestens zwei Gästen, höchstens einmal am Tag.

const RANDOM_PERCENT := 1.5
const FLOP_PERCENT := 15
const CHEAT_PERCENT := 45
const PROVOKE_PERCENT := 60
## Brett: Schankraum (Kampf GEB59VOR) mit 16 Gegnerplätzen
const BOARD := 164
const PLACEHOLDER := 107
const MOST_FOES := 8
const TIMER_BAN := "tavern_brawl_%d"
## … und ebenso, wenn die Helden Streit gesucht haben und nur hinausgeworfen wurden (F104)
const TIMER_THROWN_OUT := "tavern_thrown_out_%d"
const TIMER_QUIET := &"tavern_brawl_quiet"
const LEVEL_PRICE_FROM := 4
const LEVEL_PRICE_PERCENT := 15

enum Cause { NONE, MUSIC, DANCING, ACROBATICS, CHEATING, PROVOKED }

## Prüfläufe (Bot) bekommen keine Rauferei aus heiterem Himmel
static var random_in_tests := false

const FEMALE := Hero.Gender.FEMALE
const MALE := Hero.Gender.MALE
## Wer sich prügelt: Name, Klasse (Kampffigur und Bild), Geschlecht
const CARTER := ["Fuhrknecht", Hero.HeroClass.WARRIOR, MALE]  # TR
const DAY_LABOURER := ["Tagelöhnerin", Hero.HeroClass.ROGUE, FEMALE]  # TR
const DRIFTER := ["Herumtreiber", Hero.HeroClass.ROGUE, MALE]  # TR
const WOODCUTTER := ["Holzfäller", Hero.HeroClass.HUNTER, MALE]  # TR
const HUNTRESS := ["Jägerin", Hero.HeroClass.HUNTER, FEMALE]  # TR
const RAFTSMAN := ["Flößer", Hero.HeroClass.THORWALIAN, MALE]  # TR
const THORWALER := ["Thorwaler", Hero.HeroClass.THORWALIAN, MALE]  # TR
const THORWALER_WOMAN := ["Thorwalerin", Hero.HeroClass.THORWALIAN, FEMALE]  # TR
const DWARF := ["Zwerg", Hero.HeroClass.DWARF, MALE]  # TR
const DWARF_WOMAN := ["Zwergin", Hero.HeroClass.DWARF, FEMALE]  # TR
const ELF := ["Elf", Hero.HeroClass.MEADOW_ELF, MALE]  # TR
const ELF_WOMAN := ["Elfe", Hero.HeroClass.MEADOW_ELF, FEMALE]  # TR
const SELLSWORD := ["Söldner", Hero.HeroClass.WARRIOR, MALE]  # TR
const SELLSWORD_WOMAN := ["Söldnerin", Hero.HeroClass.WARRIOR, FEMALE]  # TR
const JUGGLER := ["Gaukler", Hero.HeroClass.JESTER, MALE]  # TR

## Die Runden am Nebentisch: `text` ohne Anlass (ganze Szene), `rise` nach einem Anlass (nur wie sie aufstehen).
## {count}/{Count} = Zahlwort, {hero} = ein Held der Gruppe
const CREWS: Array[Dictionary] = [
	{"who": [CARTER, CARTER, DAY_LABOURER],
		"text": "Am Nebentisch knallt ein leerer Krug auf die Platte. „Der war eben noch voll!“, brüllt ein Fuhrknecht und zeigt auf {hero}. Dass Ihr die ganze Zeit an Eurem eigenen Tisch gesessen habt, lässt er nicht gelten. Bänke scharren über die Dielen. {Count} Gestalten erheben sich und krempeln die Ärmel hoch.",  # TR
		"rise": "{Count} Fuhrleute schieben ihre Bänke zurück und krempeln die Ärmel hoch."},  # TR
	{"who": [THORWALER, THORWALER, THORWALER_WOMAN],
		"text": "Eine Runde Thorwaler singt seit einer Stunde dasselbe Lied, und noch immer kennt keiner die dritte Strophe. {hero} gähnt – im falschen Augenblick. Die Stille danach ist schlimmer als der Gesang. „Gefällt dir wohl nicht, was?“, fragt eine Stimme, sehr freundlich. Dann stehen {count} Seeleute um Euren Tisch, und alle lächeln.",  # TR
		"rise": "Vom langen Tisch am Fenster kommen {count} Thorwaler herüber. Sie sehen aus, als hätten sie sich den ganzen Tag auf so etwas gefreut."},  # TR
	{"who": [DWARF, DWARF, DWARF_WOMAN],
		"text": "Ein Zwerg am Ofen will wissen, ob {hero} eben über seinen Bart gelacht hat. Niemand hat gelacht. Er fragt trotzdem noch einmal, diesmal lauter, und stellt behutsam seinen Krug ab. Hinter ihm rutschen weitere von ihren Schemeln. Es sind {count}, und keiner reicht Euch weiter als bis zur Brust. Das macht es nicht besser.",  # TR
		"rise": "Von den Schemeln am Ofen rutschen {count} Zwerge. Sie stellen erst ihre Krüge ab, einen neben den anderen. Dann kommen sie."},  # TR
	{"who": [ELF, ELF_WOMAN, ELF_WOMAN],
		"text": "In der Ecke sitzen Elfen und trinken Wasser. {hero} rückt den Stuhl, die Beine kreischen über den Stein, und einer von ihnen verzieht das Gesicht, als hätte man ihn geschlagen. „Das war das dritte Mal“, sagt er leise. Die Wirtsleute räumen schon die Gläser weg. {Count} schlanke Gestalten erheben sich, ohne dass ein einziger Stuhl knarrt.",  # TR
		"rise": "In der Ecke erheben sich {count} Elfen. Man hört nichts, keinen Stuhl, keinen Schritt. „Es reicht“, sagt einer nur."},  # TR
	{"who": [WOODCUTTER, WOODCUTTER, HUNTRESS],
		"text": "Die Holzfäller am Tresen haben ihren Lohn bekommen und schon fast wieder vertrunken. Jetzt fehlt nur noch eines zu einem gelungenen Abend. Einer rempelt {hero} an, schaut auf das Bier auf seinem Hemd und strahlt. „Na endlich!“, ruft er über die Schulter. {Count} Paar schwielige Hände stellen die Becher ab.",  # TR
		"rise": "{Count} Leute aus dem Holzfällerlager lösen sich vom Tresen und lassen die Knöchel knacken."},  # TR
	{"who": [DRIFTER, DAY_LABOURER, DRIFTER],
		"text": "Der Platz von {hero} sei besetzt, sagt ein Mann mit einer krummen Nase. Seit wann? Seit eben. Er erklärt es gern noch einmal, aber dann mit seinen Freunden. Aus dem Halbdunkel unter der Treppe treten {count} Gestalten, die offenbar alle auf genau diesem Stuhl sitzen wollen.",  # TR
		"rise": "Aus dem Halbdunkel unter der Treppe treten {count} Gestalten. Ihr hattet sie bis eben für Gepäck gehalten."},  # TR
	{"who": [SELLSWORD, SELLSWORD_WOMAN, SELLSWORD],
		"text": "„Seht euch die Helden an“, sagt eine Söldnerin laut genug für den ganzen Raum und nickt in Richtung {hero}. „Bestimmt ganz oben in den Liedern. Bestimmt noch nie eine aufs Maul bekommen.“ Ihre Kameraden lachen, dann lachen sie nicht mehr. Sie legen die Waffen auf den Tisch, ordentlich nebeneinander, und nicken Euch zu, es ihnen gleichzutun. {Count} sind es.",  # TR
		"rise": "{Count} Söldner legen ihre Waffen auf den Tisch, ordentlich nebeneinander, und nicken Euch zu, es ihnen gleichzutun."},  # TR
	{"who": [CARTER, DWARF, ELF, THORWALER],
		"text": "Ein Mensch, ein Zwerg und ein Elf sitzen an einem Tisch. Was wie der Anfang eines Witzes klingt, ist seit dem Mittag eine Wette: Wer von den Fremden geht als Erster zu Boden? Alle haben auf {hero} gesetzt. Jetzt muss nur noch jemand nachhelfen. {Count} von ihnen stehen auf und entschuldigen sich im Voraus.",  # TR
		"rise": "Ein bunter Haufen erhebt sich, Menschen, Zwerge, sogar ein Elf ist dabei. {Count} sind es, und zum ersten Mal an diesem Tag sind sie sich einig."},  # TR
	{"who": [RAFTSMAN, RAFTSMAN, DAY_LABOURER],
		"text": "Die Flößer haben drei Wochen auf dem Fluss verbracht und in dieser Zeit nur miteinander geredet. Jedes neue Gesicht ist ihnen willkommen, Eures besonders. „Da hat jemand geguckt“, stellt einer fest und meint {hero}. Mehr Begründung braucht es nicht. {Count} breite Kreuze schieben sich zwischen Euch und die Tür.",  # TR
		"rise": "{Count} Flößer schieben sich mit ihren breiten Kreuzen zwischen Euch und die Tür."},  # TR
	{"who": [JUGGLER, DAY_LABOURER, CARTER, DRIFTER],
		"text": "Hier wird Hochzeit gefeiert, und zwar schon seit gestern. Der Bruder der Braut hat beschlossen, dass zu einem richtigen Fest eine Schlägerei gehört. Bisher wollte ihm niemand den Gefallen tun. Sein Blick wandert durch den Raum und bleibt an {hero} hängen. „Die da!“, jubelt er, und {count} Hochzeitsgäste setzen die Kränze ab.",  # TR
		"rise": "Eine Hochzeitsgesellschaft unterbricht ihr Fest. {Count} Gäste setzen die Kränze ab und binden sich die Haare zurück."},  # TR
]
## Der Anlass (vor `rise`)
const CAUSES := {
	Cause.MUSIC: [
		"{hero} spielt weiter. Das ist der Fehler. Beim nächsten falschen Ton fliegt ein Hering, dann ein Becher.",  # TR
		"Das Lied sollte von Heldenmut handeln, klingt aber nach einer Katze im Brunnen. „Aufhören!“, ruft jemand. {hero} hebt zur zweiten Strophe an."],  # TR
	Cause.DANCING: [
		"Bei der letzten Drehung landet {hero} auf einem fremden Schoß und in einem fremden Eintopf. Der Eintopf war noch nicht bezahlt.",  # TR
		"{hero} tanzt mit viel Schwung und ohne Rücksicht. Der Schwung reicht bis zum Nebentisch, der danach kein Tisch mehr ist."],  # TR
	Cause.ACROBATICS: [
		"Der Salto gelingt, die Landung nicht. {hero} räumt im Fallen zwei Tische ab, und auf beiden stand Bier.",  # TR
		"{hero} wirbelt drei Krüge durch die Luft. Zwei kommen zurück. Der dritte trifft jemanden, der eigentlich nur in Ruhe trinken wollte."],  # TR
	Cause.CHEATING: [
		"Jemand hält {hero} am Handgelenk fest und schüttelt. Aus dem Ärmel fallen drei Würfel, alle mit der Sechs nach oben. Einen Augenblick lang ist es sehr still.",  # TR
		"„Fünf Asse“, sagt der Mann gegenüber langsam. „Fünf.“ {hero} fällt darauf nichts ein. Den anderen schon."],  # TR
	Cause.PROVOKED: [
		"{hero} stellt sich auf einen Schemel und fragt laut, ob hier alle so aussehen oder ob heute nur ein schlechter Tag ist.",  # TR
		"{hero} trinkt einem Fremden das Bier aus, wischt sich den Mund und sagt: „Schal.“",  # TR
		"„Ich hatte mir das Gesindel hier größer vorgestellt“, sagt {hero} zu niemand Bestimmtem. Es fühlen sich trotzdem alle angesprochen."],  # TR
}
## Streit gesucht, aber keine Rauferei gefunden
const THROWN_OUT: Array[String] = [
	"Niemand steht auf. Nur der Wirt, und der ist breiter, als er hinter dem Tresen aussah. Kurz darauf betrachtet Ihr die Taverne von außen.",  # TR
	"Statt einer Antwort öffnet jemand die Tür, und viele Hände helfen Euch hindurch. Ihr landet weich, denn es hat geregnet.",  # TR
	"Die Gäste sehen Euch an, seufzen und trinken weiter. „Ihr habt genug“, sagt der Wirt und trägt {hero} höchstpersönlich vor die Tür.",  # TR
]
const TEXT_WEAPONS := "Es gibt Regeln, sogar hier: Wer eine Klinge zieht, hat den ganzen Raum gegen sich. Eure Waffen bleiben am Tisch liegen."
const TEXT_WON: Array[String] = [
	"„Schon gut, schon gut!“ Einer hebt die Hände, der Nächste hilft ihm auf. Man klopft Euch auf die Schulter, was an manchen Stellen wehtut, und legt zusammen: %s für die Sieger. Der Wirt zählt derweil die zerbrochenen Schemel und zeigt stumm zur Tür.",  # TR
	"Die Hälfte sitzt auf dem Boden, die andere Hälfte lehnt an der Wand, und alle finden, dass es ein guter Abend war. Ihr bekommt %s, wie es sich nach einer verlorenen Rauferei gehört. Danach bittet Euch der Wirt hinaus. Für heute.",  # TR
]
const TEXT_LOST: Array[String] = [
	"Als Ihr wieder klar sehen könnt, liegt Ihr in der Gasse hinter der Taverne. Jemand hat Eure Waffen neben Euch gestapelt, sehr ordentlich. Eure Börse ist um %s leichter.",  # TR
	"Zuletzt seht Ihr eine Faust, dann den Himmel. Man hat Euch vor die Tür gelegt und Eure Waffen dazu. Für den Schaden hat sich der Wirt %s aus Eurer Börse genommen.",  # TR
]
const TEXT_LOST_POOR := "Als Ihr wieder klar sehen könnt, liegt Ihr vor der Tür, die Waffen ordentlich neben Euch. Eure Börse hat man umgedreht, nichts gefunden und zurückgesteckt."
const TEXT_SURRENDERED := "Die Fäuste sinken. Ihr zahlt %s, und plötzlich sind alle sehr freundlich. Einer hält Euch sogar die Tür auf."
const TEXT_FLED := "Ihr greift im Laufen nach Euren Waffen und seid draußen, bevor jemand die Tür zuhalten kann. Hinter Euch lacht der ganze Schankraum."
const TEXT_AP := "Jeder Held erhält %d AP."
const TEXT_BANNED_TODAY := "Der Wirt steht mit verschränkten Armen in der Tür. „Heute nicht mehr. Kommt morgen wieder, wenn meine Schemel geleimt sind.“"
const TEXT_THROWN_OUT_TODAY := "Der Wirt erkennt Euch sofort und schüttelt den Kopf. „Ihr wolltet Streit, nun habt Ihr frische Luft. Kommt morgen wieder, und bringt bessere Laune mit.“"
const NUMBERS: PackedStringArray = ["", "ein", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht"]  # TR


static func is_active() -> bool:
	return not Settings.rules.no_tavern_brawls


static func banned_today(tavern: TavernData) -> bool:
	return not ban_text(tavern).is_empty()


## Was der Wirt an der Tür sagt, wenn die Gruppe heute nicht mehr hinein darf; leer = sie darf
static func ban_text(tavern: TavernData) -> String:
	if not is_active():
		return ""
	if World.timers.is_running(StringName(TIMER_BAN % tavern.index)):
		return I18n.t(TEXT_BANNED_TODAY)
	if World.timers.is_running(StringName(TIMER_THROWN_OUT % tavern.index)):
		return I18n.t(TEXT_THROWN_OUT_TODAY)
	return ""


## Streit gesucht und hinausgeworfen: bis zum nächsten Tag kein Einlass
static func ban_thrown_out(tavern: TavernData) -> void:
	World.timers.start_timer(StringName(TIMER_THROWN_OUT % tavern.index), Clock.ticks(Clock.DAY_SECONDS))


## Bricht nach einer Handlung einfach so eine Rauferei aus?
static func breaks_out(crowd: int) -> bool:
	return is_active() and crowd >= 2 and (random_in_tests or not Settings.test_run) and not World.timers.is_running(TIMER_QUIET) \
		and _can_fight() and randf() * 100.0 < RANDOM_PERCENT


## … nach einem verpatzten Auftritt, nach entdecktem Falschspiel, wenn die Helden Streit suchen?
static func follows(cause: Cause) -> bool:
	if not is_active() or not _can_fight() or Settings.test_run and not random_in_tests and cause != Cause.PROVOKED:
		return false
	var percent := FLOP_PERCENT
	if cause == Cause.CHEATING:
		percent = CHEAT_PERCENT
	elif cause == Cause.PROVOKED:
		percent = PROVOKE_PERCENT
	return randf() * 100.0 < percent


static func _can_fight() -> bool:
	return not GameState.active().able_members().is_empty()


static func thrown_out_text(hero: Hero) -> String:
	return I18n.t(THROWN_OUT.pick_random()).format({"hero": hero.character_name})


# --- Ablauf --------------------------------------------------------------------------------------

## Die Runde, die aufsteht: {crew, count, foes: Array[Enemy]}
static func gather(party: Party, no_dwarves := false) -> Dictionary:
	var crews := CREWS.filter(func(crew: Dictionary) -> bool: return not no_dwarves or not DWARF in crew.who)
	var crew: Dictionary = crews.pick_random()
	var able := party.able_members()
	var count := clampi(able.size() + randi_range(-1, 2), 2, MOST_FOES)
	var foes: Array[Enemy] = []
	var level := level_of(able)
	for i in count:
		foes.append(foe(crew.who[i] if i < crew.who.size() else crew.who.pick_random(), level))
	return {"crew": crew, "count": count, "foes": foes}


static func level_of(heroes: Array[Hero]) -> int:
	if heroes.is_empty():
		return 1
	var sum := 0
	for hero in heroes:
		sum += hero.level
	return maxi(1, roundi(sum / float(heroes.size())))


## Ein Gast mit Fäusten; `level` = mittlere Stufe der Helden
static func foe(who: Array, level: int) -> Enemy:
	var result := Enemy.new()
	result.monster_id = 0
	result.display_name = I18n.t(who[0])
	var model := Hero.new()
	model.hero_class = who[1]
	model.gender = who[2]
	result.figure = model.class_figure()
	var heads := PortraitCatalog.heads(who[1], who[2])
	if not heads.is_empty():
		result.portrait = PortraitCatalog.texture(PortraitCatalog.nlt_source(heads.pick_random()))
	result.level = level
	@warning_ignore("integer_division")
	var half := level / 2
	for key in ["MU", "KL", "CH", "FF", "GE", "IN", "KK"]:
		result.attributes[key] = _dice(1, 6, 8 + (half if key in ["MU", "GE", "KK"] else 0))
	result.life = _dice(2, 6, 14 + 2 * level)
	result.astral = _dice(0, 0, 0)
	result.armour = _dice(0, 0, 1 if who[1] in [Hero.HeroClass.DWARF, Hero.HeroClass.WARRIOR] else 0)
	result.magic_resistance = _dice(0, 0, half)
	result.attack = clampi(8 + half + randi_range(-1, 1), 7, 16)
	result.parry = clampi(6 + half + randi_range(-1, 1), 5, 13)
	@warning_ignore("integer_division")
	result.damage_1 = _dice(1, 6, 1 + level / 4)
	result.damage_2 = _dice(0, 0, 0)
	result.movement_points = 8
	return result


static func _dice(count: int, sides: int, modifier: int) -> DiceRoll:
	var roll := DiceRoll.new()
	roll.count = count
	roll.sides = sides
	roll.modifier = modifier
	return roll


## Was die Meute will, wenn sich die Helden ergeben (Heller): 1W20 bis 3W20 D nach der Klasse der Taverne, bei erfahrenen Helden mehr
static func surrender_price(quality: int, level: int) -> int:
	var dice := 3 if quality < 6 else (2 if quality < 16 else 1)
	var ducats := 0
	for i in dice:
		ducats += randi_range(1, 20)
	return roundi(ducats * (100 + maxi(0, level - LEVEL_PRICE_FROM) * LEVEL_PRICE_PERCENT) / 100.0) * 100


## Der ganze Text vor dem Kampf
static func opening(crew: Dictionary, count: int, cause: Cause, hero: Hero) -> String:
	var number := I18n.t(NUMBERS[clampi(count, 0, NUMBERS.size() - 1)])
	var values := {"count": number, "Count": number.substr(0, 1).to_upper() + number.substr(1), "hero": hero.character_name}
	if cause == Cause.NONE:
		return I18n.t(crew.text).format(values)
	return I18n.t((CAUSES[cause] as Array).pick_random()).format(values) + "\n" + I18n.t(crew.rise).format(values)


## Die Rauferei: Einleitung, Kampf, Folgen. Läuft, nachdem die Gruppe das Gebäude verlassen hat (`TavernService._brawl`)
static func run(tavern: TavernData, cause: Cause, hero: Hero) -> void:
	var party := GameState.active()
	var able := party.able_members()
	if able.is_empty():
		return
	var level := level_of(able)
	var group := gather(party, tavern.index == TavernDSA2.NO_DWARVES)
	await Ui.message(opening(group.crew, group.count, cause, hero if hero != null else able.pick_random()))
	await Ui.message(I18n.t(TEXT_WEAPONS))
	var brawl := Brawl.new()
	brawl.foes = group.foes
	brawl.price = surrender_price(tavern.quality, level)
	var scene := TownFight.scene(BOARD, [{"monster": PLACEHOLDER, "count": group.count}])
	if scene == null:
		return
	World.timers.start_timer(StringName(TIMER_BAN % tavern.index), Clock.ticks(Clock.DAY_SECONDS))
	World.timers.start_timer(TIMER_QUIET, Clock.ticks(Clock.DAY_SECONDS))
	var heroes := GameState.active_heroes()
	brawl.take_weapons(heroes)
	Brawl.running = brawl
	var result := await SceneRouter.fight(DynamicFight.NUMBER, {"scene": scene, "brawl": brawl, "saveable": false})
	Brawl.running = null
	brawl.return_weapons()
	await _aftermath(result, brawl, group.count, level, able)


static func _aftermath(result: int, brawl: Brawl, count: int, level: int, able: Array[Hero]) -> void:
	var trade := GameState.rules.trade
	var party := GameState.active()
	for hero in able:   # niemand bleibt liegen
		var missing := ConditionsDSA2.wake_life(hero) - hero.life
		if hero.unconscious and missing > 0:
			GameState.rules.conditions.heal(hero, missing)
	if brawl.surrendered:
		await Ui.message(I18n.t(TEXT_SURRENDERED) % Brawl.money_text(brawl.price))
		return
	match result:
		FightScreen.Result.VICTORY:
			var money := (count + randi_range(1, 6)) * 100
			trade.receive(party, money)
			await Ui.message(I18n.t(TEXT_WON.pick_random()) % Brawl.money_text(money))
			var share := 5 + 2 * level
			for hero in able:
				hero.adventure_points += share
			await Ui.message(I18n.t(TEXT_AP) % share)
		FightScreen.Result.FLED:
			await Ui.message(I18n.t(TEXT_FLED))
		FightScreen.Result.DEFEAT:
			var lost := mini(brawl.price, party.money_heller)
			trade.pay(party, lost)
			await Ui.message(I18n.t(TEXT_LOST.pick_random()) % Brawl.money_text(lost) if lost > 0 else I18n.t(TEXT_LOST_POOR))
