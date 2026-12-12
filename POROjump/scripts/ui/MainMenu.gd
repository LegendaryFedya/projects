extends CanvasLayer
class_name MainMenu

signal play_pressed()

const CHEAT_SCENE := preload("res://scenes/ui/CheatMenu.tscn")
const HOME_SCENE := preload("res://scenes/home/Home.tscn")
const CLASSIC_BACKGROUND_PREVIEW := preload("res://assets/background/map.png")
const XMAS_MENU_BACKGROUND := preload("res://assets/background/xmas_menu.svg")
const MUSIC_ICON := preload("res://assets/ui/music.svg")
const SPARK_ICON := preload("res://assets/ui/spark.svg")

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
@onready var snow: Node2D = $Snow
<<<<<<< HEAD
@onready var reset_root: ColorRect = $ResetConfirm

var started: bool = false
var cheat_menu: CheatMenu = null
var snowflakes: Array[Dictionary] = []
var upgrades_section: Control = null
var spin_icon: Label = null
var reveal_layer: CanvasLayer = null
var shop_upgrades_only: bool = false
var home_screen: Home = null
=======
@onready var reset_confirm: ColorRect = $ResetConfirm

var started: bool = false
var snowflakes: Array[Dictionary] = []
>>>>>>> c0c5012034e8d756eea956a9c03a3a39b91b2f91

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
    $Content/ShopButton.pressed.connect(_open_shop.bind(false))
    $Content/UpgradeButton.pressed.connect(_open_shop.bind(true))
    $Content/SettingsButton.pressed.connect(_open_settings)
    $Content/ExitButton.pressed.connect(_on_exit_pressed)
    $Content/HomeButton.pressed.connect(_open_home)
    $Content/CheatButton.pressed.connect(_toggle_cheat)
    $Settings/BackButton.pressed.connect(_close_settings)
    $Settings/ResetButton.pressed.connect(_open_reset)
    $ResetConfirm/Card/ResetButton.pressed.connect(_confirm_reset)
    $ResetConfirm/Card/Cancel.pressed.connect(_close_reset)
    $Shop/BackButton.pressed.connect(_close_shop)
    music_slider.value = Audio.music_volume
    sfx_slider.value = Audio.sfx_volume
    music_slider.value_changed.connect(_on_music_changed)
    sfx_slider.value_changed.connect(_on_sfx_changed)
    _update_volume_labels()
    $Content/PlayButton.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
        _toggle_cheat()
        return
    if cheat_menu != null:
        return
    if home_screen != null:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_home()
        return
    if shop_root.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_shop()
        return
    if reset_root.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            _close_reset()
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
    if started or settings_root.visible or shop_root.visible or reset_root.visible or cheat_menu != null or home_screen != null:
        return
    Audio.play_sfx("click")
    started = true
    play_pressed.emit()

func _on_exit_pressed() -> void:
    Audio.play_sfx("click")
    get_tree().quit()

func _open_shop(focus_upgrades: bool = false) -> void:
    Audio.play_sfx("click")
    shop_upgrades_only = focus_upgrades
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
    if spin_icon != null and shop_root.visible:
        spin_icon.rotation += delta * 0.9
        var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.07
        spin_icon.scale = Vector2(pulse, pulse)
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

# --- Shop building --------------------------------------------------------

func _rebuild_shop() -> void:
    shop_coins.text = "Монеты: %d   Кристаллы: %d" % [GameState.total_coins, GameState.crystals]
    for child in shop_content.get_children():
        shop_content.remove_child(child)
        child.queue_free()
    if shop_upgrades_only:
        upgrades_section = _add_section("ПРОКАЧКА")
        for id in GameState.UPGRADES.keys():
            _add_upgrade_card(id)
        return
    _add_section("КРУТКА")
    _add_spin_card()
    _add_section("МАГАЗИН ЗА КРИСТАЛЛ")
    for id in GameState.SKINS.keys():
        _add_crystal_card("skin", id, GameState.skin_name(id))
    for id in GameState.BACKGROUNDS.keys():
        _add_crystal_card("background", id, GameState.background_name(id))
    for id in GameState.MUSIC.keys():
        _add_crystal_card("music", id, GameState.music_name(id))
    for id in GameState.FLIGHT_EFFECTS.keys():
        _add_crystal_card("effect", id, GameState.effect_name(id))

