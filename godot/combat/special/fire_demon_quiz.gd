class_name FireDemonQuiz
extends RefCounted
## Die Wortwahl im Sonderkampf 0x495 (Zaubererturm, KAMPF.md 16.5): Die Gruppe antwortet dem
## Feuerelementar dreimal mit einem eingetippten Wort. Zählt wird gegen die Wortlisten in FDEMON.LTX: Zeilen 20–41
## sind Worte der Milde (Leben, Hilfe, Schutz …), Zeilen 42–63 Worte der Gewalt (Tod, Macht, Feuer …). Jedes Wort
## zählt nur einmal; was in keiner Liste steht, zählt nicht.

const FILE := "FDEMON"
const MERCY_FIRST := 20
const MERCY_LAST := 41
const VIOLENCE_FIRST := 42
const VIOLENCE_LAST := 63
## Mindestzahl milder Worte für den Sieg (bei jedem gewaltsamen Wort ist der Kampf verloren)
const MERCY_NEEDED := 2

var mercy_used: Array[int] = []
var violence_used: Array[int] = []


## Antwort auswerten; true, wenn es ein neues Wort der Milde war (dann antwortet das Feuerelementar 
## anerkennend, sonst abfällig)
func answer(text: String) -> bool:
	var word := text.strip_edges().to_upper()
	for line in range(MERCY_FIRST, MERCY_LAST + 1):
		if word == NltTexts.text(FILE, line) and not mercy_used.has(line):
			mercy_used.append(line)
			return true
	for line in range(VIOLENCE_FIRST, VIOLENCE_LAST + 1):
		if word == NltTexts.text(FILE, line) and not violence_used.has(line):
			violence_used.append(line)
			return false
	return false


## Das Feuerelementar wendet sich gegen den Sumpfmagier (Sieg), sonst gegen die Gruppe (Niederlage)
func passed() -> bool:
	return mercy_used.size() >= MERCY_NEEDED and violence_used.is_empty()
