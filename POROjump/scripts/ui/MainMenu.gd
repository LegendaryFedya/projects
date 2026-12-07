extends CanvasLayer
class_name MainMenu

signal play_pressed()

@onready var best_label: Label = $Content/BestLabel
@onready var coins_label: Label = $Content/TotalCoinsLabel
@onready var settings_root: ColorRect = $Settings
@onready var music_slider: HSlider = $Settings/MusicSlider
@onready var sfx_slider: HSlider = $Settings/SfxSlider
@onready var music_value: Label = $Settings/MusicLabel
@onready var sfx_value: Label = $Settings/SfxLabel

var started: bool = false

func _ready() -> void:
    var shift: float = ($Content.get_viewport_rect().size.x - 480.0) / 2.0
    $LoLIcon.position.x += shift
    $Poro.position.x += shift
    $Content.position.x += shift
    for child in settings_root.get_children():
        if child is Control:
            (child as Control).position.x += shift
    best_label.text = "Лучший результат: %d м" % GameState.best_height
    coins_label.text = "Всего монеток: %d" % GameState.total_coins
    $Content/PlayButton.pressed.connect(_on_play_pressed)
    $Content/SettingsButton.pressed.connect(_open_settings)
    $Settings/BackButton.pressed.connect(_close_settings)
    music_slider.value = Audio.music_volume
    sfx_slider.value = Audio.sfx_volume
    music_slider.value_changed.connect(_on_music_changed)
    sfx_slider.value_changed.connect(_on_sfx_changed)
    _update_volume_labels()
    $Content/PlayButton.grab_focus()

## Fallback input: works even if the Control button does not receive the click.
func _unhandled_input(event: InputEvent) -> void:
    if settings_root.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_settings()
        return
    if started:
        return
    if event is InputEventKey and event.pressed:
        if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE or event.keycode == KEY_KP_ENTER:
            if get_viewport().gui_get_focus_owner() is Button:
                return
            _on_play_pressed()
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _on_play_pressed()

func _on_play_pressed() -> void:
    if started or settings_root.visible:
        return
    Audio.play_sfx("click")
    started = true
    play_pressed.emit()

func _open_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = true
    $Settings/BackButton.grab_focus()

func _close_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = false
    $Content/SettingsButton.grab_focus()

func _on_music_changed(value: float) -> void:
    Audio.set_music_volume(value)
    _update_volume_labels()

func _on_sfx_changed(value: float) -> void:
    Audio.set_sfx_volume(value)
    _update_volume_labels()

func _update_volume_labels() -> void:
    music_value.text = "Музыка: %d%%" % int(round(music_slider.value * 100.0))
    sfx_value.text = "Звуки: %d%%" % int(round(sfx_slider.value * 100.0))
