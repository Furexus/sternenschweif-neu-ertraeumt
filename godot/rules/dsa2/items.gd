class_name ItemsDSA2
extends ItemRules
## Gegenstandsregeln nach DSA2, Teil `items` von `RulesetDSA2`:
## - Körperplätze (`docs/regeln/GEGENSTAENDE.md`): erst die Klasse
##   (GLOBL 243), dann der Platz (GLOBL 244), zuletzt der
##   Zweihänder (GLOBL 247). Rucksackplätze nehmen alles.
## - Anschauen (Auge im Charakterbildschirm): Name, Waffen- bzw. Rüstungswerte, Zustand,
##   Inhalt von Schlüsselbund und Rezeptbuch, Gewicht (ITEM.LTX). Noch nicht: Abnutzung von Schuhen
##   (Platz 14) und Rüstung, erkannte Magie.
## - Benutzen (`item_effect` und seine 19 Handler, `docs/regeln/USE_BEDINGUNGEN.md` „Benutzen
##   nach DSA2“). Essen, Trinken und Gifte übernimmt `ConsumeDSA2`, Schlüsselbund und Rezeptbuch
##   `ItemCollectionsDSA2`. Die Zaubergegenstände (Handler 1, 4, 5, 7, 13) sprechen ihren Spruch
##   ohne Probe und AE über `GameState.rules.magic`, im Kampf über die Kampffenster
##   (`cast_item_spell`, `arrivals_text`); jede Benutzung kostet eine Anwendung.
## - Licht brennt ab: je Viertelstunde.

## Höchstens so viele Stück auf einem Platz; was beim Zusammenlegen darüber geht, bleibt liegen
const MAX_STACK := 99
## Proviant verteilt die Gruppe reihum (`give_group`)
const PROVISIONS := 45
const MIRROR := 34
const GROOM_SKILL := "Betoeren"
const GROOM_SECONDS := 600
const GROOMED_SECONDS := 6 * 3600
const GROOM_CHARISMA_SECONDS := 3600
const GLOBL_CANNOT_USE := 243     # falsche Klasse
const GLOBL_WRONG_PLACE := 244    # falscher Platz am Körper
const GLOBL_VERB_PLURAL := 245    # „können“
const GLOBL_VERB := 246           # „kann“
const GLOBL_TWO_HANDED := 247     # Zweihänder, andere Hand belegt

## Handler je `Item.use_effect_index` (der Subtyp benutzbarer Gegenstände in ITEMS.DAT)
enum Handler { CONSUME, ARCANO_RING, RECIPE, DOCUMENT, ARMATRUTZ_CIRCLET, FLIM_FLAM_AMULET,
	BURNING_TORCH, IGNIFAXIUS_RING, WEAPON_POISON, POISON, INSTRUMENT, MAGIC_BOOK, LIGHT, HEADBAND,
	RECIPE_COPY, RECIPE_BOOK, FIRE_POWDER, KEY, HEATHER, WHETSTONE }
## Anwendungen, die ein Gegenstand je Handler beim Aufnehmen bekommt
const CHARGES: Array[int] = [0, 5, 1, 1, 3, 6, 1, 3, 1, 1, 1, 1, 1, 10, 10, 1, 1, 1, 1, 1]
## Sprüche der Zaubergegenstände: Ring rot Arcano, Stirnreif Armatrutz, Amulett grün Flim Flam, Ring
## silber Ignifaxius
const ITEM_SPELLS := {Handler.ARCANO_RING: 61, Handler.ARMATRUTZ_CIRCLET: 62,
	Handler.FLIM_FLAM_AMULET: 82, Handler.IGNIFAXIUS_RING: 53}
## Nur im Kampf zu benutzen (USE 21)
const FIGHT_ONLY: Array[Handler] = [Handler.ARMATRUTZ_CIRCLET, Handler.IGNIFAXIUS_RING, Handler.HEADBAND]

## Licht: Fackel und Laterne, brennend; Öl, Zunderkästchen; Brenndauer in Viertelstunden
const TORCH := 65
const BURNING_TORCH := 22
const LANTERN := 25
const BURNING_LANTERN := 249
const OIL := 41
const TINDERBOX := 85
const TORCH_QUARTERS := 10
const LANTERN_QUARTERS := 100
const QUARTER_HOUR := 900
const HYLAILER_FIRE := 239
const BRONZE_BOTTLE := 42
## Rezepte mit dem Text ihres Erzeugnisses (USE.LTX)
const RECIPE_PRODUCTS := {167: 4, 169: 5, 202: 6, 203: 7, 204: 8, 205: 9, 206: 10, 186: 11, 240: 12,
	242: 13, 243: 14, 244: 15, 241: 16, 338: 119}
## Eigene Rezepte des Ports: das Erzeugnis als Text
const TEXT_CHARM_ELIXIR := "ein CH-Elixier (aus Schnaps, Finage, Alraune, Belmart und einer vierblättrigen Einbeere)"
const OWN_RECIPE_PRODUCTS := {405: TEXT_CHARM_ELIXIR}
## Dokumente mit eigenem Text (USE.LTX); 314 hat vier Seiten, die übrigen USE 18
const DOCUMENT_TEXTS := {297: [69], 314: [115, 116, 117, 118], 318: [72], 329: [94], 331: [96],
	332: [97], 336: [98], 346: [121]}
const RUNE_DOCUMENT := 299
## Dokumente mit Bild statt Text (Magistratsdokument 319, Sumpfrantzen-Schriftrolle 333) tragen es als
## `Item.document_image`; ebenso steht der Text der übrigen Dokumente in `Item.document_pages` (die
## Tabelle oben gilt nur noch für Gegenstände ohne eigene Seiten)
## Der Vinsalter (NPC 8) liest nichts umsonst
const TRANSLATOR_NPC := 8
const RUNE_SKILL := "Sprachen"
const RUNE_HANDICAP := 2
const RUNE_MINUTES := 30
## Merker, die Dokumente setzen
const DOCUMENT_FLAGS := {314: &"binge7_parchment_read", 336: &"game_noctrux_document_read",
	333: &"suempfe_rantzen_field_unlocked"}
