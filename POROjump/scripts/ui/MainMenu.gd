extends CanvasLayer
class_name MainMenu

signal play_pressed()

const CHEAT_SCENE := preload("res://scenes/ui/CheatMenu.tscn")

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
@onready var cull_level: Label = $Shop/CullLevel
@onready var cull_info: Label = $Shop/CullInfo
@onready var cull_button: Button = $Shop/CullUpgrade
@onready var background_button: Button = $Shop/BackgroundButton
@onready var background_info: Label = $Shop/BackgroundInfo
@onready var background_preview: TextureRect = $Shop/BackgroundPreview

var started: bool = false
var cheat_menu: CheatMenu = null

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
    _update_menu_skin()
    $Content/PlayButton.pressed.connect(_on_play_pressed)
    $Content/ShopButton.pressed.connect(_open_shop)
    $Content/SettingsButton.pressed.connect(_open_settings)
    $Content/CheatButton.pressed.connect(_toggle_cheat)
    $Settings/BackButton.pressed.connect(_close_settings)
    $Shop/BackButton.pressed.connect(_close_shop)
    boots_button.pressed.connect(_on_boots_upgrade)
    rocket_button.pressed.connect(_on_rocket_upgrade)
    cull_button.pressed.connect(_on_cull_upgrade)
    background_button.pressed.connect(_on_background_pressed)
    for id in ["pink", "glases", "green"]:
        _skin_button(id).pressed.connect(_on_skin_pressed.bind(id))
    music_slider.value = Audio.music_volume
    sfx_slider.value = Audio.sfx_volume
    music_slider.value_changed.connect(_on_music_changed)
    sfx_slider.value_changed.connect(_on_sfx_changed)
    _update_volume_labels()
    $Content/PlayButton.grab_focus()

## Fallback input: works even if the Control button does not receive the click.
func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
        _toggle_cheat()
        return
    if cheat_menu != null:
        return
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
    if started or settings_root.visible or shop_root.visible or cheat_menu != null:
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
    _update_menu_skin()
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
    var cull := GameState.upgrade_level("cull")
    cull_level.text = "Ур. %d/%d" % [cull, GameState.UPGRADE_MAX]
    cull_info.text = "Бонус: %d с, монеты x%d" % [int(GameState.cull_seconds()), GameState.cull_multiplier()]
    _set_upgrade_button(cull_button, "cull", cull)
    _refresh_skins()
    _refresh_background()

func _set_upgrade_button(button: Button, id: String, level: int) -> void:
    if level >= GameState.UPGRADE_MAX:
        button.text = "МАКС"
        button.disabled = true
    else:
        button.text = "УЛУЧШИТЬ: %d" % GameState.upgrade_cost(id)
        button.disabled = GameState.total_coins < GameState.upgrade_cost(id)

func _skin_button(id: String) -> Button:
    return get_node("Shop/%sButton" % id.capitalize()) as Button

func _skin_preview(id: String) -> TextureRect:
    return get_node("Shop/%sPreview" % id.capitalize()) as TextureRect

func _skin_info(id: String) -> Label:
    return get_node("Shop/%sInfo" % id.capitalize()) as Label

func _update_menu_skin() -> void:
    var texture := GameState.skin_texture(GameState.selected_skin)
    if texture != null:
        $Poro.texture = texture

func _refresh_skins() -> void:
    for id in ["pink", "glases", "green"]:
        var button := _skin_button(id)
        var preview := _skin_preview(id)
        var info := _skin_info(id)
        preview.texture = GameState.skin_texture(id)
        info.text = GameState.skin_name(id)
        if GameState.is_skin_owned(id):
            var selected: bool = GameState.selected_skin == id
            button.text = "НАДЕТА" if selected else "НАДЕТЬ"
            button.disabled = selected
        else:
            button.text = "КУПИТЬ: %d" % GameState.skin_cost(id)
            button.disabled = GameState.total_coins < GameState.skin_cost(id)

func _on_skin_pressed(id: String) -> void:
    var ok := false
    if GameState.is_skin_owned(id):
        ok = GameState.select_skin(id)
    else:
        ok = GameState.buy_skin(id)
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_skin()
    _update_menu_coins()
    _refresh_shop()

func _refresh_background() -> void:
    var id := "arena"
    background_preview.texture = GameState.background_texture(id)
    background_info.text = GameState.background_name(id)
    if GameState.is_background_owned(id):
        var selected: bool = GameState.selected_background == id
        background_button.text = "ВКЛЮЧЕНА" if selected else "ВКЛЮЧИТЬ"
        background_button.disabled = selected
    else:
        background_button.text = "КУПИТЬ: %d" % GameState.background_cost(id)
        background_button.disabled = GameState.total_coins < GameState.background_cost(id)

func _on_background_pressed() -> void:
    var ok := false
    if GameState.is_background_owned("arena"):
        ok = GameState.select_background("arena")
    else:
        ok = GameState.buy_background("arena")
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_coins()
    _refresh_shop()

func _on_boots_upgrade() -> void:
    _buy_upgrade("boots")

func _on_rocket_upgrade() -> void:
    _buy_upgrade("rocketbelt")

func _on_cull_upgrade() -> void:
    _buy_upgrade("cull")

func _buy_upgrade(id: String) -> void:
    if GameState.buy_upgrade(id):
        Audio.play_sfx("powerup")
        _update_menu_coins()
    else:
        Audio.play_sfx("click")
    _refresh_shop()

func _update_menu_coins() -> void:
    coins_label.text = "Всего монеток: %d" % GameState.total_coins

func _toggle_cheat() -> void:
    if cheat_menu != null:
        _close_cheat()
        return
    cheat_menu = CHEAT_SCENE.instantiate() as CheatMenu
    cheat_menu.closed.connect(_close_cheat)
    add_child(cheat_menu)

func _close_cheat() -> void:
    if cheat_menu == null:
        return
    remove_child(cheat_menu)
    cheat_menu.queue_free()
    cheat_menu = null
    _update_menu_coins()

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
