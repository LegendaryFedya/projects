extends CanvasLayer
class_name GameOver

signal retry_pressed()
signal menu_pressed()

@onready var height_label: Label = $Panel/HeightLabel
@onready var coins_label: Label = $Panel/CoinsLabel
@onready var best_label: Label = $Panel/BestLabel
@onready var record_label: Label = $Panel/NewRecordLabel

func _ready() -> void:
    Audio.play_sfx("gameover")
    var size: Vector2 = $Panel.get_viewport_rect().size
    # The card is 440x500 with its centre at (240, 250) in Panel coordinates.
    $Panel.position = Vector2(size.x / 2.0 - 240.0, size.y / 2.0 - 250.0)
    $Panel/RetryButton.pressed.connect(_on_retry_pressed)
    $Panel/MenuButton.pressed.connect(_on_menu_pressed)

func setup(stats: Dictionary) -> void:
    height_label.text = "Высота: %d м" % int(stats.get("height", 0))
    coins_label.text = "Собрано монеток: %d" % int(stats.get("coins", 0))
    best_label.text = "Рекорд: %d м" % int(stats.get("best", 0))
    record_label.visible = bool(stats.get("new_record", false))

func _on_retry_pressed() -> void:
    Audio.play_sfx("click")
    retry_pressed.emit()

func _on_menu_pressed() -> void:
    Audio.play_sfx("click")
    menu_pressed.emit()
