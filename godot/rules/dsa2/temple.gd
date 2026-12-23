class_name TempleDSA2
extends TempleRules
## Tempel nach DSA2 (`docs/regeln/GEBAEUDE.md` 2): Opfer (Tempelmenü) und Wunder
##.
## - Opfer: bis zu 9999 Silberstücke auf einmal aufs Spendenkonto des Gottes
##   (`WorldState.god_favour`).
## - Jede Bitte kostet ab 10 Silber Spenden 10 Silber. Erhört wird sie bei W100 ≤ Basis + Gunst ·
##   (Spenden / 100), gerechnet mit dem Stand vor dem Abzug. Ein zweiter Wurf W(Basis) wählt das
##   Wunder; ist er gleich der Basis, lebt stattdessen ein toter Held wieder auf.
## - Viele Wunder haben eine Sperre (Zeitgeber 10–25 des Originals): Solange sie läuft, geschieht
##   nichts, und der Geweihte meldet „nicht erhört“.
## - Betroffen sind die Gruppe und ein mitreisender Gast (im Original die sieben Heldenplätze); die
##   Gruppenwirkungen überspringen Tote.
##
## Die Zeitgeber ohne Sperre (Wasser finden, Schutz zu Wasser, Jagdglück, Nachtschutz, Schutz vor
## Untoten) werten Reise, Lager und Kampf aus, sobald es sie gibt (G5, G11).

const MIRACLE := "MIRACLE"
const GLOBL_POINT := 28
const GLOBL_POINTS := 29
## Grundchance und Gunst je Gott, Index = Gott 1–14
const BASE: Array[int] = [0, 9, 9, 10, 17, 6, 10, 10, 18, 10, 19, 8, 15, 0, 10]
const FAVOUR: Array[int] = [0, 2, 15, 10, 20, 5, 10, 1, 15, 3, 15, 5, 10, 0, 1]
## So viel kostet jede Bitte ab so viel Spenden (Silber); so viel darf man auf einmal opfern
const PRAYER_COST := 10
const MAX_DONATION := 9999
## Phex erhört nur, wenn nach dem Abzug mehr gespendet ist
const PHEX_MIN_FAVOUR := 500
## Götter (`GameState.god_name`)
enum God { PRAIOS = 1, RONDRA, EFFERD, TRAVIA, BORON, HESINDE, FIRUN, TSA, PHEX, PERAINE, INGERIMM,
	RAHJA, SWAFNIR, IFIRN }
## Dauern in Sekunden
const SIX_HOURS := 6 * Clock.HOUR_SECONDS
const ONE_DAY := Clock.DAY_SECONDS
const THREE_DAYS := 3 * Clock.DAY_SECONDS
const FOUR_DAYS := 4 * Clock.DAY_SECONDS
const SEVEN_DAYS := 7 * Clock.DAY_SECONDS
## Zeitgeber ohne Sperre (Plätze 1–5)
const WATER_FINDING := &"water_finding"
const WATER_PROTECTION := &"water_protection"
const HUNTING_LUCK := &"hunting_luck"
const NIGHT_PROTECTION := &"night_protection"
const UNDEAD_PROTECTION := &"undead_protection"
## Sperren der Wunder (Plätze 10–25, in dieser Reihenfolge)
const LOCK_PRAIOS_COURAGE := &"miracle_praios_courage"
const LOCK_PRAIOS_RESISTANCE := &"miracle_praios_resistance"
const LOCK_RONDRA_SWORDS := &"miracle_rondra_swords"
const LOCK_RONDRA_WEAPON := &"miracle_rondra_weapon"
const LOCK_EFFERD_SWIMMING := &"miracle_efferd_swimming"
const LOCK_BORON_FEAR := &"miracle_boron_fear"
const LOCK_HESINDE_ANALYSIS := &"miracle_hesinde_analysis"
const LOCK_HESINDE_RESISTANCE := &"miracle_hesinde_resistance"
## A88 modern (Forum E-12): Hesindes Wunder 8 (Erfahrung, Sperre) und 9 (Astralkraft, nur einmal im Spiel)
const LOCK_HESINDE_INSIGHT := &"miracle_hesinde_insight"
const HESINDE_ASTRAL := &"miracle_hesinde_astral"
## Wunder 8: jeder lebende Held W20 AP; Wunder 9: jeder lebende Zauberkundige AE-Maximum +W6
const HESINDE_INSIGHT_AP := 20
const HESINDE_ASTRAL_DIE := 6
const LOCK_FIRUN_SATIATION := &"miracle_firun_satiation"
const LOCK_PHEX_THIEVES := &"miracle_phex_thieves"
const LOCK_PHEX_TRADER := &"miracle_phex_trader"
const LOCK_PHEX_FINGERS := &"miracle_phex_fingers"
const LOCK_INGERIMM_WEAPON := &"miracle_ingerimm_weapon"
const LOCK_RAHJA_DANCE := &"miracle_rahja_dance"
const LOCK_RAHJA_CHARISMA := &"miracle_rahja_charisma"
const LOCK_RAHJA_PERMANENT := &"miracle_rahja_permanent"
## Talente (Nummern wie im Original) und Zauber der Wunder
const TALENT_SWORDS := 3
const TALENT_SWIMMING := 14
const TALENT_DANCING := 16
const TALENT_SEDUCTION := 20
const TALENT_HAGGLING := 21
const TALENT_LOCKS := 48
const TALENT_PICKPOCKET := 49
const SPELL_ANALYSIS := 39
## Waffenwunder: die erste heile, nicht magische Waffe wird magisch bzw. die erste
## zerbrochene wieder heil
enum WeaponMiracle { MAGIC, REPAIR }
## Bruchzähler, der nie bricht (Inventarplatz +6)
const UNBREAKABLE := -99
## Zuschläge der Waffenweihe (E-11): je TP, AT und PA gewürfelt
const CONSECRATION_MIN := 1
const CONSECRATION_MAX := 2
## Wiederbelebt mit so viel LE
const REVIVED_LIFE := 7
## Volle Heilung der Gruppe
const FULL_HEAL := 1000

