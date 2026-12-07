extends Resource
class_name ChampionDefinition

## Data used by the future champion shop / selection screen.
## No shop or abilities are implemented in this phase on purpose.

@export var id: String = ""
@export var display_name: String = ""
@export var cost: int = 0
@export var unlocked_by_default: bool = false
@export var scene_path: String = ""
@export var abilities: PackedStringArray = PackedStringArray()

## Runtime-only flag, persisted by GameState in user:// save file.
var unlocked: bool = false
