@tool
class_name FightHeroSlot
extends FightFigure
## Startplatz eines Helden (FIGHT.LST). Die Helden der Gruppe stehen der Reihe nach auf den
## Plätzen 1–6; ein NPC-Begleiter nimmt immer Platz 7 (docs/regeln/KAMPF.md 8.4).
## Ohne Held zeigt der Platz im Editor eine Platzhalterfigur.

const PLACEHOLDER := "res://assets/nlt/fight/iso_chars/m_warrior/m_warrior.tres"

@export_range(1, 7) var slot := 1

## Gegenstandsnummern für die Munition (KAMPF.md 12.4): Pfeil, Bolzen; Armbrüste schießen Bolzen
const ARROW := 10
const BOLT := 13
const CROSSBOWS: Array[int] = [12, 257]
const RIGHT_HAND := "03_HandRSlot"
## Versteinerung (Merker am Helden, `Character.petrified`)
const PETRIFIED := &"petrified"
const LEFT_HAND := "11_HandLSlot"
const ATTACK_STYLE_BONUS := 2
## Ecliptifactus nach Regelwerk: Verlust, wenn der Schatten fällt
const SHADOW_PERMANENT_AE := 2
const SHADOW_LOST_DAYS := 49

## Der Held auf diesem Platz; setzt der Kampfbildschirm beim Aufbau
var hero: Hero:
	set(value):
		hero = value
		update_figure()
## Computerkampf: die KI führt den Helden; `auto_magic` erlaubt ihr
## zu zaubern
var auto_fight := false
var auto_magic := false
## … und bei schweren Wunden Heilmittel zu benutzen (`FightTactics.drink`)
var auto_remedies := false
## Letzte Handlung mit Ziel und Spruch, für „Alte Optionen“ und Sichern; zu Beginn
## des Kampfes Abwarten
enum Action { WAIT, GUARD, MOVE, MELEE, RANGED, SPELL, ITEM }
var last_action := Action.WAIT
var last_target: FightFigure
var last_spell: Spell
## Zuschlag der Attackeart beim letzten Angriff: AT +, PA − (KAMPF.md 11.1)
var attack_mode := 0
## Ecliptifactus (DSA2): Zähler, sinkt zu Beginn jeder Phase; solange er läuft, zählt
## der Waffenschaden doppelt (Zustand `ecliptifactus`)
var eclipse_left := 0
## Ecliptifactus nach Regelwerk: der kämpfende Schatten und die Treffer, die der Held während der
## Konzentration (Zustand `concentrating`) eingesteckt hat
var shadow: FightEnemy
var concentration_hits := 0
## Kampfrunden, für die der Schatten bestellt ist
var shadow_rounds := 0
## LE bei der letzten Probe auf Selbstbeherrschung (`FightPanic`), −1 = noch keine
var panic_life := -1


## Waffe in der rechten Hand, wenn sie eine heile Nahkampfwaffe ist (Kategorie 0–3); sonst
## waffenlos (Vermutung: eine zerbrochene Waffe zählt wie keine)
func weapon() -> Weapon:
	return hero.ready_weapon()


## Bruchprobe nach gleichen AT- und PA-Würfen (`w12`: der Wurf) und Waffenbruch beim Patzer: Regel
## `CombatRules.weapon_break_check`/`break_weapon` (G18.6, Scheibe 5). Liefert true, wenn die Waffe bricht.
func weapon_break_check(w12: int) -> bool:
	return GameState.rules.combat.weapon_break_check(self, w12)


func break_weapon() -> bool:
	return GameState.rules.combat.break_weapon(self)


## Die Waffe in der rechten Hand zerbricht, gleich welcher Art (Eisenrost); unzerbrechliche (−99)
## bleiben heil. Liefert true, wenn sie bricht.
func break_right_hand() -> bool:
	var w := hero.body.get(RIGHT_HAND) as Weapon
	if w == null or w.break_counter == -99:
		return false
	if not w.resource_path.is_empty():
		w = w.duplicate()
		hero.set_slot(RIGHT_HAND, w, hero.count_at(RIGHT_HAND))
	w.broken = true
	return true


