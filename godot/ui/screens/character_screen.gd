extends CanvasLayer
class_name CharacterScreen
## Der Inventarbildschirm (Charakterbildschirm): Rucksack, Körperansicht und alle Werte eines Helden auf einen Blick.
## Öffnet sich per Doppelklick auf ein Portrait (siehe `hud.gd`), schließt sich über „Zurück zum Spiel“, Esc oder
## „Zurück“ im Rechtsklick-Menü.
##
## Aufbau nach dem Mockup des Nutzers vom 11.11.2026 (`docs/formate/CHARACTER_SCREEN.md`): Papierflächen als Regionen
## an festen Stellen des 640×360-Rasters, darin Container. Alle Steuerelemente sind echte Nodes in
## `CharacterScreen.tscn`; dieses Skript liest nur Werte aus `Hero` und schreibt sie hinein.
##
## Bedienfelder (`_targets`): Über jedem liegt bei Mausberührung eine pulsierende gelbe Umrandung (`HoverFrame`) und nach
## kurzer Zeit ein Tooltip (`HoverTooltip`, abschaltbar über `Settings.tooltips`). Die Tooltip-Texte stehen unten als
## Exporte im Inspector und dürfen Platzhalter in geschweiften Klammern enthalten (`{value}` …, je Feld beschrieben).

@onready var _portrait_rect: TextureRect = %Portrait
@onready var _energy_bars: EnergyBars = %EnergyBars
@onready var _arrow_left: TextureButton = %ArrowLeft
@onready var _arrow_right: TextureButton = %ArrowRight
## Blinken des kleinen Pfeils am getragenen Gegenstand: Takt, welcher Holzpfeil unter der Maus ist, gerade sichtbar
var _arrow_blink := Timer.new()
var _hover_arrow := -1
var _arrow_shown := false
@onready var _name_label: Label = %Name
@onready var _class_label: Label = %Class
@onready var _hunger_fill: ColorRect = %HungerFill
@onready var _thirst_fill: ColorRect = %ThirstFill
@onready var _stat_level: Label = %LevelValue
@onready var _stat_ap: Label = %APValue
@onready var _stat_height: Label = %StatHeight
@onready var _stat_weight: Label = %StatWeight
@onready var _deity_label: Label = %DeityLabel
@onready var _stat_stamina: Label = %StatStamina
@onready var _stat_load: Label = %StatLoad
@onready var _status_grid: GridContainer = %StatusGrid
@onready var _inventory_grid: GridContainer = %InventoryGrid
@onready var _body_view: Control = %BodyViewContainer
## Ablageflaechen auf Auge (anschauen) und Mund (essen/trinken) der Koerperansicht
@onready var _eye_zone: Panel = %EyeZone
@onready var _mouth_zone: Panel = %MouthZone
@onready var _hover_frame: HoverFrame = %HoverFrame
@onready var _tooltip: HoverTooltip = %Tooltip
@onready var _item_name: MarqueeLabel = %ItemName
@onready var _level_arrows: TextureRect = %LevelUpArrows
@onready var _skills_page: SkillListPage = %SkillsPage
@onready var _spells_page: SkillListPage = %SpellsPage
## Beuteplätze (PT58, `open_for_loot`)
@onready var _loot: LootPanel = %LootPanel
## Wer bei „Alles nehmen“ der Reihe nach bekommt (die Helden des Kampfes)
var _loot_heroes: Array[Hero] = []
## Regionen rechts vom Schwert, die die Talent- und Zauberseite ersetzen
@onready var _attribute_regions: Array[Control] = [%BodyViewContainer, $Layout/CombatArea, $Layout/MoneyPaper,
	$Layout/NeedsBars, $Layout/AttributesPaper, $Layout/BottomPaper]

## Der System-Mauszeiger kennt den Viewport-Stretch nicht (`project.godot`:
## 640×360 -> 1920×1080 Fenster) und wuerde ein Item-Icon deshalb in
## Originalgroesse (1:1 Bildschirmpixel) zeigen - winzig neben der 3-fach
## hochskalierten Spielgrafik. `_cursor_texture()` skaliert deshalb selbst
## mit, per Nearest-Neighbor wie ueberall sonst im Projekt.
const CURSOR_SCALE := 3
## Über den Holzpfeilen (Gegenstand einem anderen Helden geben) blinkt über dem Gegenstand ein kleiner Pfeil
## (MOUSE.NVF 1 links, 2 rechts; nicht im Original): Bilder, Abstand zum Gegenstand und Blinktakt
const CARRY_ARROWS := ["res://assets/nlt/ui/mouse/001.png", "res://assets/nlt/ui/mouse/002.png"]
const CARRY_ARROW_GAP := 1
const CARRY_ARROW_BLINK := 0.45
## Stueckzahl eines Stapels unten rechts im Slot, wie im Original in der DSA-Schrift (8 px hoch,
## Ziffern bis 6 px breit: zwei Ziffern passen in den 24er-Slot) mit 1 px Schatten
const STACK_FONT := "res://assets/nlt/ui/fonts/font_nvf.fnt"
const STACK_FONT_SIZE := 8
## Abstand der Stueckzahl vom rechten und unteren Slotrand (innerhalb des Rahmens)
const STACK_INSET := 2
## Rot wie das Steuerzeichen 0xF1 des Originals: Last bei Ueberladung, die
## Zustaende (CMASK 32-38, im Export als {rot}...{/rot})
const RED := Color(1, 0.19, 0.19)
## Gelb der Hervorhebungen (Text in Klammern beim gewählten Gegenstand)
const YELLOW := "f2d926"
## Zustaende in der Reihenfolge der Anzeige (zwei Spalten wie im Mockup: krank, versteinert / vergiftet, ohnmächtig),
## danach tot, betrunken, schläft. Wert: CMASK-Text
const STATUS_TEXTS := {&"diseased": 36, &"petrified": 34, &"poisoned": 35, &"unconscious": 37, &"dead": 32,
	&"drunk": 38, &"asleep": 33}
## Zustandssymbole im unteren Papier (Knotenname → Zustand)
const STATUS_ICONS := {"SickIcon": &"diseased", "StoneIcon": &"petrified", "PoisonIcon": &"poisoned",
	"UnconIcon": &"unconscious"}
## Symptome: CMASK 10 + Krankheit, CMASK 47 + Gift; erkannt zusaetzlich „er leidet unter ...“
## (CMASK 58/84, Name GLOBLTXT 43 + Krankheit bzw. 391 + Gift)
const CMASK_DISEASE_SYMPTOMS := 10
const CMASK_POISON_SYMPTOMS := 47
const CMASK_DISEASE_KNOWN := 58
const CMASK_POISON_KNOWN := 84
const CMASK_DISEASE := 4
const CMASK_POISON := 57
const GLOBL_DISEASE_NAMES := 43
const GLOBL_POISON_NAMES := 391
const CMASK_CANNOT_USE_SKILL := 80
## Talentnamen (GLOBLTXT 75 + Engine-Index)
const GLOBL_SKILL_NAMES := 75
## Symbole der Waffenart (8 × 8) in `WeaponFiller`, je `Weapon.WeaponSkill`
const WEAPON_ICON_DIR := "res://assets/eigen/ui/character_screen/weapons/"
const WEAPON_ICONS := {Weapon.WeaponSkill.NONE: "unarmed", Weapon.WeaponSkill.BLUNT: "blunt_weapons",
	Weapon.WeaponSkill.PIERCING: "stabbing_weapons", Weapon.WeaponSkill.SWORDS: "swords", Weapon.WeaponSkill.AXES: "axe",
	Weapon.WeaponSkill.SPEARS: "spear", Weapon.WeaponSkill.TWO_HANDED: "two_handed",
	Weapon.WeaponSkill.FIREARMS: "ranged_weapons", Weapon.WeaponSkill.THROWN: "throwing_weapons"}
## Namen der Eigenschaften im Original (GLOBLTXT 308–321, Sprache der eingerichteten Daten); die Waffentalente stehen
## ab GLOBL_SKILL_NAMES in der Reihenfolge von `Weapon.WeaponSkill`
const ATTRIBUTE_TEXTS := {"MU": 308, "KL": 309, "CH": 310, "FF": 311, "GE": 312, "IN": 313, "KK": 314,
	"AG": 315, "HA": 316, "RA": 317, "GG": 318, "TA": 319, "NG": 320, "JZ": 321}

## Geschlossen (auch im Kampf: danach geht es im Kampfmenü weiter)
signal closed
## Im Kampf weggeworfen (A125: der Gegenstand liegt dann auf dem Feld)
signal item_dropped(item: Item, count: int)

## Kampfmodus (`open_for_fight`, Nutzerentscheidung vom 08.10.2026, docs/formate/KAMPF_UI.md 9b):
## keine Heldenwahl, „Benutzen“ gesperrt, jede Änderung an einem Körperplatz kostet BP und fragt
## vorher; danach schließt sich der Bildschirm. Wegwerfen kostet 1 BP, ohne Rückfrage.
const FIGHT_BP_EQUIP := 2
const FIGHT_BP_UNEQUIP := 3
const FIGHT_BP_SWAP := 5
const FIGHT_BP_DISCARD := 1
## Meldung: Der Held kann nichts mehr tragen
const GLOBL_LOAD_LIMIT := 257
const TEXT_LOOT_LEAVE := "Diese Beute bleibt zurück: %s. Trotzdem gehen?"
const TEXT_LOOT_REST := "Dafür reichen Platz oder Höchstlast nicht: %s."
const TEXT_EQUIP := "Willst du wirklich %s %s? Das kostet %d BP."
const TEXT_SWAP := "Willst du wirklich %s mit %s tauschen? Das kostet %d BP."
const TEXT_TOO_FEW_BP := "Du brauchst mindestens %d BP, um einen Gegenstand zu wechseln."
const TEXT_TOO_FEW_BP_DISCARD := "Du brauchst mindestens %d BP, um einen Gegenstand wegzuwerfen."
const TEXT_TOO_FEW_BP_SWAP := "Du brauchst mindestens %d BP, um zwei Gegenstände zu tauschen. Du kannst einen Gegenstand wegwerfen und ihn dann ersetzen, das kostet nur %d BP."
const TEXT_USE_IN_FIGHT := "Um Gegenstände wie Tränke zu benutzen, musst du sie zunächst in der linken Hand halten."
const TEXT_RIGHT_HAND := "in die rechte Hand nehmen"
const TEXT_LEFT_HAND := "in die linke Hand nehmen"
const TEXT_EQUIP_SLOT := "anlegen"
const TEXT_UNEQUIP := "ablegen"
## Texte des Rechtsklick-Menüs (CMASK 5, 7–10; „Essen/Trinken“ und „Beenden“ eigene)
const CMASK_BACK := 5
const CMASK_USE := 7
const CMASK_DISCARD := 8
const CMASK_SKILL := 9
const CMASK_SPELL := 10
const TEXT_EAT := "Essen/Trinken"
const TEXT_END := "Beenden"
const MENU_USE := 0
const MENU_DISCARD := 1
const MENU_SKILL := 2
const MENU_SPELL := 3
const MENU_BACK := 4
## Essen/Trinken: im Original ein Klick auf den Mund der Koerperansicht (`ItemRules.consume`)
const MENU_EAT := 5
## Nur sichtbar, wenn der Held krank bzw. vergiftet ist
const MENU_DISEASE := 6
const MENU_POISON := 7
## Der Optionsbildschirm (Playtest PT37)
const MENU_OPTIONS := 8
const TEXT_OPTIONS := "Optionen"
## Rechtsklick auf einen Stapel: teilen (PT22)
const MENU_SPLIT := 9
const TEXT_SPLIT := "Stapel teilen"
## Rechtsklick-Menü (Playtest 21.12.2026): Gegenstand ansehen wie auf dem Auge; „Zurück“ ausführlicher
const MENU_LOOK := 10
const TEXT_LOOK := "Ggst. anschauen"  # TR
const TEXT_BACK_TO_GAME := "Zurück zum Spiel"  # TR
## Schlüsselbund (Nutzerwunsch 21.12.2026): Schlüssel per Rechtsklick anhängen, Fenster mit den Schlüsseln am Bund
const MENU_KEY_ATTACH := 11
const MENU_KEY_TAKE := 12
## Heiltrank für den Packesel (Nutzerwunsch 25.12.2026, `DonkeyCare`)
const MENU_DONKEY := 13
const TEXT_GIVE_DONKEY := "Dem Esel verabreichen"  # TR
const TEXT_KEY_ATTACH := "Dem Schlüsselbund hinzufügen"  # TR
const TEXT_KEY_TAKE := "Schlüssel entnehmen"  # TR
const TEXT_KEYRING_EMPTY := "Am Schlüsselbund hängt kein Schlüssel."  # TR
const TEXT_KEYRING_HINT := "Doppelklick oder Rechtsklick „Schlüssel entnehmen“, um Schlüssel abzunehmen."  # TR

@export_group("Hunger und Durst")
## Text beim Klick auf den Durst-Balken, acht Stufen von 0 (kein Durst) bis 100; {name} = Held
@export var thirst_texts: PackedStringArray = PackedStringArray([  # TR
	"{name} hat überhaupt keinen Durst.",
	"{name} hat kaum Durst.",
	"{name} hätte nichts gegen einen Schluck Wasser.",
	"{name} ist durstig.",
	"{name} hat großen Durst.",
	"{name} hat quälenden Durst, die Kehle ist trocken.",
	"{name} ist dem Verdursten nahe.",
	"{name} verdurstet!"])
## Text beim Klick auf den Hunger-Balken, acht Stufen; {name} = Held
@export var hunger_texts: PackedStringArray = PackedStringArray([  # TR
	"{name} ist satt.",
	"{name} hat kaum Hunger.",
	"{name} bekommt langsam Appetit.",
	"{name} ist hungrig.",
	"{name} hat großen Hunger, der Magen knurrt.",
	"{name} hat quälenden Hunger.",
	"{name} ist dem Verhungern nahe.",
	"{name} verhungert!"])

@export_group("Stufenaufstieg")
## Platzhalter: {name} (Held), {attribute}, {value}
@export_multiline var text_raise_question := "Soll {attribute} um einen Punkt steigen?"  # TR
@export_multiline var text_raise_done := "{attribute} steigt auf {value}."  # TR
@export_multiline var text_lower_question := "Soll {name} versuchen, {attribute} zu senken? Dazu wird dreimal mit einem W20 gewürfelt; zeigt einer der Würfe höchstens {value}, sinkt der Wert um eins."  # TR
@export_multiline var text_lower_done := "Gelungen! {attribute} sinkt auf {value}."  # TR
@export_multiline var text_lower_failed := "Mißlungen. {attribute} bleibt bei {value}."  # TR
@export_multiline var text_life_question := "Soll die Lebensenergie von {name} jetzt steigen? Gewürfelt wird W6 + 1."  # TR
@export_multiline var text_life_astral_question := "Sollen Lebens- und Astralenergie von {name} jetzt steigen? Gewürfelt wird W6 + 3; die Punkte verteilst du danach."  # TR
@export_multiline var text_astral_gained := "Die Astralenergie steigt um {value} Punkte."  # TR
@export_multiline var text_auto_question := "Was soll der Computer bei {name} verteilen?"  # TR
## {open}: die Liste unten, je Held eine Zeile
@export_multiline var text_close_question := "Willst du wirklich den Inventar-Bildschirm schließen? Du hast noch folgendes zu verteilen:\n{open}"  # TR
@export var text_open_attribute := "Steigerung einer guten Eigenschaft"  # TR
@export var text_open_negative := "Senkung einer schlechten Eigenschaft"  # TR
@export var text_open_life := "LE-Steigerung"  # TR
@export var text_open_life_astral := "LE/AE-Steigerung"  # TR
## {count}
@export var text_open_skills := "{count} Talentsteigerungsversuche"  # TR
@export var text_open_spells := "{count} Zaubersteigerungsversuche"  # TR
@export var text_open_weapon_points := "{count} AT/PA-Punkte"  # TR

## Steigerungsversuch für ein Talent bzw. einen Zauber; {entry}, {value}, {left} (übrige Versuche)
@export_multiline var text_attempt_question := "Einen Steigerungsversuch für {entry} (Wert {value}) wagen? Es bleiben {left} Versuche."  # TR
@export_multiline var text_attempt_done := "Gelungen! {entry} steigt auf {value}."  # TR
@export_multiline var text_attempt_failed := "Mißlungen. {entry} bleibt bei {value}."  # TR
## Kampftalent gesteigert: AT oder PA; {entry}
## {value} (alt), {next} (neu)

