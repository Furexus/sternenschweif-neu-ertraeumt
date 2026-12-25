class_name FightPalette
extends RefCounted
## Farben des Kampfbretts und der Kampfobjekte (P13): Das Original rechnet mit der Szenenpalette des
## Ortes und überschreibt nur die Plätze 96–127 mit dem Hintergrund-AIF (docs/formate/KAMPFSZENEN.md 5).
## `tools/kampf_godot.py` legt dafür je Szenenpalette und Hintergrund eigene Atlanten ab; hier wird
## die Textur der (kopierten) TileSets getauscht.

const ATLAS_DIR := "res://assets/nlt/fight/atlas/"
const DEFAULT_PALETTE := "TOWNPAL"

## Palette und Hintergrund → {Pfad des TileSets: Kopie}
static var _copies := {}


## Szenenpalette für einen Kartennamen (`palette` der Ortsszene, `MapLoader.info`); ohne Karte die Stadtpalette,
## eine Karte ohne Ortsszene oder Palette (Land/Schiff ohne Ortsbezug) die Naturpalette
static func palette_of(map_name: String) -> String:
	if map_name.is_empty():
		return DEFAULT_PALETTE
	var palette: String = MapLoader.info(map_name).palette
	return palette if not palette.is_empty() else "NATPAL"


## Atlas-Texturen im Kampffeld tauschen. Die TileSets sind gemeinsame Ressourcen, daher je
## Palette und Hintergrund eine Kopie, die für alle Kämpfe bleibt (`DecorFade.prepared` rechnet sie nur einmal um). Ohne passende Atlanten bleibt alles beim Standard.
static func apply(battlefield: Node2D, map_name: String) -> void:
	var background := battlefield.get_node_or_null("Background") as Sprite2D
	if background == null or background.texture == null:
		return
	var key := ("%s_%s" % [palette_of(map_name), background.texture.resource_path.get_file().get_basename()]).to_lower()
	var board := load(ATLAS_DIR + "board_%s.png" % key) as Texture2D
	var objects := load(ATLAS_DIR + "objects_%s.png" % key) as Texture2D
	if board == null or objects == null:
		return
	_swap_layers(battlefield, _copies.get_or_add(key, {}), board, objects)


static func _swap_layers(node: Node, copies: Dictionary, board: Texture2D, objects: Texture2D) -> void:
	var layer := node as TileMapLayer
	if layer != null and layer.tile_set != null:
		var path := layer.tile_set.resource_path
		var texture: Texture2D = null
		if path.ends_with("fight_board.tres"):
			texture = board
		elif path.ends_with("fight_objects.tres"):
			texture = objects
		if texture != null:
			if not copies.has(path):
				var copy := layer.tile_set.duplicate(true) as TileSet
				for i in copy.get_source_count():
					(copy.get_source(copy.get_source_id(i)) as TileSetAtlasSource).texture = texture
				copies[path] = copy
			layer.tile_set = copies[path]
	for child in node.get_children():
		_swap_layers(child, copies, board, objects)
