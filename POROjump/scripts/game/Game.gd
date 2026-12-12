extends Node2D
class_name Game

## Gameplay scene: narrow vertical field, camera, procedural platforms,
## coins, item pickups and scoring.

signal game_over(stats: Dictionary)

const PLATFORM_SCENES := {
    0: preload("res://scenes/platform/NormalPlatform.tscn"),
    1: preload("res://scenes/platform/MovingPlatform.tscn"),
    2: preload("res://scenes/platform/BreakablePlatform.tscn"),
}
const GROUND_SCENE := preload("res://scenes/platform/GroundPlatform.tscn")
const COIN_SCENE := preload("res://scenes/coin/Coin.tscn")
const ITEM_SCENE := preload("res://scenes/items/Item.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")
const PORO_SCENE := preload("res://scenes/player/Poro.tscn")

var view_w: float = 480.0
const VIEW_H := 1280.0
const START_CAMERA_Y := 640.0
const START_PLAYER_Y := 1120.0
const GROUND_Y := 1160.0
const CAMERA_FOLLOW_OFFSET := 320.0
const CLEANUP_MARGIN := 400.0
const MAX_PLATFORMS := 28
const MAX_COINS := 16
const MAX_ITEMS := 5
const MAX_ENEMIES := 8
const ROCKETBELT_INVINCIBLE := 3.0

@onready var camera: Camera2D = $Camera2D
@onready var snow_layer: CanvasLayer = $SnowLayer
@onready var hud: HUD = $HUD
@onready var world: Node2D = $World
@onready var sky: TextureRect = $Background/Sky
@onready var record_line: Node2D = $World/RecordLine
@onready var record_bar: ColorRect = $World/RecordLine/Bar
@onready var record_label: Label = $World/RecordLine/Label
@onready var platform_layer: Node2D = $World/Platforms
@onready var coin_layer: Node2D = $World/Coins
@onready var item_layer: Node2D = $World/Items
@onready var enemy_layer: Node2D = $World/Enemies
@onready var trail_layer: Node2D = $World/Trail
@onready var player_layer: Node2D = $World/Player

var poro: Poro = null
var height_m: int = 0
var coins_this_run: int = 0
var best_y: float = START_PLAYER_Y
var next_spawn_y: float = 0.0
var last_gap: float = 120.0
var spawn_count: int = 0
var game_ended: bool = false

var coin_multiplier: int = 1
var cull_time_left: float = 0.0
var magnet_time_left: float = 0.0
var life_used: bool = false

var previous_best: int = 0
var record_line_y: float = 0.0
var record_crossed: bool = false
var game_snow: Array[Dictionary] = []

func _ready() -> void:
    randomize()
    view_w = get_viewport_rect().size.x
    camera.position = Vector2(view_w / 2.0, START_CAMERA_Y)
    camera.make_current()
    _spawn_ground()
    poro = PORO_SCENE.instantiate() as Poro
    poro.global_position = Vector2(view_w / 2.0, START_PLAYER_Y)
    player_layer.add_child(poro)
    poro.trail_layer = trail_layer
    poro.landed.connect(_on_poro_landed)
    next_spawn_y = GROUND_Y - 150.0
    _generate_ahead()
    hud.update_height(0)
    hud.update_best(GameState.best_height)
    hud.update_total_coins(GameState.total_coins)
    hud.update_buffs(0.0, 0.0)
    _setup_record_line()
    _apply_background()
    _setup_game_snow()

func _process(delta: float) -> void:
    var view := get_viewport_rect().size
    for flake in game_snow:
        var piece: ColorRect = flake["node"]
        piece.position.y += float(flake["speed"]) * delta
        piece.position.x += sin(piece.position.y * 0.01 + float(flake["phase"])) * 0.4
        if piece.position.y > view.y + 10.0:
            piece.position.y = -10.0
            piece.position.x = randf() * view.x

func _setup_game_snow() -> void:
    var view := get_viewport_rect().size
    for child in snow_layer.get_children():
        child.queue_free()
    game_snow.clear()
    for _i in range(26):
        var piece := ColorRect.new()
        piece.color = Color(1, 1, 1, randf_range(0.25, 0.7))
        var size := randf_range(2.0, 5.0)
        piece.size = Vector2(size, size)
        piece.position = Vector2(randf() * view.x, randf() * view.y)
        snow_layer.add_child(piece)
        game_snow.append({"node": piece, "speed": randf_range(25.0, 70.0), "phase": randf() * TAU})