var items: ItemsDSA2
var trade: TradeRules
## Was der Geweihte sagt (Puffer des Originals, vorbelegt mit „nicht erhört“)
var _answer := ""


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules, ruleset_items: ItemsDSA2,
		ruleset_trade: TradeRules) -> void:
	super(ruleset_dice, ruleset_conditions)
	items = ruleset_items
	trade = ruleset_trade


# --- Opfer ---------------------------------------------------------------------------------------

## Die Kasse in Silber, höchstens 9999
func max_donation(party: Party) -> int:
	@warning_ignore("integer_division")
	return mini(party.money_heller / 10, MAX_DONATION)


## A97 (T-36, Nutzerentscheidung 22.12.2026): Götter/Kulte vor dem Opfer – einmal am Tag je Gott. Gelungen erhört der Gott
## Bitten bis zum nächsten Tag mit 5 % höherer Chance. Der Merker nennt den Gott, negativ nach einer misslungenen Probe
const INSIGHT_FLAG := &"temple_insight_god"
const INSIGHT_TIMER := &"temple_insight"
const INSIGHT_BONUS := 5
const INSIGHT_SKILL := "Goetter/Kulte"


## Der beste Held in Götter/Kulte opfert mit Verstand; liefert ihn, wenn die Probe gerade gelungen ist, sonst null
func offering_insight(party: Party, god: int) -> Hero:
	if Settings.rules.no_extra_probes or (World.timers.is_running(INSIGHT_TIMER) and absi(GameState.world.flag(INSIGHT_FLAG)) == god):
		return null
	var best: Hero = null
	for hero in _heroes(party):
		if hero.can_act() and (best == null or hero.skill(INSIGHT_SKILL) > best.skill(INSIGHT_SKILL)):
			best = hero
	if best == null:
		return null
	var checks := GameState.rules.checks
	var known := checks.succeeded(checks.skill(best, INSIGHT_SKILL, 0))
	GameState.world.set_flag(INSIGHT_FLAG, god if known else -god)
	World.timers.start_timer(INSIGHT_TIMER, Clock.ticks(ONE_DAY))
	return best if known else null


func donate(party: Party, god: int, silver: int) -> void:
	silver = mini(silver, max_donation(party))
	if silver <= 0:
		return
	GameState.world.change_favour(god, silver)
	trade.pay(party, silver * 10)


# --- Wunder --------------------------------------------------------------------------------------

