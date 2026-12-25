@tool
class_name FightEnemy
extends FightFigure
## Gegner eines Kampfes (FIGHT.LST: Gegnerart, Feld, Blick, Erscheinungsrunde). Die Figur kommt
## aus der Gegnerart. Zu Kampfbeginn würfelt `prepare()` LE und RS aus den Formeln der Gegnerart.

@export var enemy: Enemy:
	set(value):
		if enemy != null and value != null and enemy.monster_id != value.monster_id:
			dsa2_figure = null   # ausgetauschte Gegnerart: Die Figuren der Szene passen nicht mehr
			modern_figure = null
		enemy = value
		position = foot()
		update_figure()

@export_group("Kampffigur")
## Figur mit dem Schalter „Neue Figuren in bestehenden Kämpfen“ auf DSA2 (leer = die der Gegnerart)
@export var dsa2_figure: IsoFigure:
	set(value):
		dsa2_figure = value
		update_figure()
## Figur mit demselben Schalter auf Modern (leer = wie DSA2). Änderungen merkt sich beim Speichern der Szene die Tabelle
## `combat/enemies/modern_figures.json` (`EnemyFigures`), sie überstehen also den nächsten Bau der Kampfszenen.
@export var modern_figure: IsoFigure:
	set(value):
		modern_figure = value
		update_figure()
## Zeigt im Editor alle Gegner dieser Szene mit ihrer DSA2-Figur bzw. wieder mit der modernen
@export_tool_button("Ansicht DSA2/Modern wechseln", "AnimatedSprite2D") var switch_view := _switch_view  # NO_TRANSLATE (Editor)

## Ansicht im Editor
static var _editor_dsa2 := false


## Lage des Hinterfelds eines Zweifeld-Gegners je Blick (entgegen der Blickrichtung)
const BACK_FIELD: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1)]
## Kampffiguren (ACE-Namen) zu den Sprite-Nummern, die der Kampfcode prueft
const SKELETONS: Array[String] = ["SKELETT", "SKRIEGER"]
const ZOMBIE := "ZOMBIE"
const FIRE_SPIRIT := "FEUERGEI"
const SPIDER := "SPINNE"
## Der Spinnendämon hat eine eigene Figur und bleibt eine Spinne
const SPIDER_DEMON := 76
const ARKANDOR := 51
## Arkandor hat mindestens so viele LE, jeder Gegner höchstens so viele BP
const ARKANDOR_MIN_LIFE := 500
const MAX_BP := 10


func occupied_fields() -> Array[Vector2i]:
	var fields: Array[Vector2i] = [cell]
	if is_wide():
		return square(cell, span())
	if enemy != null and enemy.two_cell:
		fields.append(cell + BACK_FIELD[facing])
	return fields


func span() -> int:
	return enemy.span if enemy != null else 1


## Groß genug, um andere Figuren zu verdecken: wird dann halb durchsichtig (`FightCover`). Die Zweifeld-Tiere der
## Originaldaten bleiben, wie sie sind.
func covers_others() -> bool:
	return is_wide() or (enemy != null and enemy.two_cell and enemy.monster_id >= Enemy.OWN_FIRST)


## Lebensenergie, Rüstungsschutz und Geschosse dieses Gegners, ausgewürfelt bzw. gesetzt in `prepare()`
var life := 0
var max_life := 0
var armour := 0
var missiles_left := 0
var throws_left := 0
var astral_energy := 0
var max_astral := 0
var magic_res := 0
## Eigenschaften dieses Gegners (ausgewürfelt aus Enemy.attributes)
var attributes := {}
## Ecliptifactus nach Regelwerk: Dieser Gegner ist der Schatten des Helden (kämpft für ihn) und
## bleibt noch so viele Runden
var shadow_of: FightHeroSlot
var shadow_rounds := 0
## Gegner des Kampfes selbst (nicht beschworen, kein Schatten): für ihn gilt der Schwierigkeitsgrad (AT/PA, Schaden;
## die LE rechnet `apply_difficulty` einmal um)
var hostile := false
## Durch Lebensraub getrunkene LE (`Enemy.sated_at`) und die in dieser Phase gelaufenen Felder (`Enemy.charge`)
var drained := 0
var charge_steps := 0
## Zorn auf Angreifer (`FightAggro`): Figur → Wert; Anlässe, zu denen er schon eine Mutprobe abgelegt hat (`FightMorale`)
var anger := {}
var shocks := 0
var _prepared := false


