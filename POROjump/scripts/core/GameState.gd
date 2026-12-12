extends Node

## Persistent, global game data: upgrades, gacha economy and cosmetics.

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

## Per-upgrade cost curve. One-off upgrades have max level 1.
const UPGRADES := {
    "jump": {"name": "Высота прыжка", "base": 100, "step": 100, "max": 10},
    "coin_spawn": {"name": "Спавн монет", "base": 120, "step": 120, "max": 10},
    "krag_stomp": {"name": "Прыжок по Krag", "base": 1000, "step": 0, "max": 1},
    "item_spawn": {"name": "Спавн предметов", "base": 150, "step": 150, "max": 10},
    "coin_multiplier": {"name": "Множитель монет", "base": 200, "step": 200, "max": 10},
    "extra_life": {"name": "Доп. жизнь", "base": 1500, "step": 0, "max": 1},
    "rocketbelt": {"name": "Rocketbelt", "base": 50, "step": 50, "max": 10},
    "magnet": {"name": "Магнит", "base": 100, "step": 100, "max": 10},
    "cull": {"name": "Cull", "base": 50, "step": 50, "max": 10},
}

const SPIN_COST := 200
const CRYSTAL_EVERY_SPINS := 10
const CRYSTAL_EVERY_DUPLICATES := 5
const GACHA_WEIGHTS := {"skin": 4, "background": 3, "music": 2, "effect": 2}

const FOOD := {
    "cookie": {"name": "Поро печенька", "cost": 100, "units": 1},
    "burger": {"name": "Бургер", "cost": 300, "units": 3},
    "cake": {"name": "Торт", "cost": 500, "units": 5},
}
const FOOD_GROWTH_UNITS := 5
const FOOD_GROWTH_STEP := 0.15

const CULL_BASE_SECONDS := 20.0
const CULL_SECONDS_PER_LEVEL := 5.0
const ROCKETBELT_BASE_HEIGHT := 600.0
const ROCKETBELT_HEIGHT_PER_LEVEL := 150.0
const MAGNET_BASE_SECONDS := 5.0
const MAGNET_SECONDS_PER_LEVEL := 5.0

var best_height: int = 0
var total_coins: int = 0
var selected_champion: String = "poro"
var champions: Dictionary = {}
var upgrades: Dictionary = {}
var owned_skins: Dictionary = {"default": true}
var selected_skin: String = "default"
var owned_backgrounds: Dictionary = {"default": true}
var selected_background: String = "default"
var owned_music: Dictionary = {"classic": true}
var selected_music: String = "classic"
var owned_effects: Dictionary = {"default": true}
var selected_effect: String = "default"
var crystals: int = 0
var duplicate_progress: int = 0
var spin_count: int = 0
var food_inventory: Dictionary = {"cookie": 0, "burger": 0, "cake": 0}
var fed_units: int = 0

signal coins_changed(value: int)
signal best_height_changed(value: int)

func _ready() -> void:
    for id in UPGRADES.keys():
        upgrades[id] = 0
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
            upgrades[id] = clampi(int(levels.get(id, 0)), 0, max_level(id))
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
    crystals = int(config.get_value("gacha", "crystals", 0))
    duplicate_progress = int(config.get_value("gacha", "duplicates", 0))
    spin_count = int(config.get_value("gacha", "spins", 0))
    var food = config.get_value("home", "food", {})
    if food is Dictionary:
        for id in FOOD.keys():
            food_inventory[id] = maxi(0, int(food.get(id, 0)))
    fed_units = maxi(0, int(config.get_value("home", "fed_units", 0)))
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
    config.set_value("gacha", "crystals", crystals)
    config.set_value("gacha", "duplicates", duplicate_progress)
    config.set_value("gacha", "spins", spin_count)
    config.set_value("home", "food", food_inventory)
    config.set_value("home", "fed_units", fed_units)
    config.save(SAVE_PATH)

func add_coins(amount: int) -> void:
    var gain := maxi(0, int(round(float(amount) * passive_multiplier())))
    total_coins += gain
    coins_changed.emit(total_coins)
    save_progress()

func report_height(height: int) -> void:
    if height > best_height:
        best_height = height
        best_height_changed.emit(best_height)
        save_progress()

func reset_progress() -> void:
    best_height = 0
    total_coins = 0
    selected_champion = "poro"
    for id in upgrades.keys():
        upgrades[id] = 0
    owned_skins = {"default": true}
    selected_skin = "default"
    owned_backgrounds = {"default": true}
    selected_background = "default"
    owned_music = {"classic": true}
    selected_music = "classic"
    owned_effects = {"default": true}
    selected_effect = "default"
    crystals = 0
    duplicate_progress = 0
    spin_count = 0
    for id in FOOD.keys():
        food_inventory[id] = 0
    fed_units = 0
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

