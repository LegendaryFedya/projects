extends Node
class_name Main

## Screen controller. Keeps the scene tree small: only one gameplay
## instance and one UI overlay are alive at a time.

const GAME_SCENE := preload("res://scenes/game/Game.tscn")
const MENU_SCENE := preload("res://scenes/ui/MainMenu.tscn")
const GAMEOVER_SCENE := preload("res://scenes/ui/GameOver.tscn")
const PAUSE_SCENE := preload("res://scenes/ui/Pause.tscn")

@onready var game_container: Node2D = $GameContainer
@onready var ui_layer: CanvasLayer = $UILayer

var current_game: Game = null
var pause_overlay: Pause = null
var esc_held: bool = false
var enter_held: bool = false

func _ready() -> void:
    # Main stays ALWAYS for input polling; the actual game must be pausable.
    game_container.process_mode = Node.PROCESS_MODE_PAUSABLE
    ui_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
    show_menu()

## Polling works even while the tree is paused (this node is PROCESS_MODE_ALWAYS).
func _process(_delta: float) -> void:
    var down := Input.is_key_pressed(KEY_ESCAPE)
    if down and not esc_held:
        _toggle_pause()
    esc_held = down

    # Enter / Space starts from the menu without relying on Control input.
    var enter_down := (Input.is_key_pressed(KEY_ENTER)
        or Input.is_key_pressed(KEY_KP_ENTER)
        or Input.is_key_pressed(KEY_SPACE))
    if enter_down and not enter_held and current_game == null and pause_overlay == null:
        start_game()
    enter_held = enter_down

func _toggle_pause() -> void:
    if current_game == null or current_game.game_ended:
        return
    if pause_overlay != null:
        _resume()
    else:
        _pause()

func _pause() -> void:
    get_tree().paused = true
    pause_overlay = PAUSE_SCENE.instantiate() as Pause
    pause_overlay.resume_pressed.connect(_resume)
    pause_overlay.menu_pressed.connect(show_menu)
    ui_layer.add_child(pause_overlay)

func _resume() -> void:
    if pause_overlay != null:
        ui_layer.remove_child(pause_overlay)
        pause_overlay.queue_free()
        pause_overlay = null
    get_tree().paused = false

func _clear() -> void:
    get_tree().paused = false
    pause_overlay = null
    for child in game_container.get_children():
        game_container.remove_child(child)
        child.queue_free()
    for child in ui_layer.get_children():
        ui_layer.remove_child(child)
        child.queue_free()
    current_game = null

func show_menu() -> void:
    _clear()
    var menu := MENU_SCENE.instantiate() as MainMenu
    menu.play_pressed.connect(start_game)
    ui_layer.add_child(menu)

func start_game() -> void:
    if current_game != null and not current_game.game_ended:
        return
    _clear()
    current_game = GAME_SCENE.instantiate() as Game
    game_container.add_child(current_game)
    current_game.game_over.connect(_on_game_over)

func _on_game_over(stats: Dictionary) -> void:
    var over := GAMEOVER_SCENE.instantiate() as GameOver
    over.retry_pressed.connect(start_game)
    over.menu_pressed.connect(show_menu)
    ui_layer.add_child(over)
    over.setup(stats)
