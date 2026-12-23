@tool
extends Item
class_name Weapon
## Waffe (`ITEMS.DAT` Bit "Waffe" gesetzt).

## Kampftalent der Waffe, `ITEMS.DAT` Byte 4 bei Waffen.
## Werte 0-6 entsprechen absichtlich `Hero.WeaponType`
## (`godot/characters/hero.gd`) - Schusswaffen/Wurfwaffen kommen
## dort bewusst nicht vor (kein Paradewert), hier aber schon, weil
## `ITEMS.DAT` sie in derselben Byte-Spalte führt.
enum WeaponSkill {
	NONE, BLUNT, PIERCING, SWORDS, AXES, SPEARS, TWO_HANDED, FIREARMS, THROWN
}

@export_group("Waffe")
## Spielzustand: die Waffe ist zerbrochen (über den `break_factor` im
## Kampf kaputtgegangen). Kaputte Gegenstände lassen sich laut
## `docs/regeln/GEGENSTAENDE.md` nur noch in die Hand
## legen. Wird von `tools/items.py` nicht gesetzt (Startzustand immer heil).
@export var broken: bool = false
## `NONE` steht für Munition (Pfeile, Bolzen), die selbst kein
## Kampftalent hat.
@export var weapon_skill: WeaponSkill = WeaponSkill.NONE
## Index in die Waffentabelle des Originals (Rohindex aus `ITEMS.DAT`
## Byte 5). Die aufgelösten Werte darunter stammen aus dieser Tabelle
## (`tools/daten/waffentabelle.json`).
@export var weapon_table_index: int = 0

@export_subgroup("Schaden und Kampfwerte")
## Trefferpunkte = so viele W6 plus Modifikator (z. B. Schwert 1W6+4).
@export var damage_dice_w6: int = 0
@export var damage_bonus: int = 0
## Körperkraft-Schwelle: KK über diesem Wert gibt einen Schadenszuschlag
## (KK − Schwelle, falls positiv). 99 = kein Zuschlag (Fernkampf).
@export var kk_threshold: int = 0
## Bruchfaktor (Waffenbruch-Wahrscheinlichkeit).
@export var break_factor: int = 0
## Spielzustand: Bruchzähler dieses Exemplars. Beim Aufnehmen wird er auf den
## Bruchfaktor gesetzt; gleiche AT- und PA-Würfe zählen ihn hoch (KAMPF.md 11.2). −99 = unzerbrechlich.
@export var break_counter: int = 0
## Spielzustand: aufgetragenes Waffengift (KAMPF.md 15.4): Gifttyp
## (1 Shurinknolle, 2 Arax, 3 Angst, 4 Schlaf, 6 Krötenschemel, 8 Kukris, 10 Expurgicum,
## 11 Vomicum; 0 = keins) und übrige Dosen. Wirkung beim Treffer: KAMPF.md 11.3.
@export var poison_type: int = 0
@export var poison_doses: int = 0
## Attacke-/Parade-Modifikator der Waffe.
@export var attack_mod: int = 0
@export var parry_mod: int = 0
## Waffengattung (steuert Kampfgrafik und Nah-/Fernkampf; NICHT identisch mit
## `weapon_skill`): 0 Messer/Dolche, 1 stumpf, 2 Schwerter/Säbel/Stich,
## 3 Äxte, 4 Schuss, 5 Wurf, 6 Wurfspeer.
@export var weapon_category: int = 0

@export_subgroup("Fernkampf (KAMPF.md 15.2)")
## Schadensbonus je Entfernungsstufe (Manhattan-Abstand ≤ 2, ≤ 4, ≤ 6, ≤ 9, ≤ 15, ≤ 20, > 20
## Felder); −99 = zu weit, kein Schaden. Leer bei Nahkampfwaffen.
@export var range_bonus: PackedInt32Array = PackedInt32Array()
## Grundschwierigkeit der Talentprobe (Probe erschwert um Basis + 2 · Stufe − 2 · Zielgröße)
@export var range_test_base: int = 0

## Grenzen der Entfernungsstufen (Manhattan-Abstand), siehe `range_bonus`
const RANGE_STEPS: Array[int] = [2, 4, 6, 9, 15, 20]


## Fernwaffe nach der Fernkampfgattung (KAMPF.md 12.1): Gattung 4 Schuss-, 5 Wurfwaffe, 6 Speer,
## nicht zerbrochen; Waffentabelleneintrag 53 ist ausgenommen
func is_ranged() -> bool:
	return weapon_category >= 4 and weapon_category <= 6 and not broken and weapon_table_index != 53


## Entfernungsstufe 0–6 für einen Manhattan-Abstand
static func range_step(distance: int) -> int:
	for i in RANGE_STEPS.size():
		if distance <= RANGE_STEPS[i]:
			return i
	return RANGE_STEPS.size()