## Die Waffe in der rechten Hand als eigenes Exemplar des Helden: Aus Dateien geladene Gegenstände
## teilen sich alle Helden; vor einer Änderung (Bruchzähler, zerbrochen) bekommt der Held eine Kopie.
## Die Waffe der rechten Hand als eigene Kopie (Bruchzähler, Bruch gelten nur für dieses Stück)
func own_weapon() -> Weapon:
	var w := weapon()
	if w != null and not w.resource_path.is_empty():
		w = w.duplicate()
		hero.set_slot(RIGHT_HAND, w, hero.count_at(RIGHT_HAND))
	return w


func _skill() -> Hero.WeaponType:
	var w := weapon()
	return (w.weapon_skill as int) as Hero.WeaponType if w != null else Hero.WeaponType.UNARMED


func is_hero() -> bool:
	return true


func is_alive() -> bool:
	return hero != null and not hero.dead and hero.life > 0


## Wie `take_damage` (`ConditionRules.damage`): Versteinerte nehmen keinen Schaden, sonst tot bei LE 0
func alive_after(damage: int) -> bool:
	if damage <= 0 or not is_alive() or has_status(&"petrified"):
		return is_alive()
	return hero.life - damage > 0


func is_capable() -> bool:
	return super() and not hero.unconscious and not fled


## Der Spieler steuert den Helden: kein NPC, kein Computerkampf, nicht verhext (kämpft gegen die
## Gruppe) und nicht auf der Flucht; sonst führt ihn die KI
func is_controllable() -> bool:
	return is_capable() and hero.npc_id == 0 and not auto_fight and not has_status(&"bewitched") \
			and not has_status(&"fleeing")


## Zwerge sind kleiner (KAMPF.md 11.3: Zielgröße 2, sonst 3)
func target_size() -> int:
	return 2 if hero.hero_class == Hero.HeroClass.DWARF else 3


## Waffe in der rechten Hand, wenn sie eine Fernwaffe ist (KAMPF.md 12.1)
func ranged_weapon() -> Weapon:
	var item: Item = hero.body.get(RIGHT_HAND)
	return item if item is Weapon and item.is_ranged() else null


## Waffenwechsel der KI (die BP zieht der Aufrufer ab): Die
## erste Nahkampfwaffe im Rucksack (keine Speere, Schuss- oder Wurfwaffen, keine Munition) kommt
## in die rechte Hand. Sonst wandert die Waffe der rechten Hand in den ersten freien
## Rucksackplatz, ohne freien Platz in die linke Hand. Liefert true, wenn eine Nahkampfwaffe genommen
## wurde. Ob der Held die Waffe führen darf, prüft der Port noch nicht.
func switch_to_melee_weapon() -> bool:
	for slot_name in Hero.BACKPACK_SLOTS:
		var item: Item = hero.backpack.get(slot_name)
		if item is Weapon and not item.weapon_skill in [Weapon.WeaponSkill.NONE, Weapon.WeaponSkill.SPEARS,
				Weapon.WeaponSkill.FIREARMS, Weapon.WeaponSkill.THROWN]:
			_swap(RIGHT_HAND, slot_name)
			return true
	for slot_name in Hero.BACKPACK_SLOTS:
		if not hero.backpack.has(slot_name):
			_swap(RIGHT_HAND, slot_name)
			return false
	_swap(RIGHT_HAND, LEFT_HAND)
	return false


## Gegenstand `index` an seinen Platz `body_slot` am Körper holen (Tausch mit dem bisherigen
## Inhalt); false, wenn der Held ihn nicht hat
func take_into(index: int, body_slot: String) -> bool:
	for slot_name in hero.body:
		if hero.body[slot_name] != null and hero.body[slot_name].item_index == index:
			_swap(body_slot, slot_name)
			return true
	for slot_name in hero.backpack:
		if hero.backpack[slot_name] != null and hero.backpack[slot_name].item_index == index:
			_swap(body_slot, slot_name)
			return true
	return false


## Munition der Schusswaffe in der rechten Hand (Pfeil bzw. Bolzen), −1 ohne Schusswaffe
func ammo_index() -> int:
	var w := ranged_weapon()
	if w == null or w.weapon_category != 4:
		return -1
	return BOLT if w.item_index in CROSSBOWS else ARROW


## Rucksackplatz mit passender Munition ("" = keine; PT51)
func backpack_ammo_slot() -> String:
	var index := ammo_index()
	if index < 0:
		return ""
	for slot_name in Hero.BACKPACK_SLOTS:
		var item: Item = hero.backpack.get(slot_name)
		if item != null and item.item_index == index:
			return slot_name
	return ""