# --- Upgrades -------------------------------------------------------------

func upgrade_level(id: String) -> int:
    return int(upgrades.get(id, 0))

func max_level(id: String) -> int:
    if UPGRADES.has(id):
        return int(UPGRADES[id].max)
    return 10

func upgrade_cost(id: String) -> int:
    if not UPGRADES.has(id):
        return 0
    var cfg: Dictionary = UPGRADES[id]
    return int(cfg.base) + int(cfg.step) * upgrade_level(id)

func can_buy_upgrade(id: String) -> bool:
    return UPGRADES.has(id) and upgrade_level(id) < max_level(id) and total_coins >= upgrade_cost(id)

func buy_upgrade(id: String) -> bool:
    if not can_buy_upgrade(id):
        return false
    total_coins -= upgrade_cost(id)
    upgrades[id] = upgrade_level(id) + 1
    coins_changed.emit(total_coins)
    save_progress()
    return true

func jump_multiplier() -> float:
    return 1.0 + 0.03 * float(upgrade_level("jump"))

func coin_spawn_chance() -> float:
    return 0.25 + 0.03 * float(upgrade_level("coin_spawn"))

func item_spawn_chance() -> float:
    return 0.03 + 0.005 * float(upgrade_level("item_spawn"))

func passive_multiplier() -> float:
    return 1.0 + 0.1 * float(upgrade_level("coin_multiplier"))

func can_stomp_krag() -> bool:
    return upgrade_level("krag_stomp") > 0

func has_extra_life() -> bool:
    return upgrade_level("extra_life") > 0

func cull_seconds() -> float:
    return CULL_BASE_SECONDS + CULL_SECONDS_PER_LEVEL * float(upgrade_level("cull"))

func cull_multiplier() -> int:
    return 2 + upgrade_level("cull") / 2

func rocketbelt_height() -> float:
    return ROCKETBELT_BASE_HEIGHT + ROCKETBELT_HEIGHT_PER_LEVEL * float(upgrade_level("rocketbelt"))

func magnet_seconds() -> float:
    return MAGNET_BASE_SECONDS + MAGNET_SECONDS_PER_LEVEL * float(upgrade_level("magnet"))

# --- Gacha ----------------------------------------------------------------

func _pool_entry(category: String, id: String, name: String) -> Array:
    return [category, id, name]

func gacha_pool() -> Array:
    var pool: Array = []
    for category in GACHA_WEIGHTS.keys():
        var weight: int = int(GACHA_WEIGHTS[category])
        var source: Dictionary = {}
        if category == "skin":
            source = SKINS
        elif category == "background":
            source = BACKGROUNDS
        elif category == "music":
            source = MUSIC
        else:
            source = FLIGHT_EFFECTS
        for id in source.keys():
            if id == "default" or id == "classic":
                continue
            for _i in weight:
                pool.append(_pool_entry(category, id, String(source[id].name)))
    return pool

func spins_until_crystal() -> int:
    return CRYSTAL_EVERY_SPINS - (spin_count % CRYSTAL_EVERY_SPINS)

func duplicates_until_crystal() -> int:
    return CRYSTAL_EVERY_DUPLICATES - duplicate_progress

func spin() -> Dictionary:
    if total_coins < SPIN_COST:
        return {"ok": false}
    total_coins -= SPIN_COST
    spin_count += 1
    var pool := gacha_pool()
    var result := {"ok": true, "category": "", "id": "", "name": "", "duplicate": false, "crystal": false, "crystals": crystals}
    if pool.is_empty():
        save_progress()
        return result
    var entry: Array = pool.pick_random()
    var category: String = entry[0]
    var id: String = entry[1]
    result.category = category
    result.id = id
    result.name = entry[2]

    var owned := false
    if category == "skin":
        owned = is_skin_owned(id)
    elif category == "background":
        owned = is_background_owned(id)
    elif category == "music":
        owned = is_music_owned(id)
    else:
        owned = is_effect_owned(id)

    if owned:
        result.duplicate = true
        duplicate_progress += 1
        if duplicate_progress >= CRYSTAL_EVERY_DUPLICATES:
            duplicate_progress = 0
            crystals += 1
            result.crystal = true
    else:
        unlock_cosmetic(category, id)

    if spin_count % CRYSTAL_EVERY_SPINS == 0:
        crystals += 1
        result.crystal = true
    result.crystals = crystals
    coins_changed.emit(total_coins)
    save_progress()
    return result