const RUNE_FLAG := &"game_rune_document_deciphered"
## Dokument des Bannstrahlordens (297), A97 (T-34, Nutzerentscheidung 22.12.2026): Auf der verwischten letzten Seite steht ein
## beschlagnahmtes Rezept für Miasthmaticum (244). Wer sie entziffert (Lesen +4, 30 Minuten je Versuch), schreibt es ab
const FADED_DOCUMENT := 297
const FADED_SKILL := "Lesen"
const FADED_HANDICAP := 4
const FADED_MINUTES := 30
const FADED_AP := 10
const FADED_RECIPE := 244
const FADED_FLAG := &"gashok_order_document_recipe_found"
## Buch 246: Heptagon +2
const MAGIC_BOOK_SPELL := "Heptagon"
const MAGIC_BOOK_BONUS := 2
## Heidekraut: braucht die Sumpfrantze; 334 löst das Drachenvideo aus und nimmt Sumpfrantze,
## Heidekraut und Noctrux-Dokument
const HEATHER := 334
## Danach: USE 99/100, Drachenvideo, Agdan (NPC 5) schließt sich an, 350 AP für die Gruppe
const TEXT_AGDAN_CHANGES := 99
const TEXT_AGDAN_DESCRIPTION := 100
const DRAGON_VIDEO := "res://assets/nlt/video/DRAGEN.ogv"
## Sprache zum Drachenvideo: SPEECHCD 57 (ATMO05), im Original bei Bild 0x21 (Bildrückruf)
const DRAGON_VIDEO_SPEECH := [57]
const AGDAN := 5
const AGDAN_AP := 350
const SWAMP_RAT := 326
const NOCTRUX_DOCUMENT := 336
## Schleifstein: Bruchzähler −1, wenn er über dem Grundwert + 1 liegt; −99 heißt unzerbrechlich
const UNBREAKABLE := -99

## USE.LTX
const TEXT_PLURAL_NOT_USABLE := 0
const TEXT_NOT_USABLE := 1
const TEXT_USED_UP := 2
const TEXT_RECIPE := 17
const TEXT_DOCUMENT := 18
const TEXT_FIGHT_ONLY := 21
const TEXT_MAGIC_BOOK := 22
const TEXT_LANTERN_LIT := 23
const TEXT_NO_OIL := 24
const TEXT_NO_TINDER := 25
const TEXT_WHICH_LIGHT := 26
const TEXT_TORCH_LIT := 27
const TEXT_NOTHING_TO_LIGHT := 29
const TEXT_WHAT_TO_BURN := 62
const TEXT_NOT_BURNABLE := 63
const TEXT_HYLAILER := 65
const TEXT_CANNOT_NOW := 66
const TEXT_FIRE_POWDER := 71
const TEXT_DRINK := 82
const TEXT_APPLY := 84
const TEXT_WHAT_TO_DO := 85
const TEXT_SELECT_ITEM := 93
const TEXT_NOT_CONSCIOUS := 95
const TEXT_RUNES := 106
const TEXT_DECIPHER := 107
const TEXT_DECIPHERED := 108
const TEXT_NOT_DECIPHERED := 109
const TEXT_WHETSTONE := 111
const TEXT_HEATHER_UNKNOWN := 114
const TEXT_NO_SWAMP_RAT := 120
const TEXT_HEATHER_NOTHING := 124
const TEXT_TRANSLATOR := 125
const TEXT_NOT_YET := "Die Wirkung von %s ist im Port noch nicht umgesetzt."


var consume_rules: ConsumeDSA2
var collections: ItemCollectionsDSA2
## Die Fenster des laufenden `use`
var _windows: Object = null


func _init(ruleset_dice: Dice, conditions: ConditionRules) -> void:
	super(ruleset_dice)
	consume_rules = ConsumeDSA2.new(ruleset_dice, conditions)
	collections = ItemCollectionsDSA2.new()


# --- Anschauen -----------------------------------------------------------------------------------

const TEXT_KEYS := 0
const TEXT_RECIPES := 1
const TEXT_THESE_ARE := 2         # „Dies sind %s.“
const TEXT_THIS_IS := 3           # „Dies ist %s.“
const TEXT_UNUSABLE_NOTE := 7     # „(nicht verwendbar)“
const TEXT_WEIGHT := 8            # „Gewicht: %d Unzen.“
const TEXT_GROUP := 9             # „Gruppe: %s“
const TEXT_DAMAGE := 10           # „Trefferpunkte: %d - %d“
const TEXT_MODIFIERS := 11        # „Attackemalus: %d / Parademalus: %d“
const TEXT_ARMOUR := 12           # „Rüstschutz: %d / Behinderung: %d“
const TEXT_BROKEN := 13
const TEXT_MAGIC := 14            # „(magisch)“
const TEXT_DAMAGED := 15          # „(beschädigt)“ bei abgenutzter Rüstung
const TEXT_SHOES_NEW := 4         # Schuhwerk nach Abnutzung 1–3, 4–6 (5), 7–9 (6)
const TEXT_SHOES_PERFECT := 31    # „Sie sind in bestem Zustand.“
const FOOT_SLOT := "13_FootSlot"
const TEXT_POISONED := 16
const TEXT_STAFF := 17            # Stabzauber des Magierstabs
const TEXT_SLIGHTLY_DAMAGED := 19
const TEXT_BADLY_DAMAGED := 20
const TEXT_EMPTY := 21
const TEXT_ONE_PORTION := 22
const TEXT_GOLDEN_AXE := 25
const TEXT_TWO_PORTIONS := 26
const TEXT_SOME_POISONED := 27    # „(%d davon vergiftet)“
const TEXT_PHIAL := 28
const TEXT_PHIAL_READ := 29
const TEXT_PHIAL_END := 30
const GLOBL_SKILL_NAMES := 75
## Gegenstaende mit eigener Zeile (Itemnummern)
const SALAMANDER_STONES := [279, 252]   # mit bestimmtem Artikel
const KUKRIS_WEAPONS := [193, 200]      # immer vergiftet
## Rüstungsstücke ohne Anzeige „(beschädigt)“ (Gegenstände 50, 51, 312)
const NOT_WORN := [50, 51, 312]
const STAFF := 133
const GOLDEN_AXE := 258
const PHIAL := 341
const WATERSKINS := [30, 185]
## Talent fuer die Aufschrift der Phiole (Talent 40)
const LANGUAGES := "Sprachen"


