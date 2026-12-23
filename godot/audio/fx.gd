class_name Fx
extends RefCounted
## Nummern der Geräusche des Originals (Einträge in FX.DAT, `docs/formate/AUDIO.md`), soweit der Port sie
## schon spielt; abgespielt über `Audio.play_fx`. Datei, sprechender Name und Lautstärke je Nummer stehen
## im Klangkatalog (`SoundLibrary`, `audio/sounds.tres`).

const MONEY := 0x47
const CLICK := 0x49
## Held stirbt (Mann bzw. Frau)
const DEATH_MALE := 0x4C
const DEATH_FEMALE := 0x4B
## Held nimmt Schaden: unter 21 Punkten bzw. ab 21 (Mann bzw. Frau)
const HURT_MALE := 0xA9
const HURT_FEMALE := 0xA6
const HURT_HARD_MALE := 0x51
const HURT_HARD_FEMALE := 0x50
## Held wird bewusstlos (Mann bzw. Frau)
const FAINT_MALE := 0x62
const FAINT_FEMALE := 0x63
## Held wacht auf (nur Männer, der Eintrag für Frauen ist leer)
const WAKE_MALE := 0x6D
## Gegner getroffen: Hund, Großkatze, sonstiges Tier, allgemein; Menschenähnliche wie Held/Stöhnen
const HIT_CANINE := 0x7F
const HIT_BIG_CAT := 0x66
const HIT_ANIMAL := 0x53
const HIT_MONSTER := 0x75
const GRUNT_1 := 0x7C
const GRUNT_2 := 0x7B
## Zauber eines Helden bzw. eines Gegners
const SPELL_HERO := 0x97
const SPELL_MONSTER := 0x92
## Tür geht auf, Tür gewaltsam öffnen
const DOOR_OPEN := 0x61
const DOOR_FORCE := 0xA2
## Schleifstein
const WHETSTONE := 0x74
## Held wird betrunken
const DRUNK := 0x5E
## Donner (Reise, Wetterstufe 4)
const THUNDER := 0xAD

## Geräusch je Zauberspruch 0–85; viele Einträge zeigen auf leere
## Plätze in FX.DAT, dann gilt `SPELL_HERO`
const SPELL := [0, 155, 144, 155, 155, 155, 146, 146, 146, 146, 146, 146, 101, 146, 146, 146, 146, 146, 147,
	147, 147, 147, 147, 147, 156, 156, 156, 145, 145, 145, 145, 149, 145, 153, 153, 153, 153, 153, 149, 149,
	149, 149, 149, 149, 149, 151, 151, 151, 151, 143, 154, 154, 154, 154, 154, 154, 154, 154, 152, 152, 148,
	148, 148, 148, 148, 148, 148, 148, 148, 148, 148, 148, 148, 150, 148, 148, 157, 158, 157, 157, 157, 157,
	157, 157, 157, 157]

## Geräusch je Monsterzauber 0–14; leer oder ohne Klang in FX.DAT → `SPELL_MONSTER`
const MONSTER_SPELL := [0, 148, 146, 146, 101, 145, 153, 143, 157, 154, 154, 146, 153, 154, 146]

## Musikinstrumente (Talent Musizieren bzw. Benutzen): Harfe (Gegenstand 37), Flöte (46), Laute (95),
## je ein Klang für gelungen und misslungen. Das Benutzen spielt immer den gelungenen.
const HARP_GOOD := 175
const HARP_BAD := 176
const FLUTE_GOOD := 177
const FLUTE_BAD := 178
const LUTE_GOOD := 179
const LUTE_BAD := 180


## Klang des Instruments `item_index`; 0 = kein Instrument
static func instrument(item_index: int, good: bool) -> int:
	match item_index:
		37:
			return HARP_GOOD if good else HARP_BAD
		46:
			return FLUTE_GOOD if good else FLUTE_BAD
		95:
			return LUTE_GOOD if good else LUTE_BAD
	return 0


## Geräusch eines Zauberspruchs (Nummer wie `Spell.number`)
static func spell(number: int) -> int:
	var id: int = SPELL[number] if number >= 0 and number < SPELL.size() else 0
	return id if stream(id) != null else SPELL_HERO


## Geräusch eines Monsterzaubers (Nummer wie `Spell.number` der Monstersprüche)
static func monster_spell(number: int) -> int:
	var id: int = MONSTER_SPELL[number] if number >= 0 and number < MONSTER_SPELL.size() else 0
	return id if id != 0 and stream(id) != null else SPELL_MONSTER