@export_group("Tooltips")
## Platzhalter überall: {name} (Held). Weitere je Feld im Kommentar.
## Portrait; {class}
@export_multiline var tip_portrait := "{name}, {class}. Lebensenergie (grün) und Astralenergie (rot) stehen am Rand."  # TR
@export_multiline var tip_arrow_left := "Vorheriger Held. Mit einem Gegenstand in der Hand: an ihn übergeben."  # TR
@export_multiline var tip_arrow_right := "Nächster Held. Mit einem Gegenstand in der Hand: an ihn übergeben."  # TR
## Gegenstand in einem Platz; {item}, {weight} (Unzen), {count}
@export_multiline var tip_item := "{item}\nGewicht: {weight} Unzen"  # TR
## Namen der Körperplätze im Tooltip wie im Spielhandbuch (`CHARACTER_SCREEN.md`; Playtest PT35, vorher die
## Knotennamen wie „HandR“)
const SLOT_TITLES := {  # TR
	"00_HeadSlot": "Kopf",
	"01_UpperarmsSlot": "Oberarme",
	"02_WristRSlot": "Handgelenk (rechts)",
	"03_HandRSlot": "Hand (rechts)",
	"04_FingerRSlot": "Finger (rechts)",
	"05_LegsSlot": "Beine",
	"06_ThighSlot": "Oberschenkel",
	"07_NeckSlot": "Hals",
	"08_ShoulderSlot": "Schulter",
	"09_TorsoSlot": "Rumpf",
	"10_WristLSlot": "Handgelenk (links)",
	"11_HandLSlot": "Hand (links)",
	"12_FingerLSlot": "Finger (links)",
	"13_FootSlot": "Fuß",
	"14_BellySlot": "Bauch",
}
## Rucksackplatz im Tooltip; %d = Nummer
const TEXT_BACKPACK_SLOT := "Rucksackplatz %d"
## leerer Platz; {slot}
@export_multiline var tip_empty_slot := "{slot}: leer"  # TR
@export_multiline var tip_eye := "Auge: Gegenstand hierher ziehen, um ihn genauer anzusehen."  # TR
@export_multiline var tip_mouth := "Mund: Speisen und Getränke hierher ziehen, um sie zu essen oder zu trinken."  # TR
## Attacke; {value}, {weapon} (mit Artikel, z. B. „ein Schwert“), {skill} (Waffentalent)
@export_multiline var tip_at := "Attacke (AT): Dies ist euer Attacke-Wert, der sich nach gewählter Waffe unterscheidet. Ihr nutzt aktuell {weapon} ({skill}), der Wert beträgt {value}. Um eine erfolgreiche Attacke durchzuführen, müsst ihr mit einem W20 höchstens diesen Wert würfeln."  # TR
## Parade; {value}, {weapon}, {skill}
@export_multiline var tip_pa := "Parade (PA): Mit diesem Wert wehrt ihr Angriffe ab. Ihr nutzt aktuell {weapon} ({skill}), der Wert beträgt {value}. Eine Parade gelingt, wenn ein W20 höchstens diesen Wert zeigt."  # TR
## Bewegungspunkte; {value}, {steps} (Laststufen)
@export_multiline var tip_bp := "Bewegungspunkte (BP): So viele Felder kommt der Held je Kampfrunde weit; Angriffe und Zauber kosten ebenfalls BP. Aktuell {value}. Die BP hängen von der Last ab:\n{steps}"  # TR
## Waffensymbol; {skill}
@export_multiline var tip_weapon := "Waffenart der Waffe in der rechten Hand: {skill}."  # TR
@export_multiline var tip_ducats := "Dukaten: die größte Münze. 1 Dukat = 10 Silbertaler = 100 Heller. Die Gruppe teilt sich ihr Vermögen."  # TR
@export_multiline var tip_silver := "Silbertaler: 1 Silbertaler = 10 Heller."  # TR
@export_multiline var tip_heller := "Heller: die kleinste Münze."  # TR
## Durst und Hunger; {value} (0–100), {state} (Stufentext)
@export_multiline var tip_thirst := "Durst: {state} Wer zu lange nichts trinkt, verliert Lebensenergie. Klick zeigt den Zustand."  # TR
@export_multiline var tip_hunger := "Hunger: {state} Wer zu lange nichts isst, verliert Lebensenergie. Klick zeigt den Zustand."  # TR
## gute Eigenschaft; {attribute}, {base}, {current}, {description}
@export_multiline var tip_attribute := "{attribute}: {description} Grundwert {base}, aktuell {current}. Proben gelingen, wenn ein W20 höchstens den Wert zeigt."  # TR
## schlechte Eigenschaft; {attribute}, {base}, {current}, {description}
@export_multiline var tip_negative := "{attribute}: {description} Grundwert {base}, aktuell {current}. Je niedriger, desto besser."  # TR
## Beschreibung je Eigenschaft (für {description})
@export var attribute_descriptions: Dictionary[String, String] = {  # TR
	"MU": "Mut beschreibt die Entschlossenheit und Kühnheit des Helden.",
	"KL": "Klugheit ist der Verstand des Helden, wichtig für Wissen und Zauberei.",
	"CH": "Charisma ist die Ausstrahlung des Helden, wichtig beim Handeln und Überzeugen.",
	"FF": "Fingerfertigkeit ist das Geschick der Hände, etwa beim Schlösserknacken.",
	"GE": "Gewandtheit ist die Beweglichkeit des Körpers, wichtig im Kampf.",
	"IN": "Intuition ist die Auffassungsgabe und das Gespür des Helden.",
	"KK": "Körperkraft bestimmt die Stärke und wie viel der Held tragen kann.",
	"AG": "Aberglaube lässt den Helden vor Unerklärlichem zurückschrecken.",
	"HA": "Höhenangst macht dem Helden an Abgründen und in der Höhe zu schaffen.",
	"RA": "Raumangst bedrückt den Helden in engen Gängen und Höhlen.",
	"GG": "Goldgier verleitet den Helden, Schätzen nicht zu widerstehen.",
	"TA": "Totenangst lässt den Helden vor Untoten und Gräbern erschaudern.",
	"NG": "Neugier treibt den Helden, alles zu untersuchen, auch Gefährliches.",
	"JZ": "Jähzorn lässt den Helden leicht die Beherrschung verlieren."}
## Lebensenergie; {value}, {max}
@export_multiline var tip_le := "Lebensenergie (LE): {value} von {max}. Sie sinkt durch Wunden, Hunger, Durst und Krankheit. Unter 5 wird der Held bewusstlos, bei 0 stirbt er."  # TR
## Zusatz zur Lebensenergie, wenn Hungern das LE-Maximum dauerhaft gesenkt hat (Forum B-52); {loss}
@export_multiline var tip_le_loss := "\nDurch Hunger und Durst dauerhaft verloren: {loss} LE vom Maximum. Nur ein Heiler gibt sie zurück."  # TR
## Astralenergie; {value}, {max}
@export_multiline var tip_ae := "Astralenergie (AE): {value} von {max}. Die Kraft, aus der Zauberkundige ihre Zauber wirken."  # TR
@export_multiline var tip_ae_none := "Astralenergie (AE): Nur Zauberkundige (Hexen, Druiden, Magier, Elfen) besitzen Astralenergie."  # TR
## Magieresistenz; {value}
@export_multiline var tip_mr := "Magieresistenz (MR): {value}. Sie erschwert feindliche Zauber gegen den Helden."  # TR
## Rüstungsschutz; {value}, {be} (Behinderung)
@export_multiline var tip_rs := "Rüstungsschutz (RS): {value}. So viele Schadenspunkte hält die Rüstung je Treffer ab. Die Behinderung durch die Rüstung beträgt {be}."  # TR
## Schutzgott; {deity}, {description}
@export_multiline var tip_deity := "Schutzgott: {deity}. {description}"  # TR
## Beschreibung je Gott (für {description})
@export var deity_descriptions: Dictionary[String, String] = {  # TR
	"keiner": "Der Held steht unter keinem besonderen göttlichen Schutz.",
	"Praios": "Praios ist der Gott der Sonne, des Gesetzes und der Wahrheit, Herr der Zwölfgötter.",
	"Rondra": "Rondra ist die Göttin des Kampfes, der Ehre und des Sturms.",
	"Efferd": "Efferd ist der Gott des Meeres, des Wassers und der Seefahrt.",
	"Travia": "Travia ist die Göttin der Gastfreundschaft, der Ehe und des Herdfeuers.",
	"Boron": "Boron wacht über Tod, Schlaf und Vergessen.",
	"Hesinde": "Hesinde ist die Göttin der Weisheit, der Gelehrsamkeit und der Magie.",
	"Firun": "Firun herrscht über den Winter und die Jagd.",
	"Tsa": "Tsa ist die Göttin der Geburt, der Erneuerung und der Freiheit.",
	"Phex": "Phex ist der Gott der Diebe, der Händler und des Glücks.",
	"Peraine": "Peraine ist die Göttin des Ackerbaus und der Heilkunst.",
	"Ingerimm": "Ingerimm ist der Gott des Feuers und des Handwerks, besonders von den Zwergen verehrt.",
	"Rahja": "Rahja ist die Göttin der Liebe, des Rausches und der Schönheit."}
## Zustände; {name}. Krankheit und Gift: Klick zeigt die Symptome
@export var status_tips: Dictionary[String, String] = {  # TR
	"diseased": "Krank: {name} leidet an einer Krankheit. Klick zeigt die Symptome; ein Heiler oder Heilkunde Krankheiten hilft.",
	"poisoned": "Vergiftet: {name} ist vergiftet. Klick zeigt die Symptome; Gegengifte und Heilkunde Gift helfen.",
	"petrified": "Versteinert: {name} ist zu Stein erstarrt und kann nicht handeln, bis der Zauber gebrochen ist.",
	"unconscious": "Ohnmächtig: {name} ist bewusstlos (LE unter 5) und erwacht erst, wenn die Lebensenergie steigt.",
	"dead": "Tot: {name} ist gestorben. Nur ein Wunder kann ihn zurückholen.",
	"drunk": "Betrunken: {name} hat zu tief ins Glas geschaut; Proben fallen schwerer.",
	"asleep": "Schläft: {name} schläft und handelt erst nach dem Aufwachen."}
## Größe; {value}
@export_multiline var tip_height := "Größe: {value} cm."  # TR
## Gewicht des Helden; {value}
@export_multiline var tip_weight := "Körpergewicht: {value} Unzen (40 Unzen sind etwa ein Kilogramm)."  # TR
## Last; {value}, {max}, {steps}
@export_multiline var tip_load := "Last: {value} von höchstens {max} Unzen, die der Held tragen kann (KK × 100). Die Bewegungspunkte sinken mit der Last:\n{steps}"  # TR
## Ausdauer; {value}
@export_multiline var tip_stamina := "Ausdauer: {value} (aktuelle Lebensenergie + Körperkraft). Sie bestimmt, wie lange der Held Anstrengungen durchhält."  # TR
## Stufe; {level}, {next} (AP der nächsten Stufe), {pending} (Hinweis auf eine anstehende Steigerung)
@export_multiline var tip_level := "Stufe {level}. Die nächste Stufe gibt es bei {next} Abenteuerpunkten.{pending}"  # TR
@export_multiline var tip_level_pending := "\nEin Stufenanstieg steht an: Eigenschaften, Energie und Steigerungsversuche warten auf die Verteilung (Plus- und Minus-Zeichen). Ein Klick hier lässt den Computer alles verteilen."  # TR
## Abenteuerpunkte; {value}, {missing}, {next}
@export_multiline var tip_ap := "Abenteuerpunkte (AP): {value}. Für die nächste Stufe ({next} AP) fehlen noch {missing}. AP gibt es für Kämpfe, gelöste Aufgaben und Abenteuer."  # TR
@export_multiline var tip_journal := "Tagebuch: Hier stehen alle Erlebnisse der Gruppe."  # TR
@export_multiline var tip_spells := "Zauber: alle Zauber des Helden mit ihren Werten."  # TR
@export_multiline var tip_skills := "Talente: alle Talente des Helden mit ihren Werten."  # TR
@export_multiline var tip_attributes := "Eigenschaften: die Übersicht mit Werten und Ausrüstung (diese Seite)."  # TR
@export_multiline var tip_back := "Zurück zum Spiel (Esc)."  # TR
## Talent; {entry}, {value}, {trio}, {category} (Beschreibung der Gruppe), {limit}
@export_multiline var tip_skill := "{entry}: Talentwert {value}. Eine Probe würfelt dreimal W20 gegen {trio}; der Talentwert gleicht Fehlwürfe aus. {category} Je Stufe steigt es höchstens {limit}-mal."  # TR
## Nahkampftalent; {entry}, {value}, {at}, {pa}
@export_multiline var tip_skill_combat := "{entry}: Talentwert {value}. Mit dieser Waffenart beträgt die Attacke {at} und die Parade {pa} (vor Waffe und Behinderung). Steigt das Talent, wählst du, ob der Punkt auf AT oder PA geht."  # TR
## Fernkampftalent; {entry}, {value}
@export_multiline var tip_skill_ranged := "{entry}: Talentwert {value}. Er bestimmt die Trefferprobe mit dieser Fernkampfwaffe."  # TR
## Beschreibung je Talentgruppe
@export var skill_category_descriptions: Dictionary[String, String] = {  # TR
	"Kampf": "Kampftalente bestimmen Attacke und Parade mit der jeweiligen Waffenart.",
	"Körper": "Körpertalente betreffen Beweglichkeit, Ausdauer und Geschick des Körpers.",
	"Gesellschaft": "Gesellschaftstalente helfen im Umgang mit anderen Menschen.",
	"Natur": "Naturtalente helfen in der Wildnis: Fährten, Pflanzen, Orientierung.",
	"Wissen": "Wissenstalente stehen für Gelehrsamkeit und Kenntnisse.",
	"Handwerk": "Handwerkstalente umfassen Fertigkeiten mit Werkzeug und Händen, auch die Heilkunst.",
	"Intuition": "Intuitionstalente beruhen auf Gespür und Wahrnehmung."}
## Zauber; {entry}, {school}, {value}, {trio}, {cost}, {description}
@export_multiline var tip_spell := "{entry} ({school}): Zauberfertigkeit {value}, Probe auf {trio}, Kosten {cost}.\n\n{description}"  # TR
@export_multiline var tip_page := "Weitere Einträge auf dieser Seite."  # TR
## Umwandeln; {left} (in diesem Aufstieg noch erlaubt)
@export_multiline var tip_transfer_skills := "Umwandeln: Talent- in Zaubersteigerungsversuche tauschen. In diesem Aufstieg geht das noch mit {left} Versuchen (Hexen, Druiden und Magier im Profi-Modus)."  # TR
@export_multiline var tip_weapon_attack := "{entry}: einen übrigen Punkt auf die Attacke legen (AT {at} → {next}, noch {open} übrig)."  # TR
@export_multiline var tip_weapon_attack_back := "{entry}: einen Punkt aus diesem Aufstieg wieder von der Attacke nehmen (AT {at} → {before})."  # TR
@export_multiline var tip_weapon_parry_back := "{entry}: einen Punkt aus diesem Aufstieg wieder von der Parade nehmen (PA {pa} → {before})."  # TR
@export_multiline var tip_weapon_parry := "{entry}: einen übrigen Punkt auf die Parade legen (PA {pa} → {next}, noch {open} übrig)."  # TR
@export_multiline var tip_transfer_spells := "Umwandeln: Zauber- in Talentsteigerungsversuche tauschen. In diesem Aufstieg geht das noch mit {left} Versuchen (Hexen, Druiden und Magier im Profi-Modus)."  # TR

## Im Kampf: die BP, die der Held noch hat (nach dem Schließen liest der Kampf sie zurück)
var in_fight := false
var fight_bp := 0
## Slot, auf dem das Rechtsklick-Menü geöffnet wurde (leer = Hintergrund)
var _context_slot: Dictionary = {}
## Das Rechtsklick-Menü ist offen
var menu_open := false
## Während eine Rückfrage offen ist, nimmt der Bildschirm keine Klicks auf Slots an
var _question_open := false

