class_name Dsa1Import
extends RefCounted
## Import von Helden aus *Die Schicksalsklinge* (G13.1c, G20.5): liest einen DSA1-Spielstand (`*.GAM`) und wandelt die
## Helden der Gruppe so um wie das Original. Herleitung, Tabellen und Abweichungen: `docs/regeln/IMPORT_DSA1.md`.
##
##     var result := Dsa1Import.read_file(path)
##     if result.error.is_empty():
##         for entry: Dsa1Import.Entry in result.entries: … entry.hero …
##
## **Behobene Fehler des Originals** (Nutzerentscheidung 02.12.2026): die Kampfart (DSA1 0x79) wird nicht übernommen
## (B-51), Gegenstand 191 (DSA1 „Dokument“, in Sternenschweif das Rezeptbuch) wird gelöscht, die Magieresistenz bleibt
## der Grundwert ohne die Gegenstandsboni der Schicksalsklinge (B-54; der Port rechnet sie aus der Ausrüstung). Den
## Spielmodus (B-57) wählt der Startbildschirm. Das Geld begrenzt Regelschalter A68 wie im Original.

## Ein umgewandelter Held mit allem, was der Importbildschirm zeigt
class Entry:
	extends RefCounted
	var hero: Hero
	## Das Portrait aus der Schicksalsklinge (32 × 32, Palette `PALETTE`)
	var portrait_image: Image
	## CHEADS-Nummer über die Prüfsumme, -1 = kein Motiv erkannt
	var matched_head := -1
	## Nicht übernommene Gegenstände als Namen (Schicksalsklinge)
	var removed: PackedStringArray = []
	## Geld laut Spielstand (Heller, vor der Begrenzung)
	var original_money := 0


## Ergebnis eines Imports: die Helden (höchstens sechs) und die Gruppenkasse, sonst `error`
class Result:
	extends RefCounted
	var entries: Array[Entry] = []
	var purse := 0
	var error := ""


const HEADER := "DSA VERSION"
## Byte 0x0E der Versionsbytes: Fassung des DSA1-Programms → Heldengröße
const RECORD_SIZES := {1: 0x6CA, 2: 0x6DA, 3: 0x6DA}
## Dateiposition der angehängten Helden
const HEROES_POINTER := 0x10
## DSA1-Zeitgeber: 100 Einträge zu 8 Byte (Dauer int32, Heldenoffset uint16, Zeitgeber-Kennung, Wert)
const TIMERS := 0xF8
const TIMER_COUNT := 100
const MAX_HEROES := 6

## Felder der Heldenstruktur (Fassung 2/3; Fassung 1 hat keinen Anzeigenamen und liegt 0x10 davor)
const NAME := 0x10
const TYPE := 0x21
const GENDER := 0x22
const MONEY := 0x2C
const ATTRIBUTES := 0x34
const NEGATIVE := 0x49
const MR := 0x66
const ATPA_BASE := 0x67
const AT := 0x68
const PA := 0x6F
const TIMER_ID := 0x7B
const NPC_ID := 0x89
const GROUP_POS := 0x8A
const FLAGS1 := 0xAA
const FLAGS2 := 0xAB
const DISEASES := 0xAE
const POISONS := 0xD6
const SKILLS := 0x108
const SKILL_COUNT := 52
const SKILL_RISE := 0x13C
const SPELLS := 0x13E
const SPELL_RISE := 0x193
const INVENTORY := 0x196
const SLOT_SIZE := 14
const SLOTS := 23
const PORTRAIT := 0x2DA
const PORTRAIT_EDGE := 32

## DSA1-Platz → Engine-Platz: Kopf, Arme, Körper → Torso, rechte Hand, linke Hand, Beine, Füße; der
## Rucksack 0–15 → 15–30
const BODY_MAP: Array[int] = [0, 1, 10, 3, 12, 5, 14]
## Gelöscht: die Gegenstände der Schicksalsklinge, deren Nummer in Sternenschweif etwas anderes ist; dazu
## alle ab 250, Magierstab und Hexenbesen (die neu kommen) und 191 (Fehler des Originals, siehe oben)
const REMOVED: Array[int] = [29, 120, 164, 170, 176, 179, 181, 187, 191, 192, 194, 195, 201, 208, 209, 210, 211, 212,
	219, 221, 222, 224, 225, 235, 247, 133, 140]
