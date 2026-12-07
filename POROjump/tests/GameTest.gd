extends Node2D

## Headless smoke tests for the core mechanics.

const GAME_SCENE := preload("res://scenes/game/Game.tscn")
const NORMAL_SCENE := preload("res://scenes/platform/NormalPlatform.tscn")
const MOVING_SCENE := preload("res://scenes/platform/MovingPlatform.tscn")
const BREAKABLE_SCENE := preload("res://scenes/platform/BreakablePlatform.tscn")
const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")

var game: Game = null
var checks: int = 0
var failures: Array[String] = []
var over_emitted: bool = false

func _ready() -> void:
    call_deferred("_run")

func _run() -> void:
    var saved_best_height := GameState.best_height
    var saved_total_coins := GameState.total_coins
    game = _new_game()
    await _frames(2)
    _check(game != null and game.poro != null, "game and poro instantiated")
    _check(game.platform_layer.get_child_count() > 0, "platforms generated at start")

    # Music resources load and start.
    Audio.play_music("menu")
    _check(Audio._music.playing and Audio._music.stream != null, "music loads and starts")

    # Automatic jump after landing on top.
    var poro := game.poro
    poro.global_position = Vector2(360.0, 980.0)
    poro.velocity = Vector2.ZERO
    var jumped := false
    for _i in range(60):
        await get_tree().physics_frame
        if poro.velocity.y < -100.0:
            jumped = true
            break
    _check(jumped, "auto jump when landing on a platform")

    # A side collision must not trigger a jump.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.item_layer)
    var side_platform := NORMAL_SCENE.instantiate() as Platform
    game.platform_layer.add_child(side_platform)
    side_platform.global_position = Vector2(200.0, 600.0)
    poro = game.poro
    poro.global_position = Vector2(200.0 + 56.0 + 23.0 + 4.0, 600.0)
    poro.velocity = Vector2(-300.0, 100.0)
    var side_jump := false
    for _i in range(10):
        await get_tree().physics_frame
        if poro.velocity.y < -100.0:
            side_jump = true
    _check(not side_jump, "side collision does not trigger a jump")

    # Platforms are one-way: Poro passes through them from below.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.item_layer)
    var pass_platform := NORMAL_SCENE.instantiate() as Platform
    game.platform_layer.add_child(pass_platform)
    pass_platform.global_position = Vector2(360.0, 600.0)
    poro = game.poro
    poro.global_position = Vector2(360.0, 680.0)
    poro.velocity = Vector2(0.0, -900.0)
    var passed := false
    for _i in range(20):
        await get_tree().physics_frame
        if poro.global_position.y < 560.0:
            passed = true
            break
    _check(passed, "Poro passes through a platform from below")

    # A jump reaches the next row with a comfortable margin.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.item_layer)
    var jump_platform := NORMAL_SCENE.instantiate() as Platform
    game.platform_layer.add_child(jump_platform)
    jump_platform.global_position = Vector2(360.0, 600.0)
    poro = game.poro
    poro.global_position = Vector2(360.0, 540.0)
    poro.velocity = Vector2(0.0, 300.0)
    var launch_y := 0.0
    var apex_y := 10000.0
    for _i in range(80):
        await get_tree().physics_frame
        if launch_y <= 0.0 and poro.velocity.y < -100.0:
            launch_y = poro.global_position.y
        if launch_y > 0.0:
            apex_y = minf(apex_y, poro.global_position.y)
    _check(launch_y > 0.0 and launch_y - apex_y >= 170.0, "jump is high enough")

    # Screen wrapping.
    game = _new_game()
    await _frames(2)
    var view_width := get_viewport_rect().size.x
    game.poro.global_position = Vector2(-50.0, 700.0)
    await _frames(2)
    _check(game.poro.global_position.x > view_width - 50.0, "wrap from left edge to right")
    game.poro.global_position = Vector2(view_width + 50.0, 700.0)
    await _frames(2)
    _check(game.poro.global_position.x < 20.0, "wrap from right edge to left")

    # Rocketbelt is weak by default but grants 3 seconds of invincibility.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.item_layer)
    game.poro.global_position = Vector2(view_width / 2.0, 800.0)
    game.poro.velocity = Vector2.ZERO
    game._spawn_item(game.poro.global_position, Item.Type.ROCKETBELT)
    await _frames(2)
    _check(game.poro.velocity.y < -600.0, "rocketbelt launches Poro up")
    _check(game.poro.invincible_time_left > 2.5, "rocketbelt grants 3 seconds of invincibility")
    game._on_enemy_hit()
    await _frames(2)
    _check(not game.game_ended, "invincibility blocks enemy damage")

    # Cull doubles collected coins and lasts 40 seconds.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.coin_layer)
    _clear_layer(game.item_layer)
    var coins_before_item := GameState.total_coins
    game._spawn_item(game.poro.global_position, Item.Type.CULL)
    await _frames(2)
    _check(game.coin_multiplier == 2 and game.cull_time_left > 35.0, "cull doubles coins for 40 seconds")
    game._spawn_coin(game.poro.global_position)
    await _frames(2)
    _check(GameState.total_coins == coins_before_item + 2, "doubled coin value applied")

    # Boots doubles jump height for 5 seconds at level 0.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.item_layer)
    game._spawn_item(game.poro.global_position, Item.Type.BOOTS)
    await _frames(2)
    _check(game.poro.jump_multiplier == 2.0 and game.boots_time_left > 4.5 and game.boots_time_left <= 5.0, "boots double jump height for 5 seconds")

    # Shop upgrades: costs, effects and purchase.
    var saved_boots := GameState.upgrade_level("boots")
    var saved_rocket := GameState.upgrade_level("rocketbelt")
    var saved_coins := GameState.total_coins
    GameState.upgrades["boots"] = 0
    GameState.upgrades["rocketbelt"] = 0
    _check(GameState.upgrade_cost("boots") == 50, "first upgrade costs 50")
    GameState.upgrades["boots"] = 2
    _check(GameState.upgrade_cost("boots") == 150, "each level adds 50 to the cost")
    _check(GameState.boots_seconds() == 7.0, "each boots level adds 1 second")
    GameState.upgrades["rocketbelt"] = 10
    _check(is_equal_approx(GameState.rocketbelt_height(), 2042.0), "each rocketbelt level adds 7% height")
    GameState.total_coins = 1000
    GameState.upgrades["boots"] = 0
    var bought := GameState.buy_upgrade("boots")
    _check(bought and GameState.upgrade_level("boots") == 1 and GameState.total_coins == 950, "buying an upgrade spends coins")
    GameState.upgrades["boots"] = saved_boots
    GameState.upgrades["rocketbelt"] = saved_rocket
    GameState.total_coins = saved_coins
    GameState.save_progress()

    # Play button starts the game.
    var menu_main := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(menu_main)
    await _frames(2)
    var play_button := menu_main.get_node("UILayer/MainMenu/Content/PlayButton") as Button
    play_button.pressed.emit()
    await _frames(2)
    _check(menu_main.current_game != null, "play button starts the game")
    var first_game: Game = menu_main.current_game
    menu_main.start_game()
    _check(menu_main.current_game == first_game, "duplicate start is ignored")
    remove_child(menu_main)
    menu_main.free()

    # Stomping an enemy kills it with a death tween and bounces Poro.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    var stomp_enemy := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(stomp_enemy)
    stomp_enemy.enemy_type = Enemy.Type.GROMP
    stomp_enemy.hit_enemy.connect(game._on_enemy_hit)
    stomp_enemy.setup(view_width / 2.0, 600.0, 0.0)
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0, 540.0)
    poro.velocity = Vector2(0.0, 500.0)
    var enemy_bounced := false
    for _i in range(15):
        await get_tree().physics_frame
        if poro.velocity.y < -100.0:
            enemy_bounced = true
            break
    _check(enemy_bounced and not game.game_ended, "stomping an enemy bounces Poro")
    _check(is_instance_valid(stomp_enemy) and stomp_enemy.dying, "enemy plays death animation")

    # Krag kills on any contact, stomping included.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    var krag_enemy := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(krag_enemy)
    krag_enemy.enemy_type = Enemy.Type.KRAG
    krag_enemy.hit_enemy.connect(game._on_enemy_hit)
    krag_enemy.setup(view_width / 2.0, 600.0, 0.0)
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0, 540.0)
    poro.velocity = Vector2(0.0, 500.0)
    await _frames(8)
    _check(poro.dead and game.game_ended, "krag kills Poro even from above")

    # Side contact is lethal: Poro dies like Mario and the overlay waits for the fall.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    var side_enemy := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(side_enemy)
    side_enemy.enemy_type = Enemy.Type.KRAG
    side_enemy.hit_enemy.connect(game._on_enemy_hit)
    side_enemy.setup(view_width / 2.0, 600.0, 0.0)
    over_emitted = false
    game.game_over.connect(func(_stats: Dictionary) -> void: over_emitted = true)
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0 + 35.0, 600.0)
    poro.velocity = Vector2(0.0, 200.0)
    await _frames(3)
    _check(game.game_ended, "side contact with an enemy ends the game")
    _check(poro.dead and poro.velocity.y < 0.0, "death animation launches Poro up")
    _check(poro.collision_mask == 0, "Poro falls through platforms after death")
    _check(not over_emitted, "game over waits for the death animation")
    await _frames(80)
    _check(over_emitted, "game over appears after the death animation")

    # Movement styles.
    var raptor := ENEMY_SCENE.instantiate() as Enemy
    add_child(raptor)
    raptor.enemy_type = Enemy.Type.RAPTOR
    raptor.setup(240.0, 400.0, 200.0)
    var raptor_min := raptor.global_position.x
    var raptor_max := raptor.global_position.x
    for _i in range(120):
        await get_tree().physics_frame
        raptor_min = minf(raptor_min, raptor.global_position.x)
        raptor_max = maxf(raptor_max, raptor.global_position.x)
    _check(raptor_max - raptor_min > 100.0, "raptor patrols the field")
    raptor.direction = -1.0
    await _frames(2)
    _check(raptor.get_node("Sprite2D").scale.x < 0.0, "raptor faces its flight direction")
    remove_child(raptor)
    raptor.free()

    var krag := ENEMY_SCENE.instantiate() as Enemy
    add_child(krag)
    krag.enemy_type = Enemy.Type.KRAG
    krag.setup(240.0, 400.0, 0.0)
    var krag_x := krag.global_position.x
    await _frames(40)
    _check(absf(krag.global_position.x - krag_x) < 0.1, "krag stands still")
    remove_child(krag)
    krag.free()

    var gromp := ENEMY_SCENE.instantiate() as Enemy
    add_child(gromp)
    gromp.enemy_type = Enemy.Type.GROMP
    gromp.setup(240.0, 400.0, 42.0)
    var gromp_min := gromp.global_position.x
    var gromp_max := gromp.global_position.x
    for _i in range(120):
        await get_tree().physics_frame
        gromp_min = minf(gromp_min, gromp.global_position.x)
        gromp_max = maxf(gromp_max, gromp.global_position.x)
    _check(gromp_max - gromp_min > 30.0 and gromp_max - gromp_min < 100.0, "gromp walks corner to corner")
    gromp.direction = -1.0
    await _frames(2)
    _check(gromp.get_node("Sprite2D").scale.x < 0.0, "gromp faces left when walking left")
    remove_child(gromp)
    gromp.free()

    # Esc toggles pause through the Main controller.
    var main := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(main)
    await _frames(2)
    main.start_game()
    await _frames(2)
    main._toggle_pause()
    await _frames(2)
    _check(get_tree().paused and main.pause_overlay != null, "Esc pauses the game")
    var frozen_y: float = main.current_game.poro.global_position.y
    await _frames(4)
    _check(main.current_game.poro.global_position.y == frozen_y, "game logic freezes while paused")
    main._toggle_pause()
    await _frames(2)
    _check(not get_tree().paused and main.pause_overlay == null, "Esc resumes the game")
    remove_child(main)
    main.free()

    # Coin pickup and persistence.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.coin_layer)
    var run_coins_before := game.coins_this_run
    var coins_before := GameState.total_coins
    game._spawn_coin(game.poro.global_position)
    await _frames(2)
    _check(game.coins_this_run == run_coins_before + 1, "coin collected on touch")
    _check(GameState.total_coins == coins_before + 1, "total coins saved between runs")

    # Camera never descends, falling out ends the game.
    game = _new_game()
    await _frames(2)
    var camera_y := game.camera.position.y
    game.poro.global_position = Vector2(360.0, camera_y + 1000.0)
    await _frames(3)
    _check(game.camera.position.y <= camera_y + 0.01, "camera never moves down")
    _check(game.game_ended, "game over when Poro falls below the camera")

    # Generation above camera and cleanup of old rows.
    game = _new_game()
    await _frames(2)
    game.camera.position.y -= 1600.0
    await _frames(3)
    var above := 0
    for child in game.platform_layer.get_children():
        if (child as Node2D).global_position.y < game.camera.position.y - 640.0:
            above += 1
    _check(above > 0, "new platforms generated above the camera")
    _check(game.platform_layer.get_child_count() <= 43, "old platforms are removed")

    # Platform type behaviour.
    var normal_check := NORMAL_SCENE.instantiate() as Platform
    var moving_check := MOVING_SCENE.instantiate() as Platform
    var breakable_check := BREAKABLE_SCENE.instantiate() as Platform
    _check(normal_check.platform_type == Platform.Type.NORMAL, "normal platform type")
    _check(moving_check.platform_type == Platform.Type.MOVING, "moving platform type")
    _check(breakable_check.platform_type == Platform.Type.BREAKABLE, "breakable platform type")
    normal_check.free()
    moving_check.free()
    breakable_check.free()

    var moving := MOVING_SCENE.instantiate() as Platform
    add_child(moving)
    moving.global_position = Vector2(360.0, 400.0)
    var moving_x := moving.global_position.x
    var min_x := moving_x
    var max_x := moving_x
    for _i in range(180):
        await get_tree().physics_frame
        min_x = minf(min_x, moving.global_position.x)
        max_x = maxf(max_x, moving.global_position.x)
    _check(max_x - min_x > 100.0, "moving platform keeps patrolling without stopping")

    var breakable := BREAKABLE_SCENE.instantiate() as Platform
    add_child(breakable)
    breakable.global_position = Vector2(360.0, 300.0)
    breakable.on_landed(null)
    await _frames(22)
    _check(not is_instance_valid(breakable) or breakable.is_queued_for_deletion(), "breakable platform disappears after landing")

    for failure in failures:
        push_error("[GameTest] FAIL: " + failure)
    print("[GameTest] %d checks, %d failures" % [checks, failures.size()])

    remove_child(moving)
    moving.free()
    remove_child(game)
    game.free()
    GameState.best_height = saved_best_height
    GameState.total_coins = saved_total_coins
    GameState.save_progress()
    Audio.stop_music()
    await _frames(3)
    get_tree().quit(1 if failures.size() > 0 else 0)

func _new_game() -> Game:
    if game != null:
        remove_child(game)
        game.free()
    var next := GAME_SCENE.instantiate() as Game
    add_child(next)
    return next

func _clear_layer(layer: Node2D) -> void:
    for child in layer.get_children():
        layer.remove_child(child)
        child.queue_free()

func _frames(count: int) -> void:
    for _i in count:
        await get_tree().physics_frame

func _check(condition: bool, name: String) -> void:
    checks += 1
    if not condition:
        failures.append(name)