var _hero: Hero
## Anlege-Animation (Helm, Ring …) wie im Original; Klicks und Tasten brechen sie ab
var equip_animation := EquipAnimation.new()
## Eigenschaftskürzel (auch LE, AE, MR, RS) -> Werte-Label
var _value_labels: Dictionary[String, Label] = {}
## Slotname -> das in `_create_icons()` erzeugte Icon-Kind des jeweiligen
## Slot-Panels, zum Befuellen in `_refresh()`.
var _backpack_icons: Dictionary[String, TextureRect] = {}
var _body_icons: Dictionary[String, TextureRect] = {}
## Slotname -> Stueckzahl-Label des Slot-Panels (Rucksack- und Koerperslots heissen verschieden)
var _count_labels: Dictionary[String, Label] = {}
## Zustandswort -> Label in `StatusGrid` (`_build_status_labels`)
var _status_labels: Dictionary[StringName, Label] = {}
## Bedienfelder in Prüfreihenfolge (kleine vor großen): {"control": Control, "key": String}
var _targets: Array[Dictionary] = []
## Schlüssel des Bedienfelds unter der Maus ("" = keins)
var _hover_key := ""
var _hover_control: Control
var _level_blink: Tween

## Gerade "in der Hand" gehaltener Gegenstand (Ziehen oder Klick-Klick,
## siehe „Gegenstaende verschieben" unten). `null` = nichts wird getragen.
var _carry_item: Item = null
## Wie viele Stueck davon (beim Teilen eines Stapels weniger als am Platz liegen)
var _carry_count := 0
## {"hero": Hero, "kind": "backpack"/"body", "slot": String} - woher `_carry_item` stammt; leer
## bei einem neuen Gegenstand (`carry_new_item`). Der Platz bleibt waehrend des Tragens
## unveraendert (nur das Icon wird ausgeblendet) - ein Abbruch muss nichts zurueckschreiben.
var _carry_source: Dictionary = {}
## Fenster mit den Schlüsseln eines Schlüsselbunds (`KeyringWindow`); ein dort genommener Schlüssel trägt als Ursprung
## {"keyring": true, "hero": null, "ring_hero", "ring_slot"} und kehrt beim Abbrechen an den Bund zurück
var _keyring_window := KeyringWindow.new()
## Gelb umrandetes Ursprungs-Panel (`_carry_view_changed`)
var _highlighted_panel: Control = null
## Slot, auf dem der aktuell gehaltene Mausknopf gedrueckt wurde -
## unterscheidet in `_on_slot_released()` einen reinen Klick (loslassen
## auf demselben Slot) von einem Ziehen (loslassen woanders).
var _pressed_slot: Dictionary = {}
## Gelber Rahmen fuers Quell-Panel waehrend des Tragens, in `_ready()`
## einmal gebaut (gleiche Form wie `StyleBoxFlat_slot` im Theme, nur mit
## leuchtender Umrandung statt der gedeckten Standardfarbe).
var _highlight_style: StyleBoxFlat
## Rahmen der passenden Körperplätze, solange ein Gegenstand in der Hand ist: darf anlegen bzw. darf nicht (PT18)
var _allowed_style: StyleBoxFlat
var _forbidden_style: StyleBoxFlat
var _slot_mark_panels: Array[Control] = []
const ALLOWED_COLOR := Color(0.3, 0.6, 1.0)
const FORBIDDEN_COLOR := Color(0.95, 0.2, 0.15)


