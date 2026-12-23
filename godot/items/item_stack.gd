class_name ItemStack
extends Resource
## Ein Gegenstand mit Anzahl, z. B. ein Platz im Inhalt einer Truhe (`Chest.contents`)

@export var item: Item
@export var count := 1


static func of(new_item: Item, new_count := 1) -> ItemStack:
	var stack := ItemStack.new()
	stack.item = new_item
	stack.count = new_count
	return stack
