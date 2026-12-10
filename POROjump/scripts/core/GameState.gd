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

const SKINS := {
    "default": {"name": "Poro", "cost": 0, "texture": "res://skins/DefaultPoro.png"},
    "pink": {"name": "Pink", "cost": 350, "texture": "res://assets/characters/poro_pink.png"},
    "glases": {"name": "Glases", "cost": 300, "texture": "res://assets/characters/poro_glases.png"},
    "green": {"name": "Green", "cost": 250, "texture": "res://assets/characters/poro_green.png"},
    "santa": {"name": "PoroSanta", "cost": 200, "texture": "res://skins/PoroSanta.png"},
    "dedmoroz": {"name": "Дед Мороз", "cost": 200, "texture": "res://assets/characters/poro_dedmoroz.png"},
    "elka": {"name": "Ёлка", "cost": 200, "texture": "res://assets/characters/poro_elka.png"},
    "oleni": {"name": "Олени", "cost": 200, "texture": "res://assets/characters/poro_oleni.png"},
    "sanki": {"name": "Санки", "cost": 200, "texture": "res://assets/characters/poro_sanki.png"},
    "sneguracka": {"name": "Снегурка", "cost": 200, "texture": "res://assets/characters/poro_sneguracka.png"},
}

const BACKGROUNDS := {
    "default": {"name": "Классика", "cost": 0, "texture": ""},
    "arena": {"name": "Арена", "cost": 200, "texture": "res://assets/background/arena.svg"},
    "xmas": {"name": "Новогодний", "cost": 150, "texture": "res://assets/background/xmas.svg"},
    "ice": {"name": "Ледяной", "cost": 200, "texture": "res://assets/background/ice.svg"},
    "cozy": {"name": "Уютный дом", "cost": 200, "texture": "res://assets/background/cozy.svg"},
}
const MUSIC := {
    "classic": {"name": "Классическая музыка", "cost": 0},
    "xmas": {"name": "Новогодняя музыка", "cost": 250},
}
const FLIGHT_EFFECTS := {
    "default": {"name": "Без эффекта", "cost": 0},
    "xmas": {"name": "Новогодний шлейф", "cost": 300},
    "fire": {"name": "Огненный шлейф", "cost": 300},
    "leaves": {"name": "Листовой шлейф", "cost": 300},
}

const UPGRADE_MAX := 10
const UPGRADE_COST_BASE := 50
const UPGRADE_COST_STEP := 50
const BOOTS_BASE_SECONDS := 5.0
const CULL_BASE_SECONDS := 20.0
const CULL_SECONDS_PER_LEVEL := 5.0
const ROCKETBELT_BASE_HEIGHT := 500.0
const ROCKETBELT_HEIGHT_PER_LEVEL := 50.0

var best_height: int = 0
var total_coins: int = 0
var selected_champion: String = "poro"
var champions: Dictionary = {}
var upgrades: Dictionary = {"boots": 0, "rocketbelt": 0, "cull": 0}
var owned_skins: Dictionary = {"default": true}
var selected_skin: String = "default"
var owned_backgrounds: Dictionary = {"default": true}
var selected_background: String = "default"
var owned_music: Dictionary = {"classic": true}
var selected_music: String = "classic"
var owned_effects: Dictionary = {"default": true}
var selected_effect: String = "default"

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
    var skins = config.get_value("skins", "owned", {})
    if skins is Dictionary:
        for id in SKINS.keys():
            owned_skins[id] = bool(skins.get(id, id == "default"))
    selected_skin = String(config.get_value("skins", "selected", "default"))
    if not is_skin_owned(selected_skin):
        selected_skin = "default"
    var backgrounds = config.get_value("backgrounds", "owned", {})
    if backgrounds is Dictionary:
        for id in BACKGROUNDS.keys():
            owned_backgrounds[id] = bool(backgrounds.get(id, id == "default"))
    selected_background = String(config.get_value("backgrounds", "selected", "default"))
    if not is_background_owned(selected_background):
        selected_background = "default"
    var music = config.get_value("music", "owned", {})
    if music is Dictionary:
        for id in MUSIC.keys():
            owned_music[id] = bool(music.get(id, id == "classic"))
    selected_music = String(config.get_value("music", "selected", "classic"))
    if not is_music_owned(selected_music):
        selected_music = "classic"
    var effects = config.get_value("effects", "owned", {})
    if effects is Dictionary:
        for id in FLIGHT_EFFECTS.keys():
            owned_effects[id] = bool(effects.get(id, id == "default"))
    selected_effect = String(config.get_value("effects", "selected", "default"))
    if not is_effect_owned(selected_effect):
        selected_effect = "default"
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
    config.set_value("skins", "owned", owned_skins)
    config.set_value("skins", "selected", selected_skin)
    config.set_value("backgrounds", "owned", owned_backgrounds)
    config.set_value("backgrounds", "selected", selected_background)
    config.set_value("music", "owned", owned_music)
    config.set_value("music", "selected", selected_music)
    config.set_value("effects", "owned", owned_effects)
    config.set_value("effects", "selected", selected_effect)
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

