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
var last_game_stats: Dictionary = {}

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

    # Cull grants a timed coin bonus according to its upgrade level.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.coin_layer)
    _clear_layer(game.item_layer)
    var coins_before_item := GameState.total_coins
    var run_before_item := game.coins_this_run
    var expected_cull: float = GameState.cull_seconds()
    var expected_cull_mult: int = GameState.cull_multiplier()
    game._spawn_item(game.poro.global_position, Item.Type.CULL)
    await _frames(2)
    _check(game.coin_multiplier == expected_cull_mult and game.cull_time_left > expected_cull - 0.5 and game.cull_time_left <= expected_cull, "cull uses upgraded duration and multiplier")
    game._spawn_coin(game.poro.global_position)
    await _frames(2)
    _check(GameState.total_coins == coins_before_item + expected_cull_mult, "coin pays the cull multiplier")
    _check(game.coins_this_run == run_before_item + expected_cull_mult, "run counter shows multiplied coins too")

    # Magnet pulls coins while its effect lasts.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.item_layer)
    _clear_layer(game.coin_layer)
    game._spawn_item(game.poro.global_position, Item.Type.MAGNET)
    await _frames(2)
    _check(game.magnet_time_left > 0.0, "magnet item activates a timer")
    game.poro.set_physics_process(false)
    game._spawn_coin(game.poro.global_position + Vector2(120.0, 0.0))
    var magnet_coin := game.coin_layer.get_child(0) as Coin
    for _i in range(25):
        game._pull_coins(0.05)
    _check(magnet_coin.global_position.distance_to(game.poro.global_position) < 60.0, "magnet pulls nearby coins in")

    # Upgrades: costs, effects and purchases.
    var saved_levels: Dictionary = GameState.upgrades.duplicate()
    var saved_upg_coins := GameState.total_coins
    GameState.total_coins = 100000
    GameState.upgrades["jump"] = 0
    _check(GameState.upgrade_cost("jump") == 100, "jump upgrade costs 100 at level 0")
    GameState.upgrades["jump"] = 2
    _check(GameState.upgrade_cost("jump") == 300 and is_equal_approx(GameState.jump_multiplier(), 1.06), "jump upgrade scales cost and height")
    GameState.upgrades["coin_spawn"] = 2
    _check(is_equal_approx(GameState.coin_spawn_chance(), 0.31), "coin spawn upgrade raises chance")
    GameState.upgrades["item_spawn"] = 2
    _check(is_equal_approx(GameState.item_spawn_chance(), 0.04), "item spawn upgrade raises chance")
    GameState.upgrades["coin_multiplier"] = 2
    _check(is_equal_approx(GameState.passive_multiplier(), 1.2), "passive multiplier upgrade works")
    GameState.upgrades["rocketbelt"] = 10
    _check(is_equal_approx(GameState.rocketbelt_height(), 2100.0), "rocketbelt is 600 + 150 per level")
    GameState.upgrades["magnet"] = 10
    _check(is_equal_approx(GameState.magnet_seconds(), 55.0), "magnet lasts 5 + 5 per level")
    GameState.upgrades["krag_stomp"] = 1
    _check(GameState.can_stomp_krag(), "krag stomp upgrade unlocks the kill")
    GameState.upgrades["extra_life"] = 1
    _check(GameState.has_extra_life(), "extra life upgrade can be bought")
    _check(GameState.upgrade_cost("krag_stomp") == 1000 and GameState.upgrade_cost("extra_life") == 1500, "one-off upgrades cost 1000 and 1500")
    GameState.total_coins = 1000
    GameState.upgrades["jump"] = 0
    var bought_upg := GameState.buy_upgrade("jump")
    _check(bought_upg and GameState.upgrade_level("jump") == 1 and GameState.total_coins == 900, "buying an upgrade spends coins")
    GameState.upgrades = saved_levels
    GameState.total_coins = saved_upg_coins
    GameState.save_progress()

    # Skins shop: prices, purchase and selection.
    var saved_skin := GameState.selected_skin
    var saved_owned: Dictionary = GameState.owned_skins.duplicate()
    var saved_skin_coins := GameState.total_coins
    GameState.total_coins = 1000
    _check(GameState.skin_cost("pink") == 350 and GameState.skin_cost("glases") == 300 and GameState.skin_cost("green") == 250, "skin prices")
    _check(GameState.skin_cost("santa") == 200 and GameState.skin_texture("santa") != null, "santa skin costs 200 and loads")
    for new_skin in ["dedmoroz", "elka", "oleni", "sanki", "sneguracka"]:
        _check(GameState.skin_cost(new_skin) == 200 and GameState.skin_texture(new_skin) != null, "new skin %s costs 200 and loads" % new_skin)
    for new_skin in ["dedmoroz", "elka", "oleni", "sanki", "sneguracka"]:
        _check(is_equal_approx(Poro.SKIN_SCALES[new_skin], 0.65), "%s skin scale is 0.65" % new_skin)
    _check(GameState.skin_texture("pink") != null, "skin textures load")
    GameState.owned_skins["pink"] = true
    _check(GameState.select_skin("default") and GameState.selected_skin == "default", "owned skins can be re-equipped")
    _check(GameState.select_skin("pink"), "pink skin can be equipped")
    var skin_poro := (preload("res://scenes/player/Poro.tscn") as PackedScene).instantiate() as Poro
    add_child(skin_poro)
    _check(skin_poro.get_node("Visual/Sprite2D").texture == GameState.skin_texture("pink"), "Poro uses the selected skin")
    remove_child(skin_poro)
    skin_poro.free()
    GameState.owned_skins = saved_owned
    GameState.selected_skin = saved_skin
    GameState.total_coins = saved_skin_coins
    GameState.save_progress()

    # Home feeding: buy food, eat it, Poro grows every 5 units.
    var saved_food_coins := GameState.total_coins
    var saved_inventory: Dictionary = GameState.food_inventory.duplicate()
    var saved_fed := GameState.fed_units
    GameState.total_coins = 1000
    GameState.food_inventory["cake"] = 0
    _check(GameState.food_cost("cookie") == 100 and GameState.food_cost("burger") == 300 and GameState.food_cost("cake") == 500, "food prices")
    _check(GameState.food_units("cookie") == 1 and GameState.food_units("burger") == 3 and GameState.food_units("cake") == 5, "food units")
    _check(GameState.buy_food("cake") and GameState.total_coins == 500 and GameState.food_inventory["cake"] == 1, "buying food adds to inventory")
    _check(GameState.consume_food("cake") and GameState.fed_units == saved_fed + 5, "eating food adds units")
    _check(GameState.poro_feed_scale() > 1.0, "five food units grow Poro")
    GameState.total_coins = saved_food_coins
    GameState.food_inventory = saved_inventory
    GameState.fed_units = saved_fed
    GameState.save_progress()

    # Gacha reveal overlay appears and closes.
    var reveal_menu := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(reveal_menu)
    await _frames(2)
    var reveal_main := reveal_menu.get_node("UILayer/MainMenu") as MainMenu
    reveal_main._show_reveal({"category": "skin", "name": "PoroSanta", "duplicate": false, "crystal": false})
    await _frames(2)
    _check(reveal_main.reveal_layer != null, "spin reveal overlay opens")
    reveal_main._close_reveal()
    _check(reveal_main.reveal_layer == null, "spin reveal overlay closes")
    _check(reveal_main.get_node("Content/UpgradeButton") == null, "upgrade button is gone from the main menu")
    reveal_main._open_shop()
    await _frames(2)
    _check(reveal_main.spin_icon != null, "shop keeps the gacha spin")
    _check(reveal_main.shop_content.get_child_count() > 2, "shop shows the gacha and cosmetic cards")
    reveal_main._close_shop()
    reveal_main._open_home()
    await _frames(2)
    _check(reveal_main.home_screen != null and reveal_main.home_screen.get_node("Poro").texture != null, "home screen opens with Poro")
    var home_bg := reveal_main.home_screen.get_node("Background") as TextureRect
    _check(String(home_bg.texture.resource_path).ends_with("home_winter.svg") and home_bg.z_index < 0, "home uses the winter background behind everything")
    var saved_home_food: Dictionary = GameState.food_inventory.duplicate()
    var saved_home_fed := GameState.fed_units
    var home_poro := reveal_main.home_screen.poro_sprite
    var home_scale := home_poro.scale.x
    GameState.food_inventory["cake"] = int(GameState.food_inventory.get("cake", 0)) + 1
    _check(reveal_main.home_screen._feed("cake") and home_poro.scale.x > home_scale, "feeding in the home grows Poro")
    reveal_main._close_home()
    _check(reveal_main.home_screen == null, "home screen closes")
    GameState.food_inventory = saved_home_food
    GameState.fed_units = saved_home_fed
    GameState.save_progress()
    remove_child(reveal_menu)
    reveal_menu.free()

    # Play button starts the game.
    var menu_main := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(menu_main)
    await _frames(2)
    var play_button := menu_main.get_node("UILayer/MainMenu/Content/PlayButton") as Button
    _check(menu_main.get_node("UILayer/MainMenu/Content/ExitButton") != null, "exit button exists")
    var menu := menu_main.get_node("UILayer/MainMenu") as MainMenu
    menu._open_shop()
    await _frames(3)
    var shop_scroll := menu.get_node("Shop/Scroll") as ScrollContainer
    var shop_content := menu.get_node("Shop/Scroll/Content") as Control
    _check(shop_content.get_combined_minimum_size().x <= shop_scroll.size.x, "shop cards fit the scroll area")
    menu._close_shop()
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
    _clear_layer(game.coin_layer)
    var stomp_enemy := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(stomp_enemy)
    stomp_enemy.enemy_type = Enemy.Type.GROMP
    stomp_enemy.hit_enemy.connect(game._on_enemy_hit)
    stomp_enemy.defeated.connect(game._on_enemy_defeated)
    stomp_enemy.setup(view_width / 2.0, 600.0, 0.0)
    var run_before_stomp := game.coins_this_run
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
    _check(stomp_enemy.get_node("HeadHitbox/CollisionShape2D").shape.radius >= 30.0, "Gromp has a large head hitbox")
    _check(absf(poro.velocity.y) >= Poro.JUMP_SPEED * 1.3, "enemy bounce is 1.5x higher")
    _check(not is_instance_valid(stomp_enemy) or stomp_enemy.dying, "enemy plays death animation")
    _check(game.coins_this_run == run_before_stomp + 5, "killing Gromp awards 5 coins")

    # Krag kills on any contact, stomping included (without the stomp upgrade).
    var saved_krag_basic := GameState.upgrade_level("krag_stomp")
    GameState.upgrades["krag_stomp"] = 0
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
    GameState.upgrades["krag_stomp"] = saved_krag_basic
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
    _check(gromp.get_node("Sprite2D").scale.x > 0.0, "gromp faces left when walking left")
    remove_child(gromp)
    gromp.free()

    # New-record flag reaches the game-over overlay.
    game = _new_game()
    await _frames(2)
    var saved_best_record := GameState.best_height
    GameState.best_height = 0
    game.height_m = 123
    last_game_stats = {}
    game.game_over.connect(_capture_stats)
    game._end_game()
    _check(bool(last_game_stats.get("new_record", false)), "new record is reported to game over")
    GameState.best_height = saved_best_record

    # Past-record line appears and confetti fires when it is crossed.
    var saved_best_line := GameState.best_height
    GameState.best_height = 10
    game = _new_game()
    await _frames(2)
    _check(game.previous_best == 10, "previous record is remembered")
    game.height_m = 5
    await _frames(2)
    _check(game.record_line.visible, "record line is shown while approaching")
    game.poro.global_position.y = game.record_line_y - 30.0
    await _frames(3)
    _check(game.record_crossed, "crossing the record triggers confetti")
    GameState.best_height = saved_best_line

    # Cosmetics are obtained through the gacha and crystals, not direct coin purchases.
    _check(GameState.background_texture("arena") != null and GameState.background_texture("ice") != null and GameState.background_texture("cozy") != null, "background textures load")
    _check(GameState.music_cost("xmas") == 250 and GameState.effect_cost("fire") == 300, "cosmetic catalog keeps its prices")
    var saved_gacha_coins := GameState.total_coins
    var saved_crystals := GameState.crystals
    var saved_spins := GameState.spin_count
    var saved_dups := GameState.duplicate_progress
    var saved_owned_skins: Dictionary = GameState.owned_skins.duplicate()
    GameState.total_coins = 1000
    _check(GameState.SPIN_COST == 200, "one spin costs 200")
    var first_spin := GameState.spin()
    _check(bool(first_spin.get("ok", false)) and GameState.total_coins == 800 and GameState.spin_count == saved_spins + 1, "spin spends coins and advances the counter")
    GameState.spin_count = 9
    var tenth_spin := GameState.spin()
    _check(bool(tenth_spin.get("crystal", false)), "every 10th spin grants a crystal")
    GameState.owned_skins["pink"] = false
    GameState.crystals = 1
    _check(GameState.buy_with_crystal("skin", "pink") and GameState.is_skin_owned("pink"), "crystal buys any cosmetic")
    _check(not GameState.buy_with_crystal("skin", "pink"), "owned cosmetic cannot be bought twice with a crystal")
    GameState.owned_skins = saved_owned_skins
    GameState.total_coins = saved_gacha_coins
    GameState.crystals = saved_crystals
    GameState.spin_count = saved_spins
    GameState.duplicate_progress = saved_dups
    GameState.save_progress()

    # Music selection and trail effects still work after the shop rework.
    var saved_music := GameState.selected_music
    GameState.owned_music["xmas"] = true
    _check(GameState.select_music("xmas") and GameState.music_track("menu") == "random_xmas", "xmas music can be selected")
    Audio.play_music("random_xmas")
    _check(Audio._current_track == "random_xmas" and Audio._music.stream != null, "xmas playlist actually starts playback")
    var full_track := load(Audio.MUSIC["xmas_0"]) as AudioStream
    _check(full_track != null and full_track.get_length() > 100.0, "xmas tracks are full length")
    _check(GameState.select_music("classic") and GameState.music_track("menu") == "menu", "classic music can be selected again")
    GameState.selected_music = saved_music

    var saved_effect := GameState.selected_effect
    GameState.owned_effects["fire"] = true
    _check(GameState.select_effect("fire") and GameState.selected_effect == "fire", "flight effect can be selected")
    _check(GameState.select_effect("default") and GameState.selected_effect == "default", "classic no-effect can be selected")
    GameState.selected_effect = "xmas"
    game = _new_game()
    await _frames(2)
    game.poro._spawn_flight_piece()
    game.poro._spawn_flight_piece()
    _check(game.trail_layer.get_child_count() >= 3, "flight trail spawns particles and a line")
    GameState.selected_effect = "fire"
    game = _new_game()
    await _frames(2)
    game.poro._spawn_flight_piece()
    var fire_piece := game.trail_layer.get_child(0) as ColorRect
    var sprite_node := game.poro.get_node("Visual/Sprite2D") as Sprite2D
    var bottom_y: float = game.poro.global_position.y + sprite_node.position.y + sprite_node.texture.get_height() * sprite_node.scale.y / 2.0
    _check(absf(fire_piece.position.y - bottom_y) < 12.0, "fire trail spawns at the sprite bottom")
    GameState.selected_effect = saved_effect
    GameState.save_progress()

    # Snowmen are stompable and reward coins; side contact is lethal.
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    _clear_layer(game.coin_layer)
    var snowman := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(snowman)
    snowman.enemy_type = Enemy.Type.SNOWMAN
    snowman.hit_enemy.connect(game._on_enemy_hit)
    snowman.defeated.connect(game._on_enemy_defeated)
    snowman.setup(view_width / 2.0, 600.0, 0.0)
    var snow_run_before := game.coins_this_run
    var world_before_stomp := game.world.get_child_count()
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0, 540.0)
    poro.velocity = Vector2(0.0, 600.0)
    var snow_bounced := false
    for _i in range(20):
        await get_tree().physics_frame
        if poro.velocity.y < -100.0:
            snow_bounced = true
            break
    _check(snow_bounced, "stomping a snowman bounces Poro")
    _check(game.coins_this_run == snow_run_before + 5, "killing a snowman awards 5 coins")
    _check(not is_instance_valid(snowman) or snowman.dying, "snowman dies on stomp")
    _check(game.world.get_child_count() > world_before_stomp, "gifts burst out of the snowman")

    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    var side_snowman := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(side_snowman)
    side_snowman.enemy_type = Enemy.Type.SNOWMAN
    side_snowman.hit_enemy.connect(game._on_enemy_hit)
    side_snowman.setup(view_width / 2.0, 600.0, 0.0)
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0 + 35.0, 600.0)
    poro.velocity = Vector2(0.0, 100.0)
    await _frames(3)
    _check(not game.game_ended, "snowman never kills on side contact")

    # Extra life rescues Poro once per run.
    var saved_life_upg := GameState.upgrade_level("extra_life")
    var saved_krag_upg := GameState.upgrade_level("krag_stomp")
    GameState.upgrades["extra_life"] = 1
    game = _new_game()
    await _frames(2)
    game.poro.global_position.y = game.camera.position.y + 1000.0
    await _frames(3)
    _check(not game.game_ended and game.life_used and game.poro.invincible_time_left > 0.0, "extra life rescues from a fall")
    GameState.upgrades["extra_life"] = saved_life_upg

    # Upgraded Krag can be stomped instead of killing Poro.
    GameState.upgrades["krag_stomp"] = 1
    game = _new_game()
    await _frames(2)
    _clear_layer(game.platform_layer)
    _clear_layer(game.enemy_layer)
    var krag_target := ENEMY_SCENE.instantiate() as Enemy
    game.enemy_layer.add_child(krag_target)
    krag_target.enemy_type = Enemy.Type.KRAG
    krag_target.hit_enemy.connect(game._on_enemy_hit)
    krag_target.defeated.connect(game._on_enemy_defeated)
    krag_target.setup(view_width / 2.0, 600.0, 0.0)
    poro = game.poro
    poro.global_position = Vector2(view_width / 2.0, 540.0)
    poro.velocity = Vector2(0.0, 600.0)
    await _frames(20)
    _check(not game.game_ended and (not is_instance_valid(krag_target) or krag_target.dying), "upgraded Krag dies on head stomp")
    GameState.upgrades["krag_stomp"] = saved_krag_upg

    # HUD shows only the shared coin counter.
    var hud_probe := (preload("res://scenes/ui/HUD.tscn") as PackedScene).instantiate() as HUD
    add_child(hud_probe)
    _check(hud_probe.get_node("TopBar").has_node("CoinsLabel") == false, "session coin label removed")
    hud_probe.update_total_coins(123)
    _check(hud_probe.get_node("TopBar/TotalLabel").text == "Монеты: 123", "shared coins shown as Монеты")
    remove_child(hud_probe)
    hud_probe.free()

    # Seasonal details: enemy hats, varied jump SFX, falling snow.
    var hat_probe := ENEMY_SCENE.instantiate() as Enemy
    _check(hat_probe.get_node("Hat").texture != null, "enemies wear santa hats")
    hat_probe.free()
    _check(Audio.SFX.has("jump_1") and Audio.SFX.has("jump_2") and Audio.SFX.has("jump_3"), "multiple jump sounds exist")
    game = _new_game()
    await _frames(2)
    _check(game.snow_layer.get_child_count() > 10, "snow falls during gameplay")

    # Temporary cheat menu grants coins.
    var cheat_main := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(cheat_main)
    await _frames(2)
    var cheat_menu_main := cheat_main.get_node("UILayer/MainMenu") as MainMenu
    var cheat_coins_before := GameState.total_coins
    cheat_menu_main._toggle_cheat()
    await _frames(2)
    _check(cheat_menu_main.cheat_menu != null, "F1 cheat menu opens")
    cheat_menu_main.cheat_menu.get_node("Panel/Add1000").pressed.emit()
    await _frames(2)
    _check(GameState.total_coins == cheat_coins_before + 1000, "cheat menu grants coins")
    cheat_menu_main._close_cheat()
    remove_child(cheat_main)
    cheat_main.free()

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
    var gift_probe := (preload("res://scenes/coin/Coin.tscn") as PackedScene).instantiate() as Coin
    _check(String(gift_probe.get_node("Sprite2D").texture.resource_path).ends_with("gift.svg"), "gift sprite replaces the coin")
    gift_probe.free()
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

    # Progress reset wipes coins, record, upgrades and purchases.
    var keep := {
        "best": GameState.best_height,
        "coins": GameState.total_coins,
        "upgrades": GameState.upgrades.duplicate(),
        "skins": GameState.owned_skins.duplicate(),
        "skin": GameState.selected_skin,
        "backgrounds": GameState.owned_backgrounds.duplicate(),
        "background": GameState.selected_background,
    }
    GameState.total_coins = 777
    GameState.best_height = 55
    GameState.upgrades["jump"] = 4
    GameState.owned_skins["pink"] = true
    GameState.selected_skin = "pink"
    GameState.owned_backgrounds["arena"] = true
    GameState.selected_background = "arena"
    GameState.reset_progress()
    _check(GameState.total_coins == 0 and GameState.best_height == 0, "reset clears coins and record")
    _check(GameState.upgrade_level("jump") == 0 and GameState.crystals == 0, "reset clears upgrades and crystals")
    _check(not GameState.is_skin_owned("pink") and GameState.selected_skin == "default", "reset clears skins")
    _check(not GameState.is_background_owned("arena") and GameState.selected_background == "default", "reset clears backgrounds")
    GameState.best_height = keep.best
    GameState.total_coins = keep.coins
    GameState.upgrades = keep.upgrades
    GameState.owned_skins = keep.skins
    GameState.selected_skin = keep.skin
    GameState.owned_backgrounds = keep.backgrounds
    GameState.selected_background = keep.background
    GameState.save_progress()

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

func _capture_stats(stats: Dictionary) -> void:
    last_game_stats = stats

func _check(condition: bool, name: String) -> void:
    checks += 1
    if not condition:
        failures.append(name)
