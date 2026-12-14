extends SceneTree
## Graceful startup/shutdown check for the offline match scene.

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("MATCH_STARTUP_FAIL: " + message)
        quit(1)

func _run() -> void:
    print("MATCH_STARTUP: loading scene")
    var packed: PackedScene = load("res://scenes/gameplay/test_ground.tscn")
    _check(packed != null, "offline match scene resource loads")
    var scene := packed.instantiate()
    root.add_child(scene)
    await process_frame
    _check(scene.get("player") != null, "player spawns in offline match")
    _check(scene.get("vehicle") != null, "practice vehicle spawns in offline match")
    _check(scene.get("safe_zone") != null, "safe zone spawns in offline match")
    _check(root.get_node_or_null("AudioManager") != null, "AudioManager autoload is available")
    print("MATCH_STARTUP: gameplay nodes ready")
    # Give terrain collision and CharacterBody3D floor snapping time to settle.
    # This catches the reported deploy/spawn fall-through instead of only
    # checking that the scene can be instantiated.
    await create_timer(2.0).timeout
    var spawned_player: CharacterBody3D = scene.get("player")
    _check(is_instance_valid(spawned_player), "spawned player remains valid after settling")
    _check(spawned_player.global_position.is_finite(), "player spawn position remains finite")
    _check(spawned_player.global_position.y > -10.0, "player does not fall through the training map")
    _check(spawned_player.is_on_floor(), "player settles onto the ground after spawn")
    print("MATCH_STARTUP: player grounded at ", spawned_player.global_position)

    # Stop procedural playback while the autoload is still alive, then allow
    # Godot's audio server two frames to release playback/resource references.
    var audio_manager: Node = root.get_node("AudioManager")
    audio_manager.call("shutdown_audio")
    await process_frame
    await process_frame
    print("MATCH_STARTUP: audio shutdown complete")

    scene.queue_free()
    await process_frame
    await process_frame
    audio_manager.call("shutdown_audio")
    await process_frame
    print("MATCH_STARTUP_PASS")
    quit(0)