## Kampffiguren nach Geräusch (nach der Figurnummer wie im Original: Hunde,
## Großkatzen, Menschenähnliche)
const CANINE_FIGURES: PackedStringArray = ["steppe_dog", "grim_wolf", "fighting_dog", "war_dog"]
const BIG_CAT_FIGURES: PackedStringArray = ["forest_lion", "sabretooth_tiger"]
const HUMANOID_FIGURES: PackedStringArray = ["skeleton", "mummy", "zombie", "pirate", "robber", "black_mage",
	"robber_captain", "warrior", "rogue", "hunter", "bailiff", "battle_mage", "knight", "human", "guard",
	"guard_captain", "beggar", "merchant", "noble", "priest", "skeleton_warrior", "dwarf_u", "elf"]


## Ein Gegner wird getroffen und lebt noch (Kampfmeldung): Hund, Großkatze, Tier, Menschen-
## ähnliche stöhnen (im Original bei Nahkampftreffern; vereinfacht immer), sonst das allgemeine Geräusch
static func enemy_hit(enemy: Enemy) -> int:
	var figure := enemy.figure.resource_path.get_file().get_basename() if enemy.figure != null else ""
	if figure in CANINE_FIGURES:
		return HIT_CANINE
	if figure in BIG_CAT_FIGURES:
		return HIT_BIG_CAT
	if enemy.is_animal:
		return HIT_ANIMAL
	return HURT_HARD_MALE if figure in HUMANOID_FIGURES else HIT_MONSTER


## Aufwachen außerhalb des Kampfs: Gähnen des ersten geweckten Mannes, nur wenn gerade kein anderes
## Geräusch läuft; der Eintrag für Frauen (0x6E) ist in FX.DAT leer
static func wake(heroes: Array) -> void:
	for hero: Hero in heroes:
		if hero != null and not hero.uses_female_forms():
			Audio.play_fx(WAKE_MALE, true)
			return


# --- Kampfgeräusche an den Bildmarken der Kampf-ACE (G15.10) ---------------------------------------------------------
# Das Original spielt sie, wenn ein Bild mit einer Marke 0x0C–0x1E gezeigt wird
# (Byte 13 des ACE-Bildkopfs, `IsoFigure.markers`), und bei jedem Feldschritt. Die Gegnerart
# erkennt es an der Figurennummer (Sprite).

## Marken: Sterben, Parade, Angriff, Gegenstand benutzen, Schuss/Wurf; Feldschritt der Helden bzw. Gegner
const MARK_DIE := 0x0C
const MARK_PARRY := 0x0D
const MARK_ATTACK := 0x0E
const MARK_USE_ITEM := 0x11
const MARK_SHOOT := 0x14
const MARK_STEP_HERO := 0x18
const MARK_STEP_ENEMY := 0x19
## Held greift an oder pariert, nach der Waffengattung (0–3 der heilen Waffe in der rechten
## Hand, sonst −1): Messer/Dolch, stumpf, Schwert, Axt, ohne Waffe
const HERO_WEAPON := {0: 0x57, 1: 0x59, 2: 0x79, 3: 0x58, -1: 0x5A}
const HERO_USE_ITEM := 0x5D
const SHOOT := 0xAB
## Gegner nach Sprite (Dämonen 23/41, Großkatzen 36/24, Hunde 37/53/54/35, Sumpfrantze 42, Harpyie 28,
## Schlinger 66, Feuergeist 43; Menschenähnliche)
const SPRITE_DEMON: Array[int] = [23, 41]
const SPRITE_ZANT := 41
const SPRITE_BIG_CAT: Array[int] = [36, 24]
const SPRITE_CANINE: Array[int] = [37, 53, 54, 35]
const SPRITE_SWAMP_RAT := 42
const SPRITE_HARPY := 28
const SPRITE_STRANGLER := 66
const SPRITE_FIRE_SPIRIT := 43
const SPRITE_HUMANOID: Array[int] = [25, 27, 31, 32, 33, 34, 45, 46, 47, 48, 49, 51, 52, 55, 56, 57, 58, 60, 61, 62, 63,
	64, 65]
## Feldschritt: Helden und Menschenähnliche, Tiere, alle anderen
const STEP_HUMAN := 0x54
const STEP_ANIMAL := 0x56
const STEP_OTHER := 0x55
## Sonderfiguren mit eigenem Abspieler: Feuergeist (FG.ACE, Figur 0x42) und Drache (DR_PARTS.ACE, 0x9F)
const FIRE_DEMON_MARKS := {0x0C: 0x4C, 0x0E: 0x6A, 0x17: 0x81}
const DRAGON_MARKS := {0x10: 0x88, 0x11: 0x86, 0x13: 0x5F, 0x15: 0x6A, 0x1B: 0x87}
## Alle übrigen Figuren (Effekte): nur wenn gerade kein Geräusch läuft
const OTHER_MARKS := {0x16: 0x64, 0x17: 0x5C, 0x1A: 0x81}


