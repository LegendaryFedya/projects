extends AnimatableBody2D
class_name Platform

## One script for all three platform types. Each type has its own scene
## so sprites can be replaced independently later.

enum Type { NORMAL, MOVING, BREAKABLE }

@export var platform_type: Type = Type.NORMAL
@export var move_speed: float = 95.0
@export var move_range: float = 150.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision: CollisionShape2D = $CollisionShape2D

var direction: float = 1.0
var breaking: bool = false

func _ready() -> void:
    if platform_type == Type.MOVING:
        sprite.modulate = Color(0.82, 0.94, 1.0)
    elif platform_type == Type.BREAKABLE:
        sprite.modulate = Color(1.0, 0.88, 0.84)

func _physics_process(delta: float) -> void:
    if platform_type != Type.MOVING or breaking:
        return
    # Always patrol the whole visible field; never stop at a spawn-relative range.
    var width := get_viewport_rect().size.x
    var margin := 70.0
    global_position.x += direction * move_speed * delta
    if global_position.x > width - margin:
        global_position.x = width - margin
        direction = -1.0
    elif global_position.x < margin:
        global_position.x = margin
        direction = 1.0

## Called by Poro only when it lands from above.
func on_landed(_player: Node) -> void:
    if platform_type != Type.BREAKABLE or breaking:
        return
    breaking = true
    collision.set_deferred("disabled", true)
    var tween := create_tween()
    tween.tween_property(sprite, "modulate", Color(1.0, 0.45, 0.4), 0.12)
    tween.tween_property(self, "scale", Vector2(0.8, 0.8), 0.12)
    tween.tween_callback(queue_free)
