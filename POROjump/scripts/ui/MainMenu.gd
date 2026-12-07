extends CanvasLayer
class_name MainMenu

signal play_pressed()

@onready var best_label: Label = $Content/BestLabel
@onready var coins_label: Label = $Content/TotalCoinsLabel

var started: bool = false

func _ready() -> void:
    var shift: float = ($Content.get_viewport_rect().size.x - 480.0) / 2.0
    $LoLIcon.position.x += shift
    $Poro.position.x += shift
    $Content.position.x += shift
    best_label.text = "Лучший результат: %d м" % GameState.best_height
    coins_label.text = "Всего монеток: %d" % GameState.total_coins
    $Content/PlayButton.pressed.connect(_on_play_pressed)
    $Content/PlayButton.grab_focus()

## Fallback input: works even if the Control button does not receive the click.
func _unhandled_input(event: InputEvent) -> void:
    if started:
        return
    if event is InputEventKey and event.pressed:
        if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE or event.keycode == KEY_KP_ENTER:
            _on_play_pressed()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _on_play_pressed()

func _on_play_pressed() -> void:
    if started:
        return
    started = true
    play_pressed.emit()
