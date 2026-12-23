class_name DiceRoll
extends Resource
## Würfelformel wie in MONSTER.DAT: Anzahl Würfel, Würfelart, fester Zuschlag – z. B. 1W6+1.
## Ohne Würfel (count = 0) ist der Wert fest gleich `modifier`.

@export var count := 0
@export_enum("–:0", "W3:3", "W4:4", "W6:6", "W20:20", "W100:100") var sides := 0
@export var modifier := 0


func roll() -> int:
	return GameState.rules.dice.sum(count, sides, modifier)


func _to_string() -> String:
	if count == 0 or sides == 0:
		return str(modifier)
	var text := "%dW%d" % [count, sides]
	if modifier != 0:
		text += "%+d" % modifier
	return text
