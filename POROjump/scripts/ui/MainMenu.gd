extends CanvasLayer
class_name MainMenu

signal play_pressed()

const CLASSIC_BACKGROUND_PREVIEW := preload("res://assets/background/map.png")
const XMAS_MENU_BACKGROUND := preload("res://assets/background/xmas_menu.svg")

@onready var best_label: Label = $Content/BestLabel
@onready var coins_label: Label = $Content/TotalCoinsLabel
@onready var settings_root: ColorRect = $Settings
@onready var music_slider: HSlider = $Settings/MusicSlider
@onready var sfx_slider: HSlider = $Settings/SfxSlider
@onready var music_value: Label = $Settings/MusicLabel
@onready var sfx_value: Label = $Settings/SfxLabel
@onready var shop_root: ColorRect = $Shop
@onready var shop_coins: Label = $Shop/Coins
@onready var shop_scroll: ScrollContainer = $Shop/Scroll
@onready var shop_content: VBoxContainer = $Shop/Scroll/Content
<<<<<<< HEAD
@onready var snow: Node2D = $Snow

var started: bool = false
var cheat_menu: CheatMenu = null
var snowflakes: Array[Dictionary] = []
=======
@onready var reset_confirm: ColorRect = $ResetConfirm

var started: bool = false
>>>>>>> d5085e5db10cf0885953e99701432a60b62ff9f6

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
    _apply_seasonal_theme()
    _setup_snow()
    $Content/PlayButton.pressed.connect(_on_play_pressed)
    $Content/ShopButton.pressed.connect(_open_shop)
    $Content/SettingsButton.pressed.connect(_open_settings)
    $Content/ExitButton.pressed.connect(_on_exit_pressed)
    $Settings/BackButton.pressed.connect(_close_settings)
    $Settings/ResetButton.pressed.connect(_open_reset_dialog)
    $ResetConfirm/Card/ResetButton.pressed.connect(_on_reset_confirmed)
    $ResetConfirm/Card/Cancel.pressed.connect(_close_reset_dialog)
    $Shop/BackButton.pressed.connect(_close_shop)
    music_slider.value = Audio.music_volume
    sfx_slider.value = Audio.sfx_volume
    music_slider.value_changed.connect(_on_music_changed)
    sfx_slider.value_changed.connect(_on_sfx_changed)
    _update_volume_labels()
    $Content/PlayButton.grab_focus()

## Fallback input: works even if the Control button does not receive the click.
func _unhandled_input(event: InputEvent) -> void:
    if reset_confirm.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_reset_dialog()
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
    if started or settings_root.visible or shop_root.visible:
        return
    Audio.play_sfx("click")
    started = true
    play_pressed.emit()

func _on_exit_pressed() -> void:
    Audio.play_sfx("click")
    get_tree().quit()

func _open_shop() -> void:
    Audio.play_sfx("click")
    _rebuild_shop()
    shop_root.visible = true
    shop_scroll.scroll_vertical = 0
    $Shop/BackButton.grab_focus()

func _close_shop() -> void:
    Audio.play_sfx("click")
    shop_root.visible = false
    _update_menu_coins()
    _update_menu_skin()
    _apply_seasonal_theme()
    $Content/ShopButton.grab_focus()

func _process(delta: float) -> void:
    if snowflakes.is_empty():
        return
    for flake in snowflakes:
        var piece: ColorRect = flake["node"]
        piece.position.y += float(flake["speed"]) * delta
        piece.position.x += sin(piece.position.y * 0.01 + float(flake["phase"])) * 0.3
        if piece.position.y > $Content.get_viewport_rect().size.y + 10.0:
            piece.position.y = -10.0
            piece.position.x = randf() * $Content.get_viewport_rect().size.x

func _setup_snow() -> void:
    for child in snow.get_children():
        child.queue_free()
    snowflakes.clear()
    for _i in range(40):
        var piece := ColorRect.new()
        piece.color = Color(1, 1, 1, randf_range(0.35, 0.85))
        var size := randf_range(2.0, 5.0)
        piece.size = Vector2(size, size)
        piece.position = Vector2(randf() * $Content.get_viewport_rect().size.x, randf() * $Content.get_viewport_rect().size.y)
        snow.add_child(piece)
        snowflakes.append({"node": piece, "speed": randf_range(20.0, 55.0), "phase": randf() * TAU})