func _add_section(title: String) -> Control:
    var label := Label.new()
    label.text = title
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
    label.custom_minimum_size = Vector2(0, 30)
    shop_content.add_child(label)
    var line := HSeparator.new()
    line.modulate = Color(0.78, 0.65, 0.38, 0.55)
    shop_content.add_child(line)
    return label

func _make_card(tint: Color = Color(0.78, 0.65, 0.38, 0.55)) -> HBoxContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.04, 0.11, 0.22, 0.98)
    style.border_color = tint
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.shadow_color = Color(0, 0, 0, 0.4)
    style.shadow_size = 6
    style.content_margin_left = 10
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    style.content_margin_right = 18
    panel.add_theme_stylebox_override("panel", style)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    panel.add_child(row)
    shop_content.add_child(panel)
    return row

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

func _button_style(disabled: bool) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.06, 0.09, 0.14, 0.9) if disabled else Color(0.02, 0.13, 0.22, 0.96)
    style.border_color = Color(0.45, 0.45, 0.5, 0.6) if disabled else Color(0.78, 0.65, 0.38)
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
    button.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.64))
    button.add_theme_stylebox_override("normal", _button_style(not enabled))
    button.add_theme_stylebox_override("hover", _button_style(not enabled))
    button.add_theme_stylebox_override("pressed", _button_style(not enabled))
    button.add_theme_stylebox_override("disabled", _button_style(true))
    if action.is_valid():
        button.pressed.connect(action)
    return button

func _add_spin_card() -> void:
    var row := _make_card(Color(0.75, 0.5, 1.0, 0.7))
    spin_icon = Label.new()
    spin_icon.text = "✦"
    spin_icon.add_theme_font_size_override("font_size", 30)
    spin_icon.add_theme_color_override("font_color", Color(0.85, 0.6, 1.0))
    spin_icon.custom_minimum_size = Vector2(56, 56)
    spin_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    spin_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(spin_icon)
    var info := "До кристалла: %d круток • %d дублей" % [GameState.spins_until_crystal(), GameState.duplicates_until_crystal()]
    row.add_child(_text_column("Волшебная крутка", info, "◆ Кристаллов: %d" % GameState.crystals))
    row.add_child(_action_button("КРУТКА: %d" % GameState.SPIN_COST,
        GameState.total_coins >= GameState.SPIN_COST, _on_spin))

func _add_upgrade_card(id: String) -> void:
    var row := _make_card()
    var icon := Label.new()
    icon.text = "+"
    icon.add_theme_font_size_override("font_size", 26)
    icon.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0))
    icon.custom_minimum_size = Vector2(56, 56)
    icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(icon)
    var level := GameState.upgrade_level(id)
    var maximum := GameState.max_level(id)
    var info := upgrade_info(id)
    var level_text := "Ур. %d/%d" % [level, maximum]
    if level < maximum:
        level_text += " • %d монет" % GameState.upgrade_cost(id)
    var info_box := VBoxContainer.new()
    info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info_box.add_theme_constant_override("separation", 3)
    info_box.add_child(_text_column(String(GameState.UPGRADES[id].name), info, level_text))
    var bar := ProgressBar.new()
    bar.min_value = 0.0
    bar.max_value = maxf(1.0, float(maximum))
    bar.value = float(level)
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(0.0, 8.0)
    var fill := StyleBoxFlat.new()
    fill.bg_color = Color(1.0, 0.85, 0.5)
    fill.set_corner_radius_all(4)
    var back := StyleBoxFlat.new()
    back.bg_color = Color(0.02, 0.05, 0.10)
    back.set_corner_radius_all(4)
    bar.add_theme_stylebox_override("fill", fill)
    bar.add_theme_stylebox_override("background", back)
    info_box.add_child(bar)
    row.add_child(info_box)
    if level >= maximum:
        row.add_child(_action_button("МАКС", false, Callable()))
    else:
        row.add_child(_action_button("УЛУЧШИТЬ", GameState.can_buy_upgrade(id), _on_upgrade.bind(id)))