func prepare() -> void:
	max_life = enemy.life.roll()
	if is_arkandor():
		max_life = maxi(max_life, ARKANDOR_MIN_LIFE)
	life = max_life
	armour = enemy.armour.roll()
	missiles_left = enemy.missiles
	throws_left = enemy.throwing_weapons
	astral_energy = enemy.astral.roll()
	max_astral = astral_energy
	magic_res = enemy.magic_resistance.roll()
	for key in enemy.attributes:
		attributes[key] = enemy.attributes[key].roll()
	if enemy.ethereal:
		FigureHull.of(self).set_shader_parameter(&"ghost", 1.0)
	_prepared = true


## Hat er sich satt getrunken (Nachtalp)?
func is_sated() -> bool:
	return enemy != null and enemy.sated_at > 0 and drained >= enemy.sated_at


## Schwierigkeitsgrad (G13.1d): LE umrechnen (einmal, zu Kampfbeginn), AT/PA und Schaden gelten danach laufend
func apply_difficulty(difficulty: Difficulty) -> void:
	hostile = true
	if is_arkandor() or difficulty.enemy_life_percent == 100:
		return   # der Endgegner bleibt, wie er ist; „Mittel“ ändert nichts
	max_life = maxi(1, Difficulty.scaled(max_life, difficulty.enemy_life_percent))
	life = max_life


## Zuschlag des Schwierigkeitsgrads auf AT und PA bzw. auf den Schaden (nur Gegner des Kampfes selbst)
func difficulty_attack_parry() -> int:
	return GameState.difficulty.enemy_attack_parry if hostile and not is_arkandor() else 0


func difficulty_damage() -> int:
	return GameState.difficulty.enemy_hit_bonus if hostile and not is_arkandor() else 0


## Vor `prepare()` (z. B. im Editor) gilt der Gegner als lebendig
func is_alive() -> bool:
	return life > 0 or not _prepared


## Wie `take_damage`: Versteinerte nehmen keinen Schaden, sonst bricht der Gegner bei LE ≤ 0 zusammen
func alive_after(damage: int) -> bool:
	if damage <= 0 or has_status(&"petrified") or not _prepared:
		return is_alive()
	return life - damage > 0


func display_name() -> String:
	return enemy.localized_name()


func _base_attack() -> int:
	return enemy.attack + difficulty_attack_parry()


func _base_parry() -> int:
	return enemy.parry + difficulty_attack_parry()


func _base_magic_resistance() -> int:
	return magic_res


func _base_attribute(key: String) -> int:
	return attributes.get(key, 0)


func level() -> int:
	return enemy.level


func astral() -> int:
	return astral_energy


## Attacken je Runde (+ Monster-Axxeleratus)
func round_phases() -> int:
	return enemy.attacks_per_round + modifier(&"attacks")


## BP aus dem Gegnerblatt, Monster-Axxeleratus verdoppelt sie (KAMPF.md 14.5)
func round_bp() -> int:
	if FightDonkey.is_donkey(self):
		return FightDonkey.movement()
	return mini(enemy.movement_points, MAX_BP) * (2 if has_status(&"axxeleratus") else 1)


## Magische Wesen (immun gegen gewöhnliche Waffen) zählen die Stufe doppelt
func threat() -> int:
	return level() * 10 * (2 if enemy.immune_to_mundane_weapons else 1) + life + astral()


func spend_astral(amount: int) -> void:
	astral_energy = maxi(0, astral_energy - amount)


func _base_armour() -> int:
	return armour


## Skelett (Sprite 25/63), Zombie (Sprite 31), Feuergeist (Sprite 43),
## Arkandor (Monster 51): fuer Sonderwaffen und Schutzgegenstaende (KAMPF.md 11.3, 11.5)
func is_skeleton() -> bool:
	return _ace_name() in SKELETONS


func is_zombie() -> bool:
	return _ace_name() == ZOMBIE


func is_undead() -> bool:
	return is_skeleton() or is_zombie()


## Höhlen- und Waldspinnen, Spinnendämon (Sprite SPINNE, KAMPF.md 3: Grafik 29)
func is_spider() -> bool:
	return _ace_name() == SPIDER or enemy.monster_id == SPIDER_DEMON


func is_fire_spirit() -> bool:
	return _ace_name() == FIRE_SPIRIT


func is_arkandor() -> bool:
	return enemy.monster_id == ARKANDOR


func _ace_name() -> String:
	return enemy.figure.ace_name if enemy.figure != null else ""


## MONSTER.DAT-Größe: 2 klein … 5 riesig (Enum ab 0)
func target_size() -> int:
	return enemy.size + 2


## Hat noch Schüsse oder Würfe (KAMPF.md 12.6)
func has_ranged() -> bool:
	return missiles_left > 0 or throws_left > 0


