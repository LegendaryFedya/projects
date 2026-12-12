extends CharacterBody2D
class_name Poro

## Poro: automatic jump on landing, horizontal A/D or arrow movement,
## wraps around the screen edges. Enemies can be stomped like platforms.

signal landed(platform: Node)

const GRAVITY := 2200.0
const JUMP_SPEED := 1050.0
const MOVE_SPEED := 430.0
const GROUND_ACCEL := 2600.0
const AIR_ACCEL := 1800.0
const FRICTION := 3000.0
const MAX_FALL_SPEED := 1400.0
const WRAP_MARGIN := 32.0
const ENEMY_BOUNCE_MULTIPLIER := 1.5
const SKIN_TEXTURES := {
    "default": preload("res://skins/DefaultPoro.png"),
    "pink": preload("res://assets/characters/poro_pink.png"),
    "glases": preload("res://assets/characters/poro_glases.png"),
    "green": preload("res://assets/characters/poro_green.png"),
    "santa": preload("res://skins/PoroSanta.png"),
    "dedmoroz": preload("res://assets/characters/poro_dedmoroz.png"),
    "elka": preload("res://assets/characters/poro_elka.png"),
    "oleni": preload("res://assets/characters/poro_oleni.png"),
    "sanki": preload("res://assets/characters/poro_sanki.png"),
    "sneguracka": preload("res://assets/characters/poro_sneguracka.png"),
}
const SKIN_SCALES := {
    "dedmoroz": 0.65,
    "elka": 0.65,
    "oleni": 0.65,
    "sanki": 0.65,
    "sneguracka": 0.65,
}

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D

var control_enabled: bool = true
var dead: bool = false
var invincible_time_left: float = 0.0
var was_on_floor: bool = false
var jump_multiplier: float = 1.0
var jump_tween: Tween = null
var trail_layer: Node2D = null
var trail_timer: float = 0.0
var last_trail_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
    add_to_group("poro")
    var id := GameState.selected_skin
    if SKIN_TEXTURES.has(id):
        sprite.texture = SKIN_TEXTURES[id]
    var scale_value: float = SKIN_SCALES.get(id, 0.5) * GameState.poro_feed_scale()
    sprite.scale = Vector2(scale_value, scale_value)
    jump_multiplier = GameState.jump_multiplier()

func _physics_process(delta: float) -> void:
    velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
    _tick_invincible(delta)
    if dead:
        move_and_slide()
        sprite.rotation += 9.0 * delta
        return

    var direction := 0.0
    if control_enabled:
        if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
            direction -= 1.0
        if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
            direction += 1.0

    if direction != 0.0:
        var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
        velocity.x = move_toward(velocity.x, direction * MOVE_SPEED, accel * delta)
    else:
        velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

    move_and_slide()

    var on_floor_now := is_on_floor()
    if on_floor_now and not was_on_floor and velocity.y >= 0.0:
        _jump_from_landing()
    was_on_floor = on_floor_now

    _wrap_screen()
    _update_facing()
    _update_flight_trail(delta, on_floor_now)

func _jump_from_landing() -> void:
    Audio.play_sfx(["jump", "jump_1", "jump_2", "jump_3"].pick_random())
    velocity.y = -JUMP_SPEED * jump_multiplier
    var platform: Node = null
    for i in get_slide_collision_count():
        var collision := get_slide_collision(i)
        if collision.get_normal().y < -0.5:
            var collider := collision.get_collider()
            if collider is Node:
                platform = collider
                if collider.has_method("on_landed"):
                    collider.on_landed(self)
            break
    _play_jump_effect()
    landed.emit(platform)

## Side hit: fly down like Mario, falling through everything.
func die() -> void:
    if dead:
        return
    dead = true
    control_enabled = false
    velocity = Vector2(0.0, -700.0)
    collision_layer = 0
    collision_mask = 0
    if jump_tween != null and jump_tween.is_valid():
        jump_tween.kill()
    visual.scale = Vector2.ONE

## Called by enemies when Poro lands on their head.
func bounce_from_enemy() -> void:
    velocity.y = -JUMP_SPEED * jump_multiplier * ENEMY_BOUNCE_MULTIPLIER
    was_on_floor = false
    _play_jump_effect()

## Rocketbelt: launch Poro upward by the given distance in pixels.
func launch_up(distance: float) -> void:
    Audio.play_sfx("rocket")
    velocity.y = -sqrt(2.0 * GRAVITY * distance)
    was_on_floor = false
    _play_jump_effect()

## Rocketbelt also makes Poro briefly invincible.
func set_invincible(seconds: float) -> void:
    invincible_time_left = maxf(invincible_time_left, seconds)

func _tick_invincible(delta: float) -> void:
    if invincible_time_left <= 0.0:
        return
    invincible_time_left = maxf(0.0, invincible_time_left - delta)
    if invincible_time_left <= 0.0:
        sprite.modulate.a = 1.0
    else:
        sprite.modulate.a = 0.5 if fmod(invincible_time_left, 0.2) < 0.1 else 1.0

func _update_flight_trail(delta: float, on_floor: bool) -> void:
    if on_floor or dead or trail_layer == null or GameState.selected_effect == "default":
        trail_timer = 0.0
        last_trail_pos = Vector2.ZERO
        return
    trail_timer -= delta
    if trail_timer > 0.0:
        return
    trail_timer = 0.035
    _spawn_flight_piece()

