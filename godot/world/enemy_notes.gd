class_name EnemyNotes
extends RefCounted
## Die Gegner im Tagebuch (A97, ES-1, Nutzerwunsch 22.12.2026): Liest ein Held im Kampf zum ersten Mal die Eigenschaften
## einer Gegnerart, stehen ihre Werte danach im Tagebuch (`WorldState.enemy_notes`; Knopf mit dem Totenkopf,
## `DiaryScreen.View.ENEMIES`), und der Zauberkundige bekommt Abenteuerpunkte.

## AP für die erste Lesung einer Gegnerart
const READ_AP := 5

const TEXT_NOTED := "%s steht jetzt im Tagebuch, Abschnitt Gegner. (%d AP)"
const TEXT_VALUES := "Stufe %d, LE %d, AE %d, RS %d, MR %d"
const TEXT_ATTACK := "AT %d, PA %d, %s je Runde, %d bis %d TP"
const TEXT_ONE_ATTACK := "ein Angriff"
const TEXT_ATTACKS := "%d Angriffe"
const TEXT_IMMUNE := "Nur Zauber und magische Waffen richten hier etwas aus."
const TEXT_CASTS := "Beherrscht Zauber."
const TEXT_RANGED := "Greift auch aus der Ferne an."
const TEXT_ANIMAL := "Ein Tier: Herr der Tiere und Sanftmut wirken."
const TEXT_SKELETON := "Untot: Viele Beherrschungszauber gehen ins Leere."
const TEXT_DRAIN := "Saugt Lebenskraft."
const TEXT_VENOM := "Giftig: Der Biss kostet auch durch die Rüstung hindurch LE."
const TEXT_GHOST := "Ein Geist: Rüstung schützt nicht vor seiner Berührung, aber Geister bannen vertreibt ihn."
const TEXT_SATED := "Verschwindet, sobald er genug Lebenskraft getrunken hat."
const TEXT_CHARGE := "Stürmt an: Mit Anlauf trifft er deutlich härter."
const TEXT_STENCH := "Stinkt erbärmlich: AT und PA der Helden neben ihm sind um %d schlechter."
const TEXT_FLEES := "Flieht, sobald weniger als %d LE bleiben."


## Werte der Gegnerart festhalten; false = sie steht schon im Tagebuch
static func record(figure: FightEnemy) -> bool:
	var notes := GameState.world.enemy_notes
	var enemy := figure.enemy
	if notes.has(enemy.monster_id):
		return false
	var damage := enemy.damage_1
	var entry := GameState.world.diary_stamp()
	entry.merge({"name": figure.display_name(), "level": figure.level(), "life": figure.max_life, "astral": figure.astral(),
		"armour": figure.armour_value(), "resistance": figure.magic_resistance(), "attack": figure.attack_value(),
		"parry": figure.parry_value(), "attacks": enemy.attacks_per_round, "damage_low": damage.count + damage.modifier,
		"damage_high": damage.count * maxi(damage.sides, 1) + damage.modifier, "immune": enemy.immune_to_mundane_weapons,
		"casts": enemy.spell_type != NO_SPELLS, "ranged": enemy.missiles > 0 or enemy.throwing_weapons > 0,
		"animal": enemy.is_animal, "undead": figure.is_undead(), "drain": enemy.life_drain != null, "venom": enemy.venom != null,
		"ghost": enemy.ethereal, "sated": enemy.sated_at > 0, "charge": enemy.charge != null, "stench": enemy.stench,
		"flees": enemy.flee_at_life})
	notes[enemy.monster_id] = entry
	return true


## Zauberart eines Gegners, der nicht zaubert (`Enemy.spell_type`)
const NO_SPELLS := 255


static func noted_text(enemy_name: String) -> String:
	return I18n.t(TEXT_NOTED) % [enemy_name, READ_AP]


## Die bekannten Gegner als Einträge fürs Tagebuch (`title`, `text`), nach dem Alphabet
static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for note: Dictionary in _sorted():
		var entry := note.duplicate()
		entry.merge({"title": note.name, "text": text(note)}, true)
		result.append(entry)
	return result


## Platz des zuletzt gelesenen Gegners in `entries` (0, wenn es keinen gibt)
static func newest_index() -> int:
	var notes := GameState.world.enemy_notes.values()
	return maxi(_sorted().find(notes[-1]), 0) if not notes.is_empty() else 0


static func _sorted() -> Array:
	var notes := GameState.world.enemy_notes.values()
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	return notes


static func text(note: Dictionary) -> String:
	var attacks: String = I18n.t(TEXT_ONE_ATTACK) if int(note.attacks) == 1 else I18n.t(TEXT_ATTACKS) % int(note.attacks)
	var lines := PackedStringArray([
		I18n.t(TEXT_VALUES) % [note.level, note.life, note.astral, note.armour, note.resistance],
		I18n.t(TEXT_ATTACK) % [note.attack, note.parry, attacks, note.damage_low, note.damage_high]])
	for remark: Array in [["immune", TEXT_IMMUNE], ["casts", TEXT_CASTS], ["ranged", TEXT_RANGED], ["animal", TEXT_ANIMAL],
			["undead", TEXT_SKELETON], ["drain", TEXT_DRAIN], ["venom", TEXT_VENOM],
			["ghost", TEXT_GHOST], ["sated", TEXT_SATED], ["charge", TEXT_CHARGE]]:
		if note.get(remark[0], false):
			lines.append(I18n.t(remark[1]))
	if int(note.get("stench", 0)) > 0:
		lines.append(I18n.t(TEXT_STENCH) % int(note.stench))
	if int(note.get("flees", 0)) > 0:
		lines.append(I18n.t(TEXT_FLEES) % int(note.flees))
	return "\n".join(lines)