func pray(party: Party, god: int) -> String:
	var world := GameState.world
	var favour: int = world.god_favour[god] if god >= 1 and god < world.god_favour.size() else 0
	if favour >= PRAYER_COST:
		world.change_favour(god, -PRAYER_COST)
	_answer = _text(0)
	var known := god >= 1 and god < BASE.size()
	@warning_ignore("integer_division")
	var limit: int = BASE[god] + FAVOUR[god] * (favour / 100) if known else 0
	if known and not Settings.rules.no_extra_probes and World.timers.is_running(INSIGHT_TIMER) and world.flag(INSIGHT_FLAG) == god:
		limit += INSIGHT_BONUS
	if not known or dice.about(I18n.t("%s erhört das Gebet") % GameState.god_name(god), limit).roll(100) > limit:
		return _answer
	var roll := dice.about(I18n.t("Welches Wunder %s wirkt") % GameState.god_name(god)).roll(BASE[god])
	if roll == BASE[god]:
		_revive(party, 35)
		return _answer
	var heroes := _heroes(party)
	match god:
		God.PRAIOS:
			_praios(heroes, roll)
		God.RONDRA:
			_rondra(heroes, roll)
		God.EFFERD:
			_efferd(heroes, roll)
		God.TRAVIA:
			_travia(heroes, roll)
		God.BORON:
			_boron(heroes, roll)
		God.HESINDE:
			_hesinde(heroes, roll)
		God.FIRUN, God.IFIRN:
			_firun(heroes, roll)
		God.TSA:
			_tsa(heroes, roll)
		God.PHEX:
			if world.god_favour[god] > PHEX_MIN_FAVOUR:
				_phex(heroes, roll)
		God.PERAINE:
			_peraine(heroes, roll)
		God.INGERIMM:
			_ingerimm(heroes, roll)
		God.RAHJA:
			_rahja(heroes, roll)
	return _answer


## Praios: nur ohne Zauberkundige in der Gruppe (auch Tote)
func _praios(heroes: Array[Hero], roll: int) -> void:
	if heroes.any(func(hero: Hero) -> bool: return hero.is_spellcaster()):
		return
	if roll <= 5:
		if _lock(LOCK_PRAIOS_COURAGE, ONE_DAY):
			_group_effect(heroes, TimedEffect.Kind.ATTRIBUTE, "MU", 1, ONE_DAY)
			_answer = _text(1)
	elif roll <= 7:
		if not World.timers.is_running(LOCK_PRAIOS_RESISTANCE):
			var hero := _random_living(heroes)
			if hero != null:
				_effect(hero, TimedEffect.Kind.MAGIC_RESISTANCE, "", 1, THREE_DAYS)
				_answer = _text(2) % hero.character_name
				_lock(LOCK_PRAIOS_RESISTANCE, THREE_DAYS)
	elif roll <= 8:
		_uncurse(heroes, 3)


func _rondra(heroes: Array[Hero], roll: int) -> void:
	if roll <= 5:
		if _lock(LOCK_RONDRA_SWORDS, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_SWORDS), 1, THREE_DAYS)
			_group_effect(heroes, TimedEffect.Kind.ATTACK, Hero.WEAPON_TYPE_NAMES[Hero.WeaponType.SWORDS], 1,
				THREE_DAYS)
			_answer = _text(4)
	elif roll <= 7:
		if not World.timers.is_running(TimerSystem.NO_MAGIC):
			World.timers.start_timer(TimerSystem.NO_MAGIC, Clock.ticks(SIX_HOURS))
			_answer = _text(5)
	elif roll <= 8:
		if _lock(LOCK_RONDRA_WEAPON, ONE_DAY):
			_weapon(heroes, 6, WeaponMiracle.MAGIC)


func _efferd(heroes: Array[Hero], roll: int) -> void:
	if roll <= 5:
		World.timers.start_timer(WATER_FINDING, Clock.ticks(THREE_DAYS))
		_answer = _text(7)
	elif roll <= 8:
		World.timers.start_timer(WATER_PROTECTION, Clock.ticks(THREE_DAYS))
		_answer = _text(8)
	elif roll <= 9:
		if _lock(LOCK_EFFERD_SWIMMING, FOUR_DAYS):
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_SWIMMING), 2, FOUR_DAYS)
			_answer = _text(9)


func _travia(heroes: Array[Hero], roll: int) -> void:
	if roll <= 10:
		for hero in heroes:   # Hunger und Durst aller auf 0, auch Tote
			hero.hunger = 0
			hero.thirst = 0
		_answer = _text(10)
	elif roll <= 15:
		_heal_most_wounded(heroes, dice.about(I18n.t("Wunder: geheilte LE")).sum(1, 6, 2), 11)
	elif roll <= 16:
		World.timers.start_timer(NIGHT_PROTECTION, Clock.ticks(SEVEN_DAYS))
		_answer = _text(12)