const FIRST_INVALID := 250
## Namen in der Schicksalsklinge für die Meldung, was nicht mitkommt
const DSA1_NAMES := {  # TR
	29: "Schriftrolle", 120: "Schleuder", 164: "Knochen mit Rune", 170: "Dokument", 176: "Schuldbuch",
	179: "Orkdokument", 181: "Grimring", 187: "Schreiben von Jarda", 191: "Dokument", 192: "Seekarte",
	194: "Schlüssel", 195: "Goldener Schlüssel", 201: "Platinschlüssel", 208: "Schlüssel", 209: "Eisenschlüssel",
	210: "Eisenschlüssel", 211: "Roter Schlüssel", 212: "Bronzeschlüssel", 219: "Goldschlüssel", 221: "Beutel",
	222: "Buch", 224: "Buch", 225: "Kristall", 235: "Empfehlungsschreiben", 247: "Empfehlungsschreiben",
	250: "Dukaten", 251: "Pfeile", 252: "Bolzen",
}
const STAFF := 133
const BROOM := 140
## Mengen, die das Original richtet: Schreibzeug immer 10, Harfe, Flöte, Öl, Laute mindestens 1
const WRITING_SET := 36
const AT_LEAST_ONE: Array[int] = [37, 41, 46, 95]
## Was aus den Händen auf die neuen Plätze rückt, wenn diese frei sind: Kraftgürtel und Totenkopfgürtel an
## den Gürtel, 196 an den Kopf, Silberschmuck und Stirnreif blau an den Hals
const HAND_MOVES := {183: "14_BellySlot", 182: "14_BellySlot", 196: "00_HeadSlot", 215: "07_NeckSlot",
	217: "07_NeckSlot"}
## MR-Boni, die die Schicksalsklinge in den Grundwert rechnet (seg050, Stufenanstieg): Stirnreif blau am Kopf,
## roter Ring in der linken Hand, blaues Amulett im Gepäck
const DSA1_MR_ITEMS := {217: [0, 2], 165: [4, 2], 163: [-1, 5]}

## Prüfsummen der 62 DSA1-Köpfe (STAR.DAT HSUMS.DAT, `tools/erschaffung_godot.py`)
const HSUMS := "res://assets/nlt/characters/hsums.json"
## Lage der Köpfe je Bildgruppe in HSUMS (männlich, weiblich; weiblich endet beim nächsten männlichen)
const HSUMS_MALE: Array[int] = [0, 0, 6, 12, 18, 24, 30, 36, 42, 48, 54, 62]
const HSUMS_FEMALE: Array[int] = [0, 3, 9, 15, 21, 27, 34, 37, 46, 51, 58]
## Palette der DSA1-Köpfe: Farben 0x20–0x3F der Schicksalsklinge,
## 6 Bit je Kanal. Sternenschweif kennt sie nicht.
const PALETTE_6BIT: PackedByteArray = [
	0x00, 0x00, 0x00, 0x00, 0x00, 0x3f, 0x00, 0x00, 0x24, 0x3c, 0x30, 0x28, 0x3c, 0x2c, 0x24, 0x3c, 0x28, 0x1c,
	0x38, 0x24, 0x18, 0x34, 0x20, 0x14, 0x30, 0x1c, 0x14, 0x28, 0x18, 0x10, 0x24, 0x14, 0x0c, 0x1c, 0x10, 0x0c,
	0x18, 0x0c, 0x08, 0x14, 0x0c, 0x08, 0x38, 0x38, 0x38, 0x30, 0x30, 0x30, 0x2c, 0x2c, 0x2c, 0x28, 0x28, 0x28,
	0x20, 0x20, 0x20, 0x1c, 0x1c, 0x1c, 0x14, 0x14, 0x14, 0x10, 0x10, 0x10, 0x00, 0x3f, 0x00, 0x00, 0x24, 0x00,
	0x3c, 0x38, 0x00, 0x34, 0x2c, 0x00, 0x28, 0x20, 0x00, 0x3c, 0x18, 0x10, 0x30, 0x10, 0x08, 0x24, 0x0c, 0x04,
	0x10, 0x08, 0x04, 0x3c, 0x3c, 0x3c]
const PALETTE_FIRST := 0x20
## Dateiname der übernommenen Portraits im Ordner `portraits` (bleiben danach für alle Helden wählbar)
const PORTRAIT_PREFIX := "dsa1_"