func _ready() -> void:
	visible = false
	for abbr in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES + ["LE", "AE", "MR", "RS"]:
		_value_labels[abbr] = get_node("%" + abbr + "_Value")
	# Eigenschaftsnamen aus den Originaltexten der eingerichteten Fassung (wie in der Erschaffung), nicht über gettext:
	# sonst übersetzt die Szene einzelne deutsche Namen und andere nicht
	for abbr: String in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES:
		var name_label: Label = _value_labels[abbr].get_parent().get_node(abbr + "_Name")
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_label.text = _attribute_name(abbr)
	_backpack_icons = _create_icons(_inventory_grid, Hero.BACKPACK_SLOTS)
	_body_icons = _create_icons(_body_view, Hero.BODY_SLOTS)
	add_child(equip_animation)
	add_child(_keyring_window)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	_build_status_labels()
	_register_targets()
	_arrow_left.pressed.connect(_switch_hero.bind(-1))
	_arrow_right.pressed.connect(_switch_hero.bind(1))
	for i in 2:
		var arrow := _arrow_left if i == 0 else _arrow_right
		arrow.mouse_entered.connect(_on_arrow_hover.bind(i))
		arrow.mouse_exited.connect(_on_arrow_hover.bind(-1))
	_arrow_blink.wait_time = CARRY_ARROW_BLINK
	_arrow_blink.timeout.connect(_blink_carry_arrow)
	add_child(_arrow_blink)
	%Journal.pressed.connect(_open_journal)
	%BackButton.pressed.connect(close)
	%AutoButton.pressed.connect(_complete_automatically)
	_loot.take_all_pressed.connect(func() -> void:
		_loot_give(_loot_heroes if not _loot_heroes.is_empty() else GameState.active_heroes()))
	_loot.take_hero_pressed.connect(func() -> void: _loot_give([_hero]))
	_loot.take_donkey_pressed.connect(_loot_to_donkey)
	_loot.extended_changed.connect(func() -> void:
		_clear_hover()
		_carry_view_changed())
	%AttributesButton.pressed.connect(show_page.bind(&"attributes"))
	%SkillsButton.pressed.connect(show_page.bind(&"skills"))
	%SpellsButton.pressed.connect(show_page.bind(&"spells"))
	show_page(&"attributes")
	# „Umwandeln“ beider Seiten in die rechte Knopfspalte unter „Computer verteilt“ (Playtest 20.12.2026)
	var column := %AutoButton.get_parent() as Container
	_skills_page.move_transfer_to(column, %AutoButton.get_index() + 1)
	_spells_page.move_transfer_to(column, %AutoButton.get_index() + 2)
	_skills_page.transfer_requested.connect(_transfer_increases.bind(true))
	_skills_page.weapon_point_assigned.connect(_refresh)
	_spells_page.transfer_requested.connect(_transfer_increases.bind(false))
	InputManager.action_pressed.connect(_on_action)
	tree_exiting.connect(func() -> void:
		InputManager.pop_context(InputManager.Context.CHARACTER_SCREEN))
	visibility_changed.connect(_clear_hover)
	# Die Plus-/Minus-Symbole erscheinen erst beim Stufenanstieg
	for abbr in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES + ["LE", "AE"]:
		(get_node("%" + abbr + "_Mark") as Control).modulate.a = 0.0
		(get_node("%" + abbr + "_Mark") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	_highlight_style = StyleBoxFlat.new()
	_highlight_style.bg_color = Color(0.16, 0.11, 0.07, 1)
	_highlight_style.set_border_width_all(2)
	_highlight_style.border_color = Color(1, 0.92, 0.2, 1)
	_highlight_style.set_corner_radius_all(2)
	_allowed_style = _highlight_style.duplicate()
	_allowed_style.border_color = ALLOWED_COLOR
	_forbidden_style = _highlight_style.duplicate()
	_forbidden_style.border_color = FORBIDDEN_COLOR


## Bedienfelder mit Umrandung und Tooltip, in der Reihenfolge der Prüfung (Plätze zuerst)
func _register_targets() -> void:
	for slot_name in _backpack_icons:
		_targets.append({"control": _panel_for("backpack", slot_name), "key": "backpack:" + slot_name})
	for slot_name in _body_icons:
		_targets.append({"control": _panel_for("body", slot_name), "key": "body:" + slot_name})
	_targets.append({"control": _eye_zone, "key": "eye"})
	_targets.append({"control": _mouth_zone, "key": "mouth"})
	for pair in [[%ArrowLeft, "arrow_left"], [%ArrowRight, "arrow_right"], [%Portrait, "portrait"],
			[%WeaponFiller, "weapon"], [%ATBox, "at"], [%PABox, "pa"], [%BPBox, "bp"],
			[%DucatsUnit, "ducats"], [%SilverUnit, "silver"], [%HellerUnit, "heller"], [%ThirstBar, "thirst"],
			[%HungerBar, "hunger"], [%APBox, "ap"], [%LevelBox, "level"], [%DeityRow, "deity"],
			[%StatHeight, "height"], [%StatWeight, "weight"], [%StatLoad, "load"], [%StatStamina, "stamina"],
			[%Journal, "journal"], [%SpellsButton, "spells"], [%SkillsButton, "skills"],
			[%AttributesButton, "attributes"], [%BackButton, "back"]]:
		_targets.append({"control": pair[0], "key": pair[1]})
	for abbr in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES + ["LE", "AE", "MR", "RS"]:
		_targets.append({"control": get_node("%" + abbr + "_Row"), "key": "attr:" + abbr})
	for icon_name in STATUS_ICONS:
		_targets.append({"control": get_node("%" + icon_name), "key": "status:" + STATUS_ICONS[icon_name]})
	for status in _status_labels:
		_targets.append({"control": _status_labels[status], "key": "status:" + status})


## Setzt in jedes benannte Slot-Panel unter `root` ein zentriertes
## Icon-TextureRect und ein Stueckzahl-Label (unten rechts) als Kinder -
## `_refresh()` befuellt beide dann nur noch aus `Hero.backpack`/`Hero.body`. Fehlt ein Slot-Panel
## (Tippfehler, Szene noch unvollstaendig), wird er stillschweigend
## uebersprungen statt die Szene zum Absturz zu bringen.
func _create_icons(root: Node, slot_names: Array[String]) -> Dictionary[String, TextureRect]:
	var icons: Dictionary[String, TextureRect] = {}
	var settings := LabelSettings.new()
	var font := load(STACK_FONT) as Font if ResourceLoader.exists(STACK_FONT) else null
	if font != null:
		settings.font = font
		settings.font_size = STACK_FONT_SIZE
	settings.shadow_color = Color.BLACK
	settings.shadow_offset = Vector2(1, 1)
	settings.shadow_size = 0
	for slot_name in slot_names:
		var slot_panel: Control = root.get_node_or_null(slot_name) as Control
		if slot_panel == null:
			push_warning("CharacterScreen: Slot-Panel '%s' fehlt in der Szene." % slot_name)
			continue
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		# KEEP_CENTERED statt KEEP_ASPECT_CENTERED: das Icon bleibt in seiner
		# tatsaechlichen Pixelgroesse, nur zentriert - kein Hoch-/Herunter-
		# skalieren, das die Pixelart-Grafik verwaschen wuerde.
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_panel.add_child(icon)
		icons[slot_name] = icon
		var count := Label.new()
		count.name = "Count"
		count.label_settings = settings
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_panel.add_child(count)
		# unten rechts verankert, waechst nach links/oben: ein- und zweistellig buendig rechts
		count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
		count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		count.grow_vertical = Control.GROW_DIRECTION_BEGIN
		count.offset_right = -STACK_INSET
		count.offset_bottom = -STACK_INSET
		_count_labels[slot_name] = count
	return icons


## Traegt die Icons der belegten Slots ein, leert alle anderen.
func _fill_slots(icons: Dictionary[String, TextureRect]) -> void:
	for slot_name in icons:
		_show_slot(slot_name)


## Icon und Stueckzahl (nur bei Stapeln ueber 1) eines Slots aus dem Helden; was gerade an der
## Maus haengt, fehlt
func _show_slot(slot_name: String) -> void:
	var item := _hero.item_at(slot_name)
	var count := _hero.count_at(slot_name)
	if _carry_item != null and not _carry_source.is_empty() and _carry_source.hero == _hero \
			and _carry_source.slot == slot_name:
		# an der Maus: ganz ausgeblendet, beim Teilen bleibt der Rest sichtbar
		count -= _carry_count
		if count <= 0:
			item = null
	var icons := _backpack_icons if _backpack_icons.has(slot_name) else _body_icons
	icons[slot_name].texture = item.icon if item else null
	if _count_labels.has(slot_name):
		_count_labels[slot_name].text = str(count) if count > 1 else ""


## Inventar geaendert (auch von ausserhalb, z. B. Benutzen): neu zeichnen, wenn es diesen Helden
## betrifft
func _on_inventory_changed(hero: Hero) -> void:
	if visible and hero == _hero:
		_refresh()


## ---------------------------------------------------------------------
## Bedienfelder: Umrandung, Tooltip, gewählter Gegenstand
## ---------------------------------------------------------------------

## Bedienfeld unter `point` (Bildschirmkoordinaten), {} wenn keins; unsichtbare und ausgeblendete Felder zählen nicht
func _target_at(point: Vector2) -> Dictionary:
	var candidates: Array[Dictionary] = []
	# Nur das Oberste an diesem Punkt zählt: Schlüsselbund, dann das Fach (Beute, Packesel), dann der Bildschirm
	if _keyring_window.is_open() and _keyring_window.contains(point):
		candidates = _keyring_window.targets()
	elif _loot.covers(point):
		candidates = _loot.targets()
	else:
		var page := _current_page()
		if page != null:
			candidates.append_array(page.targets())
		candidates.append_array(_targets)
	for target in candidates:
		var control: Control = target.control
		if _body_locked() and _body_view.is_ancestor_of(control):
			continue
		var rect: Rect2 = target.get("rect", control.get_global_rect())
		if control.is_visible_in_tree() and control.modulate.a > 0.0 and rect.has_point(point):
			return target
	return {}


## Ist das Fach (Beute, Packesel) ausgefahren, liegt es vor der Körperansicht: Ihre Plätze, Auge und Mund ruhen dann ganz,
## auch wo sie am Rand noch hervorschauen (F105)
func _body_locked() -> bool:
	return _loot.visible and _loot.extended


## Maus bewegt: Umrandung, Tooltip und die Leiste mit dem gewählten Gegenstand nachziehen
func _update_hover(point: Vector2) -> void:
	var target := _target_at(point) if not _question_open and not menu_open else {}
	var key: String = target.get("key", "")
	if key != _hover_key:
		_hover_key = key
		_hover_control = target.get("control")
		if key.is_empty():
			_hover_frame.clear()
			_tooltip.hide_text()
		else:
			_hover_frame.frame(target.get("rect", _hover_control.get_global_rect()))
	if not key.is_empty():
		# Mit einem Gegenstand in der Hand keine Tooltips (sie würden das Ablegen verdecken)
		if _carry_item != null:
			_tooltip.hide_text()
		else:
			_tooltip.show_text(_tooltip_for(key))
	_show_selected_item()


func _clear_hover() -> void:
	_hover_key = ""
	_hover_control = null
	if _hover_frame != null:
		_hover_frame.clear()
		_tooltip.hide_text()


## Leiste über der Körperansicht: der Gegenstand unter der Maus, mit Gegenstand in der Hand dahinter in Gelb
## „(Schwert in Hand)“; ohne Gegenstand unter der Maus nur der in der Hand
func _show_selected_item() -> void:
	var hovered: Item = null
	if _hover_key.begins_with("backpack:") or _hover_key.begins_with("body:"):
		var slot := _hover_key.get_slice(":", 1)
		if not _is_source({"slot": slot}):
			hovered = _hero.item_at(slot)
	elif _hover_key.begins_with("keyring:"):
		hovered = _keyring_item(_hover_key.get_slice(":", 1).to_int())
	elif _hover_key.begins_with("loot:"):
		var index := _hover_key.get_slice(":", 1).to_int()
		hovered = _loot.entries[index].item if index < _loot.entries.size() else null
	var text := ""
	if hovered != null and _carry_item != null:
		text = "%s [color=#%s](%s in Hand)[/color]" % [_escape(hovered.item_name), YELLOW, _escape(_carry_item.item_name)]
	elif hovered != null:
		text = _escape(hovered.item_name)
	elif _carry_item != null:
		text = _escape(_carry_item.item_name)
	_item_name.set_text(text)


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


## Tooltip-Text eines Bedienfelds (Platzhalter siehe die Exporte)
func _tooltip_for(key: String) -> String:
	if _hero == null:
		return ""
	var values := {"name": _hero.character_name.capitalize()}
	var kind := key.get_slice(":", 0)
	var arg := key.get_slice(":", 1)
	match kind:
		"keyring":
			var key_item := _keyring_item(arg.to_int())
			if key_item == null:
				return ""
			values.merge({"item": key_item.item_name, "weight": key_item.weight_ounces, "count": 1})
			return _fill(tip_item, values)
		"backpack", "body":
			var item := _hero.item_at(arg)
			if item == null:
				values["slot"] = _slot_title(kind, arg)
				return _fill(tip_empty_slot, values)
			values.merge({"item": item.item_name, "weight": item.weight_ounces * _hero.count_at(arg) if item.stackable
				else item.weight_ounces, "count": _hero.count_at(arg)})
			return _fill(tip_item, values)
		"attr":
			return _attribute_tooltip(arg, values)
		"status":
			return _fill(status_tips.get(arg, ""), values)
		"skill":
			var talent := Database.talent(arg)
			if talent.category == Talent.Category.COMBAT:
				values.merge({"entry": SkillListPage.display_name(arg, true), "value": _hero.skills.get(arg, 0),
					"at": _hero.attack_values.get(arg, 0), "pa": _hero.parry_values.get(arg, 0)})
				return _fill(tip_skill_combat if arg in Hero.WEAPON_TYPE_NAMES else tip_skill_ranged, values)
			values.merge({"entry": SkillListPage.display_name(arg, true), "value": _hero.skills.get(arg, 0), "trio": "/".join(talent.trio),
				"category": I18n.t(skill_category_descriptions.get(SkillListPage.CATEGORY_NAMES[talent.category], "")),
				"limit": talent.max_increase_per_level})
			return _fill(tip_skill, values)
		"spell":
			var spell := Database.spell(arg)
			values.merge({"entry": SkillListPage.display_name(arg, false), "school": SkillListPage.school_title(spell.school), "value": _hero.spell_value(arg),
				"trio": "/".join(spell.trio), "cost": I18n.t("%d AE") % spell.cost() if spell.cost() >= 0 else I18n.t("nach Wirkung"),
				"description": _spell_description(spell)})
			return _fill(tip_spell, values)
		"to_attack", "to_parry":
			var attack := kind == "to_attack"
			values.merge({"entry": SkillListPage.display_name(arg, true), "at": _hero.attack_values.get(arg, 0),
				"pa": _hero.parry_values.get(arg, 0), "open": _hero.open_weapon_points.get(arg, 0),
				"next": (_hero.attack_values.get(arg, 0) if attack else _hero.parry_values.get(arg, 0)) + 1})
			return _fill(tip_weapon_attack if attack else tip_weapon_parry, values)
		"from_attack", "from_parry":
			var attack := kind == "from_attack"
			values.merge({"entry": SkillListPage.display_name(arg, true), "at": _hero.attack_values.get(arg, 0), "pa": _hero.parry_values.get(arg, 0),
				"before": (_hero.attack_values.get(arg, 0) if attack else _hero.parry_values.get(arg, 0)) - 1})
			return _fill(tip_weapon_attack_back if attack else tip_weapon_parry_back, values)
		"page":
			return _fill(tip_page, values)
		"transfer":
			values["left"] = _hero.open_transfer
			return _fill(tip_transfer_skills if _page_name == &"skills" else tip_transfer_spells, values)
	var weapon := _hero.ready_weapon()
	var skill: Weapon.WeaponSkill = _weapon_skill()
	values["weapon"] = weapon.with_article() if weapon != null else I18n.t("keine Waffe")
	values["skill"] = NltTexts.text("GLOBLTXT", GLOBL_SKILL_NAMES + skill)
	match key:
		"portrait":
			values["class"] = _hero.class_title()
			return _fill(tip_portrait, values)
		"arrow_left":
			return _fill(tip_arrow_left, values)
		"arrow_right":
			return _fill(tip_arrow_right, values)
		"eye":
			return _fill(tip_eye, values)
		"mouth":
			return _fill(tip_mouth, values)
		"weapon":
			return _fill(tip_weapon, values)
		"at":
			values["value"] = _hero.ready_attack()
			return _fill(tip_at, values)
		"pa":
			values["value"] = _hero.ready_parry()
			return _fill(tip_pa, values)
		"bp":
			values.merge({"value": _hero.movement_points, "steps": _movement_steps_text()})
			return _fill(tip_bp, values)
		"ducats":
			return _fill(tip_ducats, values)
		"silver":
			return _fill(tip_silver, values)
		"heller":
			return _fill(tip_heller, values)
		"thirst":
			values.merge({"value": _hero.thirst, "state": _need_text(thirst_texts, _hero.thirst)})
			return _fill(tip_thirst, values)
		"hunger":
			values.merge({"value": _hero.hunger, "state": _need_text(hunger_texts, _hero.hunger)})
			return _fill(tip_hunger, values)
		"ap", "level":
			var next := GameState.rules.advancement.ap_threshold(_hero.level + 1)
			values.merge({"value": _hero.adventure_points, "next": next, "level": _hero.level,
				"missing": maxi(0, next - _hero.adventure_points),
				"pending": _fill(tip_level_pending, values) if _level_pending() else ""})
			return _fill(tip_ap if key == "ap" else tip_level, values)
		"deity":
			var deity: String = Hero.DEITY_NAMES[_hero.deity]
			values.merge({"deity": I18n.t(deity), "description": I18n.t(deity_descriptions.get(deity, ""))})
			return _fill(tip_deity, values)
		"height":
			values["value"] = _hero.height_cm
			return _fill(tip_height, values)
		"weight":
			values["value"] = _hero.body_weight_ounces
			return _fill(tip_weight, values)
		"load":
			values.merge({"value": _hero.carried_weight(), "max": GameState.rules.carrying.max_load(_hero),
				"steps": _movement_steps_text()})
			return _fill(tip_load, values)
		"stamina":
			values["value"] = _hero.stamina()
			return _fill(tip_stamina, values)
		"journal":
			return _fill(tip_journal, values)
		"spells":
			return _fill(tip_spells, values)
		"skills":
			return _fill(tip_skills, values)
		"attributes":
			return _fill(tip_attributes, values)
		"back":
			return _fill(tip_back, values)
	return ""


func _attribute_tooltip(abbr: String, values: Dictionary) -> String:
	match abbr:
		"LE":
			values.merge({"value": _hero.life, "max": _hero.max_life, "loss": _hero.life_loss})
			return _fill(tip_le, values) + (_fill(tip_le_loss, values) if _hero.life_loss > 0 else "")
		"AE":
			values.merge({"value": _hero.astral_energy, "max": _hero.max_astral})
			return _fill(tip_ae if _hero.max_astral > 0 else tip_ae_none, values)
		"MR":
			values["value"] = _hero.total_magic_resistance()
			return _fill(tip_mr, values)
		"RS":
			values.merge({"value": _hero.armour, "be": _hero.encumbrance})
			return _fill(tip_rs, values)
	var negative := abbr in Hero.NEGATIVE_ATTRIBUTES
	values["attribute"] = _attribute_name(abbr)
	values["description"] = I18n.t(attribute_descriptions.get(abbr, ""))
	values["base"] = _hero.negative_attributes.get(abbr, 0) if negative else _hero.base_attribute(abbr)
	values["current"] = _hero.negative_attribute(abbr) if negative else _hero.attribute(abbr)
	return _fill(tip_negative if negative else tip_attribute, values)


## Platzhalter füllen; der Text darf BBCode enthalten, die Werte nicht
## Name einer Eigenschaft (MU … JZ) aus den Originaltexten
static func _attribute_name(abbr: String) -> String:
	return NltTexts.text("GLOBLTXT", ATTRIBUTE_TEXTS.get(abbr, 0))


## Vorlage übersetzen (eigene Texte, `# TR`) und die Platzhalter füllen
static func _fill(template: String, values: Dictionary) -> String:
	template = I18n.t(template)
	var safe := {}
	for key in values:
		safe[key] = _escape(str(values[key]))
	return template.format(safe)


## Laststufen als Zeilen „ab 0 Unzen: 8 BP“
func _movement_steps_text() -> String:
	var lines: PackedStringArray = []
	for step in GameState.rules.carrying.movement_steps(_hero):
		lines.append(I18n.t("ab %d Unzen: %d BP") % [step.x, step.y])
	return "\n".join(lines)


## Stufentext für Hunger bzw. Durst (0–100 auf acht Stufen)
func _need_text(texts: PackedStringArray, value: int) -> String:
	if texts.is_empty():
		return ""
	var index := clampi(floori(value * texts.size() / 101.0), 0, texts.size() - 1)
	return I18n.t(texts[index]).format({"name": _hero.character_name.capitalize()})


func _slot_title(kind: String, slot: String) -> String:
	if kind == "backpack":
		return I18n.t(TEXT_BACKPACK_SLOT) % (int(slot.get_slice("_", 1)) + 1)
	return I18n.t(SLOT_TITLES.get(slot, slot.substr(3).trim_suffix("Slot")))


## Waffenart der Waffe in der rechten Hand (auch Fernkampfwaffen; sonst waffenlos)
func _weapon_skill() -> Weapon.WeaponSkill:
	var item: Item = _hero.body.get(Hero.RIGHT_HAND_SLOT)
	if item is Weapon and not (item as Weapon).broken:
		return (item as Weapon).weapon_skill
	return Weapon.WeaponSkill.NONE


## Klick auf ein Bedienfeld ohne eigenen Knopf (Durst, Hunger, Zustände); true, wenn er etwas auslöste
func _click_target(key: String) -> bool:
	match key:
		"thirst":
			_notice(_need_text(thirst_texts, _hero.thirst))
			return true
		"hunger":
			_notice(_need_text(hunger_texts, _hero.hunger))
			return true
		"status:diseased":
			_show_disease(false)
			return true
		"status:poisoned":
			_show_poison(false)
			return true
	if key.begins_with("status:"):
		_notice(_tooltip_for(key))
		return true
	if (key.begins_with("skill:") or key.begins_with("spell:")) and not in_fight:
		var page := _current_page()
		if page != null and page.can_increase(key.get_slice(":", 1)):
			_attempt(key.get_slice(":", 1), key.begins_with("skill:"))
			return true
	if key.begins_with("attr:") and _mark_shown(key.get_slice(":", 1)):
		_level_step(key.get_slice(":", 1))
		return true
	if (key == "level" or key == "ap") and _anything_open() and GameState.game_mode == GameState.GameMode.ADVANCED:
		_complete_automatically()
		return true
	return false


## Steht beim gezeigten Helden noch etwas aus einem Stufenanstieg aus? (`AdvancementRules.has_open_steps`)
func _level_pending() -> bool:
	return _hero != null and GameState.rules.advancement.has_open_steps(_hero)


## ---------------------------------------------------------------------
## Stufenaufstieg: Plus- und Minus-Zeichen, einzelne Schritte, Computer
## ---------------------------------------------------------------------

## Plus bei den guten Eigenschaften (noch unter 20), Minus bei den schlechten (über 2), Plus bei LE und – nur bei
## Zauberkundigen – AE, solange der Schritt offen ist. Im Anfängermodus verteilt der Computer, dort gibt es keine Zeichen.
func _update_marks() -> void:
	var advanced := GameState.game_mode == GameState.GameMode.ADVANCED and not in_fight
	var rules := GameState.rules.advancement
	for abbr in Character.ATTRIBUTES:
		_set_mark(abbr, advanced and _hero.open_attribute_raises > 0 and abbr in rules.raisable_attributes(_hero))
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		_set_mark(abbr, advanced and _hero.open_negative_lowers > 0 and abbr in rules.lowerable_negatives(_hero))
	_set_mark("LE", advanced and _hero.open_life_astral > 0)
	_set_mark("AE", advanced and _hero.open_life_astral > 0 and _hero.is_spellcaster())


func _set_mark(abbr: String, shown: bool) -> void:
	var mark := get_node("%" + abbr + "_Mark") as Control
	mark.modulate.a = 1.0 if shown else 0.0


func _mark_shown(abbr: String) -> bool:
	var mark := get_node_or_null("%" + abbr + "_Mark") as Control
	return mark != null and mark.modulate.a > 0.0


## Klick auf eine Eigenschaft mit Plus/Minus bzw. auf LE/AE: erst fragen, dann steigern bzw. versuchen zu senken
func _level_step(abbr: String) -> void:
	var rules := GameState.rules.advancement
	var values := {"name": _hero.character_name.capitalize()}
	if abbr in Character.ATTRIBUTES:
		values["attribute"] = _attribute_name(abbr)
		if not await _ask(_fill(text_raise_question, values)):
			return
		rules.raise_attribute(_hero, abbr)
		_hero.open_attribute_raises -= 1
		values["value"] = _hero.base_attribute(abbr)
		_refresh()
		await _notice(_fill(text_raise_done, values))
	elif abbr in Hero.NEGATIVE_ATTRIBUTES:
		values.merge({"attribute": _attribute_name(abbr), "value": _hero.negative_attributes.get(abbr, 0)})
		if not await _ask(_fill(text_lower_question, values)):
			return
		var lowered: bool = rules.lower_negative(_hero, abbr)
		_hero.open_negative_lowers -= 1
		values["value"] = _hero.negative_attributes.get(abbr, 0)
		_refresh()
		await _notice(_fill(text_lower_done if lowered else text_lower_failed, values))
	else:
		await _gain_life_astral()
	_refresh()


## LE/AE-Gewinn: ohne Zauber LE + W6 + 1 (CMASK 69); Zauberkundige verteilen W6 + 3 Punkte selbst (CMASK 67).
## Danach darf ein Magier im Profi-Modus Zauberversuche in AE tauschen (CMASK 68).
func _gain_life_astral() -> void:
	var rules := GameState.rules.advancement
	var values := {"name": _hero.character_name.capitalize()}
	var caster := _hero.is_spellcaster()
	if not await _ask(_fill(text_life_astral_question if caster else text_life_question, values)):
		return
	var roll: int = rules.roll_life_astral(_hero)
	var points: int = rules.free_points(_hero, roll)
	var life := -1
	if points > 0:
		_question_open = true
		# Schieberegler LE ↔ AE (PT49), vorbelegt wie der Computer verteilt: die Hälfte (abgerundet) auf die LE
		life = await Ui.distribute(NltTexts.text("CMASK", 67) % points, points, "LE", "AE", floori(points / 2.0))
		_question_open = false
		if life < 0:
			life = -1
	var gained: Vector2i = rules.gain_life_astral(_hero, roll, life)
	_hero.open_life_astral -= 1
	_refresh()
	await _notice(NltTexts.text("CMASK", 69) % gained.x)
	if gained.y > 0:
		await _notice(_fill(text_astral_gained, {"value": gained.y}))
	if rules.can_trade_for_astral(rules.session_for(_hero)) and await _ask(NltTexts.text("CMASK", 68)):
		var astral: int = rules.trade_for_astral(_hero)
		_refresh()
		await _notice(_fill(text_astral_gained, {"value": astral}))


## Steigerungsversuch (Talent bzw. Zauber): Rückfrage, Wurf, Meldung; ein gesteigertes Kampftalent fragt,
## ob der Punkt auf AT oder PA geht (eigenes Fenster)
func _attempt(entry: String, is_skill: bool) -> void:
	var rules := GameState.rules.advancement
	var value: int = _hero.skills.get(entry, 0) if is_skill else _hero.spell_value(entry)
	var values := {"name": _hero.character_name.capitalize(), "entry": SkillListPage.display_name(entry, is_skill), "value": value,
		"left": _hero.skill_increases if is_skill else _hero.spell_increases}
	if not await _ask(_fill(text_attempt_question, values)):
		return
	var session := rules.session_for(_hero)
	var result := rules.increase_skill(session, entry) if is_skill else rules.increase_spell(session, entry)
	values["value"] = _hero.skills.get(entry, 0) if is_skill else _hero.spell_value(entry)
	_refresh()
	match result:
		AdvancementRules.Result.INCREASED:
			await _notice(_fill(text_attempt_done, values))
			# A43: im Original immer auf die AT; sonst wird der Punkt „übrig“ und der Spieler verteilt ihn auf der
			# Kampfseite (Plus neben AT bzw. PA)
			if is_skill and entry in Hero.WEAPON_TYPE_NAMES and not Settings.rules.level_up_always_attack:
				GameState.rules.creation.open_weapon_point(_hero, Hero.WEAPON_TYPE_NAMES.find(entry) as Hero.WeaponType)
		AdvancementRules.Result.FAILED:
			var counters: Dictionary = _hero.level_skill_counters if is_skill else _hero.level_spell_counters
			var failures: int = (counters.get(entry, Vector2i.ZERO) as Vector2i).x
			await _notice(NltTexts.text("CMASK", 60) if failures >= GameState.rules.advancement.max_failures()
					else _fill(text_attempt_failed, values))
	_refresh()


## „Umwandeln“ (CMASK 72/73): von der Talentseite Talent- in Zauberversuche, von der Zauberseite umgekehrt;
## höchstens so viele, wie der Aufstieg noch erlaubt und die Seite Versuche hat
func _transfer_increases(from_skills: bool) -> void:
	var available := _hero.skill_increases if from_skills else _hero.spell_increases
	var most := mini(_hero.open_transfer, available)
	if most <= 0:
		return
	_clear_hover()
	_question_open = true
	var amount := await Ui.number(NltTexts.text("CMASK", 72 if from_skills else 73) % most, 0, most)
	_question_open = false
	if amount <= 0:
		return
	GameState.rules.advancement.transfer_increases(_hero, amount if from_skills else -amount)
	_hero.open_transfer -= amount
	_refresh()


## Beschreibung eines Zaubers (dieselben Texte wie im Kampf, `Database.spell_description`)
func _spell_description(spell: Spell) -> String:
	return Database.spell_description(spell.number)


## ---------------------------------------------------------------------
## Seiten: Eigenschaften (Körperansicht und Werte), Talente, Zauber
## ---------------------------------------------------------------------

var _page_name := &"attributes"
## Helden, die seit dem Öffnen zu sehen waren
var _viewed: Array[Hero] = []


## Seite wechseln; der Knopf der gezeigten Seite ist gesperrt
func show_page(page_name: StringName) -> void:
	if page_name == &"spells" and _hero != null and not _hero.is_spellcaster():
		page_name = &"attributes"
	_page_name = page_name
	for region in _attribute_regions:
		region.visible = page_name == &"attributes"
	_skills_page.visible = page_name == &"skills"
	_spells_page.visible = page_name == &"spells"
	%AttributesButton.disabled = page_name == &"attributes"
	%SkillsButton.disabled = page_name == &"skills"
	%SpellsButton.disabled = page_name == &"spells"
	_clear_hover()
	var page := _current_page()
	if page != null and _hero != null:
		page.show_hero(_hero)


func _current_page() -> SkillListPage:
	match _page_name:
		&"skills":
			return _skills_page
		&"spells":
			return _spells_page
	return null


## Die letzte Wahl gilt als Vorschlag, bis das Spiel endet
static var _last_auto := {"attributes": true, "skills": true, "spells": true}


## „Computer verteilt“ bzw. Klick auf die Stufe bei offenem Aufstieg: Kippschalter für das, was noch offen ist (Nutzerwunsch 25.12.2026).
## Selbst Verteiltes bleibt
func _complete_automatically() -> void:
	var hero := _hero
	var entries: Array = []
	if hero.open_attribute_raises > 0 or hero.open_negative_lowers > 0 or hero.open_life_astral > 0:
		entries.append({"key": "attributes", "text": I18n.t("Eigenschaften und LE/AE") if hero.is_spellcaster() else I18n.t("Eigenschaften und LE"),
			"tooltip": I18n.t("Gute und schlechte Eigenschaften und die Energie."), "on": _last_auto.attributes})
	if hero.skill_increases > 0 or hero.open_weapon_total() > 0:
		entries.append({"key": "skills", "text": I18n.t("Talente"),
			"tooltip": I18n.t("Alle Steigerungsversuche der Talente und übrige AT/PA-Punkte."), "on": _last_auto.skills})
	if hero.is_spellcaster() and hero.spell_increases > 0:
		entries.append({"key": "spells", "text": I18n.t("Zauber"), "tooltip": I18n.t("Alle Steigerungsversuche der Zauber."), "on": _last_auto.spells})
	if entries.is_empty() or _question_open:
		return
	_clear_hover()
	_question_open = true
	var choice := await Ui.toggles(_fill(text_auto_question, {"name": hero.character_name.capitalize()}), entries, I18n.t("Verteilen"))
	_question_open = false
	if choice.is_empty():
		return
	_last_auto.merge(choice, true)
	GameState.rules.advancement.complete_automatically(hero, choice.get("attributes", false), choice.get("skills", false), choice.get("spells", false))
	_refresh()


## Was bei `hero` aus Stufenanstiegen noch offen ist (Liste für die Warnung beim Schließen)
func _open_steps_text(hero: Hero) -> String:
	var parts: PackedStringArray = []
	if hero.open_life_astral > 0:
		parts.append(I18n.t(text_open_life_astral if hero.is_spellcaster() else text_open_life))
	if hero.open_attribute_raises > 0:
		parts.append(I18n.t(text_open_attribute))
	if hero.open_negative_lowers > 0:
		parts.append(I18n.t(text_open_negative))
	if GameState.game_mode == GameState.GameMode.ADVANCED and hero.level > 1:
		if hero.skill_increases > 0:
			parts.append(I18n.t(text_open_skills).format({"count": hero.skill_increases}))
		if hero.is_spellcaster() and hero.spell_increases > 0:
			parts.append(I18n.t(text_open_spells).format({"count": hero.spell_increases}))
	if hero.open_weapon_total() > 0:
		parts.append(I18n.t(text_open_weapon_points).format({"count": hero.open_weapon_total()}))
	return ", ".join(parts)


## Warnung beim Schließen, wenn beim gezeigten Helden noch etwas zu verteilen ist (nicht bei den anderen der Gruppe, Nutzerwunsch
## 25.12.2026); true = trotzdem schließen
func _confirm_close() -> bool:
	if in_fight or not _anything_open():
		return true
	return await _ask(_fill(text_close_question, {"open": "%s: %s" % [_hero.character_name.capitalize(), _open_steps_text(_hero)]}))


## Offene Schritte oder übrige AT/PA-Punkte beim gezeigten Helden?
func _anything_open() -> bool:
	return _level_pending() or _hero != null and _hero.open_weapon_total() > 0


## Tagebuch aufschlagen; danach geht es im Inventar beim selben Helden weiter
func _open_journal() -> void:
	_clear_hover()
	_question_open = true
	await Ui.diary()
	_question_open = false


## ---------------------------------------------------------------------
## Gegenstaende verschieben (Ziehen und Klick-Klick)
## ---------------------------------------------------------------------
##
## Zwei gleichwertige Bedienweisen, technisch derselbe Ablauf - nur der
## Zeitpunkt des Loslassens entscheidet, welche es war:
## - **Ziehen**: Maustaste auf einem belegten Slot gedrueckt halten, auf
##   einem anderen Slot loslassen -> Tausch. Irgendwo sonst losgelassen
##   (kein Slot darunter) -> zurueck an den Ursprung.
## - **Klicken**: Slot anklicken (drueckt und loesst sofort wieder, ohne
##   zu ziehen) nimmt den Gegenstand auf; er bleibt "in der Hand", bis ein
##   zweiter Druck auf einem Slot ihn platziert. Rechtsklick oder Esc
##   waehrenddessen bricht ab, statt das Kontextmenu zu oeffnen (siehe `_input()`).
##
## Mit dem Gegenstand in der Hand blaettern die Holzpfeile zum naechsten Helden: so geht er an
## einen anderen Helden ueber (beider Last und BP rechnet `Hero.set_slot` neu). Auf Koerperplaetzen
## gelten die Regeln des Originals (`ItemRules.body_slot_error`: Klasse, Platz, Zweihaender); gleiche stapelbare
## Gegenstaende werden zusammengelegt (hoechstens 99). Doppelklick, Shift+Klick oder das Rechtsklick-Menü
## teilen einen Stapel (`Ui.split`); Shift+Klick mit einem Stapel an der Maus auf ein leeres Feld legt nur einen
## Teil ab. Auf dem Auge wird der Gegenstand angeschaut (`ItemRules.examine`), auf dem Mund
## gegessen oder getrunken (`ItemRules.consume`).
##
## Erkennung per geometrischem Punkttest (`_slot_at_point()`) statt
## `gui_input` je Panel - so ist sie unabhaengig vom `mouse_filter` der
## vielen Labels/Panels dazwischen, gegen die man sonst ankaempfen muesste.

func _input(event: InputEvent) -> void:
	if visible and equip_animation.is_active():
		# Während der Anlege-Animation bricht jeder Klick und jede Taste sie ab, sonst geschieht nichts
		if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed:
			equip_animation.abort()
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	# Linksklick neben das offene Rechtsklick-Menü schließt es (Playtest 21.12.2026), ohne sonst etwas zu tun
	if visible and menu_open and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var popup := _context_popup()
		if popup != null and not popup.get_global_rect().has_point(event.position):
			close_context_menu()
			get_viewport().set_input_as_handled()
		return
	if not visible or _question_open or menu_open:
		return
	if event is InputEventMouse and not InputManager.pointer_free(event.position):
		_clear_hover()
		return
	if _keyring_window.is_open() and _keyring_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	if _switch_key(event):
		get_viewport().set_input_as_handled()
		return
	if _carry_item != null and event.is_action_pressed(&"ui_cancel"):
		_carry_cancel()
		get_viewport().set_input_as_handled()
		return
	# Esc schließt immer, auch wenn das Spielmenü auf einer anderen Taste liegt (F164); sonst meldet es der `InputManager`
	if event.is_action_pressed(&"ui_cancel") and not event.is_action(&"game_menu") \
			and InputManager.context() == InputManager.Context.CHARACTER_SCREEN:
		get_viewport().set_input_as_handled()
		_on_action(&"game_menu", InputManager.Context.CHARACTER_SCREEN)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed \
			and _carry_item == null:
		# Rechtsklick irgendwo im Bildschirm: Menü, auf einem Gegenstand für genau diesen Slot
		# (Benutzen, Wegwerfen). Hier in `_input`, damit kein Gitter oder Panel darüber den Klick
		# abfängt, bevor er den Hintergrund erreicht.
		var hovered := _slot_at_point(event.position)
		var has_item := not hovered.is_empty() and _hero.item_at(hovered.slot) != null
		_clear_hover()
		_open_context_menu(hovered if has_item else {}, event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Die Pfeile bekommen den Klick selbst (Heldenwechsel mit dem Gegenstand in der Hand)
		if _carry_item != null and _over_arrow(event.position):
			return
		# Was auf dem Fach geschieht, bleibt dort: Pfeil, Knöpfe und Rollbalken bekommen den Klick selbst
		if _loot.covers(event.position):
			if not _loot.on_tab(event.position) and _loot_click(event):
				get_viewport().set_input_as_handled()
			return
		var hit := _slot_at_point(event.position)
		if event.pressed and event.shift_pressed and not in_fight and not hit.is_empty():
			# Shift+Klick: auf einen Stapel teilen, mit einem Stapel an der Maus auf ein leeres Feld nur einen Teil
			# ablegen (PT22)
			if _carry_item == null and _hero.count_at(hit.slot) > 1:
				get_viewport().set_input_as_handled()
				_split_stack(hit)
				return
			if _carry_item != null and _carry_count > 1 and _hero.item_at(hit.slot) == null:
				get_viewport().set_input_as_handled()
				_place_part(hit)
				return
		if event.pressed and event.double_click and _carry_item != null and _is_source(hit) \
				and _carry_item.item_index == ItemCollectionsDSA2.KEYRING and not in_fight:
			_carry_end()
			get_viewport().set_input_as_handled()
			_open_keyring(hit)
			return
		if event.pressed and event.double_click and _carry_item != null and _is_source(hit) \
				and _carry_count > 1:
			_carry_end()
			_split_stack(hit)
			return
		if event.pressed and hit.is_empty() and _carry_item == null:
			var target := _target_at(event.position)
			if not target.is_empty() and _click_target(target.key):
				get_viewport().set_input_as_handled()
				return
		if event.pressed:
			_on_slot_pressed(hit, event.position)
		else:
			_on_slot_released(hit, event.position)
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT \
			and event.pressed and _carry_item != null:
		# Waehrend etwas getragen wird, bricht Rechtsklick ab, statt das
		# Kontextmenü zu öffnen.
		_carry_cancel()
		get_viewport().set_input_as_handled()


func _on_slot_pressed(hit: Dictionary, point: Vector2) -> void:
	_pressed_slot = hit
	if _carry_item != null:
		# Schon etwas in der Hand: dieser Druck platziert es (Klick-Klick).
		if not hit.is_empty():
			_carry_place(hit)
		elif not _drop_on_zone(point):
			_carry_cancel()
		return
	if hit.is_empty() or _hero.item_at(hit.slot) == null:
		return
	_carry_pick_up(hit)


func _on_slot_released(hit: Dictionary, point: Vector2) -> void:
	if _carry_item == null:
		return
	# Losgelassen auf demselben Slot, auf dem gerade erst aufgenommen wurde
	# (reiner Klick, kein Ziehen) - bleibt in der Hand, wartet auf den
	# zweiten Klick.
	if hit == _pressed_slot and _is_source(hit):
		return
	if not hit.is_empty():
		_carry_place(hit)
	elif not _drop_on_zone(point):
		_carry_cancel()


func _slot_icons(kind: String) -> Dictionary[String, TextureRect]:
	return _backpack_icons if kind == "backpack" else _body_icons


func _icon_for(kind: String, slot: String) -> TextureRect:
	return _slot_icons(kind)[slot]


func _panel_for(kind: String, slot: String) -> Control:
	return _icon_for(kind, slot).get_parent()


## Liegt der Punkt auf dem Feld, und ist es auch zu sehen? Auf den Seiten Talente und Zauber ist die Körperansicht
## verborgen; ohne diese Prüfung nahm ein Klick auf einen Reiter die Schuhe darunter auf (F99)
func _shown_at(control: Control, point: Vector2) -> bool:
	return control.is_visible_in_tree() and control.get_global_rect().has_point(point)


## Slot (Art + Name) unter dem gegebenen Bildschirmpunkt, oder ein leeres
## Dictionary, wenn keiner getroffen ist.
func _slot_at_point(point: Vector2) -> Dictionary:
	if _loot.covers(point) or _keyring_window.is_open() and _keyring_window.contains(point):
		return {}
	for kind in ["backpack"] if _body_locked() else ["backpack", "body"]:
		for slot_name in _slot_icons(kind):
			if _shown_at(_panel_for(kind, slot_name), point):
				return {"kind": kind, "slot": slot_name}
	return {}


func _over_arrow(point: Vector2) -> bool:
	return (_arrow_left.visible and _arrow_left.get_global_rect().has_point(point)) \
		or (_arrow_right.visible and _arrow_right.get_global_rect().has_point(point))


## Ist `hit` der Platz, von dem der Gegenstand in der Hand stammt (beim gerade gezeigten Helden)?
func _is_source(hit: Dictionary) -> bool:
	return not hit.is_empty() and not _carry_source.is_empty() \
		and _carry_source.hero == _hero and _carry_source.slot == hit.slot


func _carry_pick_up(source: Dictionary, count := 0) -> void:
	_carry_item = _hero.item_at(source.slot)
	_carry_count = count if count > 0 else _hero.count_at(source.slot)
	_carry_source = {"hero": _hero, "kind": source.kind, "slot": source.slot}
	_carry_view_changed()
	_set_carry_cursor()
	_tooltip.hide_text()
	_show_selected_item()


## Einen neuen Gegenstand an die Maus haengen (Debug-Konsole `item`): er gehoert noch niemandem;
## ein Klick auf einen freien Platz gibt ihn dem gezeigten Helden, Rechtsklick/Esc verwirft ihn.
func carry_new_item(item: Item, count := 1) -> void:
	_carry_cancel()
	_carry_item = item
	_carry_count = count
	_carry_source = {}
	_set_carry_cursor()
	_carry_view_changed()


## Mauszeiger = der getragene Gegenstand, Mittelpunkt als Hotspot; mit `arrow` (0 links, 1 rechts) steht darüber ein
## kleiner Pfeil. Die Holzpfeile zeigen dabei den normalen Zeiger (also den Gegenstand) statt der Hand.
func _set_carry_cursor(arrow := -1) -> void:
	for button: TextureButton in [_arrow_left, _arrow_right]:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var icon := _carry_item.icon.get_image()
	icon.convert(Image.FORMAT_RGBA8)
	var image := icon
	var hotspot := Vector2(icon.get_size()) / 2.0
	if arrow >= 0:
		var mark: Image = (load(CARRY_ARROWS[arrow]) as Texture2D).get_image()
		mark.convert(Image.FORMAT_RGBA8)
		var used := mark.get_used_rect()
		var width := maxi(icon.get_width(), used.size.x)
		var top := used.size.y + CARRY_ARROW_GAP
		image = Image.create(width, top + icon.get_height(), false, Image.FORMAT_RGBA8)
		image.blend_rect(mark, used, Vector2i(floori((width - used.size.x) / 2.0), 0))
		image.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i(floori((width - icon.get_width()) / 2.0), top))
		hotspot = Vector2(width / 2.0, top + icon.get_height() / 2.0)
	var texture := _cursor_texture(ImageTexture.create_from_image(image))
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, hotspot * CURSOR_SCALE)