## Der Text zum Anschauen von `count` Stueck `item` im Besitz von `hero`
func examine(hero: Hero, item: Item, count := 1, slot_name := "") -> String:
	if item == null:
		return _text(23)   # „Bitte zuerst einen zulässigen Gegenstand auswählen!“
	var stack := count > 1 and item.stackable
	var lines: Array[String] = []
	var title: String
	if stack or item.is_plural_name():
		title = _text(TEXT_THESE_ARE) % item.with_article(Item.Case.NOMINATIVE, false, true)
	elif item.item_index in SALAMANDER_STONES:
		title = _text(TEXT_THIS_IS) % item.with_article(Item.Case.NOMINATIVE, true)
	else:
		title = _text(TEXT_THIS_IS) % item.with_article()
	lines.append(title + collections.contents_text(item) + _shoes_note(slot_name, item))
	var values := _values(item)
	if not values.is_empty():
		lines.append("")
		lines.append_array(values)
	var notes := _notes(hero, item, count, stack)
	lines.append_array(notes)
	if item.item_index == Hero.CRESCENT_AMULET:
		lines.append("")
		lines.append(crescent_amulet_text())
	# A87 modern: ein erkannter Zaubergegenstand zeigt seine Wirkung statt des Hinweises (A85)
	var hint := ItemHints.effect(item)
	if hint.is_empty():
		hint = ItemHints.hint(item.item_index)
	if not hint.is_empty():
		lines.append("")
		lines.append(hint)
	if item.item_index == Hero.VOLCANIC_GLASS_DAGGER and not Settings.rules.druid_original:
		lines.append("")
		lines.append(I18n.t("In der Hand eines Druiden wird er zum Ritualdolch: magisch, TP +1, AT +1, PA +1."))
	if MagicDSA2.is_unholy(item):   # A97 modern (Z-16)
		lines.append("")
		lines.append(I18n.t("Von diesem Gegenstand geht eine unheilige Macht aus. Ein Destructibo könnte ihn vernichten – den Göttern zum Wohlgefallen."))
	if item.item_index == Hero.POWER_BELT and not Settings.rules.power_belt_permanent:
		lines.append("")
		var left := Hero.POWER_BELT_ACTIVATIONS - item.activations_used
		lines.append(I18n.t("Benutzt man den Gürtel, gibt er bis zum Ende des nächsten Kampfs KK +5 (noch %d Mal).") % left
			if left > 0 else I18n.t("Die Kraft dieses Gürtels ist erschöpft."))
	lines.append("")
	lines.append(_text(TEXT_WEIGHT) % (item.weight_ounces * (count if stack else 1)))
	return "\n".join(lines)


## Beschreibung des Mondsichelamuletts (Nutzerwunsch 12.12.2026, Forum B-07), mit Wirkung nur bei A78 modern
static func crescent_amulet_text() -> String:
	var text := I18n.t("Die Magie von Satinav fließt durch dieses Amulett, und es ist mit zahlreichen naturmagischen Symbolen übersät.")
	if not Settings.rules.crescent_amulet_without_effect:
		text += " " + I18n.t("Getragen stärkt es die Magieresistenz (MR +1); Hexen und Druiden gibt es zudem Astralenergie (AE +5).")
	return text


## Waffenwerte (nicht fuer gestapelte Geschosse) bzw. Ruestungswerte
func _values(item: Item) -> Array[String]:
	var lines: Array[String] = []
	if item is Weapon and not (item.stackable and (item as Weapon).weapon_skill != Weapon.WeaponSkill.THROWN):
		var weapon := item as Weapon
		lines.append(_text(TEXT_GROUP) % NltTexts.text("GLOBLTXT", GLOBL_SKILL_NAMES + weapon.weapon_skill))
		lines.append(_text(TEXT_DAMAGE) % [weapon.damage_dice_w6 + weapon.damage_bonus,
			weapon.damage_dice_w6 * 6 + weapon.damage_bonus])
		lines.append(_text(TEXT_MODIFIERS) % [weapon.attack_mod, weapon.parry_mod])
	elif item is Armour:
		var armour := item as Armour
		@warning_ignore("integer_division")
		var half := armour.encumbrance / 2
		lines.append(_text(TEXT_ARMOUR) % [armour.protection, armour.encumbrance])
		# die Behinderung halbiert auf AT und PA, der ungerade Rest auf die Parade
		lines.append(_text(TEXT_MODIFIERS) % [-half, -(armour.encumbrance - half)])
	return lines


## Zustand: zerbrochen bzw. beschaedigt, nicht verwendbar, vergiftet, Sonderzeilen, Fuellstand
func _notes(hero: Hero, item: Item, _count: int, stack: bool) -> Array[String]:
	var notes: Array[String] = []
	if (item is Weapon and (item as Weapon).broken) or (item is Armour and (item as Armour).broken):
		notes.append(_text(TEXT_BROKEN))
	elif item is Armour and (item as Armour).wear > 0 and item.item_index not in NOT_WORN:
		notes.append(_text(TEXT_DAMAGED))
	elif item is Weapon:
		var wear := _wear(item as Weapon)
		if wear > 1:
			notes.append(_text(TEXT_SLIGHTLY_DAMAGED if wear == 2 else TEXT_BADLY_DAMAGED))
	if not hero.can_use_item(item):
		notes.append(_text(TEXT_UNUSABLE_NOTE))
	if item.magic and item.magic_known:
		notes.append(_text(TEXT_MAGIC))
	var poisoned := item.item_index in KUKRIS_WEAPONS or (item is Weapon and (item as Weapon).poison_type != 0)
	if poisoned:
		if stack:
			notes.append(_text(TEXT_SOME_POISONED) % (item as Weapon).poison_doses)
		else:
			notes.append(_text(TEXT_POISONED))
	if item.item_index == STAFF:
		notes.append(_text(TEXT_STAFF) % hero.staff_spell)
	if item.item_index == GOLDEN_AXE:
		notes.append(_text(TEXT_GOLDEN_AXE))
	elif item.item_index == PHIAL:
		# Wie im Original: zaehlt die Helden der Gruppe, deren Sprachen-Probe +4 unter 0 bleibt;
		# gibt es einen, steht die Bedeutung dabei - so im Original (vermutlich vertauscht)
		var checks := GameState.rules.checks
		var failed := GameState.group_of(hero).filter(func(other: Hero) -> bool:
			return other != null and not checks.succeeded(checks.skill(other, LANGUAGES, 4), true))
		notes.append(_text(TEXT_PHIAL) + _text(TEXT_PHIAL_READ if not failed.is_empty() else TEXT_PHIAL_END))
	if item is Food:
		var fill := (item as Food).fill
		if fill == Food.Fill.EMPTY:
			notes.append(_text(TEXT_EMPTY))
		elif fill == Food.Fill.HALF:
			notes.append(_text(TEXT_ONE_PORTION))
		elif item.item_index in WATERSKINS:
			notes.append(_text(TEXT_TWO_PORTIONS))
	if not notes.is_empty():
		notes.push_front("")
	return notes


