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
@onready var shop_root: ColorRect = $Shop
@onready var shop_coins: Label = $Shop/Coins
@onready var boots_level: Label = $Shop/BootsLevel
@onready var boots_info: Label = $Shop/BootsInfo
@onready var boots_button: Button = $Shop/BootsUpgrade
@onready var rocket_level: Label = $Shop/RocketLevel
@onready var rocket_info: Label = $Shop/RocketInfo
@onready var rocket_button: Button = $Shop/RocketUpgrade

var started: bool = false

func _ready() -> void:
    var shift: float = ($Content.get_viewport_rect().size.x - 480.0) / 2.0
    $LoLIcon.position.x += shift
    $Poro.position.x += shift
    $Content.position.x += shift
    for child in settings_root.get_children():
        if child is Control:
            (child as Control).position.x += shift
    for child in shop_root.get_children():
        if child is Control:
            (child as Control).position.x += shift
    best_label.text = "Лучший результат: %d м" % GameState.best_height
    coins_label.text = "Всего монеток: %d" % GameState.total_coins
    $Content/PlayButton.pressed.connect(_on_play_pressed)
    $Content/ShopButton.pressed.connect(_open_shop)
    $Content/SettingsButton.pressed.connect(_open_settings)
    $Settings/BackButton.pressed.connect(_close_settings)
    $Shop/BackButton.pressed.connect(_close_shop)
    boots_button.pressed.connect(_on_boots_upgrade)
    rocket_button.pressed.connect(_on_rocket_upgrade)
    music_slider.value = Audio.music_volume
    sfx_slider.value = Audio.sfx_volume
    music_slider.value_changed.connect(_on_music_changed)
    sfx_slider.value_changed.connect(_on_sfx_changed)
    _update_volume_labels()
    $Content/PlayButton.grab_focus()

## Fallback input: works even if the Control button does not receive the click.
func _unhandled_input(event: InputEvent) -> void:
    if shop_root.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_shop()
        return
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
    if started or settings_root.visible or shop_root.visible:
        return
    Audio.play_sfx("click")
    started = true
    play_pressed.emit()

func _open_shop() -> void:
    Audio.play_sfx("click")
    _refresh_shop()
    shop_root.visible = true
    $Shop/BackButton.grab_focus()

func _close_shop() -> void:
    Audio.play_sfx("click")
    shop_root.visible = false
    _update_menu_coins()
    $Content/ShopButton.grab_focus()

func _refresh_shop() -> void:
    shop_coins.text = "Монеты: %d" % GameState.total_coins
    var boots := GameState.upgrade_level("boots")
    boots_level.text = "Ур. %d/%d" % [boots, GameState.UPGRADE_MAX]
    boots_info.text = "Длительность: %d с" % int(GameState.boots_seconds())
    _set_upgrade_button(boots_button, "boots", boots)
    var rocket := GameState.upgrade_level("rocketbelt")
    rocket_level.text = "Ур. %d/%d" % [rocket, GameState.UPGRADE_MAX]
    rocket_info.text = "Высота: %d" % int(GameState.rocketbelt_height())
    _set_upgrade_button(rocket_button, "rocketbelt", rocket)

func _set_upgrade_button(button: Button, id: String, level: int) -> void:
    if level >= GameState.UPGRADE_MAX:
        button.text = "МАКС"
        button.disabled = true
    else:
        button.text = "УЛУЧШИТЬ: %d" % GameState.upgrade_cost(id)
        button.disabled = GameState.total_coins < GameState.upgrade_cost(id)

func _on_boots_upgrade() -> void:
    _buy_upgrade("boots")

func _on_rocket_upgrade() -> void:
    _buy_upgrade("rocketbelt")

func _buy_upgrade(id: String) -> void:
    if GameState.buy_upgrade(id):
        Audio.play_sfx("powerup")
        _update_menu_coins()
    else:
        Audio.play_sfx("click")
    _refresh_shop()

func _update_menu_coins() -> void:
    coins_label.text = "Всего монеток: %d" % GameState.total_coins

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
