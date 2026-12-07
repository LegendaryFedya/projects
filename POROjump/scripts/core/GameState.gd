extends Node

## Persistent, global game data.
## The champion registry is the extension point for the future shop,
## champion selection, Alistar unlocks and champion abilities.

const SAVE_PATH := "user://porojump_save.cfg"
const CHAMPION_RESOURCES := {
    "poro": "res://resources/champions/poro.tres",
    "alistar": "res://resources/champions/alistar.tres",
}
const PIXELS_PER_METER := 10.0
const UPGRADE_MAX := 10
const UPGRADE_COST_BASE := 50
const UPGRADE_COST_STEP := 50
const BOOTS_BASE_SECONDS := 5.0
const ROCKETBELT_BASE_HEIGHT := 250.0
const ROCKETBELT_HEIGHT_PER_LEVEL := 179.2  # 7% of the original 2560 px launch

var best_height: int = 0
var total_coins: int = 0
var selected_champion: String = "poro"
var champions: Dictionary = {}
var upgrades: Dictionary = {"boots": 0, "rocketbelt": 0}

signal coins_changed(value: int)
signal best_height_changed(value: int)

func _ready() -> void:
    for id in CHAMPION_RESOURCES.keys():
        var definition := load(CHAMPION_RESOURCES[id]) as ChampionDefinition
        if definition != null:
            champions[id] = definition
    load_progress()

func _apply_defaults() -> void:
    for id in champions.keys():
        champions[id].unlocked = champions[id].unlocked_by_default

func load_progress() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        _apply_defaults()
        return
    best_height = int(config.get_value("progress", "best_height", 0))
    total_coins = int(config.get_value("progress", "total_coins", 0))
    selected_champion = String(config.get_value("progress", "selected_champion", "poro"))
    var levels = config.get_value("upgrades", "levels", {})
    if levels is Dictionary:
        for id in upgrades.keys():
            upgrades[id] = clampi(int(levels.get(id, 0)), 0, UPGRADE_MAX)
    var unlocks = config.get_value("champions", "unlocked", {})
    for id in champions.keys():
        var default_unlock: bool = champions[id].unlocked_by_default
        if unlocks is Dictionary:
            champions[id].unlocked = bool(unlocks.get(id, default_unlock))
        else:
            champions[id].unlocked = default_unlock

func save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("progress", "best_height", best_height)
    config.set_value("progress", "total_coins", total_coins)
    config.set_value("progress", "selected_champion", selected_champion)
    var unlocks := {}
    for id in champions.keys():
        unlocks[id] = champions[id].unlocked
    config.set_value("champions", "unlocked", unlocks)
    config.set_value("upgrades", "levels", upgrades)
    config.save(SAVE_PATH)

func add_coins(amount: int) -> void:
    total_coins += amount
    coins_changed.emit(total_coins)
    save_progress()

func report_height(height: int) -> void:
    if height > best_height:
        best_height = height
        best_height_changed.emit(best_height)
        save_progress()

func pixels_to_height(pixels: float) -> int:
    return maxi(0, int(floor(pixels / PIXELS_PER_METER)))

func get_champion(id: String) -> ChampionDefinition:
    return champions.get(id, null) as ChampionDefinition

func is_champion_unlocked(id: String) -> bool:
    var champion := get_champion(id)
    return champion != null and champion.unlocked

func get_unlocked_champions() -> Array:
    var result := []
    for id in champions.keys():
        if champions[id].unlocked:
            result.append(champions[id])
    return result

func upgrade_level(id: String) -> int:
    return int(upgrades.get(id, 0))

func upgrade_cost(id: String) -> int:
    return UPGRADE_COST_BASE + UPGRADE_COST_STEP * upgrade_level(id)

func can_buy_upgrade(id: String) -> bool:
    return upgrades.has(id) and upgrade_level(id) < UPGRADE_MAX and total_coins >= upgrade_cost(id)

func buy_upgrade(id: String) -> bool:
    if not can_buy_upgrade(id):
        return false
    total_coins -= upgrade_cost(id)
    upgrades[id] = upgrade_level(id) + 1
    coins_changed.emit(total_coins)
    save_progress()
    return true

func boots_seconds() -> float:
    return BOOTS_BASE_SECONDS + float(upgrade_level("boots"))

func rocketbelt_height() -> float:
    return ROCKETBELT_BASE_HEIGHT + ROCKETBELT_HEIGHT_PER_LEVEL * float(upgrade_level("rocketbelt"))