func upgrade_info(id: String) -> String:
    match id:
        "jump":
            return "Прыжок: +%d%%" % int((GameState.jump_multiplier() - 1.0) * 100.0)
        "coin_spawn":
            return "Монеты: %d%% рядов" % int(GameState.coin_spawn_chance() * 100.0)
        "krag_stomp":
            return "Krag: " + ("можно убить" if GameState.can_stomp_krag() else "нельзя убить")
        "item_spawn":
            return "Предметы: %.1f%%" % (GameState.item_spawn_chance() * 100.0)
        "coin_multiplier":
            return "Все монеты: x%.1f" % GameState.passive_multiplier()
        "extra_life":
            return "Доп. жизнь: " + ("есть" if GameState.has_extra_life() else "нет")
        "rocketbelt":
            return "Высота: %d" % int(GameState.rocketbelt_height())
        "magnet":
            return "Магнит: %d с" % int(GameState.magnet_seconds())
        "cull":
            return "Cull: %d с, x%d" % [int(GameState.cull_seconds()), GameState.cull_multiplier()]
    return ""

func _cosmetic_texture(category: String, id: String) -> Texture2D:
    if category == "skin":
        return GameState.skin_texture(id)
    if category == "background":
        var texture := GameState.background_texture(id)
        return texture if texture != null else CLASSIC_BACKGROUND_PREVIEW
    if category == "music":
        return MUSIC_ICON
    return SPARK_ICON

func _preview_icon(category: String, id: String, size: float, tint: Color) -> Control:
    var texture := _cosmetic_texture(category, id)
    if texture == null:
        var glyph := Label.new()
        glyph.text = "◆" if category == "skin" else ("▣" if category == "background" else ("♪" if category == "music" else "✦"))
        glyph.add_theme_font_size_override("font_size", int(size * 0.5))
        glyph.add_theme_color_override("font_color", tint)
        glyph.custom_minimum_size = Vector2(size, size)
        glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        return glyph
    var rect := TextureRect.new()
    rect.texture = texture
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    rect.custom_minimum_size = Vector2(size, size)
    if category == "music" or category == "effect":
        rect.modulate = tint
    return rect

func _add_crystal_card(category: String, id: String, name: String) -> void:
    var tint := Color(0.75, 0.45, 1.0, 0.75)
    if category == "background":
        tint = Color(0.3, 0.8, 1.0, 0.7)
    elif category == "music":
        tint = Color(0.4, 1.0, 0.6, 0.7)
    elif category == "effect":
        tint = Color(1.0, 0.55, 0.25, 0.7)
    var row := _make_card(tint)
    row.add_child(_preview_icon(category, id, 56.0, tint))
    var owned := GameState.is_cosmetic_owned(category, id)
    var selected := owned and _is_selected(category, id)
    var info := "Нужен 1 кристалл" if not owned else ("Выбрано" if selected else "Куплено")
    row.add_child(_text_column(name, info))
    if selected:
        row.add_child(_action_button("ВЫБРАНО", false, Callable()))
    elif owned:
        row.add_child(_action_button("ВЫБРАТЬ", true, _select_cosmetic.bind(category, id)))
    else:
        row.add_child(_action_button("ЗА КРИСТАЛЛ", GameState.crystals > 0, _on_crystal.bind(category, id)))

func _is_selected(category: String, id: String) -> bool:
    if category == "skin":
        return GameState.selected_skin == id
    if category == "background":
        return GameState.selected_background == id
    if category == "music":
        return GameState.selected_music == id
    return GameState.selected_effect == id

func _select_cosmetic(category: String, id: String) -> void:
    var ok := false
    if category == "skin":
        ok = GameState.select_skin(id)
    elif category == "background":
        ok = GameState.select_background(id)
    elif category == "music":
        ok = GameState.select_music(id)
    else:
        ok = GameState.select_effect(id)
    if ok and category == "music":
        Audio.play_music(GameState.music_track("menu"))
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_skin()
    _apply_seasonal_theme()
    _rebuild_shop.call_deferred()

