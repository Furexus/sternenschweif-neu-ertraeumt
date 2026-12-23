@tool
extends Item
class_name Consumable
## Gift, Kraut oder Trank (`ITEMS.DAT` Bit "Gift/Kraut/Trank" gesetzt).
## Führt immer auch das Bit "benutzbar" - `use_effect_index` (siehe
## `item.gd`) ist bei allen Consumables belegt.

## `ITEMS.DAT` Byte 4: 0 = Kraut (wird gegessen), 1 = Trank/Gift (wird getrunken). Das
## Original unterscheidet an diesem Byte zwischen der Wirkung
## eines Krauts und der eines Tranks.
enum ConsumableKind { HERB, POTION }

@export_group("Trank/Gift")
@export var kind: ConsumableKind = ConsumableKind.POTION
