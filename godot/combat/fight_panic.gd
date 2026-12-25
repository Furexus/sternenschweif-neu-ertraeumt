class_name FightPanic
extends RefCounted
## Panik (A131, Nutzerwunsch 25.12.2026): Hat ein Held kaum noch Lebensenergie, legt er zu Beginn seiner Phase eine Probe auf
## Selbstbeherrschung ab. Misslingt sie, flieht er und gehorcht nicht mehr – der Computer führt ihn zum Brettrand
## (`FightAI._flee`), gleich ob der Spieler oder der Computerkampf die übrigen Helden führt. Gewürfelt wird einmal und erst wieder,
## wenn er noch mehr LE verliert. Heilt ihn jemand, fasst er sich wieder.
##
## Nicht in Raufereien, Zweikämpfen, Sonderkämpfen und Kämpfen, aus denen man nicht fliehen kann; Begleiter haben eigene Regeln
## (`FightAI._npc_rules`).

const SELF_CONTROL := "Selbstbeherrschung"  # NO_TRANSLATE (Schlüssel des Talents)
const PANICKED := &"panicked"
## „Kaum noch LE“: ein Viertel des Maximums, aber mindestens so viele und höchstens so viele
const LEAST := 5
const MOST := 10
const TEXT_PANICS := "%s verliert die Nerven und flieht!"
const TEXT_CALMS := "%s fasst wieder Mut."


static func is_desperate(hero: Hero) -> bool:
	@warning_ignore("integer_division")
	return hero.life <= clampi(hero.max_life / 4, LEAST, MOST)


## Zu Beginn der Phase eines Helden (`FightScreen._hero_phase`)
static func check(screen: FightScreen, slot: FightHeroSlot) -> void:
	if slot.has_status(PANICKED):
		if not is_desperate(slot.hero) and slot.has_status(&"fleeing"):
			slot.remove_status(&"fleeing")
			_tell(screen, slot, TEXT_CALMS)
		if not slot.has_status(&"fleeing"):
			slot.remove_status(PANICKED)
	if not is_desperate(slot.hero):
		slot.panic_life = -1
		return
	if not _applies(screen, slot) or slot.panic_life >= 0 and slot.hero.life >= slot.panic_life:
		return
	slot.panic_life = slot.hero.life
	screen.get_node("%ActionMenu").hide()
	screen._show_actor(slot)
	var talent := Database.talent(SELF_CONTROL)
	var calm := await screen.magic.roll_trio(slot, NltTexts.skill_name(talent.engine_index), talent.trio, -slot.hero.skill(SELF_CONTROL))
	screen._close_windows()
	if calm:
		return
	slot.add_status(&"fleeing")
	slot.add_status(PANICKED)
	_tell(screen, slot, TEXT_PANICS)
	await screen.notice_read(2.0)


static func _applies(screen: FightScreen, slot: FightHeroSlot) -> bool:
	return not Settings.rules.no_panic and slot.is_capable() and slot.hero.npc_id == 0 and screen.can_flee and screen.brawl == null \
			and screen.round_number != FightScreen.AMBUSH_ROUND and screen.fight_kind != FightScene.Kind.DUEL \
			and screen.battlefield.special == FightScene.Special.NONE \
			and not [&"fleeing", &"bewitched", &"pacified", &"banned", CombatMagicDSA2.KNOTTED].any(func(status: StringName) -> bool: return slot.has_status(status)) \
			and screen._enemies_on_board().any(func(enemy: FightEnemy) -> bool: return not enemy.fights_for_heroes() and enemy.is_capable())


static func _tell(screen: FightScreen, slot: FightHeroSlot, text: String) -> void:
	screen._notice(I18n.t(text) % slot.display_name(), 2.0)