## Kampffigur je Klasse (wie `tools/chr.py` KAMPFFIGUR)

## Zeichensatz der Namen (Codepage 437, nur was in Namen vorkommt)
const CP437 := {0x81: "ü", 0x84: "ä", 0x8E: "Ä", 0x94: "ö", 0x99: "Ö", 0x9A: "Ü", 0xE1: "ß"}

const TEXT_NOT_SAVE := "Das ist kein Spielstand von „Die Schicksalsklinge“."
const TEXT_VERSION := "Diese Fassung des Spielstands kennt der Import nicht (%d)."
const TEXT_NO_HEROES := "In diesem Spielstand ist keine Gruppe mit Helden."
const TEXT_READ := "Die Datei ließ sich nicht lesen."


## Einen DSA1-Spielstand von der Platte lesen
static func read_file(path: String) -> Result:
	var data := FileAccess.get_file_as_bytes(path)
	if data.is_empty():
		var result := Result.new()
		result.error = I18n.t(TEXT_READ)
		return result
	return read_bytes(data)


## Einen DSA1-Spielstand aus seinen Bytes lesen
static func read_bytes(data: PackedByteArray) -> Result:
	var result := Result.new()
	if data.size() < TIMERS + TIMER_COUNT * 8 or data.slice(0, HEADER.length()).get_string_from_ascii() != HEADER \
			or data[0x0D] != 1:
		result.error = I18n.t(TEXT_NOT_SAVE)
		return result
	var version: int = data[0x0E]
	if not RECORD_SIZES.has(version):
		result.error = I18n.t(TEXT_VERSION) % version
		return result
	var size: int = RECORD_SIZES[version]
	var timers := data.slice(TIMERS, TIMERS + TIMER_COUNT * 8)
	var start := data.decode_u32(HEROES_POINTER)
	var position := start
	var purse_copy := 0
	while position + size <= data.size() and result.entries.size() < MAX_HEROES:
		var record := data.slice(position, position + size)
		position += size
		if version == 1:
			record = _normalize_v1(record)
		if record[GROUP_POS] == 0 or record[NPC_ID] != 0:
			continue
		var entry := convert_hero(record, timers, version == 1)
		result.entries.append(entry)
	if result.entries.is_empty():
		result.error = I18n.t(TEXT_NO_HEROES)
		return result
	# Jeder Held trägt eine Kopie der Gruppenkasse; das Original begrenzt sie je Held auf 1000 Heller, die Summe ist
	# die neue Kasse (GARIK3: fünf Helden, 5000 Heller). Ohne Begrenzung gilt die Kasse einmal.
	for entry in result.entries:
		purse_copy = maxi(purse_copy, entry.original_money)
	if Settings.rules.dsa1_import_money_cap:
		for entry in result.entries:
			result.purse += clampi(entry.original_money, 0, 1000) if entry.original_money >= 0 else 1000
	else:
		result.purse = maxi(purse_copy, 0)
	return result


## Fassung 1 (Heldengröße 0x6CA) hat keinen Anzeigenamen: Name verdoppeln, dann liegt alles wie in Fassung 2/3
## (alle Felder 0x10 vor denen von Fassung 2/3, Portrait bei 0x2CA). Vermutung, ohne Beispieldatei geprüft.
static func _normalize_v1(record: PackedByteArray) -> PackedByteArray:
	var result := record.slice(0, NAME)
	result.append_array(record.slice(0, NAME))
	result.append_array(record.slice(NAME))
	return result


