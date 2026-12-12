extends Node2D

func _ready() -> void:
    call_deferred("_run")

func _run() -> void:
    GameState.total_coins = 1000
    GameState.buy_food("cookie")
    GameState.buy_food("burger")
    GameState.buy_food("cake")
    var main := (preload("res://scenes/main/Main.tscn") as PackedScene).instantiate() as Main
    add_child(main)
    await get_tree().process_frame
    var menu := main.get_node("UILayer/MainMenu") as MainMenu
    menu._open_home()
    menu.home_screen._toggle_menu()
    var bg := menu.home_screen.get_node("Background") as TextureRect
    print("HOME BG texture=", bg.texture, " size=", bg.size, " visible=", bg.visible, " z=", bg.z_index)
    for _i in range(6):
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("C:/Users/Admin/AppData/Local/Temp/opencode/home.png")
    get_tree().quit()
