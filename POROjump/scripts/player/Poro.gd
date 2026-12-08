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
    "default": preload("res://assets/characters/poro.png"),
    "pink": preload("res://assets/characters/poro_pink.png"),
    "glases": preload("res://assets/characters/poro_glases.png"),
    "green": preload("res://assets/characters/poro_green.png"),
}

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D

var control_enabled: bool = true
var dead: bool = false
var invincible_time_left: float = 0.0
var was_on_floor: bool = false
var jump_multiplier: float = 1.0
var jump_tween: Tween = null

func _ready() -> void:
    add_to_group("poro")
    var id := GameState.selected_skin
    if SKIN_TEXTURES.has(id):
        sprite.texture = SKIN_TEXTURES[id]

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

func _jump_from_landing() -> void:
    Audio.play_sfx("jump")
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