## Einen Helden umwandeln (Struktur wie Fassung 2/3)
static func convert_hero(source: PackedByteArray, timers: PackedByteArray, short_portrait := false) -> Entry:
	var b := source.duplicate()
	_undo_timers(b, timers)
	# „Phantom gesehen“ und „ermutigt“ gelten nicht weiter
	b[FLAGS2] = b[FLAGS2] & ~0x90
	var entry := Entry.new()
	var hero := Hero.new()
	entry.hero = hero
	hero.character_name = _name(b)
	hero.hero_class = clampi(b[TYPE], 0, Hero.HeroClass.WOOD_ELF) as Hero.HeroClass
	hero.gender = Hero.Gender.FEMALE if b[GENDER] != 0 else Hero.Gender.MALE
	hero.voice_gender = hero.gender
	hero.height_cm = b[0x23]
	hero.body_weight_ounces = b.decode_u16(0x24)
	hero.deity = clampi(b[0x26], 0, Hero.Deity.size() - 1) as Hero.Deity
	hero.level = b[0x27]
	hero.adventure_points = b.decode_u32(0x28)
	entry.original_money = b.decode_s32(MONEY)
	# Eigenschaften: zurück auf den Grundwert; Boni der Ausrüstung kommen beim Anlegen
	var attributes: Dictionary[String, int] = {}
	for i in Character.ATTRIBUTES.size():
		attributes[Character.ATTRIBUTES[i]] = b[ATTRIBUTES + 3 * i]
	hero.attributes = attributes
	hero.attribute_mods = {}
	var negative: Dictionary[String, int] = {}
	for i in Hero.NEGATIVE_ATTRIBUTES.size():
		negative[Hero.NEGATIVE_ATTRIBUTES[i]] = b[NEGATIVE + 3 * i]
	hero.negative_attributes = negative
	hero.negative_attribute_mods = {}
	hero.max_life = b.decode_s16(0x5E)
	hero.life = b.decode_s16(0x60)
	hero.max_astral = b.decode_s16(0x62)
	hero.astral_energy = b.decode_s16(0x64)
	hero.life_loss = b.decode_s8(0x7A)
	hero.hunger = clampi(b[0x7F], 0, 100)
	hero.thirst = clampi(b[0x80], 0, 100)
	var flags: int = b[FLAGS1]
	hero.dead = flags & 0x01 != 0
	hero.petrified = flags & 0x04 != 0
	hero.unconscious = flags & 0x40 != 0
	_read_afflictions(b, hero)
	# Talente und Zauber in der Reihenfolge der Engine
	var skills: Dictionary[String, int] = {}
	for i in SKILL_COUNT:
		var talent := Database.talent_by_index(i)
		if talent != null:
			skills[talent.talent_name] = b.decode_s8(SKILLS + i)
	hero.skills = skills
	hero.skill_increases = b.decode_s8(SKILL_RISE)
	var spells: Dictionary[String, int] = {}
	for spell in Database.spells():
		spells[spell.spell_name] = b.decode_s8(SPELLS + spell.number - 1)
	hero.spells = spells
	hero.spell_increases = b.decode_s8(SPELL_RISE)
	hero.magic_school = b[0x194]
	hero.staff_spell = b[0x195]
	# Attacke und Parade: gespeicherter gemeinsamer Grundwert → Grundwerte des Ports, Verteilung bleibt (wie chr.py)
	hero.attack_base = b[ATPA_BASE]
	hero.parry_base = b[ATPA_BASE]
	var attack_values: Dictionary[String, int] = {}
	var parry_values: Dictionary[String, int] = {}
	for i in Hero.WEAPON_TYPE_NAMES.size():
		attack_values[Hero.WEAPON_TYPE_NAMES[i]] = b.decode_s8(AT + i)
		parry_values[Hero.WEAPON_TYPE_NAMES[i]] = b.decode_s8(PA + i)
	hero.attack_values = attack_values
	hero.parry_values = parry_values
	hero.update_attack_base()
	hero.update_parry_base()
	hero.attack_style = Hero.AttackStyle.NORMAL
	# Magieresistenz: der Grundwert ohne die Gegenstandsboni, die die Schicksalsklinge eingerechnet hat
	hero.magic_resistance = b.decode_s8(MR) - _dsa1_mr_bonus(b)
	hero.armour = 0
	hero.encumbrance = 0
	_read_inventory(b, entry)
	_give_class_item(entry)
	_tidy_body(entry)
	hero.figure = load_figure(hero)
	hero.update_movement_points()
	# Portrait: Motiv über die Prüfsumme, sonst das alte Bild
	var pixels := b.slice(PORTRAIT, PORTRAIT + PORTRAIT_EDGE * PORTRAIT_EDGE)
	entry.portrait_image = portrait_image(pixels)
	entry.matched_head = match_head(pixels, b[TYPE], b[GENDER] != 0, 0x300 if short_portrait else 0x400)
	if entry.matched_head >= 0:
		hero.portrait_source = PortraitCatalog.nlt_source(entry.matched_head)
	return entry


## Name: Anzeigename klein geschrieben, der erste Buchstabe groß („ARBOSCH“ → „Arbosch“)
static func _name(b: PackedByteArray) -> String:
	var text := ""
	for i in 16:
		var c: int = b[NAME + i]
		if c == 0:
			break
		text += CP437.get(c, String.chr(c) if c < 128 else "?")
	text = text.strip_edges().to_lower()
	return text.left(1).to_upper() + text.substr(1)