func _physics_process(delta: float) -> void:
    if poro == null:
        return

    best_y = minf(best_y, poro.global_position.y)
    var new_height := GameState.pixels_to_height(START_PLAYER_Y - best_y)
    if new_height != height_m:
        height_m = new_height
        hud.update_height(height_m)

    _update_record_line()

    _tick_buffs(delta)

    # Camera only ever moves up (smaller y on screen).
    # Delta-based smoothing keeps the same feel even when frames are slow.
    if not game_ended:
        var target_y := minf(camera.position.y, poro.global_position.y - CAMERA_FOLLOW_OFFSET)
        var follow := 1.0 - exp(-8.0 * delta)
        camera.position.y = minf(camera.position.y, lerpf(camera.position.y, target_y, follow))

    if magnet_time_left > 0.0:
        _pull_coins(delta)

    _generate_ahead()
    _cleanup_below()

    if poro.global_position.y > camera.position.y + VIEW_H / 2.0 + 60.0:
        _handle_fall()

func _pull_coins(delta: float) -> void:
    for child in coin_layer.get_children():
        var coin := child as Coin
        if coin == null:
            continue
        var to_poro := poro.global_position - coin.global_position
        if to_poro.length() > 160.0:
            continue
        coin.global_position += to_poro.normalized() * 320.0 * delta

func _handle_fall() -> void:
    if GameState.has_extra_life() and not life_used:
        life_used = true
        poro.global_position.y = camera.position.y + VIEW_H / 2.0 - 220.0
        poro.velocity = Vector2(poro.velocity.x, -400.0)
        poro.set_invincible(3.0)
        _play_landing_snow()
        Audio.play_sfx("powerup")
        return
    _end_game()

func _tick_buffs(delta: float) -> void:
    if cull_time_left > 0.0:
        cull_time_left = maxf(0.0, cull_time_left - delta)
        if cull_time_left == 0.0:
            coin_multiplier = 1
    if magnet_time_left > 0.0:
        magnet_time_left = maxf(0.0, magnet_time_left - delta)
    hud.update_buffs(cull_time_left, magnet_time_left, poro.invincible_time_left)

func _setup_record_line() -> void:
    previous_best = GameState.best_height
    record_bar.offset_right = view_w
    record_label.offset_right = view_w - 10.0
    if previous_best <= 0:
        record_line.visible = false
        return
    record_line_y = START_PLAYER_Y - float(previous_best * GameState.PIXELS_PER_METER)
    record_line.global_position = Vector2(0.0, record_line_y)
    record_label.text = "РЕКОРД: %d м" % previous_best
    record_line.visible = false

func _update_record_line() -> void:
    if previous_best <= 0:
        return
    if height_m >= previous_best - 100:
        record_line.visible = true
    if not record_crossed and best_y <= record_line_y:
        record_crossed = true
        _play_confetti()

func _play_confetti() -> void:
    var colors := [
        Color(1, 0.85, 0.4), Color(0.4, 0.9, 1), Color(1, 0.45, 0.6), Color(0.6, 1, 0.6),
    ]
    for i in range(12):
        var piece := ColorRect.new()
        piece.color = colors[i % colors.size()]
        piece.size = Vector2(8.0, 8.0)
        piece.position = Vector2(
            poro.global_position.x + randf_range(-30.0, 30.0),
            poro.global_position.y + randf_range(-20.0, 20.0)
        )
        world.add_child(piece)
        var tween := create_tween()
        tween.tween_property(piece, "position", piece.position + Vector2(randf_range(-90.0, 90.0), randf_range(90.0, 190.0)), 0.7)
        tween.parallel().tween_property(piece, "rotation", randf_range(-4.0, 4.0), 0.7)
        tween.parallel().tween_property(piece, "modulate:a", 0.0, 0.7)
        tween.tween_callback(piece.queue_free)

func _apply_background() -> void:
    var texture := GameState.background_texture(GameState.selected_background)
    if texture != null:
        sky.texture = texture

func _spawn_ground() -> void:
    var ground := GROUND_SCENE.instantiate() as Platform
    ground.global_position = Vector2(view_w / 2.0, GROUND_Y)
    ground.scale.x = view_w / 720.0
    platform_layer.add_child(ground)

func _next_gap() -> float:
    var difficulty := minf(float(height_m) / 900.0, 1.0)
    return randf_range(90.0, 116.0 + difficulty * 6.0)

