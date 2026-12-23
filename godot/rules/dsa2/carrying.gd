class_name CarryingDSA2
extends CarryingRules
## Traglast und Bewegung nach DSA2 (`docs/regeln/TRAGLAST_BEWEGUNG.md`): Höchstlast KK × 100 Unzen
## (beim Aufnehmen), Bewegungspunkte gestaffelt nach Last im Verhältnis zur KK
##. Gerechnet wird mit der aktuellen KK.

const OUNCES_PER_KK := 100
## Regelwerk (A30 aus): KK × 50 Unzen
const RULEBOOK_OUNCES_PER_KK := 50
const BASE_MOVEMENT := 8
## Ab KK × 50 Unzen 7 BP, ab KK × 75 je 2 weniger, ab KK × 100 noch 2 weniger, ab KK × 110 nur 1
const LIGHT_LOAD := 50
const HEAVY_LOAD := 75
const FULL_LOAD := 100
const OVERLOAD := 110
## Wer Gegenstand 340 (ein zweites „Schwert“) bei sich hat, verliert 1 BP
const HEAVY_SWORD := 340


func max_load(hero: Hero) -> int:
	return hero.attribute("KK") * (OUNCES_PER_KK if Settings.rules.carrying_dsa2 else RULEBOOK_OUNCES_PER_KK)


## Solange die Last unter der Höchstlast liegt, kommt der ganze Gegenstand bzw. Stapel dazu, auch
## wenn er sie dann überschreitet. Übergaben ohne Prüfung (leere Flaschen, Modus 2) fragen
## hier nicht.
func can_take_more(hero: Hero) -> bool:
	return hero.carried_weight() < max_load(hero)


func movement_steps(hero: Hero) -> Array[Vector2i]:
	var kk := hero.attribute("KK")
	return [Vector2i(0, BASE_MOVEMENT), Vector2i(kk * LIGHT_LOAD, BASE_MOVEMENT - 1),
		Vector2i(kk * HEAVY_LOAD, BASE_MOVEMENT - 3), Vector2i(kk * FULL_LOAD, BASE_MOVEMENT - 5), Vector2i(kk * OVERLOAD, 1)]


## Bewegungspunkte. Das „−1“ gilt nicht einer Beinwunde, sondern dem Besitz von Gegenstand 340
## (ein zweites „Schwert“, `HEAVY_SWORD`); die Hast (+4) rechnet der Kampf dazu.
func movement_points(hero: Hero) -> int:
	var kk := hero.attribute("KK")
	var weight := hero.carried_weight()
	var points := BASE_MOVEMENT
	if weight >= kk * LIGHT_LOAD:
		points = BASE_MOVEMENT - 1
	if weight >= kk * HEAVY_LOAD:
		points -= 2
	if weight >= kk * FULL_LOAD:
		points -= 2
	if weight >= kk * OVERLOAD:
		points = 1
	if points > 1 and hero.has_item(HEAVY_SWORD):
		points -= 1
	return points