## Laufende Zeitgeber der Schicksalsklinge rückgängig machen: Wert vom Heldenfeld abziehen
static func _undo_timers(b: PackedByteArray, timers: PackedByteArray) -> void:
	var id: int = b[TIMER_ID]
	if id == 0:
		return
	for i in TIMER_COUNT:
		var o := i * 8
		if timers.decode_s32(o) == 0 or timers[o + 6] != id:
			continue
		var offset := timers.decode_u16(o + 4)
		if offset < b.size():
			b[offset] = (b[offset] - timers.decode_s8(o + 7)) & 0xFF


## Krankheiten (7) und Gifte (9): je 5 Byte, Byte 0 = -1 aktiv, 1 = Genesung (wie Sternenschweif)
static func _read_afflictions(b: PackedByteArray, hero: Hero) -> void:
	var diseases: Dictionary[int, Affliction] = {}
	for number in range(1, 8):
		var affliction := _affliction(b, DISEASES + number * 5)
		if affliction != null:
			diseases[number] = affliction
	hero.diseases = diseases
	var poisons: Dictionary[int, Affliction] = {}
	for number in range(1, 10):
		var affliction := _affliction(b, POISONS + number * 5)
		if affliction != null:
			poisons[number] = affliction
	hero.poisons = poisons


static func _affliction(b: PackedByteArray, o: int) -> Affliction:
	var state := b.decode_s8(o)
	if state != -1 and state != 1:
		return null
	var affliction := Affliction.new()
	affliction.state = Affliction.State.ACTIVE if state == -1 else Affliction.State.RECOVERING
	affliction.counter = b.decode_s8(o + 1)
	affliction.taken_kk = b.decode_s8(o + 2)
	affliction.taken_ge = b.decode_s8(o + 3)
	affliction.onset_done = b[o + 4] & 1 != 0
	affliction.diagnosed = b[o + 4] & 2 != 0
	return affliction


static func _slot_item(b: PackedByteArray, slot: int) -> int:
	return b.decode_s16(INVENTORY + slot * SLOT_SIZE)


static func _dsa1_mr_bonus(b: PackedByteArray) -> int:
	var bonus := 0
	for item_index: int in DSA1_MR_ITEMS:
		var where: int = DSA1_MR_ITEMS[item_index][0]
		var carried := false
		for slot in SLOTS:
			if _slot_item(b, slot) == item_index and (where < 0 or slot == where):
				carried = true
		if carried:
			bonus += int(DSA1_MR_ITEMS[item_index][1])
	return bonus


## Platzname im Port zu einem DSA1-Platz
static func _target_slot(slot: int) -> String:
	if slot < BODY_MAP.size():
		return Hero.ENGINE_BODY_SLOTS[BODY_MAP[slot]]
	return Hero.BACKPACK_SLOTS[slot - BODY_MAP.size()]


## Gegenstände übernehmen: Nummer, Anzahl, Zustand; Löschliste und Mengen wie im Original
static func _read_inventory(b: PackedByteArray, entry: Entry) -> void:
	for slot in SLOTS:
		var o := INVENTORY + slot * SLOT_SIZE
		var index := b.decode_s16(o)
		if index == 0:
			continue
		if index < 0 or index >= FIRST_INVALID or index in REMOVED:
			if index != STAFF and index != BROOM:
				entry.removed.append(I18n.t(DSA1_NAMES.get(index, "Gegenstand %d" % index)))
			continue
		var template := Database.item(index)
		if template == null:
			entry.removed.append(I18n.t("Gegenstand %d") % index)
			continue
		# Das Original liest die Anzahl als Byte
		var count := b.decode_s8(o + 2)
		if template.stackable and count <= 0:
			count = 1
		elif index == WRITING_SET:
			count = 10
		elif index in AT_LEAST_ONE and count < 1:
			count = 1
		elif not template.stackable:
			count = maxi(count, 1) if count != 0 else 1
		entry.hero.set_slot(_target_slot(slot), _item_state(template, b, o), count)