func _trail_anchor() -> Vector2:
    var half_height := 0.0
    if sprite.texture != null:
        half_height = sprite.texture.get_height() * absf(sprite.scale.y) / 2.0
    return global_position + Vector2(sprite.position.x, sprite.position.y + half_height)

func _spawn_flight_piece() -> void:
    var effect := GameState.selected_effect
    # Fire and leaves stream from the very bottom of any Poro sprite.
    var current := global_position if effect == "xmas" else _trail_anchor()
    _spawn_trail_line(last_trail_pos, current, effect)
    last_trail_pos = current

    if effect == "xmas":
        _spawn_trail_particle([Color(1, 1, 1, 0.95), Color(1, 0.32, 0.36, 0.95),
            Color(0.35, 1, 0.55, 0.95), Color(1, 0.86, 0.42, 0.95)], 2.0, 5.0, true, false, current)
    elif effect == "fire":
        _spawn_trail_particle([Color(1, 0.18, 0.08, 0.98), Color(1, 0.38, 0.08, 0.98),
            Color(1, 0.62, 0.12, 0.98), Color(1, 0.9, 0.3, 0.98)], 4.0, 9.0, false, false, current)
    else:
        _spawn_trail_particle([Color(0.16, 0.6, 0.2, 0.92), Color(0.35, 0.85, 0.25, 0.92),
            Color(0.08, 0.45, 0.16, 0.92)], 5.0, 9.0, false, true, current)

func _spawn_trail_particle(colors: Array[Color], min_size: float, max_size: float, snowflake: bool = false, leaf: bool = false, origin: Vector2 = Vector2.ZERO) -> void:
    var count := 2 if snowflake or leaf else 1
    for _i in count:
        var piece := ColorRect.new()
        piece.color = colors.pick_random()
        var size := randf_range(min_size, max_size)
        piece.size = Vector2(size, size * (0.5 if leaf else 1.0))
        var base := origin if origin != Vector2.ZERO else global_position
        var y_range := Vector2(-6.0, 14.0) if snowflake else Vector2(-3.0, 4.0)
        piece.position = base + Vector2(randf_range(-10.0, 10.0), randf_range(y_range.x, y_range.y))
        piece.rotation = randf() * TAU if leaf or snowflake else 0.0
        trail_layer.add_child(piece)
        var spin := randf_range(-6.0, 6.0) if leaf or snowflake else randf_range(-1.0, 1.0)
        var tween := create_tween()
        tween.tween_property(piece, "position", piece.position + Vector2(randf_range(-26.0, 26.0), randf_range(16.0, 48.0)), 0.5)
        tween.parallel().tween_property(piece, "rotation", spin, 0.5)
        tween.parallel().tween_property(piece, "modulate:a", 0.0, 0.5)
        tween.tween_callback(piece.queue_free)
    if snowflake and randf() < 0.4:
        _spawn_snowflake_cross(origin)

func _spawn_snowflake_cross(origin: Vector2 = Vector2.ZERO) -> void:
    var base := origin if origin != Vector2.ZERO else global_position
    for i in range(2):
        var bar := ColorRect.new()
        bar.color = Color(1, 1, 1, 0.85)
        bar.size = Vector2(9.0, 1.5) if i == 0 else Vector2(1.5, 9.0)
        bar.position = base + Vector2(randf_range(-8.0, 8.0), randf_range(-4.0, 10.0))
        trail_layer.add_child(bar)
        var tween := create_tween()
        tween.tween_property(bar, "position", bar.position + Vector2(randf_range(-20.0, 20.0), randf_range(14.0, 36.0)), 0.45)
        tween.parallel().tween_property(bar, "modulate:a", 0.0, 0.45)
        tween.tween_callback(bar.queue_free)

func _spawn_trail_line(from: Vector2, to: Vector2, effect: String) -> void:
    if from == Vector2.ZERO:
        return
    var delta := to - from
    if delta.length() < 3.0:
        return
    var line := ColorRect.new()
    line.size = Vector2(delta.length(), 2.5 if effect == "fire" else 2.0)
    if effect == "xmas":
        line.color = [Color(1, 1, 1, 0.55), Color(1, 0.4, 0.4, 0.55), Color(0.4, 1, 0.5, 0.55)].pick_random()
    elif effect == "fire":
        line.color = Color(1, 0.35, 0.08, 0.65)
    else:
        line.color = Color(0.2, 0.7, 0.25, 0.55)
    line.position = (from + to) / 2.0 - line.size / 2.0
    line.rotation = delta.angle()
    trail_layer.add_child(line)
    var tween := create_tween()
    tween.tween_property(line, "modulate:a", 0.0, 0.35)
    tween.tween_callback(line.queue_free)

func _play_jump_effect() -> void:
    if jump_tween != null and jump_tween.is_valid():
        jump_tween.kill()
    visual.scale = Vector2(1.22, 0.78)
    jump_tween = create_tween()
    jump_tween.tween_property(visual, "scale", Vector2(1.0, 1.0), 0.18)
    jump_tween.set_ease(Tween.EASE_OUT)
    jump_tween.set_trans(Tween.TRANS_ELASTIC)

func _wrap_screen() -> void:
    var width := get_viewport_rect().size.x
    if global_position.x < -WRAP_MARGIN:
        global_position.x = width + WRAP_MARGIN
    elif global_position.x > width + WRAP_MARGIN:
        global_position.x = -WRAP_MARGIN

func _update_facing() -> void:
    if absf(velocity.x) > 20.0:
        # The Poro art faces left by default, so moving right flips it.
        sprite.scale.x = absf(sprite.scale.x) * (1.0 if velocity.x < 0.0 else -1.0)