func _boron(heroes: Array[Hero], roll: int) -> void:
	if roll <= 3:
		if not World.timers.is_running(UNDEAD_PROTECTION):
			World.timers.start_timer(UNDEAD_PROTECTION, Clock.ticks(THREE_DAYS))
			_answer = _text(13)
	elif roll <= 4:
		_revive_from(heroes, 14)
	elif roll <= 5:
		if _lock(LOCK_BORON_FEAR, FOUR_DAYS):
			_group_effect(heroes, TimedEffect.Kind.ATTRIBUTE, "TA", -1, FOUR_DAYS)
			_answer = _text(15)


func _hesinde(heroes: Array[Hero], roll: int) -> void:
	if roll <= 3:
		if _lock(LOCK_HESINDE_ANALYSIS, FOUR_DAYS):
			_group_effect(heroes, TimedEffect.Kind.SPELL, Database.spell_by_number(SPELL_ANALYSIS).spell_name, 1,
				FOUR_DAYS)
			_answer = _text(16)
	elif roll <= 6:
		_uncurse(heroes, 17)
	elif roll <= 7:
		if _lock(LOCK_HESINDE_RESISTANCE, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.MAGIC_RESISTANCE, "", 5, THREE_DAYS)
			_answer = _text(18)
	elif Settings.rules.hesinde_miracles_original:
		return
	elif roll <= 8:
		if _lock(LOCK_HESINDE_INSIGHT, SEVEN_DAYS):
			for hero in heroes:
				if not hero.dead:
					hero.adventure_points += dice.about(I18n.t("%s: AP durch Hesinde") % hero.character_name).roll(HESINDE_INSIGHT_AP)
			_answer = I18n.t("Ein Hauch von Hesindes Weisheit streift Euch. Ihr versteht manches, was Ihr erlebt habt, plötzlich viel besser.")
	elif roll <= 9:
		var casters := heroes.filter(func(hero: Hero) -> bool: return not hero.dead and hero.is_spellcaster())
		if not casters.is_empty() and not GameState.world.granted_miracles.get(HESINDE_ASTRAL, false):
			GameState.world.granted_miracles[HESINDE_ASTRAL] = true
			for hero: Hero in casters:
				var gain := dice.about(I18n.t("%s: AE durch Hesinde") % hero.character_name).roll(HESINDE_ASTRAL_DIE)
				hero.max_astral += gain
				hero.astral_energy += gain
			_answer = I18n.t("Hesinde schenkt den Zauberkundigen unter Euch einen Funken ihrer Weisheit. Ihre Astralkraft wächst.")


## Firun und Ifirn
func _firun(heroes: Array[Hero], roll: int) -> void:
	if roll <= 3:
		World.timers.start_timer(HUNTING_LUCK, Clock.ticks(THREE_DAYS))
		_answer = _text(19)
	elif roll <= 6:
		World.timers.start_timer(HUNTING_LUCK, Clock.ticks(SEVEN_DAYS))
		_answer = _text(19)
	elif roll <= 7:
		if not World.timers.is_running(LOCK_FIRUN_SATIATION):
			var hero := _random_living(heroes)
			if hero != null:
				_effect(hero, TimedEffect.Kind.SATIATION, "", 1, SEVEN_DAYS)
				hero.hunger = 0
				hero.thirst = 0
				_answer = _text(20) % hero.character_name
				_lock(LOCK_FIRUN_SATIATION, SEVEN_DAYS)


func _tsa(heroes: Array[Hero], roll: int) -> void:
	if roll <= 10:
		_heal_most_wounded(heroes, dice.about(I18n.t("Wunder: geheilte LE")).sum(2, 6), 21)
	elif roll <= 15:
		for hero in heroes:
			conditions.heal(hero, FULL_HEAL)
		_answer = _text(22)
	elif roll <= 18:
		_revive_from(heroes, 23)


func _phex(heroes: Array[Hero], roll: int) -> void:
	if roll <= 5:
		if _lock(LOCK_PHEX_THIEVES, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_PICKPOCKET), 1, THREE_DAYS)
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_LOCKS), 1, THREE_DAYS)
			_answer = _text(24)
	elif roll <= 8:
		if _lock(LOCK_PHEX_TRADER, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_HAGGLING), 1, THREE_DAYS)
			_answer = _text(25)
	elif roll <= 9:
		if _lock(LOCK_PHEX_FINGERS, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.ATTRIBUTE, "FF", 1, THREE_DAYS)
			_answer = _text(26)