## Maus über einem Holzpfeil (0 links, 1 rechts, −1 = weg): beim Tragen blinkt der kleine Pfeil
func _on_arrow_hover(arrow: int) -> void:
	_hover_arrow = arrow
	_arrow_shown = false
	if _carry_item == null or arrow < 0:
		_arrow_blink.stop()
		if _carry_item != null:
			_set_carry_cursor()
		return
	_blink_carry_arrow()
	_arrow_blink.start()


func _blink_carry_arrow() -> void:
	if _carry_item == null or _hover_arrow < 0:
		_arrow_blink.stop()
		return
	_arrow_shown = not _arrow_shown
	_set_carry_cursor(_hover_arrow if _arrow_shown else -1)


## `icon` auf CURSOR_SCALE hochskaliert (Nearest-Neighbor, scharfe
## Pixelkanten statt verwaschen) - fuer den Mauszeiger in `_carry_pick_up()`.
func _cursor_texture(icon: Texture2D) -> ImageTexture:
	var image := icon.get_image()
	image.resize(image.get_width() * CURSOR_SCALE, image.get_height() * CURSOR_SCALE,
		Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


## Der Gegenstand in der Hand landet auf `target` (beim gezeigten Helden): zurueck auf den
## eigenen Platz, zusammenlegen, im Kampf mit BP-Kosten, sonst tauschen. Gilt eine Regel nicht,
## kommt die Meldung des Originals, und der Gegenstand bleibt, wo er war.
func _carry_place(target: Dictionary) -> void:
	if _carry_item == null:
		return
	if _is_source(target):
		# Auf dem eigenen Ursprungsslot platziert - keine echte Bewegung
		_carry_end()
		return
	var target_item := _hero.item_at(target.slot)
	if target_item != null and _carry_is_key() and target_item.item_index == ItemCollectionsDSA2.KEYRING:
		await _attach_carried(_hero, target.slot)
		return
	var from_loot: bool = _carry_source.get("loot", false)
	var carried := _carry_item
	if target_item != null and target_item.item_index == _carry_item.item_index and _carry_item.stackable \
			and ItemsDSA2.same_state(target_item, _carry_item):
		var load_error := _load_error(null)
		if not load_error.is_empty():
			await _notice(load_error)
			return
		_merge_into(target)
		if from_loot and _loot.donkey == null:
			EventBus.item_received.emit(_hero, carried.item_index)
		return
	var source_hero: Hero = _carry_source.get("hero")
	# Neue Gegenstaende und Teilstapel nur auf freie Plaetze (sonst bleiben sie in der Hand)
	var partial := source_hero != null and _carry_count < source_hero.count_at(_carry_source.slot)
	if target_item != null and (source_hero == null or partial):
		return
	var error := _move_error(target, target_item)
	if not error.is_empty():
		if source_hero != null:
			_carry_cancel()
		await _notice(error)
		return
	if in_fight and (target.kind == "body" or _carry_source.get("kind", "") == "body"):
		_fight_place(target)
		return
	_move_carried_to(target, target_item, _hero.count_at(target.slot))
	_carry_end()
	if from_loot and _loot.donkey == null:
		EventBus.item_received.emit(_hero, carried.item_index)
	await _play_equip_animation(target)


## Anlege-Animation zum Gegenstand, der jetzt auf `target` liegt (nur Körperplätze, `EquipAnimation`)
func _play_equip_animation(target: Dictionary) -> void:
	var item := _hero.item_at(target.slot) if target.kind == "body" else null
	if item == null:
		return
	var slot := _panel_for("body", target.slot)
	var from := Rect2(slot.global_position, slot.size)
	await equip_animation.play(item.item_index, target.slot, _hero.uses_female_forms(), from)


## Tausch bzw. Ablage: der Zielgegenstand geht auf den Ursprungsplatz, der getragene aufs Ziel.
## Jede Aenderung zeichnet ueber `EventBus.inventory_changed` neu (`_on_inventory_changed`):
## Ruestung und Ausruestungsboni koennen RS, BE, Eigenschaften, Last und BP geaendert haben.
func _move_carried_to(target: Dictionary, target_item: Item, target_count: int) -> void:
	var source_hero: Hero = _carry_source.get("hero")
	if source_hero != null:
		var left := source_hero.count_at(_carry_source.slot) - _carry_count
		if left > 0:
			source_hero.set_slot(_carry_source.slot, _carry_item, left)
		else:
			source_hero.set_slot(_carry_source.slot, target_item, target_count)
	_hero.set_slot(target.slot, _carry_item, _carry_count)


## Gleichen stapelbaren Gegenstand auf `target` legen: hoechstens 99 Stueck, der Rest bleibt am
## Ursprung bzw. (neuer Gegenstand) in der Hand
func _merge_into(target: Dictionary) -> void:
	var source_hero: Hero = _carry_source.get("hero")
	var total := _hero.count_at(target.slot) + _carry_count
	var kept := mini(total, GameState.rules.items.max_stack())
	var rest := total - kept
	var source_left := 0
	if source_hero != null:
		source_left = source_hero.count_at(_carry_source.slot) - _carry_count
	_hero.set_slot(target.slot, _hero.item_at(target.slot), kept)
	if source_hero != null:
		var stays := source_left + rest
		source_hero.set_slot(_carry_source.slot, _carry_item if stays > 0 else null, stays)
		_carry_end()
	elif rest > 0:
		_carry_count = rest
	else:
		_carry_end()


## Regelverstoss beim Ablegen auf `target` (`ItemRules.body_slot_error`), "" = erlaubt. Geprueft werden der
## getragene Gegenstand am Ziel und bei einem Tausch der Zielgegenstand am Ursprung, jeweils mit
## dem, was danach in der anderen Hand liegt.
func _move_error(target: Dictionary, target_item: Item) -> String:
	var load_error := _load_error(target_item)
	if not load_error.is_empty():
		return load_error
	var error := GameState.rules.items.body_slot_error(_hero, _carry_item, target.slot,
			_after_move(_hero, Hero.other_hand(target.slot), target, target_item))
	if not error.is_empty() or target_item == null or _carry_source.is_empty():
		return error
	var source_hero: Hero = _carry_source.hero
	return GameState.rules.items.body_slot_error(source_hero, target_item, _carry_source.slot,
			_after_move(source_hero, Hero.other_hand(_carry_source.slot), target, target_item))


## Höchstlast (PT62, GLOBLTXT 257): ein Held nimmt von einem anderen Helden oder aus der Beute nur etwas, solange seine
## Last unter der Höchstlast liegt; beim Tausch (`target_item`) ebenso der Held, von dem der Gegenstand kommt. "" = erlaubt
func _load_error(target_item: Item) -> String:
	var giver: Hero = _carry_source.get("hero")
	var takers: Array[Hero] = []
	if _carry_source.get("loot", false) or giver != null and giver != _hero:
		takers.append(_hero)
	if giver != null and giver != _hero and target_item != null:
		takers.append(giver)
	for taker in takers:
		if not GameState.rules.carrying.can_take_more(taker):
			return NltTexts.text("GLOBLTXT", GLOBL_LOAD_LIMIT) % taker.character_name
	return ""


## Was nach dem Zug auf `slot` von `hero` liegt (`target`/`target_item`: Ziel des Zugs)
func _after_move(hero: Hero, slot: String, target: Dictionary, target_item: Item) -> Item:
	if slot.is_empty():
		return null
	if hero == _hero and slot == target.slot:
		return _carry_item
	if not _carry_source.is_empty() and _carry_source.hero == hero and slot == _carry_source.slot:
		# ein Teilstapel laesst den Rest liegen, sonst kommt der Zielgegenstand dorthin
		return _carry_item if _carry_count < hero.count_at(slot) else target_item
	return hero.item_at(slot)


## Doppelklick auf einen Stapel: aufteilen (`Ui.split`), der gewaehlte Teil kommt an die Maus
func _split_stack(hit: Dictionary) -> void:
	var item := _hero.item_at(hit.slot)
	var count := _hero.count_at(hit.slot)
	if item == null or count < 2:
		return
	_question_open = true
	var taken := await Ui.split(item.with_article(Item.Case.NOMINATIVE, false, true), count)
	_question_open = false
	if taken > 0:
		_carry_pick_up(hit, taken)


## Mit einem Stapel an der Maus auf das leere Feld `hit` nur einen Teil legen (Frage wie beim Teilen); der Rest bleibt an
## der Maus (PT22)
func _place_part(hit: Dictionary) -> void:
	var item := _carry_item
	var total := _carry_count
	var source := _carry_source.duplicate()
	_question_open = true
	var part := await Ui.split(item.with_article(Item.Case.NOMINATIVE, false, true), total)
	_question_open = false
	if part <= 0 or part >= total or _carry_item != item:
		return
	_carry_count = part
	await _carry_place(hit)
	if _hero.item_at(hit.slot) != item:
		if _carry_item == item:
			_carry_count = total   # nicht abgelegt, noch in der Hand (Beute): wieder der ganze Stapel
		return   # nicht abgelegt (Regel verletzt): die Hand ist ohnehin leer
	_carry_item = item
	_carry_count = total - part
	_carry_source = source
	_carry_view_changed()
	_set_carry_cursor()
	_show_selected_item()


## Im Kampf auf einen Körperplatz legen: 2 BP, von dort in den Rucksack ablegen 3 BP, Tausch mit
## einem belegten Platz 5 BP. Erst fragen; bei Nein bleibt alles, wie es war. Danach schließt sich der Bildschirm.
## Umsortieren im Rucksack kostet nichts.
func _fight_place(target: Dictionary) -> void:
	var source := _carry_source.duplicate()
	var item := _carry_item
	var target_item := _hero.item_at(target.slot)
	var target_count := _hero.count_at(target.slot)
	_carry_cancel()
	var swap := target_item != null
	var cost := FIGHT_BP_SWAP if swap else (FIGHT_BP_UNEQUIP if target.kind == "backpack" else FIGHT_BP_EQUIP)
	if fight_bp < cost:
		await _notice(I18n.t(TEXT_TOO_FEW_BP_SWAP) % [FIGHT_BP_SWAP, FIGHT_BP_DISCARD + FIGHT_BP_EQUIP]
				if swap else I18n.t(TEXT_TOO_FEW_BP) % cost)
		return
	var question: String
	if swap:
		# Zuerst der Gegenstand am Körper, dann der andere
		var on_body := target_item if target.kind == "body" else item
		var other := item if on_body == target_item else target_item
		question = I18n.t(TEXT_SWAP) % [on_body.item_name, other.item_name, cost]
	else:
		question = I18n.t(TEXT_EQUIP) % [item.item_name, _slot_text(target), cost]
	if not await _ask(question):
		return
	_carry_item = item
	_carry_count = _hero.count_at(source.slot)
	_carry_source = source
	_move_carried_to(target, target_item, target_count)
	_carry_end()
	fight_bp -= cost
	await _play_equip_animation(target)
	close()


## Was mit dem Gegenstand geschieht, je nach Zielplatz
func _slot_text(target: Dictionary) -> String:
	if target.kind != "body":
		return I18n.t(TEXT_UNEQUIP)
	if target.slot == FightHeroSlot.RIGHT_HAND:
		return I18n.t(TEXT_RIGHT_HAND)
	if target.slot == FightHeroSlot.LEFT_HAND:
		return I18n.t(TEXT_LEFT_HAND)
	return I18n.t(TEXT_EQUIP_SLOT)


## Ja/Nein-Frage im Popup-Fenster des Originals, mitten im Bildschirm
func _ask(text: String) -> bool:
	_clear_hover()
	_question_open = true
	var yes := await Ui.confirm(text)
	_question_open = false
	return yes


## Hinweis im Popup-Fenster (`Ui.message`); ein Klick schließt ihn
func _notice(text: String) -> void:
	_clear_hover()
	_question_open = true
	await Ui.message(text)
	_question_open = false


## Gegenstand auf Auge oder Mund losgelassen: anschauen bzw. essen/trinken; Getränke auf dem Durstbalken und Speisen auf
## dem Hungerbalken wie auf dem Mund (PT60). Liefert, ob `point` eine dieser Flaechen traf. Danach liegt der Gegenstand
## wieder an seinem Platz.
func _drop_on_zone(point: Vector2) -> bool:
	var eye := not _body_locked() and _shown_at(_eye_zone, point)
	var mouth := not _body_locked() and _shown_at(_mouth_zone, point)
	var food := _carry_item as Food
	if food != null and not in_fight:
		var bar: Control = %ThirstBar if food.satiates == Food.Satiation.THIRST else %HungerBar
		mouth = mouth or _shown_at(bar, point)
	if not eye and not mouth:
		return false
	var item := _carry_item
	var count := _carry_count
	var source := _carry_source.duplicate()
	_carry_end()
	if source.get("keyring", false):
		_return_to_keyring(source, item)
		if eye:
			_notice(GameState.rules.items.examine(_hero, item, count, ""))
		return true
	if source.get("loot", false):
		# Beute: anschauen ja, essen erst aus dem eigenen Gepäck; sie bleibt bei der Beute
		_loot.put(item, count)
		if eye:
			_notice(GameState.rules.items.examine(_hero, item, count, ""))
		return true
	if eye:
		var owner_hero: Hero = source.get("hero", _hero)
		_notice(_examine_text(owner_hero, item, count, str(source.get("slot", ""))))
	elif not source.is_empty() and source.hero == _hero and not in_fight:
		# Essen nur aus dem eigenen Gepaeck; was ein anderer Held traegt, muss erst herueber
		_use_item(source, true)
	return true


## Gegenstand zurueck an seinen Platz (er hat ihn nie verlassen); ein neuer Gegenstand (ohne
## Ursprung) wird verworfen
func _carry_cancel() -> void:
	if _carry_item == null:
		return
	if _carry_source.get("loot", false):
		_loot.put(_carry_item, _carry_count)
	elif _carry_source.get("keyring", false):
		_return_to_keyring(_carry_source, _carry_item)
	_carry_end()


func _carry_end() -> void:
	_carry_item = null
	_carry_count = 0
	_carry_source = {}
	_pressed_slot = {}
	_arrow_blink.stop()
	Input.set_custom_mouse_cursor(null)
	for button: TextureButton in [_arrow_left, _arrow_right]:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_carry_view_changed()
	if _item_name != null:
		_show_selected_item()


## Klick auf das ausgefahrene Beutepapier (PT58): einen Eintrag aufnehmen, den Gegenstand in der Hand in die Beute legen
## (auch einen eines Helden). Liefert, ob der Klick verbraucht ist.
func _loot_click(event: InputEventMouseButton) -> bool:
	if not _loot.contains(event.position):
		return false
	if event.pressed:
		if _carry_item == null:
			var index := _loot.entry_at(event.position)
			if index < 0:
				return false
			var entry := _loot.take(index)
			_carry_item = entry.item
			_carry_count = entry.count
			_carry_source = {"loot": true, "hero": null}
			_pressed_slot = {}
			_carry_view_changed()
			_set_carry_cursor()
			_tooltip.hide_text()
			_show_selected_item()
			return true
		_carry_to_loot()
		return true
	# losgelassen: Ziehen von einem Helden endet in der Beute; aus der Beute aufgenommen bleibt es in der Hand
	if _carry_item != null and not _carry_source.get("loot", false):
		_carry_to_loot()
		return true
	return _carry_item != null


## Den Gegenstand in der Hand in die Beute legen; ein Held gibt ihn dabei ab
func _carry_to_loot() -> void:
	var giver: Hero = _carry_source.get("hero")
	if giver != null and in_fight:
		_carry_cancel()   # A125: einem Toten nimmt man nur etwas ab
		return
	if _loot.donkey != null and not _carry_source.get("loot", false):
		var room := _loot.donkey.room_for(_carry_item, _carry_count)
		if room <= 0:
			var why := _loot.donkey.refusal(_carry_item)
			_carry_cancel()
			await _notice(why)
			return
		_carry_count = room
	if giver != null:
		var left := giver.count_at(_carry_source.slot) - _carry_count
		giver.set_slot(_carry_source.slot, _carry_item if left > 0 else null, maxi(left, 0))
	_loot.put(_carry_item, _carry_count)
	_carry_source = {}
	_carry_end()


## „Alles nehmen“ bzw. „Held trägt, was geht“: jeder Eintrag der Reihe nach an `heroes` (Platz und Höchstlast); was
## bleibt, wird aufgezählt
func _loot_give(heroes: Array[Hero]) -> void:
	_carry_cancel()
	var rest: Array[ItemStack] = []
	for entry in _loot.entries:
		if not LootPanel.give_entry(heroes, entry):
			rest.append(entry)
	_loot.entries.assign(rest)
	_loot.refresh()
	_refresh()
	if not rest.is_empty():
		await _notice(I18n.t(TEXT_LOOT_REST) % LootPanel.describe(rest))


## „Auf den Packesel“: von der Beute kommt in die Packtaschen, was passt
func _loot_to_donkey() -> void:
	_carry_cancel()
	var donkey := PackDonkey.of()
	if donkey == null:
		return
	var rest: Array[ItemStack] = []
	for entry in _loot.entries:
		var taken := donkey.add(entry.item, entry.count)
		if taken < entry.count:
			rest.append(ItemStack.of(entry.item, entry.count - taken))
	_loot.entries.assign(rest)
	_loot.refresh()
	if not rest.is_empty():
		await _notice(I18n.t(TEXT_LOOT_REST) % LootPanel.describe(rest))


## Ursprungsplatz gelb umranden und sein Icon ausblenden, solange sein Held gezeigt wird; dazu die Körperplätze, auf die
## der Gegenstand in der Hand passt, blau (der gezeigte Held darf ihn anlegen) bzw. rot (darf nicht) umranden (PT18)
func _carry_view_changed() -> void:
	if _highlighted_panel != null:
		_highlighted_panel.remove_theme_stylebox_override("panel")
		_highlighted_panel = null
	for panel: Control in _slot_mark_panels:
		panel.remove_theme_stylebox_override("panel")
	_slot_mark_panels.clear()
	if _hero == null:
		return
	if _carry_item != null and not _body_locked():
		var style := _allowed_style if _hero.can_use_item(_carry_item) else _forbidden_style
		for slot_name: String in equip_slots(_carry_item):
			var panel := _panel_for("body", slot_name)
			panel.add_theme_stylebox_override("panel", style)
			_slot_mark_panels.append(panel)
	if _carry_is_key():
		for kind in ["backpack"] if _body_locked() else ["backpack", "body"]:
			for slot_name: String in _slot_icons(kind):
				var ring := _hero.item_at(slot_name)
				if ring != null and ring.item_index == ItemCollectionsDSA2.KEYRING:
					var ring_panel := _panel_for(kind, slot_name)
					ring_panel.add_theme_stylebox_override("panel", _allowed_style)
					_slot_mark_panels.append(ring_panel)
	if not _carry_source.is_empty() and _carry_source.hero == _hero:
		_highlighted_panel = _panel_for(_carry_source.kind, _carry_source.slot)
		_highlighted_panel.add_theme_stylebox_override("panel", _highlight_style)
	_fill_slots(_backpack_icons)
	_fill_slots(_body_icons)


## Körperplätze, auf denen `item` getragen wird: die passenden Plätze, die Hände nur bei Waffen und Schilden (in die
## Hände passt sonst jeder Gegenstand). Leer: kein Ausrüstungsgegenstand.
static func equip_slots(item: Item) -> Array[String]:
	var slots: Array[String] = []
	if item == null:
		return slots
	var hand_item := item is Weapon or (item is Armour and (item as Armour).armour_type == Armour.ArmourType.SHIELD)
	for slot_name: String in Hero.BODY_SLOTS:
		if slot_name in Hero.HANDS:
			if hand_item:
				slots.append(slot_name)
		elif item.fits_body_slot(slot_name):
			slots.append(slot_name)
	return slots


## Zeigt den Bildschirm fuer den gegebenen Helden an und befuellt alle
## Felder. Ein Gegenstand in der Hand faellt dabei an seinen Platz zurueck.
func open_for(hero: Hero) -> void:
	_carry_cancel()
	# Neu geöffnet immer auf der Seite Eigenschaften, egal wo der Spieler zuletzt war (Playtest 21.12.2026)
	if not visible and _page_name != &"attributes":
		show_page(&"attributes")
	_show_hero(hero)
	_show_donkey(hero)
	if not visible:
		InputManager.push_context(InputManager.Context.CHARACTER_SCREEN)
	visible = true


## Fach des Packesels ausgeklappt zeigen (Klick auf den Esel in der grauen Leiste)
func unfold_donkey() -> void:
	if _loot.visible and _loot.donkey != null:
		_loot.set_extended(true)


## Fach des Packesels (A127) für die Helden seiner Gruppe; nicht im Kampf und nicht, solange Beute zu verteilen ist
func _show_donkey(hero: Hero) -> void:
	if _loot.visible and _loot.donkey == null:
		return
	var donkey := PackDonkey.of()
	if donkey == null or in_fight or not (hero in GameState.active().members or hero == GameState.guest):
		_loot.visible = false
		_loot.donkey = null
		return
	_loot.show_donkey(donkey)


## Inventar mit der Beute eines Kampfes (PT58): Beuteplätze rechts neben dem Rucksack (`LootPanel`), Gegenstände frei auf
## die Helden ziehen und zurück; `heroes` bekommen bei „Alles nehmen“ der Reihe nach. Was beim Schließen übrig ist, liefert
## `loot_left` (Einträge wie Inventarplätze, `LootPanel.entries_of`)
func open_for_loot(hero: Hero, stacks: Array[ItemStack], heroes: Array[Hero] = []) -> void:
	open_for_entries(hero, LootPanel.entries_of(stacks), heroes)


## Ebenso mit fertigen Einträgen, die ihre Anwendungen behalten (Last eines toten Packesels)
func open_for_entries(hero: Hero, entries: Array[ItemStack], heroes: Array[Hero] = []) -> void:
	in_fight = false
	_loot_heroes = heroes
	_loot.show_entries(entries)
	open_for(hero)


## Einen Toten im Kampf durchsuchen (A125): Beuteplätze wie nach dem Kampf, aber nur für diesen Helden und nur in den Rucksack;
## `bp` = seine übrigen BP (Anlegen und Ablegen kosten wie sonst im Kampf)
func open_for_corpse(hero: Hero, bp: int, stacks: Array[ItemStack]) -> void:
	_loot_heroes = [hero] as Array[Hero]
	_loot.show_entries(LootPanel.entries_of(stacks), true)
	open_for_fight(hero, bp)


## Die Beute, die beim Schließen übrig blieb (zusammengefasst je Gegenstand, nicht stapelbare als Stückzahl)
func loot_left() -> Array[ItemStack]:
	return LootPanel.stacks_of(_loot.entries)


func _show_hero(hero: Hero) -> void:
	if hero != _hero:
		_keyring_window.close()
	_hero = hero
	if hero not in _viewed:
		_viewed.append(hero)
	_refresh()


## Schließen; steht bei einem Helden noch ein Stufenanstieg offen, fragt der Bildschirm vorher (`force` überspringt das)
func close(force := false) -> void:
	close_context_menu()
	_keyring_window.close()
	_carry_cancel()
	_clear_hover()
	if not force and visible and not await _confirm_close():
		return
	if not force and visible and _loot.visible and _loot.donkey == null and not in_fight and not _loot.is_empty() \
			and not await _ask(I18n.t(TEXT_LOOT_LEAVE) % LootPanel.describe(_loot.entries)):
		return
	_loot.visible = false
	_loot.donkey = null
	for hero in _viewed:
		GameState.rules.advancement.settle_weapon_points(hero)
	_viewed.clear()
	# Eigene Rückfragen und Hinweise schließen mit (sonst blieben sie über der 3D-Ansicht stehen, PT10)
	if _question_open:
		Ui.dismiss_popups()
		_question_open = false
	if visible:
		InputManager.pop_context(InputManager.Context.CHARACTER_SCREEN)
	visible = false
	if in_fight:
		in_fight = false
		_arrow_left.visible = true
		_arrow_right.visible = true
	closed.emit()


## Esc (`game_menu`) schließt den Bildschirm wie „Zurück“; erst in der 3D-Ansicht öffnet Esc das
## Spielmenü. Ein Gegenstand in der Hand fängt Esc vorher ab (`_input`, fällt zurück).
func _on_action(action: StringName, context: InputManager.Context) -> void:
	if action == &"game_menu" and context == InputManager.Context.CHARACTER_SCREEN and visible and not _question_open:
		if _keyring_window.is_open():
			_keyring_window.close()
			return
		close()


## Bildschirm im Kampf öffnen: Held fest (keine Pfeile), `bp` = seine übrigen BP
func open_for_fight(hero: Hero, bp: int) -> void:
	in_fight = true
	fight_bp = bp
	_arrow_left.visible = false
	_arrow_right.visible = false
	open_for(hero)


## Heldenwechsel per Tastatur (Playtest PT21): Pfeil links/rechts wie die Pfeile, Ziffern 1–7 (auch Ziffernblock) für
## den Helden an dieser Stelle der Portraitleiste; ohne Helden dort geschieht nichts. Nicht im Kampf (Held fest) und
## nicht, solange ein Eingabefeld die Tasten bekommt. Liefert, ob die Taste verbraucht ist.
func _switch_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or in_fight or key.ctrl_pressed or key.alt_pressed:
		return false
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return false
	match key.keycode:
		KEY_LEFT:
			_switch_hero(-1)
			return true
		KEY_RIGHT:
			_switch_hero(1)
			return true
	var digit := -1
	if key.keycode >= KEY_1 and key.keycode <= KEY_7:
		digit = key.keycode - KEY_1
	elif key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_7:
		digit = key.keycode - KEY_KP_1
	if digit < 0:
		return false
	var members := GameState.active_heroes()
	if digit < members.size() and members[digit] != _hero:
		_show_hero(members[digit])
	return true


## Wechselt zum vorherigen (-1) oder naechsten (+1) Helden der aktiven
## Gruppe, in derselben Reihenfolge wie die Portraets in `hud.gd`
## (`GameState.active_heroes()`: leere Plaetze uebersprungen, der NPC-Gast am Ende).
## Wrappt am Anfang/Ende der Gruppe um. Ein Gegenstand in der Hand bleibt dort (Uebergabe).
func _switch_hero(direction: int) -> void:
	var members := GameState.active_heroes()
	if members.is_empty():
		return
	var index := members.find(_hero)
	index = (maxi(index, 0) + direction + members.size()) % members.size()
	_show_hero(members[index])


## Rechtsklick-Menü (G18, Nutzerwunsch 21.11.2026: im Stil aller Menüs, `Ui.choose`). Einträge je nach Lage: im Kampf
## ist „Benutzen“ gesperrt (mit Hinweis beim Überfahren), Talente und Zauber gehen dort nicht, und „Zurück“ heißt
## „Beenden“; „Wegwerfen“, „Benutzen“ und „Essen/Trinken“ nur mit einem Gegenstand unter der Maus; „Krankheit“ und
## „Gift“ nur, wenn der Held krank bzw. vergiftet ist. Je Eintrag {id, text, disabled, tooltip}.
func menu_entries(slot: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var add := func(id: int, text: String, disabled := false, tooltip := "") -> void:
		entries.append({"id": id, "text": text, "disabled": disabled, "tooltip": tooltip})
	if not slot.is_empty():
		add.call(MENU_LOOK, I18n.t(TEXT_LOOK))
	add.call(MENU_USE, NltTexts.text("CMASK", CMASK_USE), in_fight or slot.is_empty(), I18n.t(TEXT_USE_IN_FIGHT) if in_fight else "")
	add.call(MENU_EAT, I18n.t(TEXT_EAT), in_fight or slot.is_empty())
	var potion: Item = _hero.item_at(slot.slot) if not slot.is_empty() and _hero != null else null
	if potion != null and potion.item_index in DonkeyCare.POTIONS and not in_fight and DonkeyCare.donkey_of(_hero) != null:
		add.call(MENU_DONKEY, I18n.t(TEXT_GIVE_DONKEY))
	add.call(MENU_DISCARD, NltTexts.text("CMASK", CMASK_DISCARD), slot.is_empty())
	if not slot.is_empty() and _hero != null and _hero.count_at(slot.slot) > 1 and not in_fight:
		add.call(MENU_SPLIT, I18n.t(TEXT_SPLIT))
	var slot_item: Item = _hero.item_at(slot.slot) if not slot.is_empty() and _hero != null else null
	if slot_item != null and slot_item.item_index in ItemCollectionsDSA2.KEYS \
			and not _hero.slot_of(ItemCollectionsDSA2.KEYRING).is_empty():
		add.call(MENU_KEY_ATTACH, I18n.t(TEXT_KEY_ATTACH), in_fight)
	if slot_item != null and slot_item.item_index == ItemCollectionsDSA2.KEYRING:
		add.call(MENU_KEY_TAKE, I18n.t(TEXT_KEY_TAKE), in_fight or slot_item.attached.is_empty())
	add.call(MENU_SKILL, NltTexts.text("CMASK", CMASK_SKILL), in_fight)
	add.call(MENU_SPELL, NltTexts.text("CMASK", CMASK_SPELL), in_fight)
	if _hero != null and _hero.active_disease() != 0:
		add.call(MENU_DISEASE, NltTexts.text("CMASK", CMASK_DISEASE))
	if _hero != null and _hero.active_poison() != 0:
		add.call(MENU_POISON, NltTexts.text("CMASK", CMASK_POISON))
	add.call(MENU_OPTIONS, I18n.t(TEXT_OPTIONS))
	add.call(MENU_BACK, I18n.t(TEXT_END) if in_fight else I18n.t(TEXT_BACK_TO_GAME))
	return entries


## Rechtsklick-Menü; `slot` ist der Slot unter der Maus (leer = Hintergrund), `at` die Klickstelle
func _open_context_menu(slot: Dictionary, at := Vector2(-1, -1)) -> void:
	if menu_open:
		return
	_context_slot = slot
	var entries := menu_entries(slot)
	var disabled: Array = []
	var tooltips := {}
	for i in entries.size():
		if entries[i].disabled:
			disabled.append(i)
		if not str(entries[i].tooltip).is_empty():
			tooltips[i] = entries[i].tooltip
	menu_open = true
	# wie ein gewöhnliches Kontextmenü: die linke obere Ecke an der Maus
	var index := await Ui.choose("", entries.map(func(entry: Dictionary) -> String: return entry.text), disabled,
		tooltips, at if at.x >= 0.0 else get_viewport().get_mouse_position())
	menu_open = false
	if index >= 0 and visible:
		_on_context_menu_id_pressed(entries[index].id)


## Das offene Rechtsklick-Menü (eine PopupList unter `Ui`); null ohne
func _context_popup() -> PopupList:
	for child in Ui.get_children():
		if child is PopupList and child.visible and not child.is_queued_for_deletion():
			return child
	return null


## Ein offenes Rechtsklick-Menü ohne Wahl schließen (wie Rechtsklick/Esc)
func close_context_menu() -> void:
	for child in Ui.get_children():
		if child is PopupList and menu_open:
			(child as PopupList).chosen.emit(-1)


func _on_context_menu_id_pressed(id: int) -> void:
	if id == MENU_BACK:
		close()
	elif id == MENU_LOOK and not _context_slot.is_empty():
		var slot_name := str(_context_slot.slot)
		var item := _hero.item_at(slot_name)
		if item != null:
			_notice(_examine_text(_hero, item, _hero.count_at(slot_name), slot_name))
	elif id == MENU_DISCARD and not _context_slot.is_empty():
		_discard(_context_slot)
	elif id == MENU_USE and not _context_slot.is_empty() and not in_fight:
		_use_item(_context_slot)
	elif id == MENU_EAT and not _context_slot.is_empty() and not in_fight:
		_use_item(_context_slot, true)
	elif id == MENU_SKILL and not in_fight:
		_use_skill()
	elif id == MENU_SPELL and not in_fight:
		_cast_spell()
	elif id == MENU_SPLIT and not _context_slot.is_empty():
		_split_stack(_context_slot)
	elif id == MENU_KEY_ATTACH and not _context_slot.is_empty() and not in_fight:
		_attach_from_slot(str(_context_slot.slot))
	elif id == MENU_KEY_TAKE and not _context_slot.is_empty() and not in_fight:
		_open_keyring(_context_slot)
	elif id == MENU_DONKEY and not _context_slot.is_empty() and not in_fight:
		_give_donkey(_context_slot)
	elif id == MENU_DISEASE:
		_show_disease(true)
	elif id == MENU_POISON:
		_show_poison(true)
	elif id == MENU_OPTIONS:
		_clear_hover()
		_question_open = true
		await OptionsOverlay.run()
		_question_open = false


## ---------------------------------------------------------------------
## Schlüsselbund (Nutzerwunsch 21.12.2026)
## ---------------------------------------------------------------------

## Hat der Gegenstand in der Hand an einem Schlüsselbund Platz (einer der Schlüssel, nicht im Kampf)?
func _carry_is_key() -> bool:
	return _carry_item != null and _carry_item.item_index in ItemCollectionsDSA2.KEYS and not in_fight


## Der Schlüssel auf Platz `index` des offenen Fensters, null ohne
func _keyring_item(index: int) -> Item:
	var list := _keyring_window.keys() if _keyring_window.is_open() else ([] as Array[int])
	return Database.item(list[index]) if index >= 0 and index < list.size() else null


## Anschauen; beim Schlüsselbund dazu, wie man Schlüssel abnimmt
func _examine_text(hero: Hero, item: Item, count: int, slot_name: String) -> String:
	var text := GameState.rules.items.examine(hero, item, count, slot_name)
	if item.item_index == ItemCollectionsDSA2.KEYRING and not in_fight:
		text += "\n\n" + I18n.t(TEXT_KEYRING_HINT)
	return text


## Fenster des Schlüsselbunds auf `slot` (gezeigter Held) öffnen; ohne Schlüssel nur ein Hinweis
func _open_keyring(slot: Dictionary) -> void:
	var ring := _hero.item_at(str(slot.slot))
	if ring == null or ring.item_index != ItemCollectionsDSA2.KEYRING:
		return
	if ring.attached.is_empty():
		await _notice(I18n.t(TEXT_KEYRING_EMPTY))
		return
	_clear_hover()
	var panel := _panel_for(str(slot.kind), str(slot.slot))
	var model := _panel_for("backpack", Hero.BACKPACK_SLOTS[0])
	_keyring_window.open(_hero, str(slot.slot), panel.get_global_rect(), model.get_theme_stylebox("panel"), model.size,
		_inventory_grid.get_theme_constant("h_separation"))


## Maus bei offenem Fenster; liefert, ob das Ereignis verbraucht ist. Im Fenster: Schlüssel nehmen bzw. den Schlüssel in
## der Hand anhängen (auch beim Loslassen nach dem Ziehen). Linksklick daneben schließt es; mit einem Gegenstand in der
## Hand geht der Klick danach normal weiter (Ablegen)
func _keyring_input(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not _keyring_window.contains(button.position):
		if button.pressed:
			_keyring_window.close()
			_clear_hover()
			return _carry_item == null
		return false
	if _carry_item != null:
		# Einen gerade aus dem Fenster genommenen Schlüssel loslassen: bleibt in der Hand (Klick-Klick)
		if not button.pressed and _carry_source.get("keyring", false) and _pressed_slot.is_empty():
			return true
		if _carry_is_key():
			_attach_carried(_keyring_window.hero, _keyring_window.ring_slot)
		return true
	if button.pressed:
		var index := _keyring_window.index_at(button.position)
		if index >= 0:
			_take_from_keyring(index)
	return true


## Schlüssel `index` vom Bund des Fensters an die Maus
func _take_from_keyring(index: int) -> void:
	var owner_hero := _keyring_window.hero
	var ring_slot := _keyring_window.ring_slot
	var key_index: int = _keyring_window.keys()[index]
	GameState.rules.items.own(owner_hero, ring_slot).attached.erase(key_index)
	_carry_item = Database.item(key_index)
	_carry_count = 1
	_carry_source = {"keyring": true, "hero": null, "ring_hero": owner_hero, "ring_slot": ring_slot}
	_pressed_slot = {}
	_keyring_window.refresh()
	if _keyring_window.keys().is_empty():
		_keyring_window.close()
	_carry_view_changed()
	_set_carry_cursor()
	_tooltip.hide_text()
	_show_selected_item()


## Ein vom Bund genommener Schlüssel kehrt zurück (Abbrechen, Anschauen)
func _return_to_keyring(source: Dictionary, item: Item) -> void:
	var owner_hero: Hero = source.get("ring_hero")
	var ring_slot := str(source.get("ring_slot", ""))
	var ring := owner_hero.item_at(ring_slot) if owner_hero != null else null
	if ring != null and ring.item_index == ItemCollectionsDSA2.KEYRING:
		GameState.rules.items.own(owner_hero, ring_slot).attached.append(item.item_index)
	elif owner_hero != null:
		owner_hero.add_to_backpack(item)
	if _keyring_window.is_open():
		_keyring_window.refresh()


## Den Schlüssel in der Hand an den Bund `ring_slot` von `ring_hero` hängen; hängt er schon dort, USE 104 und er fällt
## zurück
func _attach_carried(ring_hero: Hero, ring_slot: String) -> void:
	var key_index := _carry_item.item_index
	var ring := ring_hero.item_at(ring_slot)
	if key_index in ring.attached:
		_carry_cancel()
		await _notice(NltTexts.text("USE", ItemCollectionsDSA2.TEXT_ALREADY_ATTACHED))
		return
	var source_hero: Hero = _carry_source.get("hero")
	var from_loot: bool = _carry_source.get("loot", false)
	if source_hero != null:
		var left := source_hero.count_at(_carry_source.slot) - 1
		source_hero.set_slot(_carry_source.slot, _carry_item if left > 0 else null, maxi(left, 0))
	GameState.rules.items.own(ring_hero, ring_slot).attached.append(key_index)
	_carry_source = {}
	_carry_end()
	if from_loot:
		EventBus.item_received.emit(ring_hero, key_index)
	if _keyring_window.is_open():
		_keyring_window.refresh()
	_refresh()


## Rechtsklick „Dem Schlüsselbund hinzufügen“: der Schlüssel auf `slot_name` an den ersten Bund des gezeigten Helden
func _attach_from_slot(slot_name: String) -> void:
	var key := _hero.item_at(slot_name)
	var ring_slot := _hero.slot_of(ItemCollectionsDSA2.KEYRING)
	if key == null or ring_slot.is_empty():
		return
	if key.item_index in _hero.item_at(ring_slot).attached:
		await _notice(NltTexts.text("USE", ItemCollectionsDSA2.TEXT_ALREADY_ATTACHED))
		return
	_hero.remove_one(slot_name)
	GameState.rules.items.own(_hero, ring_slot).attached.append(key.item_index)
	_refresh()


const GROUP_OPTIONS := "res://locations/group_choices.gd"


## „Talent anwenden“ (`SkillUse`): wer nicht handeln kann,
## bekommt CMASK 80
func _use_skill() -> void:
	if not _hero.can_act():
		await _notice(NltTexts.text("CMASK", CMASK_CANNOT_USE_SKILL) % _hero.character_name)
		return
	_question_open = true
	await SkillUse.use(_hero, SkillUse.here())
	_question_open = false
	# Geldscheißer (B-69): Ist der gezeigte Held mit ihm davongelaufen, schließt der Bildschirm; ist die Gruppe leer,
	# springt das Spiel zur nächsten
	if not _hero in GameState.active_heroes():
		close(true)
		# Erst beim Aufruf laden: Der Bildschirm hängt an einem Autoload, GroupChoices zöge das Lager (und `World`) mit
		await (load(GROUP_OPTIONS) as GDScript).leave_empty_group()
		return
	_refresh()


## „Zauber sprechen“: Spruch, Ziel und Wirkung über `MagicRules.cast_menu`
func _cast_spell() -> void:
	_question_open = true
	await GameState.rules.magic.cast_menu(_hero)
	_question_open = false
	_refresh()


## Symptome der ersten aktiven Krankheit (CMASK 11-17); `with_name` (Menue „Krankheit“): ist sie
## erkannt, steht dahinter, woran der Held leidet (CMASK 58)
func _show_disease(with_name: bool) -> void:
	var kind := _hero.active_disease()
	if kind == 0:
		return
	var text := NltTexts.text("CMASK", CMASK_DISEASE_SYMPTOMS + kind) % _hero.character_name
	if with_name and _hero.diseases[kind].diagnosed:
		text += NltTexts.text("CMASK", CMASK_DISEASE_KNOWN) % [_hero.pronoun(),
			NltTexts.text("GLOBLTXT", GLOBL_DISEASE_NAMES + kind)]
	await _notice(text)


## Symptome des ersten aktiven Gifts (CMASK 48-56), erkannt mit Namen (CMASK 84)
func _show_poison(with_name: bool) -> void:
	var kind := _hero.active_poison()
	if kind == 0:
		return
	var text := NltTexts.text("CMASK", CMASK_POISON_SYMPTOMS + kind) % _hero.character_name
	if with_name and _hero.poisons[kind].diagnosed:
		text += NltTexts.text("CMASK", CMASK_POISON_KNOWN) % [_hero.pronoun(),
			NltTexts.text("GLOBLTXT", GLOBL_POISON_NAMES + kind)]
	await _notice(text)


## Ein rotes Label je Zustand in `StatusGrid`; Klick zeigt die Symptome bzw. eine Erklärung
## (im Original Klickfelder 0x7C/0x7D des Charakterbildschirms)
func _build_status_labels() -> void:
	for status: StringName in STATUS_TEXTS:
		var label := Label.new()
		label.name = String(status).capitalize().replace(" ", "")
		label.text = NltTexts.plain(NltTexts.text("CMASK", STATUS_TEXTS[status]))
		label.add_theme_color_override("font_color", RED)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_status_grid.add_child(label)
		_status_labels[status] = label


## Gegenstand benutzen (`ItemRules.use`, mit seinen Rückfragen und Meldungen) bzw. essen/trinken
## (`ItemRules.consume`, Ergebnis als Hinweis); danach Werte und Slots neu zeichnen
func _use_item(slot: Dictionary, eat_index := false) -> void:
	_context_slot = {}
	if eat_index:
		var text := GameState.rules.items.consume(_hero, slot.slot)
		_refresh()
		if not text.is_empty():
			await _notice(text)
		return
	_question_open = true
	await GameState.rules.items.use(_hero, slot.slot)
	_question_open = false
	_refresh()


## Dem Packesel einen Heiltrank verabreichen
func _give_donkey(slot: Dictionary) -> void:
	_context_slot = {}
	var donkey := DonkeyCare.donkey_of(_hero)
	if donkey == null:
		return
	var text := DonkeyCare.give_potion(_hero, slot.slot, donkey)
	_refresh()
	if not text.is_empty():
		await _notice(text)


## Gegenstand (ganzer Stapel) wegwerfen; im Kampf kostet das 1 BP, das Inventar bleibt offen
func _discard(slot: Dictionary) -> void:
	if in_fight:
		if fight_bp < FIGHT_BP_DISCARD:
			await _notice(I18n.t(TEXT_TOO_FEW_BP_DISCARD) % FIGHT_BP_DISCARD)
			return
		fight_bp -= FIGHT_BP_DISCARD
		item_dropped.emit(_hero.item_at(slot.slot), _hero.count_at(slot.slot))
	_hero.set_slot(slot.slot, null)
	_context_slot = {}


func _refresh() -> void:
	if _hero == null:
		return
	_portrait_rect.texture = _hero.current_portrait()
	_energy_bars.show_hero(_hero)
	# character_name ist bei .CHR-Helden komplett grossgeschrieben (so steht der Name in der Originaldatei) - fuer die
	# Anzeige in Groß-/Kleinschreibung umwandeln, ohne das gespeicherte Feld selbst anzufassen.
	_name_label.text = _hero.character_name.capitalize()
	_class_label.text = _hero.class_title()

	_set_need(_thirst_fill, _hero.thirst)
	_set_need(_hunger_fill, _hero.hunger)

	_stat_level.text = str(_hero.level)
	_stat_ap.text = str(_hero.adventure_points)
	_show_level_arrows(_level_pending())
	# Eigener Knopf „Computer verteilt“, solange ein Aufstieg offen ist (PT41; Klick auf die Stufe geht weiter)
	%AutoButton.visible = _anything_open() and not in_fight and GameState.game_mode == GameState.GameMode.ADVANCED
	var money := GameState.money_of(_hero)
	@warning_ignore("integer_division")
	(%DucatsValue as Label).text = str(money / 100)
	@warning_ignore("integer_division")
	(%SilverValue as Label).text = str(money % 100 / 10)
	(%HellerValue as Label).text = str(money % 10)
	_stat_height.text = I18n.t("Größe: %d cm") % _hero.height_cm
	_stat_weight.text = I18n.t("Gewicht: %d U.") % _hero.body_weight_ounces
	_deity_label.text = Hero.DEITY_NAMES[_hero.deity]

	for abbr in Character.ATTRIBUTES:
		_value_labels[abbr].text = "%d / %d" % [_hero.base_attribute(abbr), _hero.attribute(abbr)]
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		_value_labels[abbr].text = "%d / %d" % [_hero.negative_attributes.get(abbr, 0), _hero.negative_attribute(abbr)]
	_value_labels["LE"].text = "%d / %d" % [_hero.life, _hero.max_life]
	# dauerhaft durch Hunger gesenktes LE-Maximum rot (Forum B-52; Tooltip nennt den Verlust)
	if _hero.life_loss > 0:
		_value_labels["LE"].add_theme_color_override("font_color", RED)
	else:
		_value_labels["LE"].remove_theme_color_override("font_color")
	_value_labels["AE"].text = "%d / %d" % [_hero.astral_energy, _hero.max_astral]
	_value_labels["MR"].text = str(_hero.total_magic_resistance())
	_value_labels["RS"].text = str(_hero.armour)

	# Kampfwerte mit der geführten Waffe (wie im Kampf, ohne die Attackeart)
	(%ATValue as Label).text = str(_hero.ready_attack())
	(%PAValue as Label).text = str(_hero.ready_parry())
	(%BPValue as Label).text = str(_hero.movement_points)
	var icon_path: String = WEAPON_ICON_DIR + WEAPON_ICONS[_weapon_skill()] + ".png"
	(%WeaponIcon as TextureRect).texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
	%SpellsButton.visible = _hero.is_spellcaster()

	_carry_view_changed()

	# wie im Original (CMASK 23/24): Ausdauer = LE + KK, Last = getragenes Gewicht in Unzen, BP aus
	# der Last; ueberladen (BP 1) stehen Last und BP rot
	_stat_stamina.text = I18n.t("Ausdauer: %d") % _hero.stamina()
	_stat_load.text = I18n.t("Last: %d/%d") % [_hero.carried_weight(), GameState.rules.carrying.max_load(_hero)]
	var overloaded := _hero.movement_points == 1
	for label: Label in [_stat_load, %BPValue]:
		if overloaded:
			label.add_theme_color_override("font_color", RED)
		else:
			label.remove_theme_color_override("font_color")
	var states := {&"dead": _hero.dead, &"unconscious": _hero.unconscious and not _hero.dead,
		&"drunk": _hero.drunk and not _hero.unconscious and not _hero.dead, &"asleep": _hero.asleep,
		&"petrified": _hero.petrified, &"diseased": _hero.active_disease() != 0,
		&"poisoned": _hero.active_poison() != 0}
	for status in _status_labels:
		_status_labels[status].visible = states[status]
	# Ohne Zustand schließt „Größe“ direkt an „Schutzgott“ an (Nutzervorgabe 25.12.2026)
	_status_grid.visible = states.values().has(true)
	for icon_name in STATUS_ICONS:
		# Die Symbole behalten ihren Platz (2 × 2 wie im Mockup), unsichtbar sind sie ganz durchsichtig
		(get_node("%" + icon_name) as Control).modulate.a = 1.0 if states[STATUS_ICONS[icon_name]] else 0.0
	_update_marks()
	var page := _current_page()
	if page != null:
		if page._hero != _hero:
			page.show_hero(_hero)
		else:
			page.refresh()
	if _page_name == &"spells" and not _hero.is_spellcaster():
		show_page(&"attributes")
	_show_selected_item()
	if not _hover_key.is_empty():
		_tooltip.show_text(_tooltip_for(_hover_key))


## Füllstand eines senkrechten Balkens: zeigt die Versorgung (voll = satt bzw. kein Durst, wie im Mockup), sinkt mit
## Hunger bzw. Durst (0–100)
## Balken wie im Mockup (PT61): die dunkle Farbe füllt den ganzen Balken, die helle zeigt von unten den Stand
## (voll = satt bzw. nicht durstig)
func _set_need(fill: ColorRect, value: int) -> void:
	var bar := fill.get_parent() as TextureRect
	# Höhe aus der Grafik, nicht aus dem Container (beim ersten Öffnen ist er noch nicht angeordnet)
	var full := (bar.texture.get_height() if bar.texture != null else 120) - 26.0
	fill.offset_top = fill.offset_bottom - full
	var level := fill.get_child(0) as ColorRect
	level.offset_top = -roundf(full * clampf(1.0 - value / 100.0, 0.0, 1.0))
	level.offset_bottom = 0.0


## Rote Pfeile neben der Stufe: blinken langsam, solange ein Stufenanstieg ansteht
func _show_level_arrows(pending: bool) -> void:
	_level_arrows.visible = pending
	if pending and (_level_blink == null or not _level_blink.is_valid()):
		_level_blink = create_tween().set_loops()
		_level_blink.tween_property(_level_arrows, "modulate:a", 0.15, 0.6)
		_level_blink.tween_property(_level_arrows, "modulate:a", 1.0, 0.6)
	elif not pending and _level_blink != null:
		_level_blink.kill()
		_level_blink = null
		_level_arrows.modulate.a = 1.0
