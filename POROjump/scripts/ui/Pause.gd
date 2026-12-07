extends CanvasLayer
class_name Pause

signal resume_pressed()
signal menu_pressed()

func _ready() -> void:
    var size: Vector2 = $Panel.get_viewport_rect().size
    $Panel.position = Vector2(size.x / 2.0 - 170.0, size.y / 2.0 - 130.0)
    $Panel/ResumeButton.pressed.connect(_on_resume_pressed)
    $Panel/MenuButton.pressed.connect(_on_menu_pressed)

func _on_resume_pressed() -> void:
    Audio.play_sfx("click")
    resume_pressed.emit()

func _on_menu_pressed() -> void:
    Audio.play_sfx("click")
    menu_pressed.emit()