func unlock_cosmetic(category: String, id: String) -> void:
    if category == "skin" and SKINS.has(id):
        owned_skins[id] = true
    elif category == "background" and BACKGROUNDS.has(id):
        owned_backgrounds[id] = true
    elif category == "music" and MUSIC.has(id):
        owned_music[id] = true
    elif category == "effect" and FLIGHT_EFFECTS.has(id):
        owned_effects[id] = true

func is_cosmetic_owned(category: String, id: String) -> bool:
    if category == "skin":
        return is_skin_owned(id)
    if category == "background":
        return is_background_owned(id)
    if category == "music":
        return is_music_owned(id)
    if category == "effect":
        return is_effect_owned(id)
    return false

func buy_with_crystal(category: String, id: String) -> bool:
    if crystals <= 0 or is_cosmetic_owned(category, id):
        return false
    if category == "skin" and not SKINS.has(id):
        return false
    if category == "background" and not BACKGROUNDS.has(id):
        return false
    if category == "music" and not MUSIC.has(id):
        return false
    if category == "effect" and not FLIGHT_EFFECTS.has(id):
        return false
    crystals -= 1
    unlock_cosmetic(category, id)
    save_progress()
    return true

# --- Cosmetic helpers -----------------------------------------------------

func skin_cost(id: String) -> int:
    return int(SKINS.get(id, {"cost": 0}).cost)

func skin_name(id: String) -> String:
    return String(SKINS.get(id, {"name": ""}).name)

func skin_texture(id: String) -> Texture2D:
    if SKINS.has(id):
        return load(SKINS[id].texture) as Texture2D
    return null

func is_skin_owned(id: String) -> bool:
    return SKINS.has(id) and bool(owned_skins.get(id, false))

func select_skin(id: String) -> bool:
    if not is_skin_owned(id):
        return false
    selected_skin = id
    save_progress()
    return true

func background_cost(id: String) -> int:
    return int(BACKGROUNDS.get(id, {"cost": 0}).cost)

func background_name(id: String) -> String:
    return String(BACKGROUNDS.get(id, {"name": ""}).name)

func background_texture(id: String) -> Texture2D:
    if BACKGROUNDS.has(id) and String(BACKGROUNDS[id].texture) != "":
        return load(BACKGROUNDS[id].texture) as Texture2D
    return null

func is_background_owned(id: String) -> bool:
    return BACKGROUNDS.has(id) and bool(owned_backgrounds.get(id, false))

func select_background(id: String) -> bool:
    if not is_background_owned(id):
        return false
    selected_background = id
    save_progress()
    return true

func music_cost(id: String) -> int:
    return int(MUSIC.get(id, {"cost": 0}).cost)

func music_name(id: String) -> String:
    return String(MUSIC.get(id, {"name": ""}).name)

func is_music_owned(id: String) -> bool:
    return MUSIC.has(id) and bool(owned_music.get(id, false))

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
    return int(FLIGHT_EFFECTS.get(id, {"cost": 0}).cost)

func effect_name(id: String) -> String:
    return String(FLIGHT_EFFECTS.get(id, {"name": ""}).name)

func is_effect_owned(id: String) -> bool:
    return FLIGHT_EFFECTS.has(id) and bool(owned_effects.get(id, false))

func select_effect(id: String) -> bool:
    if not is_effect_owned(id):
        return false
    selected_effect = id
    save_progress()
    return true

# --- Home feeding ---------------------------------------------------------

func food_cost(id: String) -> int:
    return int(FOOD.get(id, {"cost": 0}).cost)

func food_units(id: String) -> int:
    return int(FOOD.get(id, {"units": 0}).units)

func food_name(id: String) -> String:
    return String(FOOD.get(id, {"name": ""}).name)

func buy_food(id: String) -> bool:
    if not FOOD.has(id) or total_coins < food_cost(id):
        return false
    total_coins -= food_cost(id)
    food_inventory[id] = int(food_inventory.get(id, 0)) + 1
    coins_changed.emit(total_coins)
    save_progress()
    return true

func consume_food(id: String) -> bool:
    if not FOOD.has(id) or int(food_inventory.get(id, 0)) <= 0:
        return false
    food_inventory[id] = int(food_inventory[id]) - 1
    fed_units += food_units(id)
    save_progress()
    return true

func poro_feed_scale() -> float:
    return 1.0 + FOOD_GROWTH_STEP * float(fed_units / FOOD_GROWTH_UNITS)