func _apply_seasonal_theme() -> void:
    var xmas: bool = GameState.selected_music == "xmas" or GameState.selected_background == "xmas"
    $Cover.texture = XMAS_MENU_BACKGROUND
    $Cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    $Cover.modulate = Color(1, 1, 1, 1)
    $Background.color = Color(0.03, 0.08, 0.16, 0.25) if xmas else Color(0.01, 0.03, 0.09, 0.45)
    $Shop.color = Color(0.02, 0.05, 0.10, 0.985) if xmas else Color(0.01, 0.03, 0.09, 0.985)

func _update_menu_skin() -> void:
    var texture := GameState.skin_texture(GameState.selected_skin)
    if texture != null:
        $Poro.texture = texture

func _update_menu_coins() -> void:
    coins_label.text = "Всего монеток: %d" % GameState.total_coins

func _rebuild_shop() -> void:
    shop_coins.text = "Монеты: %d" % GameState.total_coins
    for child in shop_content.get_children():
        shop_content.remove_child(child)
        child.queue_free()
    _add_section("ПРЕДМЕТЫ")
    for id in ["boots", "rocketbelt", "cull"]:
        _add_item_card(id)
    _add_section("СКИНЫ ПОРО")
    for id in GameState.SKINS.keys():
        _add_skin_card(id)
    _add_section("ФОН ИГРЫ")
    for id in GameState.BACKGROUNDS.keys():
        _add_background_card(id)
    _add_section("МУЗЫКА")
    for id in GameState.MUSIC.keys():
        _add_music_card(id)
    _add_section("ЭФФЕКТЫ ПОЛЁТА")
    for id in GameState.FLIGHT_EFFECTS.keys():
        _add_effect_card(id)

func _add_section(title: String) -> void:
    var label := Label.new()
    label.text = title
    label.add_theme_font_size_override("font_size", 18)
    label.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0))
    label.custom_minimum_size = Vector2(0, 26)
    shop_content.add_child(label)

func _make_card() -> HBoxContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.02, 0.09, 0.19, 0.98)
    style.border_color = Color(0.78, 0.65, 0.38, 0.45)
    style.set_border_width_all(2)
    style.set_corner_radius_all(10)
    style.content_margin_left = 8
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    style.content_margin_right = 22
    panel.add_theme_stylebox_override("panel", style)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    panel.add_child(row)
    shop_content.add_child(panel)
    return row

func _preview(texture: Texture2D, size: Vector2) -> TextureRect:
    var rect := TextureRect.new()
    rect.texture = texture
    rect.custom_minimum_size = size
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    return rect

func _text_column(title: String, info: String, level: String = "") -> VBoxContainer:
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 2)
    var name_label := Label.new()
    name_label.text = title
    name_label.add_theme_font_size_override("font_size", 17)
    name_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
    column.add_child(name_label)
    if level != "":
        var level_label := Label.new()
        level_label.text = level
        level_label.add_theme_font_size_override("font_size", 14)
        level_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.55))
        column.add_child(level_label)
    var info_label := Label.new()
    info_label.text = info
    info_label.add_theme_font_size_override("font_size", 14)
    info_label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.88))
    column.add_child(info_label)
    return column

func _button_style(enabled: bool, hover: bool = false, pressed: bool = false) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    if not enabled:
        style.bg_color = Color(0.06, 0.09, 0.14, 0.9)
        style.border_color = Color(0.45, 0.45, 0.5, 0.6)
    elif pressed:
        style.bg_color = Color(0.1, 0.4, 0.58, 1)
        style.border_color = Color(0.62, 0.88, 1)
    elif hover:
        style.bg_color = Color(0.07, 0.3, 0.45, 0.98)
        style.border_color = Color(1, 0.86, 0.52)
        style.shadow_color = Color(1, 0.85, 0.5, 0.3)
        style.shadow_size = 8
    else:
        style.bg_color = Color(0.02, 0.13, 0.22, 0.96)
        style.border_color = Color(0.78, 0.65, 0.38)
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 4
    style.content_margin_bottom = 4
    return style