func _pick_platform_type() -> int:
    if spawn_count < 6:
        return 0
    var roll := randf()
    if roll < 0.12:
        return 1
    if roll < 0.22:
        return 2
    return 0

func _generate_ahead() -> void:
    var top_limit := camera.position.y - VIEW_H / 2.0 - 120.0
    while next_spawn_y > top_limit:
        last_gap = _next_gap()
        _spawn_row(next_spawn_y)
        next_spawn_y -= last_gap

func _spawn_row(y: float) -> void:
    spawn_count += 1
    var type := _pick_platform_type()
    var x := randf_range(60.0, view_w - 60.0)
    if type == 1:
        x = clampf(x, 100.0, view_w - 100.0)

    var platform := PLATFORM_SCENES[type].instantiate() as Platform
    platform.global_position = Vector2(x, y)
    platform_layer.add_child(platform)

    if spawn_count > 2 and randf() < GameState.item_spawn_chance():
        _spawn_item(Vector2(x, y - 34.0))

    _spawn_enemies(x, y, type)

    if spawn_count > 1 and randf() < GameState.coin_spawn_chance():
        var count := 1 if randf() < 0.85 else 2
        for _i in count:
            var cx := clampf(x + randf_range(-50.0, 50.0), 30.0, view_w - 30.0)
            var cy := y + last_gap * 0.5 + randf_range(-8.0, 8.0)
            _spawn_coin(Vector2(cx, cy))

func _spawn_coin(position: Vector2) -> void:
    var coin := COIN_SCENE.instantiate() as Coin
    coin.global_position = position
    coin.collected.connect(_on_coin_collected)
    coin_layer.add_child(coin)

func _spawn_item(position: Vector2, forced_type: int = -1) -> void:
    var item := ITEM_SCENE.instantiate() as Item
    if forced_type >= 0:
        item.item_type = forced_type
    else:
        var roll := randf()
        if roll < 1.0 / 3.0:
            item.item_type = Item.Type.ROCKETBELT
        elif roll < 2.0 / 3.0:
            item.item_type = Item.Type.CULL
        else:
            item.item_type = Item.Type.MAGNET
    item.global_position = position
    item.collected.connect(_on_item_collected)
    item_layer.add_child(item)

func _spawn_enemies(x: float, y: float, platform_type: int) -> void:
    if spawn_count < 8 or randf() >= 0.12:
        return
    var roll := randf()
    var enemy_type := Enemy.Type.GROMP
    if roll < 0.28:
        enemy_type = Enemy.Type.RAPTOR
    elif roll < 0.50:
        enemy_type = Enemy.Type.KRAG
    elif roll > 0.72:
        enemy_type = Enemy.Type.SNOWMAN

    # Raptor flies on its own; ground enemies never sit on a moving platform.
    if platform_type == 1 and enemy_type != Enemy.Type.RAPTOR:
        return

    var enemy := ENEMY_SCENE.instantiate() as Enemy
    enemy.enemy_type = enemy_type
    if enemy_type == Enemy.Type.RAPTOR:
        enemy.speed = 100.0
    elif enemy_type == Enemy.Type.GROMP:
        enemy.speed = 70.0
    enemy.hit_enemy.connect(_on_enemy_hit)
    enemy.defeated.connect(_on_enemy_defeated)
    enemy_layer.add_child(enemy)

    # setup() needs the enemy inside the tree to read the viewport size.
    if enemy_type == Enemy.Type.RAPTOR:
        enemy.setup(view_w / 2.0, y - randf_range(60.0, 120.0), view_w / 2.0 - 40.0)
    elif enemy_type == Enemy.Type.KRAG or enemy_type == Enemy.Type.SNOWMAN:
        var spot: float = [-42.0, 0.0, 42.0].pick_random()
        enemy.setup(clampf(x + spot, 50.0, view_w - 50.0), y - 31.0, 0.0)
    else:
        enemy.setup(x, y - 31.0, 42.0)

func _cleanup_below() -> void:
    var limit := camera.position.y + VIEW_H / 2.0 + CLEANUP_MARGIN
    _free_below(platform_layer, limit)
    _free_below(coin_layer, limit)
    _free_below(item_layer, limit)
    _free_below(enemy_layer, limit)
    _trim(platform_layer, MAX_PLATFORMS)
    _trim(coin_layer, MAX_COINS)
    _trim(item_layer, MAX_ITEMS)
    _trim(enemy_layer, MAX_ENEMIES)