## Eigenes Exemplar, wenn der Gegenstand einen Zustand trägt: zerbrochen (Merker Bit 0), Bruchfaktor (+6), Abnutzung
## (+7), als magisch erkannt (Bit 7). Füllstand des Wasserschlauchs (Bit 1/2) und Gifte (Bit 5/6) bleiben weg.
static func _item_state(template: Item, b: PackedByteArray, o: int) -> Item:
	var flags: int = b[o + 4]
	var break_factor := b.decode_s8(o + 6)
	var wear := b.decode_s8(o + 7)
	var weapon := template as Weapon
	var armour := template as Armour
	var changed := flags & 0x81 != 0 and (weapon != null or armour != null or flags & 0x80 != 0)
	changed = changed or (weapon != null and break_factor != weapon.break_factor) or (armour != null and wear > 0)
	if not changed:
		return template
	var item := template.duplicate() as Item
	if flags & 0x80 != 0:
		item.magic_known = true
	if item is Weapon:
		(item as Weapon).broken = flags & 1 != 0
		(item as Weapon).break_factor = break_factor
	elif item is Armour:
		(item as Armour).broken = flags & 1 != 0
		(item as Armour).wear = maxi(wear, 0)
	return item


## Magier bekommen einen neuen Magierstab, Hexen einen neuen Besen in die rechte Hand; ist das Gepäck voll, räumt das
## Original Rucksackplätze von vorn (Magier immer den ersten, Hexen den nächsten). Ist die rechte Hand frei (der alte Stab
## bzw. Besen lag dort und ist gelöscht), kommt der neue gleich dorthin: Das Original räumte bei vollem Rucksack trotzdem den
## ersten Platz (Bugfix-Fassung 165)
static func _give_class_item(entry: Entry) -> void:
	var hero := entry.hero
	var index := STAFF if hero.hero_class == Hero.HeroClass.MAGE else (BROOM if hero.hero_class == Hero.HeroClass.WITCH \
		else 0)
	if index == 0 or Database.item(index) == null:
		return
	if hero.item_at(Hero.RIGHT_HAND_SLOT) == null:
		hero.set_slot(Hero.RIGHT_HAND_SLOT, Database.item(index))
		return
	var clear := 0
	while not hero.add_to_backpack(Database.item(index)):
		var slot := Hero.BACKPACK_SLOTS[clear]
		if hero.item_at(slot) != null:
			entry.removed.append(hero.item_at(slot).item_name)
		hero.set_slot(slot, null)
		if hero.hero_class == Hero.HeroClass.WITCH:
			clear += 1
	_move(hero, hero.slot_of(index), Hero.RIGHT_HAND_SLOT)


## Was am Körper nicht erlaubt ist, kommt in den Rucksack oder wird gegen ein erlaubtes gleicher Art getauscht; ohne
## Platz bleibt es zurück. Danach rücken Gürtel, Schmuck und Stirnreif aus den Händen auf ihre Plätze.
static func _tidy_body(entry: Entry) -> void:
	var hero := entry.hero
	for engine_slot in 15:
		var slot := Hero.ENGINE_BODY_SLOTS[engine_slot]
		var item := hero.item_at(slot)
		if item == null or hero.can_use_item(item):
			continue
		var free := ""
		var swapped := false
		for pack_slot in Hero.BACKPACK_SLOTS:
			var other := hero.item_at(pack_slot)
			if other == null:
				if free.is_empty():
					free = pack_slot
			elif _same_kind(other, item) and hero.can_use_item(other):
				_move(hero, slot, pack_slot)
				swapped = true
				break
		if swapped:
			continue
		if free.is_empty():
			entry.removed.append(item.item_name)
			hero.set_slot(slot, null)
		else:
			_move(hero, slot, free)
	for hand: String in [Hero.RIGHT_HAND_SLOT, Hero.HANDS[1]]:
		var item := hero.item_at(hand)
		if item != null and HAND_MOVES.has(item.item_index) and hero.item_at(HAND_MOVES[item.item_index]) == null:
			_move(hero, hand, HAND_MOVES[item.item_index])


## Gleiche Art (ITEMS.DAT Byte 2): gleiche Klasse und gleicher Rüstungs- bzw. Waffentyp
static func _same_kind(a: Item, b: Item) -> bool:
	if a.get_script() != b.get_script():
		return false
	if a is Armour:
		return (a as Armour).armour_type == (b as Armour).armour_type
	if a is Weapon:
		return (a as Weapon).weapon_skill == (b as Weapon).weapon_skill
	return true