func _peraine(heroes: Array[Hero], roll: int) -> void:
	if roll <= 10:
		_heal_most_wounded(heroes, dice.about(I18n.t("Wunder: geheilte LE")).sum(1, 6), 27)
	elif roll <= 16:
		_heal_most_wounded(heroes, dice.about(I18n.t("Wunder: geheilte LE")).sum(2, 6), 27)
	elif roll <= 18:
		# erster Held mit einer Krankheit; geheilt wird sie über `heal_disease`
		for hero in heroes:
			if hero.active_disease() != 0:
				conditions.heal_disease(hero)
				_answer = _text(28) % hero.character_name
				return


## Ingerimm. A20: Im Original sind die beiden Einzelwunder vertauscht – „repariert“ macht die Waffe
## magisch, „zur magischen Waffe umgearbeitet“ repariert sie.
func _ingerimm(heroes: Array[Hero], roll: int) -> void:
	var swapped := Settings.rules.ingerimm_weapon_swap
	if roll <= 5:
		_improve_weapons(heroes)
		_answer = _text(29)
	elif roll <= 6:
		if _lock(LOCK_INGERIMM_WEAPON, ONE_DAY):
			_weapon(heroes, 30, WeaponMiracle.MAGIC if swapped else WeaponMiracle.REPAIR)
	elif roll <= 7:
		_weapon(heroes, 31, WeaponMiracle.REPAIR if swapped else WeaponMiracle.MAGIC)


func _rahja(heroes: Array[Hero], roll: int) -> void:
	if roll <= 8:
		if _lock(LOCK_RAHJA_DANCE, SEVEN_DAYS):
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_SEDUCTION), 2, SEVEN_DAYS)
			_group_effect(heroes, TimedEffect.Kind.TALENT, _talent(TALENT_DANCING), 2, SEVEN_DAYS)
			_answer = _text(32)
	elif roll <= 13:
		if _lock(LOCK_RAHJA_CHARISMA, THREE_DAYS):
			_group_effect(heroes, TimedEffect.Kind.ATTRIBUTE, "CH", 1, THREE_DAYS)
			_answer = _text(33)
	elif roll <= 14:
		if _lock(LOCK_RAHJA_PERMANENT, SEVEN_DAYS):
			# Talent steigern, auf den Talentwert selbst, ohne Tote
			for key in [_talent(TALENT_SEDUCTION), _talent(TALENT_DANCING)]:
				for hero in heroes:
					if not hero.dead:
						hero.skills[key] = hero.skills.get(key, 0) + 1
			_answer = _text(34)


# --- Hilfen --------------------------------------------------------------------------------------

## Die Gruppe und ein mitreisender Gast
func _heroes(party: Party) -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in party.members:
		if hero != null:
			result.append(hero)
	if GameState.guest != null and party == GameState.active():
		result.append(GameState.guest)
	return result


## Sperre `name`: läuft sie noch, false; sonst für `seconds` setzen und true. Die Wunder setzen sie
## vor ihrer Wirkung, sie greift erst bei der nächsten Bitte.
func _lock(name: StringName, seconds: int) -> bool:
	if World.timers.is_running(name):
		return false
	World.timers.start_timer(name, Clock.ticks(seconds))
	return true


## Zeitwirkung für jeden lebenden Helden
func _group_effect(heroes: Array[Hero], kind: TimedEffect.Kind, key: String, value: int, seconds: int) -> void:
	for hero in heroes:
		if not hero.dead:
			_effect(hero, kind, key, value, seconds)


## Die Meldungen der Eigenschaftsänderung zeigt das Original hier nicht, nur den Spruch des Geweihten
func _effect(hero: Hero, kind: TimedEffect.Kind, key: String, value: int, seconds: int) -> void:
	var messages: Array[String] = []
	conditions.add_effect(hero, kind, key, value, seconds, messages)


func _talent(engine_index: int) -> String:
	return Database.talent_by_index(engine_index).talent_name


## Ein zufälliger lebender Held
func _random_living(heroes: Array[Hero]) -> Hero:
	var living := heroes.filter(func(hero: Hero) -> bool: return not hero.dead)
	return dice.about(I18n.t("Wunder: gewählter Held")).pick(living) if not living.is_empty() else null