## Kampffigur `figure` zeigt ein Bild mit der Marke `marker`: das Geräusch dazu spielen (wie im Original, auch beim
## Feldschritt)
static func fight_marker(figure: AnimatedSprite2D, marker: int) -> void:
	var iso := figure.sprite_frames as IsoFigure
	if marker == 0 or iso == null:
		return
	var hero: Hero = figure.get("hero") if iso.kind == "hero" else null
	var enemy: Enemy = figure.get("enemy") if iso.kind == "enemy" else null
	if marker == MARK_STEP_HERO or marker == MARK_STEP_ENEMY:
		Audio.play_fx(fight_step(iso, enemy))
		return
	var id := 0
	match iso.kind:
		"hero":
			id = hero_marker(hero, marker)
		"enemy":
			id = enemy_marker(iso.sprite_id, enemy != null and enemy.is_animal, marker)
		_:
			if OTHER_MARKS.has(marker):
				Audio.play_fx(OTHER_MARKS[marker], true)
			return
	if id != 0:
		Audio.play_fx(id)


## Geräusch eines Feldschritts
static func fight_step(iso: IsoFigure, enemy: Enemy) -> int:
	if iso.kind != "enemy":
		return STEP_HUMAN
	if enemy != null and enemy.is_animal:
		return STEP_ANIMAL
	return STEP_HUMAN if iso.sprite_id in SPRITE_HUMANOID else STEP_OTHER


## Helden-Figur (Sprung bei Marke − 0x0D)
static func hero_marker(hero: Hero, marker: int) -> int:
	match marker:
		MARK_PARRY, MARK_ATTACK:
			return HERO_WEAPON[melee_category(hero)]
		MARK_USE_ITEM:
			return HERO_USE_ITEM
		MARK_SHOOT:
			return SHOOT
	return 0


## Waffengattung: 0–3 der heilen Waffe in der rechten Hand, sonst −1
static func melee_category(hero: Hero) -> int:
	var item: Item = hero.body.get(Hero.RIGHT_HAND_SLOT) if hero != null else null
	if item is Weapon and not (item as Weapon).broken and (item as Weapon).weapon_category <= 3:
		return (item as Weapon).weapon_category
	return -1


## Gegner-Figur (Sprung bei Marke − 0x0C): Sterben, Parade, Angriff, Schuss
static func enemy_marker(sprite: int, animal: bool, marker: int) -> int:
	match marker:
		MARK_DIE:
			if animal:
				return 0x4D
			if sprite in SPRITE_DEMON:
				return 0x4F
			if sprite == SPRITE_HARPY:
				return 0x76
			return 0x4C if sprite in SPRITE_HUMANOID else 0x4D
		MARK_PARRY, MARK_ATTACK:
			var attack := marker == MARK_ATTACK
			if sprite in SPRITE_BIG_CAT:
				return 0x66
			if sprite == SPRITE_SWAMP_RAT:
				return 0x68
			if sprite == SPRITE_ZANT:
				return 0x89 if attack else 0x8B
			if sprite in SPRITE_DEMON:
				return 0x67
			if sprite == SPRITE_FIRE_SPIRIT:
				return 0x85
			if sprite == SPRITE_HARPY:
				return 0x7D
			if sprite == SPRITE_STRANGLER:
				return 0x7E if attack else 0x8A
			if sprite in SPRITE_CANINE:
				return 0x7F
			return 0x78 if animal else 0x7A
		MARK_SHOOT:
			return SHOOT
	return 0


## Sonderfigur mit eigenem Abspieler (`marks`: `FIRE_DEMON_MARKS` oder `DRAGON_MARKS`)
static func special_marker(marks: Dictionary, marker: int) -> void:
	if marks.has(marker):
		Audio.play_fx(marks[marker])


## Zufälliges Stöhnen eines getroffenen Helden (51 : 49)
static func grunt() -> int:
	return GRUNT_1 if randi_range(0, 99) < 51 else GRUNT_2


## Klang zu einer Nummer (null = gibt es nicht, z. B. leerer Eintrag oder noch nicht exportiert)
static func stream(id: int) -> AudioStream:
	var entry := SoundLibrary.get_default().by_id(id)
	return entry.stream() if entry != null else null
