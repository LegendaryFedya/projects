extends Area2D
class_name Coin

signal collected(coin: Coin)

@onready var sprite: Sprite2D = $Sprite2D

var phase: float = 0.0
var base_scale: float = 0.55

func _ready() -> void:
    phase = randf() * TAU
    base_scale = sprite.scale.x
    body_entered.connect(_on_body_entered)

func _process(_delta: float) -> void:
    var t := Time.get_ticks_msec() / 1000.0
    sprite.position.y = sin(t * 3.0 + phase) * 4.0
    sprite.scale.x = base_scale * (0.85 + absf(cos(t * 2.0 + phase)) * 0.15)

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("poro") and monitoring:
        set_deferred("monitoring", false)
        collected.emit(self)
        queue_free()
