extends CanvasLayer
class_name CheatMenu

## Temporary debug panel. Give yourself coins without playing.

signal closed()

func _ready() -> void:
    var size: Vector2 = $Panel.get_viewport_rect().size
    $Panel.position = Vector2(size.x / 2.0 - 180.0, size.y / 2.0 - 190.0)
    $Panel/CloseButton.pressed.connect(_close)
    $Panel/Add100.pressed.connect(_give.bind(100))
    $Panel/Add1000.pressed.connect(_give.bind(1000))
    $Panel/Add10000.pressed.connect(_give.bind(10000))

func _give(amount: int) -> void:
    GameState.add_coins(amount)
    $Panel/Info.text = "Выдано +%d. Всего: %d" % [amount, GameState.total_coins]

func _close() -> void:
    closed.emit()