## Heilung für den Helden, dem am meisten LE fehlen (bei Gleichstand der erste); fehlt
## keinem etwas, bleibt es bei „nicht erhört“
func _heal_most_wounded(heroes: Array[Hero], amount: int, text: int) -> void:
	var target: Hero = null
	var most := 0
	for hero in heroes:
		if not hero.dead and hero.missing_life() > most:
			target = hero
			most = hero.missing_life()
	if target == null:
		return
	amount = mini(amount, most)
	conditions.heal(target, amount)
	_answer = _text(text) % [target.character_name, amount,
		NltTexts.text("GLOBLTXT", GLOBL_POINTS if amount > 1 else GLOBL_POINT)]


## Wiederbelebung des ersten toten Helden: 7 LE
func _revive(party: Party, text: int) -> void:
	_revive_from(_heroes(party), text)


func _revive_from(heroes: Array[Hero], text: int) -> void:
	for hero in heroes:
		if hero.dead:
			hero.dead = false
			conditions.heal(hero, REVIVED_LIFE)
			GameState.hero_state_changed.emit(hero)
			_answer = _text(text) % hero.character_name
			return


## Fluch des ersten verfluchten Helden aufheben. Der Spruch kommt auch dann, wenn
## der Held nicht in der aktiven Gruppe steht und deshalb verflucht bleibt.
func _uncurse(heroes: Array[Hero], text: int) -> void:
	for hero in heroes:
		if hero.cursed:
			if hero == GameState.guest or GameState.active().members.has(hero):
				hero.cursed = false
			_answer = _text(text) % hero.character_name
			return


## Waffenwunder an der ersten passenden Waffe des ersten lebenden Helden; Text:
## Waffe, Held
func _weapon(heroes: Array[Hero], text: int, miracle: WeaponMiracle) -> void:
	for hero in heroes:
		if hero.dead:
			continue
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var weapon := hero.item_at(slot_name) as Weapon
			if weapon == null:
				continue
			if miracle == WeaponMiracle.MAGIC and not weapon.broken and not weapon.magic:
				consecrate(items.own(hero, slot_name) as Weapon)
			elif miracle == WeaponMiracle.REPAIR and weapon.broken:
				(items.own(hero, slot_name) as Weapon).broken = false
			else:
				continue
			_answer = _text(text) % [weapon.item_name, hero.character_name]
			return


## Weihe einer Waffe zur magischen Waffe (Rondra, Ingerimm). Ergänzung ohne Schalter (Nutzerwunsch 12.12.2026,
## Forum E-11): Im Original wird die Waffe nur „magisch“ (trifft Wesen, die gegen gewöhnliche Waffen gefeit sind).
## Jetzt zusätzlich je gewürfelt TP +1 bis +2, AT +1 bis +2 und PA +1 bis +2, und sie ist unzerbrechlich. Was sie
## kann, weiß die Gruppe (der Priester sagt es ja), also gilt ihre Wirkung als erkannt (A87).
func consecrate(weapon: Weapon) -> void:
	weapon.magic = true
	weapon.magic_known = true
	weapon.effect_known = true
	weapon.damage_bonus += dice.about(I18n.t("Waffenweihe: TP")).between(CONSECRATION_MIN, CONSECRATION_MAX)
	weapon.attack_mod += dice.about(I18n.t("Waffenweihe: AT")).between(CONSECRATION_MIN, CONSECRATION_MAX)
	weapon.parry_mod += dice.about(I18n.t("Waffenweihe: PA")).between(CONSECRATION_MIN, CONSECRATION_MAX)
	weapon.break_counter = UNBREAKABLE


## Ingerimm: der Bruchzähler jeder Waffe jedes lebenden Helden sinkt um 2, nicht unter 0
func _improve_weapons(heroes: Array[Hero]) -> void:
	for hero in heroes:
		if hero.dead:
			continue
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var weapon := hero.item_at(slot_name) as Weapon
			if weapon == null or weapon.break_counter == UNBREAKABLE or weapon.break_counter <= 0:
				continue
			(items.own(hero, slot_name) as Weapon).break_counter = maxi(0, weapon.break_counter - 2)


func _text(index: int) -> String:
	return NltTexts.text(MIRACLE, index)


## Travia-Schutz, Efferds Wasserfinden, Firuns Jagdglück
func camp_blessings() -> Dictionary:
	return {"Travia-Schutz": World.timers.is_running(NIGHT_PROTECTION), "Efferd": World.timers.is_running(WATER_FINDING),
		"Firun": World.timers.is_running(HUNTING_LUCK)}