## Munition aus dem Rucksack in die linke Hand nehmen (Tausch mit dem bisherigen Inhalt, wie Anlegen im Inventar)
func reload_ammo() -> bool:
	var slot_name := backpack_ammo_slot()
	if slot_name.is_empty():
		return false
	_swap(LEFT_HAND, slot_name)
	return true


func has_item(index: int) -> bool:
	return not hero.slot_of(index).is_empty()


## Wirkt der Gegenstand (`Hero.has_effect_of`, A116)?
func has_effect_of(index: int) -> bool:
	return hero.has_effect_of(index)


## Eine Einheit des Gegenstands `index` entfernen (am Körper wird er abgelegt)
func remove_item(index: int) -> void:
	var slot_name := hero.slot_of(index)
	if slot_name.is_empty():
		return
	hero.remove_one(slot_name)


## Inhalte zweier Plätze tauschen (Körperplätze heißen wie in `Hero.body`, Rucksackplätze wie in
## `Hero.BACKPACK_SLOTS`), Stückzahlen eingeschlossen
func _swap(a: String, b: String) -> void:
	if a == b:
		return
	var item_a := hero.item_at(a)
	var count_a := hero.count_at(a)
	var item_b := hero.item_at(b)
	var count_b := hero.count_at(b)
	# erst beide Plätze leeren, damit Ausrüstung sauber ab- und wieder angelegt wird
	hero.set_slot(a, null)
	hero.set_slot(b, null)
	hero.set_slot(a, item_b, count_b)
	hero.set_slot(b, item_a, count_a)


## Gegenstand, der beim Treffen vergiftet sein kann (KAMPF.md 11.3): bei Schusswaffen die Munition
## in der linken Hand, sonst die Waffe in der rechten
func poisoned_item() -> Weapon:
	var w := ranged_weapon()
	var item: Item = hero.body.get(LEFT_HAND if w != null and w.weapon_category == 4 else RIGHT_HAND)
	var held_weapon := item as Weapon
	return held_weapon if held_weapon != null and held_weapon.poison_doses > 0 else null


## Munition vorhanden: Schusswaffen brauchen Pfeile bzw. Bolzen in der linken Hand, Wurfwaffen
## werfen sich selbst
func has_ammo() -> bool:
	var w := ranged_weapon()
	if w == null:
		return false
	if w.weapon_category != 4:
		return true
	var left: Item = hero.body.get(LEFT_HAND)
	return left != null and left.item_index == (BOLT if w.item_index in CROSSBOWS else ARROW)


## Ein Geschoss verbrauchen (auch bei einem Fehlschuss). Wurfwaffen verlassen die rechte Hand;
## liegt dieselbe Wurfwaffe in der linken Hand, rückt sie nach. Liefert die geworfene Waffe
## (für die Rückgabe nach dem Kampf), sonst null.
func consume_ammo() -> Item:
	var w := ranged_weapon()
	if w == null:
		return null
	var slot_name := LEFT_HAND if w.weapon_category == 4 else RIGHT_HAND
	var thrown: Item = null if w.weapon_category == 4 else w
	hero.remove_one(slot_name)
	var left := hero.item_at(LEFT_HAND)
	if thrown != null and hero.item_at(RIGHT_HAND) == null and left != null \
			and left.item_index == thrown.item_index:
		var left_count := hero.count_at(LEFT_HAND)
		hero.set_slot(LEFT_HAND, null)
		hero.set_slot(RIGHT_HAND, left, left_count)
	return thrown


## Fernkampf (Regel `CombatRules`, G18.6, Scheibe 5): Zielwert der Trefferprobe auf Entfernungsstufe `step` gegen
## Zielgröße `size`, Schadenszuschlag der Fernwaffe (−99 = zu weit), Ausweichen gegen Geschosse
func ranged_target(step: int, size: int) -> int:
	return GameState.rules.combat.ranged_target(self, step, size)


## Animation zum Schuss bzw. Wurf (KAMPFGRAFIK.md 3)
func ranged_animation() -> String:
	var w := ranged_weapon()
	return ["shoot", "throw", "throw_spear"][w.weapon_category - 4] if w != null else "attack"


func range_bonus(step: int) -> int:
	return GameState.rules.combat.range_bonus(self, step)


func dodge_value() -> int:
	return GameState.rules.combat.dodge_value(self)


func display_name() -> String:
	return hero.character_name