## Wipes coins, record, upgrades, purchases and champion unlocks.
func reset_progress() -> void:
    best_height = 0
    total_coins = 0
    selected_champion = "poro"
    upgrades = {"boots": 0, "rocketbelt": 0, "cull": 0}
    owned_skins = {"default": true}
    selected_skin = "default"
    owned_backgrounds = {"default": true}
    selected_background = "default"
    _apply_defaults()
    coins_changed.emit(total_coins)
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

func cull_seconds() -> float:
    return CULL_BASE_SECONDS + CULL_SECONDS_PER_LEVEL * float(upgrade_level("cull"))

## Level 0/1 -> x2, level 2/3 -> x3, level 4/5 -> x4 ... level 10 -> x7.
func cull_multiplier() -> int:
    return 2 + upgrade_level("cull") / 2

func rocketbelt_height() -> float:
    return ROCKETBELT_BASE_HEIGHT + ROCKETBELT_HEIGHT_PER_LEVEL * float(upgrade_level("rocketbelt"))

func skin_cost(id: String) -> int:
    if SKINS.has(id):
        return int(SKINS[id].cost)
    return 0

func skin_name(id: String) -> String:
    if SKINS.has(id):
        return String(SKINS[id].name)
    return ""

func skin_texture(id: String) -> Texture2D:
    if SKINS.has(id):
        return load(SKINS[id].texture) as Texture2D
    return null

func is_skin_owned(id: String) -> bool:
    return SKINS.has(id) and bool(owned_skins.get(id, false))

func buy_skin(id: String) -> bool:
    if not SKINS.has(id) or is_skin_owned(id) or total_coins < skin_cost(id):
        return false
    total_coins -= skin_cost(id)
    owned_skins[id] = true
    selected_skin = id
    coins_changed.emit(total_coins)
    save_progress()
    return true

func select_skin(id: String) -> bool:
    if not is_skin_owned(id):
        return false
    selected_skin = id
    save_progress()
    return true

func background_cost(id: String) -> int:
    if BACKGROUNDS.has(id):
        return int(BACKGROUNDS[id].cost)
    return 0

func background_name(id: String) -> String:
    if BACKGROUNDS.has(id):
        return String(BACKGROUNDS[id].name)
    return ""

func background_texture(id: String) -> Texture2D:
    if BACKGROUNDS.has(id) and String(BACKGROUNDS[id].texture) != "":
        return load(BACKGROUNDS[id].texture) as Texture2D
    return null

func is_background_owned(id: String) -> bool:
    return BACKGROUNDS.has(id) and bool(owned_backgrounds.get(id, false))

func buy_background(id: String) -> bool:
    if not BACKGROUNDS.has(id) or is_background_owned(id) or total_coins < background_cost(id):
        return false
    total_coins -= background_cost(id)
    owned_backgrounds[id] = true
    selected_background = id
    coins_changed.emit(total_coins)
    save_progress()
    return true

func select_background(id: String) -> bool:
    if not is_background_owned(id):
        return false
    selected_background = id
    save_progress()
    return true

func music_cost(id: String) -> int:
    if MUSIC.has(id):
        return int(MUSIC[id].cost)
    return 0

func music_name(id: String) -> String:
    if MUSIC.has(id):
        return String(MUSIC[id].name)
    return ""

func is_music_owned(id: String) -> bool:
    return MUSIC.has(id) and bool(owned_music.get(id, false))

func buy_music(id: String) -> bool:
    if not MUSIC.has(id) or is_music_owned(id) or total_coins < music_cost(id):
        return false
    total_coins -= music_cost(id)
    owned_music[id] = true
    selected_music = id
    coins_changed.emit(total_coins)
    save_progress()
    return true

func select_music(id: String) -> bool:
    if not is_music_owned(id):
        return false
    selected_music = id
    save_progress()
    return true

func music_track(context: String) -> String:
    if selected_music == "xmas":
        return "random_xmas"
    return context

func effect_cost(id: String) -> int:
    if FLIGHT_EFFECTS.has(id):
        return int(FLIGHT_EFFECTS[id].cost)
    return 0

func effect_name(id: String) -> String:
    if FLIGHT_EFFECTS.has(id):
        return String(FLIGHT_EFFECTS[id].name)
    return ""

func is_effect_owned(id: String) -> bool:
    return FLIGHT_EFFECTS.has(id) and bool(owned_effects.get(id, false))

func buy_effect(id: String) -> bool:
    if not FLIGHT_EFFECTS.has(id) or is_effect_owned(id) or total_coins < effect_cost(id):
        return false
    total_coins -= effect_cost(id)
    owned_effects[id] = true
    selected_effect = id
    coins_changed.emit(total_coins)
    save_progress()
    return true

func select_effect(id: String) -> bool:
    if not is_effect_owned(id):
        return false
    selected_effect = id
    save_progress()
    return true
