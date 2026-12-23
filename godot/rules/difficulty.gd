class_name Difficulty
extends Resource
## Schwierigkeitsgrad (G13.1d, `docs/OPTIONALES.md` §2): Stellschrauben, die das Regelwerk nur an wenigen Stellen
## lesen (`GameState.difficulty`). „Mittel“ ist das Original; das Original selbst kennt keine Schwierigkeitsgrade.
## Gehört zum Spielstand und lässt sich jederzeit ändern (Startbildschirm, Optionen → Spiel).

enum Level { EASY, NORMAL, HARD, MANUAL }

## Vorgaben der drei Grade (Nutzerentscheidung 12.12.2026); „Manuell“ beginnt mit den Werten des zuletzt gewählten
const PRESETS := {
	Level.EASY: {"enemy_life_percent": 75, "enemy_attack_parry": -2, "extra_enemies": 0, "enemy_hit_bonus": -1,
		"disease_percent": 50, "needs_percent": 75, "rest_bonus": 1, "trap_damage_percent": 50, "price_percent": 90},
	Level.NORMAL: {"enemy_life_percent": 100, "enemy_attack_parry": 0, "extra_enemies": 0, "enemy_hit_bonus": 0,
		"disease_percent": 100, "needs_percent": 100, "rest_bonus": 0, "trap_damage_percent": 100, "price_percent": 100},
	Level.HARD: {"enemy_life_percent": 120, "enemy_attack_parry": 1, "extra_enemies": 2, "enemy_hit_bonus": 0,
		"disease_percent": 150, "needs_percent": 125, "rest_bonus": 0, "trap_damage_percent": 150, "price_percent": 110},
}
## Die Stellschrauben mit Grenzen und Schrittweite für die Schieber (`min`, `max`, `step`)
const RANGES := {
	"enemy_life_percent": [50, 200, 5],
	"enemy_attack_parry": [-5, 5, 1],
	"extra_enemies": [0, 3, 1],
	"enemy_hit_bonus": [-3, 3, 1],
	"disease_percent": [0, 300, 10],
	"needs_percent": [50, 200, 5],
	"rest_bonus": [0, 5, 1],
	"trap_damage_percent": [0, 300, 10],
	"price_percent": [50, 200, 5],
}

@export var level := Level.NORMAL
## LE der Gegner in Prozent (ausgewürfelt wie im Original, dann umgerechnet, mindestens 1)
@export var enemy_life_percent := 100
## Zuschlag auf AT und PA der Gegner
@export var enemy_attack_parry := 0
## Höchstzahl zusätzlicher Gegner je Kampf (gewürfelt 1 bis zu dieser Zahl; nicht in Sonder- und Bosskämpfen). Sie
## bringen Abenteuerpunkte wie jeder andere Gegner.
@export var extra_enemies := 0
## Zuschlag auf die Trefferpunkte der Gegner (ein Treffer macht vor dem Rüstungsschutz mindestens 1)
@export var enemy_hit_bonus := 0
## Chance auf Krankheiten in Prozent der Chance des Originals (Ansteckung, Wundfieber, Schlachtfeldfieber …)
@export var disease_percent := 100
## Hunger und Durst in Prozent des Originals
@export var needs_percent := 100
## Zusätzliche LE und AE je Rast (Schlaf im Lager, in der Herberge)
@export var rest_bonus := 0
## Schaden von Fallen in Prozent
@export var trap_damage_percent := 100
## Kaufpreise in Prozent (vor dem Feilschen)
@export var price_percent := 100


## Neuer Schwierigkeitsgrad mit den Werten von `preset_level`
static func of(preset_level: Level) -> Difficulty:
	var result := Difficulty.new()
	result.select(preset_level)
	return result


## Einen der drei Grade wählen (setzt alle Werte); `MANUAL` behält die Werte
func select(preset_level: Level) -> void:
	level = preset_level
	if PRESETS.has(preset_level):
		for key: String in PRESETS[preset_level]:
			set(key, PRESETS[preset_level][key])
	emit_changed()


## Eine Stellschraube einzeln setzen: daraus wird „Manuell“
func set_value(key: String, value: int) -> void:
	var limits: Array = RANGES[key]
	set(key, clampi(value, limits[0], limits[1]))
	level = Level.MANUAL
	emit_changed()


## Der Grad, dessen Werte genau diesen entsprechen, sonst `MANUAL`
func matching_level() -> Level:
	for preset_level: Level in PRESETS:
		var same := true
		for key: String in PRESETS[preset_level]:
			same = same and get(key) == PRESETS[preset_level][key]
		if same:
			return preset_level
	return Level.MANUAL


## `value` um `percent` Prozent umgerechnet, gerundet
static func scaled(value: int, percent: int) -> int:
	return roundi(value * percent / 100.0)


## Wie `scaled`, aber der Bruchteil zählt mit seiner Wahrscheinlichkeit (kleine Werte wie 2 Hungerpunkte je Stunde);
## bei 100 % unverändert und ohne Wurf
static func scaled_random(value: int, percent: int, dice: Dice) -> int:
	if percent == 100:
		return value
	var exact := value * percent / 100.0
	var whole := floori(exact)
	var rest := roundi((exact - whole) * 100)
	if rest > 0 and dice.about(I18n.t("Hunger und Durst: angebrochener Punkt zählt"), rest).roll(100) <= rest:
		whole += 1
	return whole