## AT des Waffentalents + Waffen-AT − BE/2, mindestens 0 (KAMPF.md 11.1, Attackeart normal)
func _base_attack() -> int:
	var w := weapon()
	@warning_ignore("integer_division")
	return maxi(0, hero.attack(_skill()) + (w.attack_mod if w else 0) + hero.druid_dagger_bonus() + attack_mode
			- hero.encumbrance / 2)


## PA des Waffentalents + Waffen-PA − Attackeart − BE/2, bei ungerader BE noch −1, mindestens 0
func _base_parry() -> int:
	var w := weapon()
	@warning_ignore("integer_division")
	return maxi(0, hero.parry(_skill()) + (w.parry_mod if w else 0) + hero.druid_dagger_bonus() - attack_mode
			- hero.encumbrance / 2 - hero.encumbrance % 2)


## Beim Wählen von „Angriff“ gilt die eingestellte Attackeart: Aggressiv +2, Vorsichtig −2
func apply_attack_style() -> void:
	match hero.attack_style:
		Hero.AttackStyle.AGGRESSIVE:
			attack_mode = ATTACK_STYLE_BONUS
		Hero.AttackStyle.CAUTIOUS:
			attack_mode = -ATTACK_STYLE_BONUS
		_:
			attack_mode = 0


## Rucksackplätze, die „Waffe wechseln“ anbietet: Waffen, dazu der erste leere Platz
## (die Hand freimachen), wenn die rechte Hand belegt ist. Nur Waffen, die der Held führen darf
## (`Hero.can_use_item`: Klassenverbot, Ausnahme Orkwaffen des NPC 1).
func weapon_choices() -> Array[String]:
	var out: Array[String] = []
	var offer_empty := hero.body.has(RIGHT_HAND)
	for slot_name in Hero.BACKPACK_SLOTS:
		var item: Item = hero.backpack.get(slot_name)
		if item is Weapon:
			if hero.can_use_item(item):
				out.append(slot_name)
		elif item == null and offer_empty:
			out.append(slot_name)
			offer_empty = false
	return out


## Waffe aus dem Rucksackplatz in die rechte Hand (Tausch)
func take_weapon(slot_name: String) -> void:
	_swap(RIGHT_HAND, slot_name)
	update_figure()


## Nach einem Treffer: Folgen für die Waffe (Kukris verliert sein Gift); verletzt die Waffe `target` überhaupt?
## Regel `CombatRules.after_weapon_damage`/`harmless_against` (G18.6, Scheibe 5)
func after_weapon_damage(target: FightFigure) -> void:
	GameState.rules.combat.after_weapon_damage(self, target)


func harmless_against(target: FightFigure) -> bool:
	return GameState.rules.combat.harmless_against(self, target)


func _base_armour() -> int:
	return hero.armour


func _base_magic_resistance() -> int:
	return hero.total_magic_resistance()


func _base_attribute(key: String) -> int:
	return hero.attribute(key)


func level() -> int:
	return hero.level


## Das rote Amulett (173) trägt nach seinem Analüs einen Feuerbann; mit A92 modern wirkt er, solange es dabei ist
const FIRE_WARD_AMULET := 173
## Ein außerhalb des Kampfs gesprochener Feuerbann (Zeitwirkung am Helden, `MagicDSA2`) wirkt auch hier. Die
## Versteinerung ist wie im Original ein Merker am Helden (`Character.petrified`, G20.1b): ein versteinerter
## Held ist es auch im Kampf
func has_status(status: StringName) -> bool:
	return super(status) or (status == &"fire_ward" and (hero.has_spell_state(TimedEffect.Kind.FIRE_WARD)
			or hero.has_promised_item(FIRE_WARD_AMULET))) or (status == PETRIFIED and hero.petrified)


## Versteinern (Paralü, Drache) bzw. Lösen schreibt durch auf den Helden: es bleibt nach dem Kampf (wie im Original, G20.1b)
func add_status(status: StringName, rounds := -1) -> void:
	super(status, rounds)
	if status == PETRIFIED:
		hero.petrified = true


func remove_status(status: StringName) -> void:
	super(status)
	if status == PETRIFIED:
		hero.petrified = false


func astral() -> int:
	return hero.astral_energy


func spend_astral(amount: int) -> void:
	hero.change_astral(-amount)


## Axxeleratus: zwei Phasen
func round_phases() -> int:
	return 2 if has_status(&"axxeleratus") else 1