## Zustand der Schuhe (nur auf dem Fußplatz): Der Zähler (0–9) wird im Spielcode nie
## erhöht und ist daher immer 0, also „in bestem Zustand“; die Texte 4–6 für 1–9 sind nicht erreichbar.
## Zustand der Schuhe auf dem Fußplatz (`Armour.shoe_wear`, steigt unterwegs, `TravelRules.footwear`)
func _shoes_note(slot_name: String, item: Item) -> String:
	if slot_name != FOOT_SLOT:
		return ""
	var wear := (item as Armour).shoe_wear if item is Armour else 0
	if wear <= 0:
		return _text(TEXT_SHOES_PERFECT)
	@warning_ignore("integer_division")
	return _text(TEXT_SHOES_NEW + mini((wear - 1) / 3, 2))


## Abnutzung einer Waffe: 1 heil, 2 leicht, 3 schwer beschaedigt. Bis zum Bruchfaktor
## heil, danach die halbe Spanne bis 15 leicht beschaedigt.
func _wear(weapon: Weapon) -> int:
	if weapon.break_counter <= weapon.break_factor:
		return 1
	@warning_ignore("integer_division")
	var half := (15 - weapon.break_factor) / 2
	return 2 if weapon.break_counter <= weapon.break_factor + half else 3


func _text(index: int) -> String:
	return NltTexts.text("ITEM", index)


# --- Körperplätze --------------------------------------------------------------------------------

func max_stack() -> int:
	return MAX_STACK


func body_slot_error(hero: Hero, item: Item, slot_name: String, other_hand: Item) -> String:
	if item == null or slot_name not in Hero.BODY_SLOTS:
		return ""
	if not hero.can_use_item(item):
		return _globl(GLOBL_CANNOT_USE) % [hero.character_name, hero.class_title(),
			item.with_article(Item.Case.ACCUSATIVE)]
	if not item.fits_body_slot(slot_name):
		var verb := _globl(GLOBL_VERB_PLURAL if item.is_plural_name() else GLOBL_VERB)
		var text := _globl(GLOBL_WRONG_PLACE) % [item.with_article(), verb]
		return text.left(1).to_upper() + text.substr(1)
	if slot_name in Hero.HANDS and other_hand != null and (_two_handed(item) or _two_handed(other_hand)):
		return _globl(GLOBL_TWO_HANDED) % [hero.character_name, hero.pronoun()]
	return ""


## Zweihänderwaffe: Waffe mit dem Kampftalent Zweihänder (ITEMS.DAT-Subtyp 6)
func _two_handed(item: Item) -> bool:
	return item is Weapon and (item as Weapon).weapon_skill == Weapon.WeaponSkill.TWO_HANDED


# --- Benutzen ------------------------------------------------------------------------------------

## `item_effect`: Vorprüfungen, dann Essen/Trinken oder der Handler des Gegenstands
func use(hero: Hero, slot_name: String, target_slot := "", ui: Object = null,
		in_fight := false) -> void:
	_windows = ui
	var item := hero.item_at(slot_name)
	if item == null:
		await _say(_use(TEXT_SELECT_ITEM))
		return
	if not hero.can_act():
		if hero.asleep or hero.unconscious:
			# Bewusstlose (und Schlafende) werden gefüttert, wenn es etwas zu essen ist
			if not hero.dead and not hero.petrified and _feedable(item):
				await _say(consume(hero, slot_name))
			else:
				await _say(_use(TEXT_NOT_CONSCIOUS, [hero.character_name]))
		else:
			await _say(_use(TEXT_CANNOT_NOW, [hero.character_name]))
		return
	if item.item_index == Hero.POWER_BELT and not Settings.rules.power_belt_permanent:
		await _say(activate_power_belt(hero, slot_name, in_fight))
		return
	if item.item_index == MIRROR and not Settings.rules.no_extra_probes:
		await _say(groom(hero, in_fight))
		return
	if not item.usable:
		if item is Food:
			await _say(consume(hero, slot_name))
		else:
			await _say(_not_usable(item))
		return
	if not hero.can_use_item(item):
		await _say(_globl(GLOBL_CANNOT_USE) % [hero.character_name, hero.class_title(),
			item.with_article(Item.Case.ACCUSATIVE)])
		return
	if item is Consumable and not is_throwable(item):
		if item.item_index not in ConsumeDSA2.ASK_DRINK_OR_WEAPON:
			await _say(consume(hero, slot_name))
			return
		var choice: int = await _ui().choose(_use(TEXT_WHAT_TO_DO), [_use(TEXT_DRINK), _use(TEXT_APPLY)])
		if choice == 0:
			await _say(consume(hero, slot_name))
		elif choice == 1:
			await _say(consume_rules.weapon_poison(hero, slot_name))
		return
	if hero.count_at(slot_name) < 1:
		await _say(_use(TEXT_USED_UP, [item.with_article(Item.Case.NOMINATIVE, true)]))
		return
	await _handle(hero, slot_name, item, target_slot, in_fight)


## Bewusstlose füttern: Nahrung bzw. ein Kraut oder Trank, aber kein Wurfgift
func _feedable(item: Item) -> bool:
	return (item is Food and not item.usable) or (item is Consumable and not is_throwable(item))


## USE 1 „%s kann nicht benutzt werden.“ mit dem Namen samt Artikel; Plural-Namen USE 0
## (`item_effect`, Liste der Plural-Namen)
func _not_usable(item: Item) -> String:
	var text := _use(TEXT_PLURAL_NOT_USABLE if item.is_plural_name() else TEXT_NOT_USABLE,
		[item.with_article()])
	return text.left(1).to_upper() + text.substr(1)


