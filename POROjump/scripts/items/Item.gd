extends Area2D
class_name Item

## Pickups that appear on platforms. Effects are applied by Game.gd.

enum Type { ROCKETBELT, CULL, MAGNET }

signal collected(item_type: int)

const TEXTURES := {
    Type.ROCKETBELT: preload("res://iteams/Hextech_Rocketbelt_item_HD.webp"),
    Type.CULL: preload("res://iteams/Cull_item_HD.webp"),
    Type.MAGNET: preload("res://assets/ui/magnet.svg"),
}

@export var item_type: Type = Type.ROCKETBELT

@onready var sprite: Sprite2D = $Sprite2D

var phase: float = 0.0

func _ready() -> void:
    sprite.texture = TEXTURES[item_type]
    var scale_value := 0.45 if item_type == Type.ROCKETBELT else (0.7 if item_type == Type.MAGNET else 0.35)
    sprite.scale = Vector2(scale_value, scale_value)
    phase = randf() * TAU
    body_entered.connect(_on_body_entered)

func _process(_delta: float) -> void:
    var t := Time.get_ticks_msec() / 1000.0
    sprite.position.y = sin(t * 3.0 + phase) * 4.0
    sprite.rotation = sin(t * 2.0 + phase) * 0.12

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("poro") and monitoring:
        set_deferred("monitoring", false)
        collected.emit(item_type)
        queue_free()