## BP aus der Last (`Hero.movement_points`), Axxeleratus +4, höchstens 12 (KAMPF.md 9.1). Wer
## überladen ist (1 BP), bleibt es auch mit Axxeleratus.
func round_bp() -> int:
	if hero == null:
		return 0
	var haste := 4 if has_status(&"axxeleratus") and hero.movement_points > 1 else 0
	return mini(12, hero.movement_points + haste)


## Magiekundige (Klasse ≥ 7) zählen die Stufe doppelt
func threat() -> int:
	return level() * 10 * (2 if hero.is_spellcaster() else 1) + hero.life + astral()


func spell_value(spell: Spell) -> int:
	return hero.spells.get(spell.spell_name, -99)


## Schaden nach dem Regelwerk (`ConditionRules.damage`, DSA2: tot bzw.
## bewusstlos unter 5 LE); dazu die Animationen „die“ bzw. „fall“ und die Geräusche der Kampfmeldungen
## (Todesschrei, Ohnmacht, sonst Stöhnen). Die Todesmeldung kommt im Kampf nicht.
func take_damage(amount: int) -> void:
	if Brawl.running != null:   # A126: in einer Rauferei stirbt niemand
		amount = mini(amount, hero.life - 1)
	if amount <= 0 or not is_alive() or has_status(&"petrified"):
		return
	if has_status(&"concentrating"):
		concentration_hits += 1
	remove_status(&"asleep")
	remove_status(&"duplicatus")
	remove_status(&"duplicatus2")
	var was_unconscious := hero.unconscious
	var messages: Array[String] = []
	GameState.rules.conditions.damage(hero, amount, messages)
	var male := not hero.uses_female_forms()
	if hero.dead:
		Audio.play_fx(Fx.DEATH_MALE if male else Fx.DEATH_FEMALE)
		await perform("die", 8.0)  # NO_TRANSLATE (Animation)
	elif hero.unconscious and not was_unconscious:
		Audio.play_fx(Fx.FAINT_MALE if male else Fx.FAINT_FEMALE)
		await perform("fall", 8.0)
	else:
		Audio.play_fx(Fx.grunt())


## Der Ecliptifactus-Schatten ist gefallen (Regelwerk): Der Held verliert alle AE, davon 2 dauerhaft,
## und hat 7 Wochen keinen Schatten
func lose_shadow() -> void:
	shadow = null
	hero.max_astral = maxi(0, hero.max_astral - SHADOW_PERMANENT_AE)
	hero.change_astral(-hero.astral_energy)
	hero.days_without_shadow = SHADOW_LOST_DAYS


func heal(amount: int) -> void:
	var was_unconscious := hero.unconscious
	GameState.rules.conditions.heal(hero, amount)
	if was_unconscious and not hero.unconscious:
		update_figure()


func _rest_animation() -> StringName:
	if hero == null:
		return super()
	if not is_alive():
		return &"corpse"
	if hero.unconscious:
		return IsoFigure.animation_for("lying", facing)
	if has_status(&"petrified"):
		return IsoFigure.animation_for("petrified", facing)
	# Stehen mit Schusswaffe (179 …) bzw. Wurfspeer (187 …) wie im Original
	var shooter := ranged_weapon()
	if shooter != null and shooter.weapon_category != 5:
		var stand := IsoFigure.animation_for("stand_bow" if shooter.weapon_category == 4 else "stand_spear", facing)
		if sprite_frames != null and sprite_frames.has_animation(stand):
			return stand
	return super()


## Waffengattung 0 Dolch, 1 stumpf, 2/3 Schwert/Axt; waffenlos allgemein
func attack_animation() -> String:
	var w := weapon()
	if w == null:
		return "attack"
	return ["attack_dagger", "attack_blunt", "attack_sword", "attack_sword"][w.weapon_category]


func parry_animation() -> String:
	var w := weapon()
	if w == null:
		return "parry"
	return ["parry_dagger", "parry_blunt", "parry_sword", "parry_sword"][w.weapon_category]


func _figure() -> IsoFigure:
	if hero != null and hero.figure != null:
		return hero.figure
	# Helden aus älteren Spielständen ohne Figur: die ihrer Klasse
	if hero != null and hero.class_figure() != null:
		return hero.class_figure()
	return load(PLACEHOLDER) if ResourceLoader.exists(PLACEHOLDER) else null
