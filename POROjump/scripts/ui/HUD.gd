extends CanvasLayer
class_name HUD

@onready var height_label: Label = $TopBar/HeightLabel
@onready var best_label: Label = $TopBar/BestLabel
@onready var coins_label: Label = $TopBar/CoinsLabel
@onready var total_label: Label = $TopBar/TotalLabel
@onready var buff_label: Label = $BuffLabel

func _ready() -> void:
    $TopBar/CoinIcon.position.x = $TopBar.get_viewport_rect().size.x - 185.0

func update_height(value: int) -> void:
    height_label.text = "Высота: %d м" % value

func update_best(value: int) -> void:
    best_label.text = "Рекорд: %d м" % value

func update_coins(value: int) -> void:
    coins_label.text = "Монеты: %d" % value

func update_total_coins(value: int) -> void:
    total_label.text = "Всего: %d" % value

func update_buffs(cull_seconds: float, boots_seconds: float, invincible_seconds: float = 0.0) -> void:
    var parts: Array[String] = []
    if cull_seconds > 0.0:
        parts.append("Cull x%d: %d с" % [GameState.cull_multiplier(), int(ceil(cull_seconds))])
    if boots_seconds > 0.0:
        parts.append("Boots x1.5: %d с" % int(ceil(boots_seconds)))
    if invincible_seconds > 0.0:
        parts.append("Rocket: %d с" % int(ceil(invincible_seconds)))
    buff_label.text = "  |  ".join(parts)
