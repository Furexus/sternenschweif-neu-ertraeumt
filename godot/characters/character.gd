@tool
extends Resource
class_name Character
## Basisklasse fuer alles, was im Spiel eigenstaendig handelt und kaempft:
## Helden, Nicht-Spieler-Charaktere und Monster.
##
## Hier stehen nur Werte, die es bei **allen** dreien gibt. Alles, was nur
## Helden/NPCs haben (Talente, Zauber, negative Eigenschaften, Geld,
## Beduerfnisse), gehoert in `hero.gd`.
##
## Belegt ist das durch zwei Quellen: die Heldenstruktur der Originaldaten
## (`.CHR`-Dateien, siehe `docs/formate/CHR_GAM.md`) und die Monstertabelle
## `MONSTER.DAT` (siehe `docs/formate/STAR_DAT_TABELLEN.md`). Beide fuehren
## Eigenschaften, LE, AE, Magieresistenz, Ruestungsschutz, Attacke/Parade
## und Stufe - Monster allerdings als Wuerfelformel, aus der beim Erzeugen
## eines konkreten Gegners feste Werte werden. Deshalb stehen sie hier als
## einfache Zahlen.
##
## Eine Charakter-Resource ist immer **eine konkrete Figur**, kein geteiltes
## Template: neue Figuren per `.new()` bzw. `duplicate(true)` erzeugen, nie
## ein per `load()` zwischengespeichertes Exemplar mehrfach benutzen (siehe
## `docs/VISION_UND_ROADMAP.md`, Abschnitt 5).

## Die sieben positiven Eigenschaften, als Kuerzel wie im Loesungsbuch und
## im Original (`NEEDS.DAT`, Probentabellen,
## Heldenblatt) durchgehend benutzt. `attributes` und
## `attribute_mods` sind Dictionaries mit genau diesen sieben
## Schluesseln - ein Dictionary statt eines Arrays, damit ein Blick auf die
## Daten auch ohne Nachschlagen zeigt, welcher Wert wofuer steht.
const ATTRIBUTES := ["MU", "KL", "CH", "FF", "GE", "IN", "KK"]

const ATTRIBUTE_NAMES := {
	"MU": "Mut",
	"KL": "Klugheit",
	"CH": "Charisma",
	"FF": "Fingerfertigkeit",
	"GE": "Gewandtheit",
	"IN": "Intuition",
	"KK": "Koerperkraft",
}

@export_group("Identitaet")
@export var character_name: String = ""
## Portrait im Normalzustand.
@export var portrait: Texture2D
## Portrait bei Krankheit/Vergiftung/starker Erschoepfung. Stammt aus
## derselben Bildnummer wie `portrait`, aber aus `CHEADS2.NVF` statt
## `CHEADS.NVF` (siehe `docs/formate/CHR_GAM.md` Abschnitt „Portraits").
@export var portrait_wounded: Texture2D
## Portrait bei Tod - ein Totenschaedel, bei allen Figuren identisch
## (`CHEADS.NVF` Bild 123).
@export var portrait_dead: Texture2D
## Großes Portrait (eigene Grafik, 64 x 64, `assets/eigen/portraits/neutral/`, gleiche
## Bildnummer wie `portrait`); `tools/chr.py` setzt es, wenn die Datei da ist
@export var portrait_large: Texture2D
## Großes Portrait bei Verwundung (eigene Grafik, 64 x 64, `assets/eigen/portraits/wounded/`, gleiche
## Bildnummer); fehlt es, gilt `portrait_wounded`
@export var portrait_wounded_large: Texture2D

@export_group("Eigenschaften")
## Grundwerte der sieben Eigenschaften. Getrennt von
## `attribute_mods`, damit temporaere Effekte (Traenke, Zauber,
## Krankheiten) den Grundwert nie ueberschreiben - das Original fuehrt
## dafuer je Eigenschaft drei Bytes (Grundwert, aktueller Wert,
## Bonus/Malus), was auf dasselbe hinauslaeuft.
@export var attributes: Dictionary[String, int] = {}
## Temporaere Auf-/Abschlaege, gleiche Schluessel.
@export var attribute_mods: Dictionary[String, int] = {}

@export_group("Energien")
@export var life: int = 0
@export var max_life: int = 0
@export var astral_energy: int = 0
@export var max_astral: int = 0
## Dauerhafter LE-Verlust (z. B. durch bestimmte Gifte); verringert das
## erreichbare Maximum, ohne den Maximalwert selbst zu veraendern.
@export var life_loss: int = 0

