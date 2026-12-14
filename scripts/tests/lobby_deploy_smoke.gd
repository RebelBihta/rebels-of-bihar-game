extends SceneTree
## Verifies the playable lobby controls and its real Deploy scene transition.

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("LOBBY_DEPLOY_FAIL: " + message)
        quit(1)

func _run() -> void:
    print("LOBBY_DEPLOY: loading lobby")
    var packed: PackedScene = load("res://scenes/lobby/lobby.tscn")
    _check(packed != null, "lobby scene resource loads")
    var lobby := packed.instantiate()
    root.add_child(lobby)
    await process_frame
    _check(lobby.get("_selected_team") == "SOLO", "Solo is the default queue selection")

    var squad_button := lobby.get("_team_buttons").get("SQUAD") as Button
    _check(squad_button != null and not squad_button.disabled, "Squad selection is available")
    squad_button.emit_signal("pressed")
    await process_frame
    _check(lobby.get("_selected_team") == "SQUAD", "Squad selection updates the lobby state")
    _check(str(lobby.get("_mode_hint").text).begins_with("SQUAD"), "Squad selection updates its mode description")

    var ranked_button: Button
    for button in lobby.find_children("*", "Button", true, false):
        if str(button.text).begins_with("RANKED"):
            ranked_button = button
            break
    _check(ranked_button != null and ranked_button.disabled, "Ranked stays visibly locked without online matchmaking")

    var deploy_button: Button
    for button in lobby.find_children("*", "Button", true, false):
        if str(button.text).begins_with("DEPLOY"):
            deploy_button = button
            break
    _check(deploy_button != null and not deploy_button.disabled, "Deploy button is available")
    print("LOBBY_DEPLOY: selection and queue checks passed")
    deploy_button.emit_signal("pressed")
    await create_timer(1.25).timeout

    var gameplay := root.get_node_or_null("TestGround")
    _check(gameplay != null, "Deploy transitions from lobby into the gameplay scene")
    _check(gameplay.get("player") != null, "deployed gameplay scene creates the player")
    _check(gameplay.get("vehicle") != null, "deployed gameplay scene creates the practice vehicle")
    var audio_manager: Node = root.get_node("AudioManager")
    audio_manager.call("shutdown_audio")
    gameplay.queue_free()
    await process_frame
    await process_frame
    audio_manager.call("shutdown_audio")
    await process_frame
    print("LOBBY_DEPLOY_PASS")
    quit(0)