func _handle(hero: Hero, slot_name: String, item: Item, target_slot: String, in_fight: bool) -> void:
	var handler := item.use_effect_index as Handler
	if handler in FIGHT_ONLY and not in_fight:
		await _say(_use(TEXT_FIGHT_ONLY))
		return
	match handler:
		Handler.RECIPE:
			await _say(_recipe_text(item.item_index))
		Handler.DOCUMENT:
			await _read_document(hero, slot_name, item)
		Handler.BURNING_TORCH:
			await _burn(hero, target_slot)
		Handler.WEAPON_POISON:
			await _say(consume_rules.weapon_poison(hero, slot_name))
		Handler.POISON:
			if not in_fight:
				var target := await _choose_hero(hero, ConsumeDSA2.TEXT_WHO)
				if target != null:
					await _say(consume_rules.poison_hero(hero, slot_name, target))
		Handler.INSTRUMENT:
			# kein Text, kein Geräusch: Läuft gerade STATUS oder TAVERN, wechselt die Musik auf die gelungene
			# Fassung des Instruments (Sequenz 3 Harfe, 1 Flöte, 5 Laute; nur mit Musik); sonst nichts
			if MusicTrack.instruments_playing():
				Music.play_variant(MusicTrack.instrument_sequence(item.item_index, true))
		Handler.MAGIC_BOOK:
			await _say(_use(TEXT_MAGIC_BOOK))
			hero.spells[MAGIC_BOOK_SPELL] = hero.spells.get(MAGIC_BOOK_SPELL, 0) + MAGIC_BOOK_BONUS
			hero.remove_one(slot_name)
		Handler.LIGHT:
			await _say(await _light(hero, slot_name, item, target_slot))
		Handler.RECIPE_COPY:
			await collections.copy_recipe(self, hero, slot_name, target_slot)
		Handler.RECIPE_BOOK:
			await collections.read_recipe_book(self, hero, slot_name)
		Handler.FIRE_POWDER:
			await _say(_use(TEXT_FIRE_POWDER))
		Handler.KEY:
			await collections.keyring(self, hero, slot_name, target_slot)
		Handler.HEATHER:
			var refused := _heather(hero, item)
			if refused.is_empty():
				await _dragon_video()
			else:
				await _say(refused)
		Handler.WHETSTONE:
			await _say(_sharpen(hero))
		Handler.ARCANO_RING, Handler.ARMATRUTZ_CIRCLET, Handler.FLIM_FLAM_AMULET, Handler.IGNIFAXIUS_RING:
			if in_fight and _ui().has_method("cast_item_spell"):
				await _ui().cast_item_spell(hero, ITEM_SPELLS[handler])
			else:
				await GameState.rules.magic.cast_from_item(hero, ITEM_SPELLS[handler], _windows)
			_use_charge(hero, slot_name)
		Handler.HEADBAND:
			# Stirnband: zeigt die Gegner, die noch zum Kampf unterwegs sind
			_use_charge(hero, slot_name)
			if _ui().has_method("arrivals_text"):
				await _say(_ui().arrivals_text())


## Kraftgürtel aktivieren (A86 modern, Forum E-01): nur am Körper und außerhalb des Kampfs; wirkt bis zum Ende des
## nächsten Kampfs, fünfmal je Gürtel. Liefert die Meldung.
func activate_power_belt(hero: Hero, slot_name: String, in_fight := false) -> String:
	if in_fight:
		return I18n.t("Den Kraftgürtel muss man vor dem Kampf aktivieren.")
	if slot_name != hero.power_belt_slot():
		return I18n.t("%s muss den Kraftgürtel erst umlegen.") % hero.character_name
	if hero.power_belt_active:
		return I18n.t("Der Kraftgürtel von %s ist schon aktiviert; er wirkt bis zum Ende des nächsten Kampfs.") % hero.character_name
	var belt := hero.item_at(slot_name)
	if belt.activations_used >= Hero.POWER_BELT_ACTIVATIONS:
		return I18n.t("Die Kraft dieses Gürtels ist erschöpft.")
	belt = own(hero, slot_name)
	belt.activations_used += 1
	hero.power_belt_active = true
	hero.update_power_belt()
	return I18n.t("%s spürt, wie Kraft aus dem Gürtel strömt: KK +5 bis zum Ende des nächsten Kampfs (noch %d Mal).") % [
		hero.character_name, Hero.POWER_BELT_ACTIVATIONS - belt.activations_used]


## Messingspiegel (34, A97, Nutzerentscheidung 22.12.2026): Der Held macht sich zehn Minuten lang zurecht – Betören +1 für den
## Abend (sechs Stunden) und CH +1 für eine Stunde; erst danach geht es wieder. Liefert die Meldung.
func groom(hero: Hero, in_fight := false) -> String:
	if in_fight:
		return I18n.t("Mitten im Kampf ist keine Zeit, um in den Spiegel zu schauen.")
	if hero.timed_effects.any(func(effect: TimedEffect) -> bool:
			return effect.kind == TimedEffect.Kind.TALENT and effect.key == GROOM_SKILL):
		return I18n.t("%s wirft einen Blick in den Spiegel: Alles sitzt noch, wie es soll.") % hero.character_name
	World.clock.advance(GROOM_SECONDS)
	var messages: Array[String] = []
	GameState.rules.conditions.add_effect(hero, TimedEffect.Kind.TALENT, GROOM_SKILL, 1, GROOMED_SECONDS, messages)
	GameState.rules.conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, "CH", 1, GROOM_CHARISMA_SECONDS, messages)
	return I18n.t("%s kämmt sich vor dem Messingspiegel die Haare, wischt sich den Reisestaub aus dem Gesicht und zupft die Kleidung zurecht. So kann man sich sehen lassen! (Betören +1 für den Abend, CH +1 für eine Stunde)") % hero.character_name


## Eine Anwendung des Gegenstands verbrauchen; er bleibt auch mit 0 Anwendungen liegen
func _use_charge(hero: Hero, slot_name: String) -> void:
	hero.set_slot(slot_name, hero.item_at(slot_name), hero.count_at(slot_name) - 1)


## Rezept lesen (Handler 2): USE 17 mit dem Erzeugnis
func _recipe_text(recipe: int) -> String:
	if recipe in OWN_RECIPE_PRODUCTS:
		return _use(TEXT_RECIPE, [I18n.t(OWN_RECIPE_PRODUCTS[recipe])])
	return _use(TEXT_RECIPE, [_use(RECIPE_PRODUCTS.get(recipe, TEXT_DOCUMENT))])


## Dokument lesen (Handler 3)
func _read_document(hero: Hero, slot_name: String, item: Item) -> void:
	var index := item.item_index
	if hero.npc_id == TRANSLATOR_NPC:
		await _say(_use(TEXT_TRANSLATOR))
		return
	if index == RUNE_DOCUMENT:
		await _read_runes(hero, slot_name, item)
		return
	if item.document_image != null:
		# ganzes Bild mit eingebautem Text; steht im Gegenstand selbst
		await _ui().document(item.document_image)
	elif not item.document_pages.is_empty():
		for page in item.document_pages:
			await _say(page)
	else:
		for text in DOCUMENT_TEXTS.get(index, [TEXT_DOCUMENT]):
			await _say(_use(text))
	if DOCUMENT_FLAGS.has(index):
		GameState.world.set_flag(DOCUMENT_FLAGS[index])
	if index == FADED_DOCUMENT and not Settings.rules.no_extra_probes and not GameState.world.is_set(FADED_FLAG):
		await _read_faded_page(hero)