func _action_button(text: String, enabled: bool, action: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.disabled = not enabled
    button.custom_minimum_size = Vector2(112, 40)
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", Color(1, 0.88, 0.58))
    button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
    button.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.64))
    button.add_theme_stylebox_override("normal", _button_style(enabled))
    button.add_theme_stylebox_override("hover", _button_style(enabled, true))
    button.add_theme_stylebox_override("pressed", _button_style(enabled, false, true))
    var focus_style := _button_style(enabled, true)
    focus_style.draw_center = false
    button.add_theme_stylebox_override("focus", focus_style)
    button.add_theme_stylebox_override("disabled", _button_style(false))
    if action.is_valid():
        button.pressed.connect(action)
    return button

func _add_item_card(id: String) -> void:
    var row := _make_card()
    var icon := "res://iteams/Boots_of_Swiftness_item_HD.webp"
    if id == "rocketbelt":
        icon = "res://iteams/Hextech_Rocketbelt_item_HD.webp"
    elif id == "cull":
        icon = "res://iteams/Cull_item_HD.webp"
    row.add_child(_preview(load(icon), Vector2(56, 56)))
    var level := GameState.upgrade_level(id)
    var title := "Cull"
    var info := "Бонус: %d с, монеты x%d" % [int(GameState.cull_seconds()), GameState.cull_multiplier()]
    if id == "boots":
        title = "Boots of Swiftness"
        info = "Длительность: %d с" % int(GameState.boots_seconds())
    elif id == "rocketbelt":
        title = "Hextech Rocketbelt"
        info = "Высота: %d" % int(GameState.rocketbelt_height())
    var level_text := "Ур. %d/%d" % [level, GameState.UPGRADE_MAX]
    if level < GameState.UPGRADE_MAX:
        level_text += " • %d монет" % GameState.upgrade_cost(id)
    row.add_child(_text_column(title, info, level_text))
    if level >= GameState.UPGRADE_MAX:
        row.add_child(_action_button("МАКС", false, Callable()))
    else:
        row.add_child(_action_button("УЛУЧШИТЬ",
            GameState.total_coins >= GameState.upgrade_cost(id), _buy_upgrade.bind(id)))

func _add_skin_card(id: String) -> void:
    var row := _make_card()
    row.add_child(_preview(GameState.skin_texture(id), Vector2(56, 56)))
    var owned := GameState.is_skin_owned(id)
    var selected := GameState.selected_skin == id
    var info := "Цена: %d монет" % GameState.skin_cost(id)
    if selected:
        info = "Выбрано"
    elif owned:
        info = "Куплено"
    row.add_child(_text_column(GameState.skin_name(id), info))
    if selected:
        row.add_child(_action_button("ВЫБРАНО", false, Callable()))
    elif owned:
        row.add_child(_action_button("ВЫБРАТЬ", true, _on_skin_pressed.bind(id)))
    else:
        row.add_child(_action_button("КУПИТЬ",
            GameState.total_coins >= GameState.skin_cost(id), _on_skin_pressed.bind(id)))

func _add_background_card(id: String) -> void:
    var row := _make_card()
    var texture := GameState.background_texture(id)
    if texture == null:
        texture = CLASSIC_BACKGROUND_PREVIEW
    row.add_child(_preview(texture, Vector2(88, 56)))
    var owned := GameState.is_background_owned(id)
    var selected := GameState.selected_background == id
    var info := "Цена: %d монет" % GameState.background_cost(id)
    if selected:
        info = "Выбрано"
    elif owned:
        info = "Куплено"
    row.add_child(_text_column(GameState.background_name(id), info))
    if selected:
        row.add_child(_action_button("ВЫБРАНО", false, Callable()))
    elif owned:
        row.add_child(_action_button("ВЫБРАТЬ", true, _on_background_pressed.bind(id)))
    else:
        row.add_child(_action_button("КУПИТЬ",
            GameState.total_coins >= GameState.background_cost(id), _on_background_pressed.bind(id)))

