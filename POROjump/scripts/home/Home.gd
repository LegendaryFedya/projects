extends CanvasLayer
class_name Home

## Cosy home screen: buy food, drag it into Poro's mouth, feed him to grow.

signal closed()

const FOOD_TEXTURES := {
    "cookie": preload("res://assets/ui/food_cookie.svg"),
    "burger": preload("res://assets/ui/food_burger.svg"),
    "cake": preload("res://assets/ui/food_cake.svg"),
}
const PORO_BASE_SCALE := 2.4
const PORO_FEET_Y := 993.6

@onready var poro_sprite: Sprite2D = $Poro
@onready var coin_label: Label = $CoinsLabel
@onready var menu_panel: Control = $SideMenu
@onready var tray: HBoxContainer = $Tray/Items

var drag_id: String = ""
var drag_ghost: TextureRect = null

func _ready() -> void:
    var skin := GameState.skin_texture(GameState.selected_skin)
    if skin != null:
        poro_sprite.texture = skin
    _apply_poro_scale()

    $CloseButton.pressed.connect(_close)
    $MenuToggle.pressed.connect(_toggle_menu)
    $SideMenu/Close.pressed.connect(_toggle_menu)
    for id in GameState.FOOD.keys():
        var button: Button = $SideMenu/Panel.get_node("Buy_%s" % id)
        button.pressed.connect(_buy_food.bind(id))
    _refresh()

func _close() -> void:
    closed.emit()

func _toggle_menu() -> void:
    menu_panel.visible = not menu_panel.visible

func _buy_food(id: String) -> void:
    var ok := GameState.buy_food(id)
    Audio.play_sfx("powerup" if ok else "click")
    _refresh()

func _apply_poro_scale() -> void:
    var skin_scale: float = Poro.SKIN_SCALES.get(GameState.selected_skin, 1.0)
    var scale_value := PORO_BASE_SCALE * skin_scale * GameState.poro_feed_scale()
    poro_sprite.scale = Vector2(scale_value, scale_value)
    poro_sprite.position.y = PORO_FEET_Y - 64.0 * scale_value

func _refresh() -> void:
    coin_label.text = "Монеты: %d" % GameState.total_coins
    for id in GameState.FOOD.keys():
        var label: Label = $SideMenu/Panel.get_node("Info_%s" % id)
        label.text = "%s\n%d монет • %d ед. • у тебя: %d" % [
            GameState.food_name(id), GameState.food_cost(id), GameState.food_units(id),
            int(GameState.food_inventory.get(id, 0))]
        var button: Button = $SideMenu/Panel.get_node("Buy_%s" % id)
        button.disabled = GameState.total_coins < GameState.food_cost(id)
    _rebuild_tray()

func _rebuild_tray() -> void:
    for child in tray.get_children():
        tray.remove_child(child)
        child.queue_free()
    for id in GameState.FOOD.keys():
        var count: int = int(GameState.food_inventory.get(id, 0))
        for _i in mini(count, 6):
            tray.add_child(_make_food_icon(id))

func _make_food_icon(id: String, clickable: bool = true) -> TextureRect:
    var icon := TextureRect.new()
    icon.texture = FOOD_TEXTURES.get(id, null)
    icon.custom_minimum_size = Vector2(66, 66)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    if clickable:
        icon.gui_input.connect(_on_food_input.bind(id, icon))
    else:
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return icon

func _on_food_input(event: InputEvent, id: String, icon: TextureRect) -> void:
    if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
        return
    if int(GameState.food_inventory.get(id, 0)) <= 0:
        return
    drag_id = id
    drag_ghost = _make_food_icon(id, false)
    drag_ghost.size = Vector2(72, 72)
    drag_ghost.z_index = 50
    add_child(drag_ghost)
    _move_ghost(event.position)
    icon.modulate = Color(1, 1, 1, 0.35)
    get_viewport().set_input_as_handled()

func _move_ghost(point: Vector2) -> void:
    if drag_ghost != null:
        drag_ghost.position = point - drag_ghost.size / 2.0

func _input(event: InputEvent) -> void:
    if drag_ghost == null:
        return
    if event is InputEventMouseMotion:
        _move_ghost(event.position)
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        if _mouth_rect().has_point(event.position):
            _feed(drag_id)
        drag_ghost.queue_free()
        drag_ghost = null
        drag_id = ""
        _refresh()
        get_viewport().set_input_as_handled()

func _feed(id: String) -> bool:
    if not GameState.consume_food(id):
        return false
    Audio.play_sfx("powerup")
    _apply_poro_scale()
    return true

func _mouth_rect() -> Rect2:
    var scale_value := poro_sprite.scale.x
    var center := poro_sprite.global_position
    return Rect2(center + Vector2(-40.0, 8.0) * scale_value, Vector2(80.0, 70.0) * scale_value)