## Die verwischte Seite des Bannstrahler-Dokuments entziffern; ohne Platz fürs Rezept bleibt der Fund offen
func _read_faded_page(hero: Hero) -> void:
	if not await _ui().confirm(I18n.t("Ein letztes Blatt klebt an der Rückseite. Wasser hat die Tinte verlaufen lassen, nur einzelne Wörter sind noch zu erkennen: „… beim Alchimisten beschlagnahmt …“ Soll %s versuchen, die Seite zu entziffern?") % hero.character_name):
		return
	var result := GameState.rules.checks.skill(hero, FADED_SKILL, FADED_HANDICAP)
	World.clock.advance(FADED_MINUTES * 60)
	if result <= 0:
		await _say(I18n.t("%s hält das Blatt gegen das Licht, dreht und wendet es, doch die Buchstaben verschwimmen immer wieder. Vielleicht gelingt es später mit ausgeruhten Augen.") % hero.character_name)
		return
	await _say(I18n.t("Wort für Wort setzt %s die Seite wieder zusammen: „Beim Alchimisten beschlagnahmt: ein Rezept für grünen Giftnebel, genannt Miasthmaticum. Das Teufelszeug ist zu verbrennen. Eine Abschrift bleibt bei den Akten, falls es uns einmal nützlich wird.“ Darunter stehen die Zutaten.") % hero.character_name)
	if give_finder(hero, GameState.active_heroes(), Database.item(FADED_RECIPE)).given == 0:
		await _say(I18n.t("Für eine Abschrift ist in Eurem Gepäck kein Platz mehr."))
		return
	GameState.world.set_flag(FADED_FLAG)
	hero.adventure_points += FADED_AP
	await _say(I18n.t("%s schreibt das Rezept für Miasthmaticum sorgfältig ab. (%d AP)") % [hero.character_name, FADED_AP])


## Runendokument: unentziffert fragt es, ob man es entziffern will (Probe Sprachen +2, 30 Minuten)
func _read_runes(hero: Hero, slot_name: String, item: Item) -> void:
	if not item.undeciphered:
		await _say(_use(TEXT_RUNES))
		return
	if not await _ui().confirm(_use(TEXT_DECIPHER)):
		return
	var result := GameState.rules.checks.skill(hero, RUNE_SKILL, RUNE_HANDICAP)
	World.clock.advance(RUNE_MINUTES * 60)
	if result <= 0:
		await _say(_use(TEXT_NOT_DECIPHERED))
		return
	await _say(_use(TEXT_DECIPHERED))
	await _say(_use(TEXT_RUNES))
	own(hero, slot_name).undeciphered = false
	GameState.world.set_flag(RUNE_FLAG)


## Brennende Fackel (Handler 6): was verbrennen? Nur Hylailer Feuer explodiert
func _burn(hero: Hero, target_slot: String) -> void:
	if target_slot.is_empty():
		target_slot = await choose_item(hero, _use(TEXT_WHAT_TO_BURN))
	var target := hero.item_at(target_slot) if not target_slot.is_empty() else null
	if target == null:
		return
	if target.item_index != HYLAILER_FIRE:
		await _say(_use(TEXT_NOT_BURNABLE, [target.with_article(Item.Case.ACCUSATIVE, true)]))
		return
	var messages: Array[String] = [_use(TEXT_HYLAILER, [hero.character_name])]
	GameState.rules.conditions.damage(hero, dice.about(I18n.t("%s: Schaden durch das Hylailer Feuer") % hero.character_name).between(10, 25), messages)
	hero.remove_one(target_slot)
	await _say("\n".join(PackedStringArray(messages)))


## Licht (Handler 12)
func _light(hero: Hero, slot_name: String, item: Item, target_slot: String) -> String:
	var name := hero.character_name
	var burning_lantern := hero.slot_of(BURNING_LANTERN)
	if item.item_index == BURNING_LANTERN:
		return _refill(hero, burning_lantern)
	var tinder := hero.slot_of(TINDERBOX)
	if tinder.is_empty():
		return _use(TEXT_NO_TINDER, [name])
	if hero.count_at(tinder) < 1:
		return _use(TEXT_USED_UP, [hero.item_at(tinder).with_article(Item.Case.NOMINATIVE, true)])
	if item.item_index == OIL:
		return _refill(hero, burning_lantern) if not burning_lantern.is_empty() \
			else _use(TEXT_NOTHING_TO_LIGHT, [name])
	# Was entzündet wird: das Benutzte, das Ziel, sonst Fackel und (so im Original) die brennende
	# Laterne – eine unangezündete Laterne findet das Zunderkästchen allein nicht
	var torch := hero.slot_of(TORCH)
	var lantern := burning_lantern
	var target := hero.item_at(target_slot) if not target_slot.is_empty() else null
	if item.item_index == TORCH:
		torch = slot_name
	elif item.item_index == LANTERN:
		lantern = slot_name
	elif target != null and target.item_index == TORCH:
		torch = target_slot
		lantern = ""
	elif target != null and target.item_index == LANTERN:
		torch = ""
		lantern = target_slot
	if not torch.is_empty() and not lantern.is_empty():
		var choice: int = await _ui().choose(_use(TEXT_WHICH_LIGHT, [name]),
			[Database.item(TORCH).with_article(Item.Case.ACCUSATIVE, true),
			Database.item(LANTERN).with_article(Item.Case.ACCUSATIVE, true)])
		if choice == 0:
			lantern = ""
		elif choice == 1:
			torch = ""
		else:
			return ""
	if not torch.is_empty():
		set_burning(hero, torch, BURNING_TORCH, TORCH_QUARTERS)
		return _use(TEXT_TORCH_LIT, [name])
	if not lantern.is_empty():
		return _refill(hero, lantern)
	return _use(TEXT_NOTHING_TO_LIGHT, [name])


## Laterne auf `slot_name` mit Öl brennen lassen bzw. nachfüllen: Brenndauer 100, das Öl wird zur
## Bronzeflasche; ohne Öl USE 24
func _refill(hero: Hero, slot_name: String) -> String:
	var oil := hero.slot_of(OIL)
	if slot_name.is_empty() or oil.is_empty():
		return _use(TEXT_NO_OIL, [hero.character_name])
	set_burning(hero, slot_name, BURNING_LANTERN, LANTERN_QUARTERS)
	hero.remove_one(oil)
	if hero.item_at(oil) == null:
		hero.set_slot(oil, Database.item(BRONZE_BOTTLE))
	else:
		hero.add_to_backpack(Database.item(BRONZE_BOTTLE))
	return _use(TEXT_LANTERN_LIT, [hero.character_name])


