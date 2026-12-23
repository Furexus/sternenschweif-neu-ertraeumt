@tool
class_name IsoFigure
extends SpriteFrames
## Kampffigur (Held oder Gegner) mit allen Animationen ihrer ACE-Datei, docs/formate/KAMPFSZENEN.md.
##
## Animationen heißen "<animation>_<blick>" (stand_se, step_sw, attack_ne …), solche ohne Blick nur
## "<animation>" (corpse, die). Blick 0–3 = se, sw, nw, ne. Alle Bilder einer Figur sind gleich groß
## (AtlasTexture mit Rand); ihre linke obere Ecke liegt bei Fußpunkt + `origin`. Damit genügt ein
## AnimatedSprite2D mit centered = false und offset = origin. Erzeugt von
## res://tools/build_fight_assets.gd.

const FACINGS: Array[String] = ["se", "sw", "nw", "ne"]

## Lage der linken oberen Bildecke relativ zum Fußpunkt
@export var origin := Vector2.ZERO
## Name der ACE-Datei im Original
@export var ace_name := ""
## "hero" (Helden-ACE und THURAZZ), "enemy" oder "effect"
@export var kind := ""
## Sprite-Nummer der Gegner (20–68, STAR-Index − 0xB5; MONSTER.DAT Byte 1), sonst −1
@export var sprite_id := -1
## Bildmarken der ACE (Byte 13 des Bildkopfs) je Animation: {Bildnummer: Marke}; sie lösen Kampfgeräusche aus
## (`Fx.fight_marker`)
@export var markers: Dictionary = {}


static func animation_for(base: String, facing: int) -> StringName:
	return StringName("%s_%s" % [base, FACINGS[facing]])


## Bildmarke von Bild `frame` der Animation `animation` (0 = keine)
func marker(animation: StringName, frame: int) -> int:
	return int(markers.get(animation, {}).get(frame, 0))


## Vorschaubild: Stehen nach Südwesten (im Inspector über addons/iso_figure_preview)
func preview_texture() -> Texture2D:
	return get_frame_texture(&"stand_sw", 0) if has_animation(&"stand_sw") else null