## Zwei Plätze tauschen
static func _move(hero: Hero, from: String, to: String) -> void:
	if from.is_empty() or from == to:
		return
	var item := hero.item_at(from)
	var count := hero.count_at(from)
	var other := hero.item_at(to)
	var other_count := hero.count_at(to)
	hero.set_slot(from, null)
	hero.set_slot(to, null)
	hero.set_slot(to, item, count)
	if other != null:
		hero.set_slot(from, other, other_count)


## --- Portraits ----------------------------------------------------------------------------------

## CHEADS-Nummer zum alten Bild: Summe der Bildbytes in HSUMS suchen, im Bereich für Klasse und Geschlecht;
## -1 = kein Treffer (das Original nimmt dann das erste Bild der Gruppe, der Port das alte Bild)
static func match_head(pixels: PackedByteArray, type: int, female: bool, length := 0x400) -> int:
	var sums := _hsums()
	if sums.is_empty():
		return -1
	var total := 0
	for i in mini(length, pixels.size()):
		total += pixels.decode_s8(i)
	var group := clampi(type, 0, PortraitCatalog.ELF_GROUP)
	var first := HSUMS_FEMALE[group] if female else HSUMS_MALE[group]
	var end := HSUMS_MALE[group + 1] if female else HSUMS_FEMALE[group]
	for i in range(first, mini(end, sums.size())):
		if int(sums[i]) == total:
			var base := PortraitCatalog.FEMALE_FIRST[group] if female else PortraitCatalog.MALE_FIRST[group]
			return base + i - first
	return -1


static var _sums_cache: Array = []


static func _hsums() -> Array:
	if _sums_cache.is_empty() and FileAccess.file_exists(HSUMS):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(HSUMS))
		if data is Dictionary and data.get("summen") is Array:
			_sums_cache = data.summen
	return _sums_cache


## Das alte Portrait als Bild (Farben 0x20–0x3F der DSA1-Palette; andere Werte kommen nicht vor und werden schwarz)
static func portrait_image(pixels: PackedByteArray) -> Image:
	var rgb := PackedByteArray()
	rgb.resize(PORTRAIT_EDGE * PORTRAIT_EDGE * 3)
	for i in mini(pixels.size(), PORTRAIT_EDGE * PORTRAIT_EDGE):
		var c: int = pixels[i] - PALETTE_FIRST
		if c < 0 or c * 3 >= PALETTE_6BIT.size():
			continue
		for k in 3:
			@warning_ignore("integer_division")
			rgb[i * 3 + k] = PALETTE_6BIT[c * 3 + k] * 255 / 63
	return Image.create_from_data(PORTRAIT_EDGE, PORTRAIT_EDGE, false, Image.FORMAT_RGB8, rgb)


## Das alte Portrait in den Ordner `portraits` legen (bleibt danach wählbar) und dem Helden geben. Ein gleiches Bild
## wird wiederverwendet, ein anderes mit demselben Namen bekommt eine Nummer.
static func use_old_portrait(entry: Entry) -> void:
	var file := save_old_portrait(entry)
	if not file.is_empty():
		entry.hero.portrait_wounded_source = ""
		entry.hero.portrait_source = PortraitCatalog.custom_source(file)


static func save_old_portrait(entry: Entry) -> String:
	var stem := PORTRAIT_PREFIX + entry.hero.character_name.to_lower().validate_filename().replace(" ", "_")
	var png := entry.portrait_image.save_png_to_buffer()
	var directory := PortraitCatalog.directory()
	for n in 100:
		var file := stem + ("" if n == 0 else "_%d" % (n + 1)) + ".png"
		var path := directory.path_join(file)
		if FileAccess.file_exists(path):
			if FileAccess.get_file_as_bytes(path) == png:
				return file
			continue
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out == null:
			return ""
		out.store_buffer(png)
		out.close()
		return file
	return ""


## Das Motiv aus Sternenschweif (über die Prüfsumme) bzw., ohne Treffer, das alte Bild
static func use_matched_portrait(entry: Entry) -> void:
	if entry.matched_head < 0:
		use_old_portrait(entry)
		return
	entry.hero.portrait_wounded_source = ""
	entry.hero.portrait_source = PortraitCatalog.nlt_source(entry.matched_head)


## Kampffigur nach Klasse und Geschlecht (auch nach einem Wechsel des Geschlechts)
static func load_figure(hero: Hero) -> IsoFigure:
	return hero.class_figure()