## Den Gegenstand auf `slot_name` durch die brennende Fassung `item_index` mit `quarters`
## Viertelstunden Brenndauer ersetzen (auch für den Zauber Brenne)
func set_burning(hero: Hero, slot_name: String, item_index: int, quarters: int) -> void:
	var burning := Database.item(item_index).duplicate() as Item
	burning.burn_quarters = quarters
	hero.set_slot(slot_name, burning, hero.count_at(slot_name))


## Heidekraut (Handler 18)
func _heather(hero: Hero, item: Item) -> String:
	var group := GameState.group_of(hero)
	if not group.any(func(other: Hero) -> bool: return other != null and other.has_item(SWAMP_RAT)):
		return _use(TEXT_NO_SWAMP_RAT)
	if GameState.world.flag(DOCUMENT_FLAGS[NOCTRUX_DOCUMENT]) == 0:
		return _use(TEXT_HEATHER_UNKNOWN, [hero.character_name, hero.pronoun()])
	if item.item_index != HEATHER:
		return _use(TEXT_HEATHER_NOTHING)
	for index in [SWAMP_RAT, HEATHER, NOCTRUX_DOCUMENT]:
		_remove_from_group(group, index)
	return ""


## Wer Agdan erlöst hat, kann Meister Eolan ehrlich berichten, auch wenn Agdan nicht mehr dabei ist
const HONEST_REPORT_FLAG := &"lowangen_honest_report_possible"


## Die Sumpfrantze wird wieder Agdan: USE 99 und 100, das Drachenvideo DRAGEN.FLI (die Musik
## schweigt dabei und läuft danach weiter), Agdan schließt sich an (NPC 5), die Gruppe teilt sich 350 AP
## (gleichmäßig auf die lebenden Helden, abgerundet)
func _dragon_video() -> void:
	await _say(_use(TEXT_AGDAN_CHANGES))
	await _say(_use(TEXT_AGDAN_DESCRIPTION))
	# das Video über die Fenster des Ablaufs (Prüfläufe ersetzen sie und überspringen es)
	if _ui().has_method("video"):
		Music.push(null, 0.3)
		await _ui().video(DRAGON_VIDEO, DRAGON_VIDEO_SPEECH)
		Music.pop(0.3)
	# über die Ereignisschicht (`EventServices`, G18.10): das Regelwerk ruft sie nicht selbst
	await EventBus.request(&"join_companion", [AGDAN])
	share_ap(GameState.active().members, AGDAN_AP)
	GameState.world.set_flag(HONEST_REPORT_FLAG)


## AP verteilen: `amount` gleichmäßig auf die lebenden Helden der Gruppe (abgerundet)
static func share_ap(group: Array[Hero], amount: int) -> void:
	var living := group.filter(func(hero: Hero) -> bool: return hero != null and not hero.dead)
	if living.is_empty():
		return
	@warning_ignore("integer_division")
	var share := amount / living.size()
	for hero: Hero in living:
		hero.adventure_points += share


## Schleifstein (Handler 19): jede heile, nicht gestapelte Waffe des Helden, deren
## Bruchzähler über dem Grundwert + 1 liegt, bekommt einen Punkt zurück
func _sharpen(hero: Hero) -> String:
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var weapon := hero.item_at(slot_name) as Weapon
		if weapon == null or weapon.stackable or weapon.broken:
			continue
		if weapon.break_counter > weapon.break_factor + 1 and weapon.break_counter != UNBREAKABLE \
				and weapon.break_counter > 0:
			(own(hero, slot_name) as Weapon).break_counter -= 1
	Audio.play_fx(Fx.WHETSTONE)
	return _use(TEXT_WHETSTONE, [hero.character_name, hero.possessive_pronoun(),
		hero.possessive_pronoun()])


# --- Essen, Kampf --------------------------------------------------------------------------------

func consume(hero: Hero, slot_name: String, owner: Hero = null) -> String:
	return consume_rules.consume(hero, slot_name, owner)


func is_throwable(item: Item) -> bool:
	return item != null and item.item_index in ConsumeDSA2.THROWABLES


func throw_effect(item: Item, target: FightFigure) -> Dictionary:
	return consume_rules.throw_effect(item, target)


# --- Besitz und Zeit -----------------------------------------------------------------------------

## Schlüssel am Schlüsselbund zählen mit
func carries(hero: Hero, item_index: int) -> bool:
	return hero.has_item(item_index) or collections.on_keyring(self, hero, item_index)


## Gegenstand übergeben: nur solange die Last unter der Höchstlast liegt (`CarryingRules`); ein
## stapelbarer Gegenstand kommt auf einen vorhandenen Stapel (bis 99), sonst in den ersten freien
## Rucksackplatz, ein nicht stapelbarer je Stück in einen eigenen Platz mit seinen Anwendungen
func give(hero: Hero, item: Item, count := 1) -> int:
	var given := 0
	while given < count and GameState.rules.carrying.can_take_more(hero):
		if item.stackable:
			var slot := _stack_slot(hero, item)
			if not slot.is_empty():
				var room := MAX_STACK - hero.count_at(slot)
				var added := mini(room, count - given)
				hero.set_slot(slot, hero.item_at(slot), hero.count_at(slot) + added)
				given += added
				continue
		var free := _free_backpack_slot(hero)
		if free.is_empty():
			break
		var amount := mini(MAX_STACK, count - given) if item.stackable else 1
		hero.set_slot(free, item, amount if item.stackable else initial_count(item))
		given += amount
	if given > 0:
		# Tagebuch beim ersten Erhalt (I_ENTRY.DAT, `DiarySystem`)
		EventBus.item_received.emit(hero, item.item_index)
	return given


## Gruppe: Proviant (45) geht zuerst Stück für Stück reihum, dann nimmt
## jeder Held der Reihe nach, so viel er kann
func give_group(heroes: Array[Hero], item: Item, count := 1) -> int:
	var takers: Array[Hero] = heroes.filter(func(hero: Hero) -> bool: return hero != null and not hero.dead)
	var given := 0
	if item.item_index == PROVISIONS and count > 1 and takers.size() > 1:
		for attempt in count * 3:
			if given >= count:
				break
			given += give(takers[attempt % takers.size()], item, 1)
	for hero in takers:
		if given >= count:
			break
		given += give(hero, item, count - given)
	return given