## Verbraucht einen Schuss, sonst einen Wurf; liefert dessen Schaden {"dice", "bonus", "kind"}
## mit kind = "shot" oder "throw"
func use_ranged() -> Dictionary:
	if missiles_left > 0:
		missiles_left -= 1
		return {"dice": enemy.missile_damage.count, "bonus": damage_bonus(enemy.missile_damage), "kind": "shot"}
	throws_left -= 1
	return {"dice": enemy.throwing_damage.count, "bonus": damage_bonus(enemy.throwing_damage), "kind": "throw"}


## Zuschlag eines Schadenswurfs mit dem Schwierigkeitsgrad; ein Treffer macht vor dem Rüstungsschutz mindestens 1
func damage_bonus(roll: DiceRoll) -> int:
	var extra := difficulty_damage()
	if extra >= 0:
		return roll.modifier + extra
	return maxi(roll.modifier + extra, mini(roll.modifier, 1 - roll.count))


func heal(amount: int) -> void:
	life = mini(max_life, life + amount)


## Bei LE ≤ 0 bricht der Gegner zusammen und bleibt als Leiche liegen (kein Hindernis mehr); lebt er
## noch, kommt das Treffergeräusch seiner Art (`Fx.enemy_hit`)
func take_damage(amount: int) -> void:
	if has_status(&"petrified"):
		return
	life -= amount
	if life > 0 and amount > 0:
		Audio.play_fx(Fx.enemy_hit(enemy))
		if FightDonkey.is_donkey(self):
			FightDonkey.hurt(self)
	if life <= 0:
		await perform("die" if Brawl.running == null else "fall", 8.0)  # NO_TRANSLATE (Animation)
		# Ein Schatten hinterlässt keine Leiche; sein Held zahlt den Preis
		if shadow_of != null:
			shadow_of.lose_shadow()
			hide()


## Stirbt auf der Stelle, auch versteinert oder verwandelt (der Erzdämon erscheint an seinem Platz)
func crush() -> void:
	for status: StringName in [&"petrified", &"fly_agaric"]:
		remove_status(status)
	await take_damage(life)


## Auch ein versteinerter Gegner kommt an die Reihe: Die Versteinerung kann sich dann lösen
## (`CombatMagic.release_states`)
func takes_phases() -> bool:
	return visible and appear_round == 0 and is_alive() and not fled and not has_status(&"knotted")


## Leiche, versteinert bzw. Fliegenpilz (Salander: die Figur wird durch FIGHTDIV 217 ersetzt)
func _rest_animation() -> StringName:
	if not is_alive():
		return &"corpse" if Brawl.running == null else IsoFigure.animation_for("lying", facing)
	if has_status(&"fly_agaric"):
		return &"fly_agaric"
	if has_status(&"petrified"):
		return IsoFigure.animation_for("petrified", facing)
	return super()


## Unter Salander zeigt der Gegner den Fliegenpilz der Effektfigur (FIGHTDIV 217)
func _figure() -> IsoFigure:
	if has_status(&"fly_agaric"):
		return load(FightMagicView.EFFECTS)
	if modern_figure != null and not shows_dsa2():
		return modern_figure
	if dsa2_figure != null:
		return dsa2_figure
	return enemy.figure if enemy != null else null


## A133: Figuren wie im Original?
static func shows_dsa2() -> bool:
	return _editor_dsa2 if Engine.is_editor_hint() else Settings.rules.old_enemy_figures


## Die Heldenfiguren haben je Waffengattung eigene Angriffe, „attack“ ist dort der Faustschlag (beim Magier der Stab)
const WEAPONS := {"rogue": "dagger", "witch": "blunt", "druid": "blunt"}


func attack_animation() -> String:
	return _with_weapon("attack")


func parry_animation() -> String:
	return _with_weapon("parry")


func _with_weapon(base: String) -> String:
	var figure_name := EnemyFigures.name_of(sprite_frames as IsoFigure)
	if Brawl.running != null or not FigureCatalog.is_own(figure_name):
		return base
	var kind := figure_name.get_slice("_", 1)
	if kind == "mage":   # Stab, die Magierin nimmt den Dolch
		return base if figure_name.begins_with("m_") else base + "_dagger"
	return "%s_%s" % [base, WEAPONS.get(kind, "sword")]


func _switch_view() -> void:
	_editor_dsa2 = not _editor_dsa2
	for node in get_parent().get_children():
		if node is FightFigure:
			(node as FightFigure).update_figure()


## Bild und Lage folgen aus der Figur und dem Schalter und gehören deshalb nicht in die Szene
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"sprite_frames", &"animation", &"offset"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE and get_index() == 0 and owner != null:
		EnemyFigures.record(get_parent().get_children(), owner.scene_file_path)
