@tool
class_name Trap
extends FieldObject
## Falle als Feldobjekt (G5.3): Betritt die Gruppe das Feld (in Blickrichtung `facings`), legt der erste
## marschfähige Held eine verdeckte Probe ab (`check_kind`, `check_id`, `check_modifier`, z. B. Talent 51):
## gelingt sie, kommt `avoided_text`, sonst `hit_text` und der Schaden (`damage`, Würfelformel wie „1W6“) für den
## Helden bzw. die ganze Gruppe. Ohne Probe trifft die Falle immer. `once`: nur einmal (Zustand im Ortszustand).
## Im Spiel wird daraus ein kleiner Ablauf für den Ereignisläufer (`flow`), so sehen Würfelfenster und Texte
## aus wie bei Ereignissen. Fallen mit Sonderlogik (Hebel, Spieloption, nie scharf) bleiben Ereignisse.

enum CheckKind { NONE, ATTRIBUTE, SKILL }

const PERSISTENT: PackedStringArray = ["triggered"]
const HERO := "select_hero_1"

@export var check_kind := CheckKind.SKILL
## Talentnummer (`Database.talent_by_index`) bzw. Eigenschaftskürzel („GE“)
@export var check_id := ""
@export var check_modifier := 0
## Schaden bei Misslingen (Würfelformel wie „1W6“ oder „1W5+1“), leer = keiner
@export var damage := ""
## Schaden für alle Helden statt nur den ersten
@export var whole_party := false
@export var once := false
## Fallgrube: Wurfhaken und Seil in der Gruppe (`Hero.has_grappling_hook`, A97) fangen den Sturz ab – eigener Text, halber Schaden
@export var pit := false
@export_group("Texte")
## Texte (LTX-Datei ohne Endung, Nummer) und ihre Platzhalter, `{hero}` bzw. `{hero:sein}` = der Held
@export var avoided_text_file := ""
@export var avoided_text_index := 0
@export var avoided_text_args := PackedStringArray()
@export var hit_text_file := ""
@export var hit_text_index := 0
@export var hit_text_args := PackedStringArray()

const TEXT_HOOK := "Plötzlich gibt der Boden unter {hero} nach! Im letzten Augenblick fliegt der Wurfhaken über den Grubenrand und greift. {hero:Er} baumelt am Seil, statt unten aufzuschlagen, und Ihr zieht {hero:ihn} wieder herauf."

## Schon ausgelöst (mit `once` danach wirkungslos)
var triggered := false


## Die Falle auslösen
func spring() -> void:
	if once and triggered:
		return
	triggered = true
	var file := EditorFile.new()
	var trap_flow := flow()
	file.flows[trap_flow.id] = trap_flow
	await EventRunner.new(file, trap_flow.id).run()


func _hook_helps() -> bool:
	return pit and not Settings.rules.no_extra_probes \
		and GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.has_grappling_hook())


## Schaden als Formel, mit dem Schwierigkeitsgrad umgerechnet (G13.1d); mit Wurfhaken die Hälfte
func _damage_formula() -> String:
	var percent := GameState.difficulty.trap_damage_percent
	if _hook_helps():
		return "-(((%s)*%d/100+1)/2)" % [damage, percent]
	return "-(%s)" % damage if percent == 100 else "-((%s)*%d/100)" % [damage, percent]


## Der Ablauf der Falle als Ereignis (ohne Datei)
func flow() -> EditorFlow:
	var nodes := {}
	# Was bei einem Treffer kommt: Text, dann Schaden; ohne beides nichts
	var damage_id := "damage" if not damage.is_empty() else ""
	var hit_id := "hit" if not hit_text_file.is_empty() else damage_id
	nodes["start"] = {"type": "start", "repeat": "always", "next": {"out": HERO}}
	if check_kind == CheckKind.NONE:
		nodes[HERO] = {"type": "select_hero", "mode": "first", "next": {"out": hit_id} if not hit_id.is_empty() else {}}
	else:
		nodes[HERO] = {"type": "select_hero", "mode": "first", "next": {"out": "check"}}
		var check := {"kind": "attribute", "id": check_id, "modifier": check_modifier}
		if check_kind == CheckKind.SKILL:
			check.kind = "skill"
			check.id = int(check_id)
		var ports := {}
		if not avoided_text_file.is_empty():
			ports["success"] = "avoided"
			nodes["avoided"] = _text(avoided_text_file, avoided_text_index, avoided_text_args, "")
		if not hit_id.is_empty():
			ports["fail"] = hit_id
		nodes["check"] = {"type": "hidden_check", "check": check, "performer": "ref", "ref": HERO,
			"success_rule": "any", "next": ports}
	if not hit_text_file.is_empty():
		nodes["hit"] = _text(hit_text_file, hit_text_index, hit_text_args, damage_id)
		if _hook_helps():
			nodes["hit"].erase("text_ref")
			nodes["hit"].erase("text_args")
			nodes["hit"]["text"] = I18n.t(TEXT_HOOK).replace("{hero", "{hero:" + HERO)
	if not damage.is_empty():
		nodes["damage"] = {"type": "effect", "target": "party" if whole_party else "ref", "ref": HERO, "stat": "le",
			"amount": _damage_formula(), "next": {}}
	var result := EditorFlow.new()
	result.id = "trap_%d_%d" % [cell.x, cell.y]
	result.title = "Falle %s" % cell  # NO_TRANSLATE (Editor-Titel)
	for key: String in nodes:
		result.nodes[key] = nodes[key]
	return result


func _text(file: String, index: int, args: PackedStringArray, next: String) -> Dictionary:
	return {"type": "text", "text_ref": [{"file": file + ".LTX", "index": index}],
		"text_args": Array(args).map(func(arg: String) -> String: return arg.replace("{hero", "{hero:" + HERO)),
		"next": {"out": next} if not next.is_empty() else {}}


func _draw_marker() -> void:
	_draw_letter("F", Color(0.95, 0.25, 0.2) if not triggered else Color(0.5, 0.5, 0.5))