## Ein Fund an den Handelnden (PT39): erst `finder`, was er nicht mehr tragen kann, der Reihe nach an die übrigen
## lebenden Helden. Liefert {"given": Anzahl, "passed": ob andere etwas bekamen}
func give_finder(finder: Hero, heroes: Array[Hero], item: Item, count := 1) -> Dictionary:
	var given := give(finder, item, count) if finder != null and not finder.dead else 0
	var passed := false
	for hero in heroes:
		if given >= count:
			break
		if hero == null or hero == finder or hero.dead:
			continue
		var more := give(hero, item, count - given)
		passed = passed or more > 0
		given += more
	return {"given": given, "passed": passed}


## Ein nicht stapelbares Exemplar unverändert weitergeben (Lagerhaus, F57): erster lebender Held mit freiem Platz
## unter der Höchstlast, wie `give`
func give_instance(heroes: Array[Hero], item: Item, charges: int) -> bool:
	for hero in heroes:
		if hero == null or hero.dead or not GameState.rules.carrying.can_take_more(hero):
			continue
		var free := _free_backpack_slot(hero)
		if free.is_empty():
			continue
		hero.set_slot(free, item, charges)
		EventBus.item_received.emit(hero, item.item_index)
		return true
	return false


func _stack_slot(hero: Hero, item: Item) -> String:
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var other := hero.item_at(slot_name)
		if other != null and other.item_index == item.item_index and hero.count_at(slot_name) < MAX_STACK \
				and same_state(other, item):
			return slot_name
	return ""


## Lassen sich zwei Stücke derselben Art stapeln? Zerbrochene und heile nicht (Bugfix-Fassung 360, F91: im Original
## landeten sie im selben Stapel, der dann ganz heil bzw. ganz zerbrochen war)
static func same_state(a: Item, b: Item) -> bool:
	return (a.get(&"broken") == true) == (b.get(&"broken") == true)


func _free_backpack_slot(hero: Hero) -> String:
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == null:
			return slot_name
	return ""


## Stapel 1; nicht gestapelte benutzbare Gegenstände die Anwendungen ihres Handlers. Für
## alles andere setzt das Original 0, das nie gelesen wird; der Port 1.
func initial_count(item: Item) -> int:
	if item.stackable or not item.usable:
		return 1
	return CHARGES[item.use_effect_index] if item.use_effect_index < CHARGES.size() else 1


func time_step_seconds() -> int:
	return QUARTER_HOUR


## Je Viertelstunde: brennende Fackeln und Laternen brennen ab; die Fackel verschwindet, die
## Laterne wird wieder zur Laterne
func time_step(hero: Hero) -> void:
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot_name)
		if item == null or item.item_index not in [BURNING_TORCH, BURNING_LANTERN]:
			continue
		var burning := own(hero, slot_name)
		# Brennend erhalten, nie angezündet (Ereignis, Truhe, Laden, Debug-Befehl): Die Vorlage hat die Brenndauer 0 – sie
		# erlosch bei der nächsten Viertelstunde (Port-Fehler, 28.11.2026). Jetzt die volle Brenndauer wie beim Anzünden
		if burning.burn_quarters <= 0:
			burning.burn_quarters = TORCH_QUARTERS if item.item_index == BURNING_TORCH else LANTERN_QUARTERS
		burning.burn_quarters -= 1
		if burning.burn_quarters > 0:
			continue
		if item.item_index == BURNING_TORCH:
			hero.remove_one(slot_name)
		else:
			hero.set_slot(slot_name, Database.item(LANTERN), hero.count_at(slot_name))


# --- Hilfen --------------------------------------------------------------------------------------

## Eigenes Exemplar des Gegenstands auf `slot_name`, damit sich sein Zustand ändern lässt; der
## Spielstand speichert nur, worin es von der Vorlage abweicht
func own(hero: Hero, slot_name: String) -> Item:
	var item := hero.item_at(slot_name)
	if item == null or item.resource_path.is_empty():
		return item
	var copy := item.duplicate() as Item
	copy.attached = item.attached.duplicate()   # Arrays teilt `duplicate()` sonst mit der Vorlage
	hero.set_slot(slot_name, copy, hero.count_at(slot_name))
	return copy


## Rüstung abnutzen (gerufen vom Ignifaxius, mit höchstens dem übrigen Schutz)
func wear_armour(hero: Hero, slot_name: String, amount: int) -> void:
	var worn := hero.item_at(slot_name) as Armour
	if worn == null:
		return
	amount = mini(amount, worn.protection - worn.wear)
	if amount <= 0:
		return
	worn = own(hero, slot_name) as Armour
	worn.wear += amount
	hero.armour -= amount


## Den ersten Gegenstand `item_index` in der Gruppe wegnehmen
func _remove_from_group(group: Array[Hero], item_index: int) -> void:
	for other in group:
		if other == null:
			continue
		var slot := other.slot_of(item_index)
		if not slot.is_empty():
			other.remove_one(slot)
			return


## Auswahl eines Gegenstands aus dem Gepäck des Helden; "" = Abbruch. `ui`: andere Fenster als die
## des laufenden `use` (Zauber)
func choose_item(hero: Hero, title: String, ui: Object = null) -> String:
	var slots: Array[String] = []
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) != null:
			slots.append(slot_name)
	var names: Array = slots.map(func(slot_name: String) -> String: return hero.item_at(slot_name).item_name)
	var index: int = await (ui if ui != null else _ui()).choose(title, names)
	return slots[index] if index >= 0 else ""


## Auswahl eines Helden der Gruppe, der handeln kann; null = Abbruch
func _choose_hero(hero: Hero, title: int) -> Hero:
	var candidates: Array[Hero] = []
	for other in GameState.group_of(hero):
		if other != null and other.can_act():
			candidates.append(other)
	var names: Array = candidates.map(func(other: Hero) -> String: return other.character_name)
	var index: int = await _ui().choose(_use(title), names)
	return candidates[index] if index >= 0 else null


func _say(text: String) -> void:
	if not text.is_empty():
		await _ui().message(text)


func _ui() -> Object:
	return _windows if _windows != null else Ui.dialogs


## USE.LTX-Text `index` mit Werten
func _use(index: int, values: Array = []) -> String:
	var text := NltTexts.text("USE", index).replace("^", NltTexts.NO_BREAK_SPACE)
	return text % values if not values.is_empty() else text


func _globl(index: int) -> String:
	return NltTexts.text("GLOBLTXT", index)
