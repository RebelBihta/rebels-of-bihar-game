extends SceneTree
## Boots the launch screen and shuts generated audio down before exiting.

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/boot/main_menu.tscn")
    if packed == null:
        push_error("MAIN_MENU_SMOKE_FAIL: main menu scene could not load")
        quit(1)
        return
    var scene := packed.instantiate()
    root.add_child(scene)
    # Preserve the former three-second startup window without force-killing
    # the process while the lobby music stream is active.
    for frame_index in range(200):
        await process_frame
    var audio_manager := root.get_node_or_null("AudioManager")
    if audio_manager != null:
        audio_manager.call("shutdown_audio")
    await process_frame
    root.remove_child(scene)
    scene.free()
    await process_frame
    await process_frame
    print("MAIN_MENU_SMOKE_PASS")
    quit(0)