func _on_spin() -> void:
    var result: Dictionary = GameState.spin()
    if not bool(result.get("ok", false)):
        Audio.play_sfx("click")
        return
    if bool(result.get("duplicate", false)):
        Audio.play_sfx("click")
    else:
        Audio.play_sfx("powerup")
    if bool(result.get("crystal", false)):
        Audio.play_sfx("powerup")
    shop_coins.text = "Монеты: %d   Кристаллы: %d" % [GameState.total_coins, GameState.crystals]
    _update_menu_coins()
    _update_menu_skin()
    _apply_seasonal_theme()
    _rebuild_shop.call_deferred()
    _show_reveal(result)

func _show_reveal(result: Dictionary) -> void:
    _close_reveal()
    var category: String = String(result.get("category", ""))
    var item_name: String = String(result.get("name", "??"))
    var rarity_text := "НОВОЕ!"
    var tint := Color(0.75, 0.5, 1.0)
    if bool(result.get("duplicate", false)):
        rarity_text = "ДУБЛИКАТ"
        tint = Color(0.6, 0.65, 0.75)
    if bool(result.get("crystal", false)):
        rarity_text = "+ ФИОЛЕТОВЫЙ КРИСТАЛЛ"
        tint = Color(0.8, 0.45, 1.0)
    if category == "background":
        tint = Color(0.3, 0.85, 1.0)
    elif category == "music":
        tint = Color(0.4, 1.0, 0.6)
    elif category == "effect":
        tint = Color(1.0, 0.6, 0.3)

    reveal_layer = CanvasLayer.new()
    reveal_layer.layer = 25
    reveal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(reveal_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.01, 0.02, 0.06, 0.92)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    reveal_layer.add_child(dim)
    _play_reveal_effects(tint)

    var card := PanelContainer.new()
    var card_style := StyleBoxFlat.new()
    card_style.bg_color = Color(0.04, 0.10, 0.20)
    card_style.border_color = tint
    card_style.set_border_width_all(4)
    card_style.set_corner_radius_all(16)
    card_style.shadow_color = Color(tint.r, tint.g, tint.b, 0.5)
    card_style.shadow_size = 24
    card_style.content_margin_left = 30
    card_style.content_margin_right = 30
    card_style.content_margin_top = 24
    card_style.content_margin_bottom = 24
    card.add_theme_stylebox_override("panel", card_style)
    card.anchor_left = 0.5
    card.anchor_top = 0.5
    card.offset_left = -170.0
    card.offset_right = 170.0
    card.offset_top = -180.0
    card.offset_bottom = 180.0
    reveal_layer.add_child(card)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    card.add_child(column)
    var caption := Label.new()
    caption.text = "НАГРАДА КРУТКИ"
    caption.add_theme_font_size_override("font_size", 18)
    caption.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(caption)
    var icon := _preview_icon(category, String(result.get("id", "")), 110.0, tint)
    icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    column.add_child(icon)
    var name_label := Label.new()
    name_label.text = item_name
    name_label.add_theme_font_size_override("font_size", 24)
    name_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
    name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(name_label)
    var rarity_label := Label.new()
    rarity_label.text = rarity_text
    rarity_label.add_theme_font_size_override("font_size", 16)
    rarity_label.add_theme_color_override("font_color", tint)
    rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(rarity_label)
    var continue_button := _action_button("ПРОДОЛЖИТЬ", true, _close_reveal)
    continue_button.custom_minimum_size = Vector2(240, 44)
    column.add_child(continue_button)

    card.scale = Vector2(0.2, 0.2)
    var tween := create_tween()
    tween.tween_property(card, "scale", Vector2.ONE, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
    var icon_tween := create_tween()
    icon_tween.tween_property(icon, "rotation", TAU * 2.0, 0.7).set_ease(Tween.EASE_OUT)
    continue_button.grab_focus()

func _play_reveal_effects(tint: Color) -> void:
    var screen: Vector2 = $Content.get_viewport_rect().size
    var center: Vector2 = screen / 2.0

    var flash := ColorRect.new()
    flash.color = Color(tint.r, tint.g, tint.b, 0.4)
    flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    reveal_layer.add_child(flash)
    var flash_tween := create_tween()
    flash_tween.tween_property(flash, "modulate:a", 0.0, 0.6)

    for i in range(12):
        var ray := ColorRect.new()
        ray.color = Color(tint.r, tint.g, tint.b, 0.55)
        ray.size = Vector2(150.0, 4.0)
        ray.position = center - Vector2(0.0, 2.0)
        ray.rotation = float(i) * TAU / 12.0
        ray.pivot_offset = Vector2(0.0, 2.0)
        reveal_layer.add_child(ray)
        var ray_tween := create_tween()
        ray_tween.tween_property(ray, "scale:x", 0.2, 0.05)
        ray_tween.chain().tween_property(ray, "scale:x", 1.6, 0.5)
        ray_tween.parallel().tween_property(ray, "modulate:a", 0.0, 0.55)
        ray_tween.tween_callback(ray.queue_free)

    for _i in range(26):
        var sparkle := ColorRect.new()
        sparkle.color = colors_for_sparks.pick_random()
        sparkle.size = Vector2(randf_range(3.0, 7.0), randf_range(3.0, 7.0))
        sparkle.position = center + Vector2(randf_range(-40.0, 40.0), randf_range(-40.0, 40.0))
        reveal_layer.add_child(sparkle)
        var sparkle_tween := create_tween()
        sparkle_tween.tween_property(sparkle, "position",
            sparkle.position + Vector2(randf_range(-190.0, 190.0), randf_range(-190.0, 190.0)), 0.7)
        sparkle_tween.parallel().tween_property(sparkle, "rotation", randf_range(-5.0, 5.0), 0.7)
        sparkle_tween.parallel().tween_property(sparkle, "modulate:a", 0.0, 0.7)
        sparkle_tween.tween_callback(sparkle.queue_free)

var colors_for_sparks: Array[Color] = [
    Color(1, 0.88, 0.5), Color(0.6, 0.9, 1), Color(1, 0.5, 0.6), Color(0.75, 0.5, 1),
]

func _close_reveal() -> void:
    if reveal_layer == null:
        return
    remove_child(reveal_layer)
    reveal_layer.queue_free()
    reveal_layer = null

func _on_upgrade(id: String) -> void:
    var ok := GameState.buy_upgrade(id)
    Audio.play_sfx("powerup" if ok else "click")
    _update_menu_coins()
    _rebuild_shop.call_deferred()

func _on_crystal(category: String, id: String) -> void:
    var ok := GameState.buy_with_crystal(category, id)
    Audio.play_sfx("powerup" if ok else "click")
    if ok:
        _select_cosmetic(category, id)
    _rebuild_shop.call_deferred()

# --- Other menus ----------------------------------------------------------

func _open_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = true
    $Settings/BackButton.grab_focus()

func _close_settings() -> void:
    Audio.play_sfx("click")
    settings_root.visible = false
    $Content/SettingsButton.grab_focus()

func _open_home() -> void:
    if home_screen != null:
        return
    Audio.play_sfx("click")
    home_screen = HOME_SCENE.instantiate() as Home
    home_screen.closed.connect(_close_home)
    add_child(home_screen)

func _close_home() -> void:
    if home_screen == null:
        return
    remove_child(home_screen)
    home_screen.queue_free()
    home_screen = null
    _update_menu_coins()

func _open_reset() -> void:
    Audio.play_sfx("click")
    reset_root.visible = true
    $ResetConfirm/Card/ResetButton.grab_focus()

func _close_reset() -> void:
    Audio.play_sfx("click")
    reset_root.visible = false
    $Settings/ResetButton.grab_focus()

func _confirm_reset() -> void:
    GameState.reset_progress()
    Audio.play_sfx("powerup")
    _close_reset()
    _update_menu_coins()
    _update_menu_skin()
    _apply_seasonal_theme()
    best_label.text = "Лучший результат: %d м" % GameState.best_height

func _on_music_changed(value: float) -> void:
    Audio.set_music_volume(value)
    _update_volume_labels()

func _on_sfx_changed(value: float) -> void:
    Audio.set_sfx_volume(value)
    _update_volume_labels()

func _update_volume_labels() -> void:
    music_value.text = "Музыка: %d%%" % int(round(music_slider.value * 100.0))
    sfx_value.text = "Звуки: %d%%" % int(round(sfx_slider.value * 100.0))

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
