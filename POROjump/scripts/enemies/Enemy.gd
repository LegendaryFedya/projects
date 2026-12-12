extends Area2D
class_name Enemy

## Enemy with three behaviours. Landing on the head kills it and bounces Poro;
## touching it from the side or below ends the game.

enum Type { RAPTOR, KRAG, GROMP, SNOWMAN }

signal hit_enemy()
signal defeated(enemy_type: int, at: Vector2)

const TEXTURES := {
    Type.RAPTOR: preload("res://enemis/raptor.png"),
    Type.KRAG: preload("res://enemis/Krag.png"),
    Type.GROMP: preload("res://enemis/gromp.png"),
    Type.SNOWMAN: preload("res://assets/enemies/snowman.svg"),
}

@export var enemy_type: Type = Type.KRAG
@export var speed: float = 90.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var head_hitbox: Area2D = $HeadHitbox

var left_bound: float = 40.0
var right_bound: float = 440.0
var origin: Vector2 = Vector2.ZERO
var direction: float = 1.0
var elapsed: float = 0.0
var dying: bool = false

func _ready() -> void:
    sprite.texture = TEXTURES[enemy_type]
    if enemy_type == Type.SNOWMAN:
        sprite.scale = Vector2(0.5, 0.5)
        var body_shape := CircleShape2D.new()
        body_shape.radius = 26.0
        get_node("CollisionShape2D").shape = body_shape
    body_entered.connect(_on_body_entered)
    head_hitbox.body_entered.connect(_on_head_entered)
    if enemy_type == Type.RAPTOR or enemy_type == Type.GROMP or enemy_type == Type.SNOWMAN or (enemy_type == Type.KRAG and GameState.can_stomp_krag()):
        # A wider head sensor makes stomping these moving enemies much easier.
        var big_shape := CircleShape2D.new()
        big_shape.radius = 34.0
        head_hitbox.get_node("CollisionShape2D").shape = big_shape
    else:
        head_hitbox.monitoring = false

## center_x/y: spawn point. patrol_range: half-width of the patrol zone.
## 0 range means the enemy stands still (Krag).
func setup(center_x: float, y: float, patrol_range: float) -> void:
    global_position = Vector2(center_x, y)
    origin = global_position
    left_bound = clampf(center_x - patrol_range, 40.0, get_viewport_rect().size.x - 40.0)
    right_bound = clampf(center_x + patrol_range, 40.0, get_viewport_rect().size.x - 40.0)
    direction = 1.0 if randf() > 0.5 else -1.0

func _physics_process(delta: float) -> void:
    if dying:
        return
    elapsed += delta
    if enemy_type == Type.RAPTOR:
        _patrol(delta)
        # Simple flap: small bob and tilt, plus look toward the flight direction.
        sprite.scale.x = 0.09 if direction > 0.0 else -0.09
        sprite.position.y = sin(elapsed * 8.0) * 4.0
        sprite.rotation = sin(elapsed * 8.0) * 0.08
    elif enemy_type == Type.GROMP:
        _patrol(delta)
        sprite.scale.x = -0.09 if direction > 0.0 else 0.09

func _patrol(delta: float) -> void:
    if left_bound >= right_bound:
        return
    global_position.x += direction * speed * delta
    if global_position.x >= right_bound:
        global_position.x = right_bound
        direction = -1.0
    elif global_position.x <= left_bound:
        global_position.x = left_bound
        direction = 1.0

func _on_body_entered(body: Node2D) -> void:
    if dying or not body.is_in_group("poro"):
        return
    # Snowman (and upgraded Krag) never hurt Poro - only head stomps work.
    if enemy_type == Type.SNOWMAN or (enemy_type == Type.KRAG and GameState.can_stomp_krag()):
        var snow_poro := body as Poro
        if snow_poro != null and snow_poro.velocity.y > 100.0 and snow_poro.global_position.y < global_position.y - 18.0:
            _stomp(snow_poro)
        return
    # Krag kills on any contact, stomping included.
    if enemy_type == Type.KRAG:
        hit_enemy.emit()
        return
    var poro := body as Poro
    if poro != null and poro.velocity.y > 100.0 and poro.global_position.y < global_position.y - 18.0:
        _stomp(poro)
    else:
        hit_enemy.emit()

func _on_head_entered(body: Node2D) -> void:
    if dying or not body.is_in_group("poro"):
        return
    var poro := body as Poro
    if poro != null and poro.velocity.y > 0.0 and poro.global_position.y < global_position.y + 10.0:
        _stomp(poro)

func _stomp(poro: Poro) -> void:
    if dying:
        return
    poro.bounce_from_enemy()
    defeated.emit(enemy_type, global_position)
    _die()

func _die() -> void:
    Audio.play_sfx("stomp")
    dying = true
    set_deferred("monitoring", false)
    var tween := create_tween()
    tween.tween_property(sprite, "scale", Vector2(0.14, 0.04), 0.14)
    tween.tween_property(self, "modulate:a", 0.0, 0.14)
    tween.tween_callback(queue_free)
