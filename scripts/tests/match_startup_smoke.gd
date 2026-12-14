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
    # CharacterBody3D.is_on_floor() can be false on the exact frame a steep DEM
    # triangle changes its contact normal. Verify the actual ground gap with a
    # physics ray instead of treating that one-frame state as a fall-through.
    var ground_query := PhysicsRayQueryParameters3D.create(
        spawned_player.global_position + Vector3.UP * 0.25,
        spawned_player.global_position + Vector3.DOWN * 20.0,
        1
    )
    ground_query.exclude = [spawned_player.get_rid()]
    var ground_hit := spawned_player.get_world_3d().direct_space_state.intersect_ray(ground_query)
    var terrain_body_count := 0
    var terrain_shape_count := 0
    for body in scene.find_children("*", "StaticBody3D", true, false):
        if str(body.name).begins_with("BiharTerrainChunkCollision_"):
            terrain_body_count += 1
            var shape_node := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
            if shape_node != null and shape_node.shape != null:
                terrain_shape_count += 1
    var sampled_ground_y := 0.0
    var terrain_node := scene.get_node_or_null("BihtaDEMDrivenTerrain")
    if terrain_node != null and terrain_node.has_method("get_height_at_local_position"):
        sampled_ground_y = float(terrain_node.call("get_height_at_local_position", spawned_player.global_position.x, spawned_player.global_position.z))
    print("MATCH_STARTUP: terrain bodies=", terrain_body_count, " valid_shapes=", terrain_shape_count,
        " sampled_ground_y=", sampled_ground_y, " player_y=", spawned_player.global_position.y,
        " ray_hit=", not ground_hit.is_empty())
    _check(terrain_body_count == 16 and terrain_shape_count == 16, "all 16 DEM terrain chunks register non-empty collision shapes")
    _check(not ground_hit.is_empty(), "terrain collision is reachable beneath the spawned player within 20 metres")
    if not ground_hit.is_empty():
        var ground_gap: float = spawned_player.global_position.y - float(ground_hit.position.y)
        print("MATCH_STARTUP: ground collider=", ground_hit.collider.name, " hit_y=", ground_hit.position.y,
            " ground gap=", ground_gap, " floor_contact=", spawned_player.is_on_floor())
        _check(ground_gap >= -0.1 and ground_gap <= 1.35, "player remains within capsule-height of the ground")
        _check(absf(float(ground_hit.position.y) - sampled_ground_y) <= 0.35, "physics collision height matches the sampled DEM surface")
    print("MATCH_STARTUP: player spawn verified at ", spawned_player.global_position)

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
