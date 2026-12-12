extends CanvasLayer
class_name Home

## Cosy home screen: buy food, drag it into Poro's mouth, feed him to grow.

signal closed()

const FOOD_TEXTURES := {
    "cookie": preload("res://assets/ui/food_cookie.svg"),
    "burger": preload("res://assets/ui/food_burger.svg"),
    "cake": preload("res://assets/ui/food_cake.svg"),
}

@onready var poro_sprite: Sprite2D = $Poro
@onready var coin_label: Label = $CoinsLabel
@onready var menu_panel: Control = $SideMenu
@onready var tray: HBoxContainer = $Tray/Items

var dragging: Dictionary = {}
var poro_base_scale: float = 2.4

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
    var scale_value := poro_base_scale * GameState.poro_feed_scale()
    poro_sprite.scale = Vector2(scale_value, scale_value)

func _refresh() -> void:
    coin_label.text = "Монеты: %d" % GameState.total_coins
    for id in GameState.FOOD.keys():
        var label: Label = $SideMenu/Panel.get_node("Info_%s" % id)
        label.text = "%d монет • %d ед. • у тебя: %d" % [
            GameState.food_cost(id), GameState.food_units(id), int(GameState.food_inventory.get(id, 0))]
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

func _make_food_icon(id: String) -> TextureRect:
    var icon := TextureRect.new()
    icon.texture = FOOD_TEXTURES.get(id, null)
    icon.custom_minimum_size = Vector2(66, 66)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.gui_input.connect(_on_food_input.bind(id, icon))
    return icon

func _on_food_input(event: InputEvent, id: String, icon: TextureRect) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        dragging = {"id": id, "node": icon}
        icon.z_index = 10
        icon.scale = Vector2(1.2, 1.2)

func _unhandled_input(event: InputEvent) -> void:
    if dragging.is_empty():
        return
    var icon: TextureRect = dragging["node"]
    if event is InputEventMouseMotion:
        icon.global_position = event.position - icon.size / 2.0
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        var mouth := Rect2(
            poro_sprite.global_position.x - 55.0 * GameState.poro_feed_scale(),
            poro_sprite.global_position.y + 10.0 * GameState.poro_feed_scale(),
            110.0 * GameState.poro_feed_scale(),
            80.0 * GameState.poro_feed_scale()
        )
        if mouth.has_point(event.position) and GameState.consume_food(String(dragging["id"])):
            Audio.play_sfx("powerup")
            _apply_poro_scale()
        dragging = {}
        _refresh()