func _free_below(layer: Node2D, limit: float) -> void:
    for child in layer.get_children():
        if child is Node2D and (child as Node2D).global_position.y > limit:
            child.queue_free()

func _trim(layer: Node2D, maximum: int) -> void:
    while layer.get_child_count() > maximum:
        layer.get_child(0).queue_free()
        layer.remove_child(layer.get_child(0))

func _on_poro_landed(_platform: Node) -> void:
    _play_landing_snow()

func _play_landing_snow() -> void:
    for i in range(12):
        var flake := ColorRect.new()
        flake.color = Color(1, 1, 1, 0.9)
        var size := randf_range(2.0, 6.0)
        flake.size = Vector2(size, size)
        flake.position = Vector2(
            poro.global_position.x + randf_range(-18.0, 18.0),
            poro.global_position.y + 20.0
        )
        world.add_child(flake)
        var tween := create_tween()
        tween.tween_property(flake, "position", flake.position + Vector2(randf_range(-48.0, 48.0), randf_range(-18.0, 30.0)), 0.45)
        tween.parallel().tween_property(flake, "modulate:a", 0.0, 0.35)
        tween.tween_callback(flake.queue_free)

func _on_coin_collected(_coin: Coin) -> void:
    Audio.play_sfx("coin")
    coins_this_run += coin_multiplier
    GameState.add_coins(coin_multiplier)
    hud.update_total_coins(GameState.total_coins)

func _on_item_collected(item_type: int) -> void:
    Audio.play_sfx("powerup")
    match item_type:
        Item.Type.ROCKETBELT:
            poro.launch_up(GameState.rocketbelt_height())
            poro.set_invincible(ROCKETBELT_INVINCIBLE)
        Item.Type.CULL:
            coin_multiplier = GameState.cull_multiplier()
            cull_time_left = GameState.cull_seconds()
        Item.Type.MAGNET:
            magnet_time_left = GameState.magnet_seconds()
    hud.update_buffs(cull_time_left, magnet_time_left, poro.invincible_time_left)

func _on_enemy_defeated(enemy_type: int, at: Vector2 = Vector2.ZERO) -> void:
    if enemy_type == Enemy.Type.KRAG and not GameState.can_stomp_krag():
        return
    Audio.play_sfx("coin")
    coins_this_run += 5
    GameState.add_coins(5)
    hud.update_total_coins(GameState.total_coins)
    if enemy_type == Enemy.Type.SNOWMAN:
        _spawn_gift_burst(at)

func _spawn_gift_burst(at: Vector2) -> void:
    var colors := [
        Color(0.85, 0.2, 0.25), Color(1, 0.82, 0.35),
        Color(0.2, 0.55, 0.85), Color(0.95, 0.45, 0.5),
    ]
    for i in range(7):
        var gift := ColorRect.new()
        gift.color = colors[i % colors.size()]
        var size := randf_range(5.0, 9.0)
        gift.size = Vector2(size, size)
        gift.position = at + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
        gift.rotation = randf_range(-0.6, 0.6)
        world.add_child(gift)
        var tween := create_tween()
        tween.tween_property(gift, "position",
            gift.position + Vector2(randf_range(-55.0, 55.0), randf_range(20.0, 70.0)), 0.55)
        tween.parallel().tween_property(gift, "rotation", randf_range(-5.0, 5.0), 0.55)
        tween.parallel().tween_property(gift, "modulate:a", 0.0, 0.55)
        tween.tween_callback(gift.queue_free)

func _on_enemy_hit() -> void:
    if game_ended or poro.invincible_time_left > 0.0:
        return
    Audio.play_sfx("death")
    poro.die()
    _end_game(1.2)

func _end_game(delay: float = 0.0) -> void:
    if game_ended:
        return
    game_ended = true
    if poro != null:
        poro.control_enabled = false
    var new_record := height_m > GameState.best_height
    GameState.report_height(height_m)
    hud.update_best(GameState.best_height)
    var stats := {
        "height": height_m,
        "coins": coins_this_run,
        "best": GameState.best_height,
        "new_record": new_record,
    }
    # Wait for Poro's death fall so the overlay does not cover it.
    if delay > 0.0:
        get_tree().create_timer(delay).timeout.connect(func() -> void: game_over.emit(stats))
    else:
        game_over.emit(stats)