@export_group("Kampf")
## Isometrische Kampffigur (alle Animationen, IsoFigure). Bei Helden haengt
## sie nur von Klasse und Geschlecht ab (`tools/chr.py` setzt sie).
@export var figure: IsoFigure
@export var level: int = 1
@export var magic_resistance: int = 0
## Ruestungsschutz aus getragener Ruestung.
@export var armour: int = 0
## Behinderung durch Ruestung (verringert u. a. Attacke/Parade).
@export var encumbrance: int = 0
## Grundwert fuer Attacke, nach der Pen-&-Paper-Formel (MU+GE+KK)/5.
## Gespeichert statt nur berechnet, weil darauf die vom Spieler verteilten
## Waffenboni aufsetzen (siehe `hero.gd`).
##
## Achtung: das Original benutzt fuer Attacke **und** Parade dieselbe
## Formel (die Parade-Formel; ein aus Schicksalsklinge geerbter Bug, siehe
## `docs/charaktere/TALENTE.md` Abschnitt „Kampftalente"). Wir korrigieren
## das hier bewusst und benutzen fuer Attacke die *richtige*
## Pen-&-Paper-Formel - dieses Projekt ist ohnehin kein cloningetreuer
## Nachbau, sondern ein eigenes Spiel auf DSA-Mechanik.
@export var attack_base: int = 0
## Grundwert fuer Parade: (IN+GE+KK)/5. Bei dieser Formel stimmen Original
## und Pen & Paper ueberein.
@export var parry_base: int = 0

@export_group("Zustand")
@export var dead: bool = false
@export var asleep: bool = false
@export var petrified: bool = false
@export var unconscious: bool = false
## Verflucht (Statusbit 0x0AA Bit 5); heben die Wunder von Praios und Hesinde auf
@export var cursed: bool = false


## Portrait fuer die Anzeige (3D-Ansicht, Charakterbildschirm, Kampf): mit der Option
## `Settings.hd_portraits` (Vorgabe an) das große Bild, sonst das Original. Fehlt das
## grosse Bild, gilt das kleine.
func portrait_texture(wounded := false) -> Texture2D:
	var small := portrait_wounded if wounded and portrait_wounded != null else portrait
	if not Settings.hd_portraits:
		return small
	var large := portrait_wounded_large if wounded else portrait_large
	return large if large != null else small


## Name im Genitiv („Yazindas“, „Durins“, „Melinas“; nach s/x/z/ß ein Apostroph)
func genitive_name() -> String:
	return genitive(character_name)


static func genitive(name: String) -> String:
	return name + ("’" if name.right(1) in ["s", "x", "z", "ß"] else "s")


## Aktueller Wert einer Eigenschaft, also Grundwert plus temporaerem
## Modifikator. Fuer Proben immer diesen benutzen, nicht `attributes`.
func attribute(abbr: String) -> int:
	return attributes.get(abbr, 0) + attribute_mods.get(abbr, 0)


## Unveraenderter Grundwert, ohne temporaere Effekte. Die Engine rechnet
## damit z. B. den Attacke/Parade-Grundwert aus.
func base_attribute(abbr: String) -> int:
	return attributes.get(abbr, 0)


## (MU + GE + KK) / 5, wobei ein Rest ab 3 aufgerundet wird - dieselbe
## Rundungsregel wie beim Original (siehe `compute_parry_base()`).
func compute_attack_base() -> int:
	var total := base_attribute("MU") + base_attribute("GE") + base_attribute("KK")
	return _divide_and_round(total)


## (IN + GE + KK) / 5, Rest ab 3 aufgerundet. Das ist die Formel, die auch
## die Original-Engine fuer ihren (gemeinsamen) AT/PA-Grundwert benutzt.
func compute_parry_base() -> int:
	var total := base_attribute("IN") + base_attribute("GE") + base_attribute("KK")
	return _divide_and_round(total)


func _divide_and_round(total: int) -> int:
	@warning_ignore("integer_division")
	var whole := total / 5
	return whole + (1 if total % 5 >= 3 else 0)


## Setzt `attack_base` neu und gibt die Differenz zurueck. `hero.gd`
## verschiebt damit alle gespeicherten Attackewerte um denselben Betrag,
## damit die vom Spieler gewaehlte Verteilung erhalten bleibt.
func update_attack_base() -> int:
	var new_value := compute_attack_base()
	var difference := new_value - attack_base
	attack_base = new_value
	return difference


## Gegenstueck fuer die Paradewerte.
func update_parry_base() -> int:
	var new_value := compute_parry_base()
	var difference := new_value - parry_base
	parry_base = new_value
	return difference


## Verfügbar für Proben und Auswahlen: weder tot noch versteinert noch
## bewusstlos; schlafen darf sie
func is_available() -> bool:
	return not (dead or petrified or unconscious)


## Kann die Figur gerade handeln?
func can_act() -> bool:
	return not (dead or asleep or petrified or unconscious)


## Wie viel LE bis zum Hoechstwert fehlen (der dauerhafte Verlust `life_loss` zaehlt nicht mit)
func missing_life() -> int:
	return maxi(0, max_life - life_loss - life)


func change_life(amount: int) -> void:
	life = clampi(life + amount, 0, max_life - life_loss)
	if life == 0:
		dead = true


func change_astral(amount: int) -> void:
	astral_energy = clampi(astral_energy + amount, 0, max_astral)