func _add_music_card(id: String) -> void:
    var row := _make_card()
    var note := Label.new()
    note.text = "♪"
    note.add_theme_font_size_override("font_size", 30)
    note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
    note.custom_minimum_size = Vector2(56, 56)
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(note)
    var owned := GameState.is_music_owned(id)
    var selected := GameState.selected_music == id
    var info := "Цена: %d монет" % GameState.music_cost(id)
    if selected:
        info = "Выбрано"
    elif owned:
        info = "Куплено"
    row.add_child(_text_column(GameState.music_name(id), info))
    if selected:
        row.add_child(_action_button("ВЫБРАНО", false, Callable()))
    elif owned:
        row.add_child(_action_button("ВЫБРАТЬ", true, _on_music_pressed.bind(id)))
    else:
        row.add_child(_action_button("КУПИТЬ",
            GameState.total_coins >= GameState.music_cost(id), _on_music_pressed.bind(id)))

func _on_music_pressed(id: String) -> void:
    var ok := false
    if GameState.is_music_owned(id):
        ok = GameState.select_music(id)
    else:
        ok = GameState.buy_music(id)
    Audio.play_sfx("powerup" if ok else "click")
    if ok:
        Audio.play_music(GameState.music_track("menu"))
    _apply_seasonal_theme()
    _update_menu_coins()
    _rebuild_shop.call_deferred()

func _buy_upgrade(id: String) -> void:
    if GameState.buy_upgrade(id):
        Audio.play_sfx("powerup")
        _update_menu_coins()
    else:
        Audio.play_sfx("click")
    _rebuild_shop.call_deferred()

func _on_skin_pressed(id: String) -> void:
    var ok := GameState.select_skin(id) if GameState.is_skin_owned(id) else GameState.buy_skin(id)
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_skin()
    _update_menu_coins()
    _rebuild_shop.call_deferred()

func _on_background_pressed(id: String) -> void:
    var ok := false
    if GameState.is_background_owned(id):
        ok = GameState.select_background(id)
    else:
        ok = GameState.buy_background(id)
    Audio.play_sfx("powerup" if ok else "click")
    _apply_seasonal_theme()
    _update_menu_coins()
    _rebuild_shop.call_deferred()

func _add_effect_card(id: String) -> void:
    var row := _make_card()
    var icon := Label.new()
    icon.text = "✦"
    icon.add_theme_font_size_override("font_size", 26)
    icon.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0))
    icon.custom_minimum_size = Vector2(56, 56)
    icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(icon)
    var owned := GameState.is_effect_owned(id)
    var selected := GameState.selected_effect == id
    var info := "Цена: %d монет" % GameState.effect_cost(id)
    if selected:
        info = "Выбрано"
    elif owned:
        info = "Куплено"
    row.add_child(_text_column(GameState.effect_name(id), info))
    if selected:
        row.add_child(_action_button("ВЫБРАНО", false, Callable()))
    elif owned:
        row.add_child(_action_button("ВЫБРАТЬ", true, _on_effect_pressed.bind(id)))
    else:
        row.add_child(_action_button("КУПИТЬ",
            GameState.total_coins >= GameState.effect_cost(id), _on_effect_pressed.bind(id)))

func _on_effect_pressed(id: String) -> void:
    var ok := false
    if GameState.is_effect_owned(id):
        ok = GameState.select_effect(id)
    else:
        ok = GameState.buy_effect(id)
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_coins()
    _rebuild_shop.call_deferred()

func _open_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = true
    $Settings/BackButton.grab_focus()

func _close_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = false
    $Content/SettingsButton.grab_focus()

func _open_reset_dialog() -> void:
    Audio.play_sfx("click")
    reset_confirm.visible = true
    $ResetConfirm/Card/Cancel.grab_focus()

func _close_reset_dialog() -> void:
    if not reset_confirm.visible:
        return
    Audio.play_sfx("click")
    reset_confirm.visible = false
    $Settings/ResetButton.grab_focus()

func _on_reset_confirmed() -> void:
    reset_confirm.visible = false
    GameState.reset_progress()
    Audio.play_sfx("powerup")
    best_label.text = "Лучший результат: %d м" % GameState.best_height
    _update_menu_coins()
    _update_menu_skin()
    $Settings/ResetButton.grab_focus()

func _on_music_changed(value: float) -> void:
    Audio.set_music_volume(value)
    _update_volume_labels()

func _on_sfx_changed(value: float) -> void:
    Audio.set_sfx_volume(value)
    _update_volume_labels()

func _update_volume_labels() -> void:
    music_value.text = "Музыка: %d%%" % int(round(music_slider.value * 100.0))
    sfx_value.text = "Звуки: %d%%" % int(round(sfx_slider.value * 100.0))
