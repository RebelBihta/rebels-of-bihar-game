extends Node3D
## Offline match-flow prototype. This is not online matchmaking or a ranked result.

signal phase_changed(phase: String, detail: String)
signal match_won
signal match_lost

const MatchRules = preload("res://scripts/battle_royale/match_rules.gd")
const SquadmateScript = preload("res://scripts/battle_royale/squadmate.gd")

const PHASE_WAITING := "WAITING"
const PHASE_COUNTDOWN := "COUNTDOWN"
const PHASE_AIRDROP := "AIRDROP"
const PHASE_SPAWN_ISLAND := "SPAWN_ISLAND"
const PHASE_ACTIVE := "ACTIVE"
const PHASE_WON := "WON"
const PHASE_LOST := "LOST"
const COUNTDOWN_SECONDS := 12.0
const PLANE_SPEED := 12.0
const PLANE_START_X := -55.0
const PLANE_END_X := 55.0
const PLANE_ALTITUDE := 84.0
const PLANE_REAR_EXIT_OFFSET := Vector3(-2.0, -1.0, 0.0)

var phase := PHASE_WAITING
var countdown_remaining := 0.0
var player: Node3D
var remaining_bots := 0
var total_bots := 0
var plane_root: Node3D
var spawn_island_root: Node3D
var player_has_jumped := false
var plane_progress := 0.0
var plane_duration := (PLANE_END_X - PLANE_START_X) / PLANE_SPEED
var plane_material: StandardMaterial3D
var queue_mode := MatchRules.QUEUE_SOLO
var configured_team_size := 1
var eliminations := 0
var assists := 0
var survival_seconds := 0.0
var local_score := 0
var final_placement := 0
var squadmates: Array[Node] = []
var revive_target: Node
var revive_progress := 0.0
var squad_command := "FOLLOW"
var self_revive_progress := 0.0
var self_revive_origin := Vector3.ZERO
var self_revive_active := false
var player_out_of_match := false
var teammate_rescue_target: Node
var teammate_rescue_progress := 0.0
const TEAMMATE_RESCUE_DURATION := 4.0
const TEAMMATE_RESCUE_RADIUS := 2.8
const SELF_REVIVE_DURATION := 3.5
const SELF_REVIVE_MOVE_LIMIT := 1.8
const REVIVE_DURATION := 4.0
const REVIVE_RADIUS := 3.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    _build_transport_plane()
    plane_root.visible = false
    _build_spawn_island()


func _build_spawn_island() -> void:
    spawn_island_root = Node3D.new()
    spawn_island_root.name = "PreMatchSpawnIsland"
    spawn_island_root.position = Vector3(PLANE_START_X, PLANE_ALTITUDE - 1.2, 0.0)
    add_child(spawn_island_root)

    var platform := MeshInstance3D.new()
    platform.name = "SpawnIslandDeck"
    var deck_mesh := BoxMesh.new()
    deck_mesh.size = Vector3(34.0, 2.4, 28.0)
    platform.mesh = deck_mesh
    var deck_material := StandardMaterial3D.new()
    deck_material.albedo_color = Color(0.075, 0.105, 0.14)
    deck_material.metallic = 0.35
    deck_material.roughness = 0.68
    platform.material_override = deck_material
    spawn_island_root.add_child(platform)

    var border_material := StandardMaterial3D.new()
    border_material.albedo_color = Color(0.85, 0.12, 0.18)
    border_material.emission_enabled = true
    border_material.emission = Color(0.8, 0.035, 0.08)
    border_material.emission_energy_multiplier = 1.6
    for side in [-1.0, 1.0]:
        for end in [-1.0, 1.0]:
            var beacon := MeshInstance3D.new()
            beacon.name = "SpawnBeacon"
            var beacon_mesh := CylinderMesh.new()
            beacon_mesh.top_radius = 0.22
            beacon_mesh.bottom_radius = 0.3
            beacon_mesh.height = 3.0
            beacon.mesh = beacon_mesh
            beacon.material_override = border_material
            beacon.position = Vector3(side * 15.2, 1.8, end * 12.2)
            spawn_island_root.add_child(beacon)

    var collision := StaticBody3D.new()
    collision.name = "SpawnIslandCollision"
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = deck_mesh.size
    shape.shape = box
    collision.add_child(shape)
    spawn_island_root.add_child(collision)


func _build_transport_plane() -> void:
    plane_root = Node3D.new()
    plane_root.name = "OfflineTransportPlane"
    add_child(plane_root)
    plane_material = StandardMaterial3D.new()
    plane_material.albedo_color = Color(0.19, 0.22, 0.27)
    plane_material.roughness = 0.82
    _plane_box("Fuselage", Vector3(10.0, 1.0, 1.25), Vector3.ZERO)
    _plane_box("MainWing", Vector3(3.0, 0.18, 17.0), Vector3(0.0, 0.05, 0.0))
    _plane_box("TailWing", Vector3(1.5, 0.14, 6.0), Vector3(-4.1, 0.48, 0.0))
    _plane_box("TailFin", Vector3(2.0, 1.5, 0.18), Vector3(-4.1, 1.0, 0.0))
    var nose := MeshInstance3D.new()
    var nose_mesh := SphereMesh.new()
    nose_mesh.radius = 0.62
    nose_mesh.height = 1.2
    nose.mesh = nose_mesh
    nose.material_override = plane_material
    nose.name = "NoseCone"
    nose.position = Vector3(5.0, 0.0, 0.0)
    nose.scale = Vector3(1.5, 0.8, 0.8)
    plane_root.add_child(nose)
    for side in [-1.0, 1.0]:
        _plane_box("Engine_%s" % str(side), Vector3(2.0, 0.72, 0.72), Vector3(-0.2, -0.55, side * 5.0))


func _plane_box(node_name: String, size: Vector3, at: Vector3) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    var visual := MeshInstance3D.new()
    visual.name = node_name
    visual.mesh = mesh
    visual.material_override = plane_material
    visual.position = at
    plane_root.add_child(visual)


func start_match(target_player: Node3D, bots: Array, selected_queue: String = "SOLO") -> bool:
    if phase != PHASE_WAITING or not is_instance_valid(target_player):
        return false
    player = target_player
    queue_mode = MatchRules.normalize_queue(selected_queue)
    _clear_squadmates()
    configured_team_size = MatchRules.team_size(queue_mode)
    eliminations = 0
    assists = 0
    survival_seconds = 0.0
    local_score = 0
    final_placement = 0
    player_out_of_match = false
    remaining_bots = 0
    total_bots = 0
    for bot in bots:
        if not is_instance_valid(bot):
            continue
        total_bots += 1
        remaining_bots += 1
        if bot.has_signal("eliminated"):
            bot.eliminated.connect(_on_bot_eliminated)
    _spawn_squadmates()
    player_has_jumped = false
    player.set("aircraft_mode", true)
    player.global_position = Vector3(PLANE_START_X, PLANE_ALTITUDE + 0.2, 0.0)
    player.set("velocity", Vector3.ZERO)
    if player.has_signal("drop_landed"):
        player.connect("drop_landed", _on_player_landed)
    var player_stats = player.get("combat_stats")
    if player_stats != null and player_stats.has_signal("eliminated"):
        player_stats.connect("eliminated", _on_player_eliminated)
    countdown_remaining = COUNTDOWN_SECONDS
    _set_phase(PHASE_COUNTDOWN, "MATCH STARTS IN %02d" % int(ceil(countdown_remaining)))
    return true


func _process(delta: float) -> void:
    _update_revive(delta)
    _update_self_revive(delta)
    _update_teammate_rescue(delta)
    if phase == PHASE_COUNTDOWN:
        countdown_remaining = maxf(0.0, countdown_remaining - delta)
        if countdown_remaining <= 0.0:
            begin_airdrop()
        else:
            phase_changed.emit(PHASE_COUNTDOWN, "MATCH STARTS IN %02d" % int(ceil(countdown_remaining)))
    elif phase == PHASE_AIRDROP:
        _update_plane(delta)
    elif phase == PHASE_ACTIVE:
        survival_seconds += delta


func begin_airdrop() -> bool:
    if phase != PHASE_COUNTDOWN or not is_instance_valid(player):
        return false
    plane_progress = 0.0
    player_has_jumped = false
    plane_root.position = Vector3(PLANE_START_X, PLANE_ALTITUDE, 0.0)
    plane_root.visible = true
    spawn_island_root.visible = false
    player.set("aircraft_mode", true)
    # A fresh match must not inherit the previous practice drop/parachute state.
    player.set("drop_active", false)
    player.set("parachute_deployed", false)
    if player.has_method("_set_parachute_visible"):
        player.call("_set_parachute_visible", false)
    player.global_position = plane_root.global_position + PLANE_REAR_EXIT_OFFSET
    _set_phase(PHASE_AIRDROP, "AIRCRAFT INBOUND  ·  TAP JUMP TO CHOOSE YOUR DROP POINT")
    return true


func _update_plane(delta: float) -> void:
    plane_progress = minf(1.0, plane_progress + delta / maxf(plane_duration, 0.1))
    var x := lerpf(PLANE_START_X, PLANE_END_X, plane_progress)
    plane_root.position = Vector3(x, PLANE_ALTITUDE + sin(plane_progress * PI) * 1.2, 0.0)
    plane_root.rotation.z = sin(plane_progress * TAU) * 0.008
    if not player_has_jumped and is_instance_valid(player):
        player.global_position = plane_root.global_position + Vector3(0.0, -1.0, 2.0)
        player.velocity = Vector3.ZERO
        if Input.is_action_just_pressed("jump"):
            _jump_from_aircraft()
    if plane_progress >= 1.0 and not player_has_jumped:
        _jump_from_aircraft()


func _jump_from_aircraft() -> void:
    if phase != PHASE_AIRDROP or player_has_jumped or not is_instance_valid(player):
        return
    player_has_jumped = true
    var exit_position := plane_root.global_position + PLANE_REAR_EXIT_OFFSET
    player.set("aircraft_mode", false)
    player.start_drop(exit_position)
    _set_phase(PHASE_AIRDROP, "FREEFALL  ·  STEER TO YOUR LANDING ZONE  ·  PARACHUTE AUTO-OPENS")


func _on_player_landed() -> void:
    if phase != PHASE_AIRDROP:
        return
    plane_root.visible = false
    for teammate in squadmates:
        if is_instance_valid(teammate):
            teammate.set_combat_active(true)
    _set_phase(PHASE_ACTIVE, "MATCH LIVE  ·  SQUAD SUPPORT ACTIVE")
    # Enemy AI remains dormant through lobby/countdown/airdrop and joins combat
    # only after the player lands, preventing pre-match spawn damage.
    for enemy in get_tree().get_nodes_in_group("enemy_bot"):
        if is_instance_valid(enemy) and enemy.has_method("set_combat_active"):
            enemy.call("set_combat_active", true)
    if remaining_bots <= 0:
        _declare_winner()


func _on_bot_eliminated() -> void:
    if phase == PHASE_WON or phase == PHASE_LOST:
        return
    remaining_bots = maxi(0, remaining_bots - 1)
    eliminations += 1
    phase_changed.emit(phase, "HOSTILES %02d / %02d  ·  KILLS %02d" % [remaining_bots, total_bots, eliminations])
    if phase == PHASE_ACTIVE and remaining_bots <= 0:
        _declare_winner()


func _on_teammate_downed(_teammate: Node) -> void:
    phase_changed.emit(phase, "TEAMMATE DOWN  ·  GET CLOSE AND REVIVE")


func _on_teammate_eliminated(_teammate: Node) -> void:
    phase_changed.emit(phase, "SQUADMATE ELIMINATED  ·  TEAM SUPPORT REDUCED")
    if phase == PHASE_ACTIVE and player_out_of_match and get_active_squadmate_count() <= 0:
        _declare_team_wipe()


func get_active_squadmate_count() -> int:
    var count := 0
    for teammate in squadmates:
        if is_instance_valid(teammate) and str(teammate.get("state")) != "ELIMINATED":
            count += 1
    return count


func _declare_team_wipe() -> void:
    if phase != PHASE_ACTIVE:
        return
    plane_root.visible = false
    final_placement = 2
    local_score = MatchRules.calculate_local_score(final_placement, eliminations, assists, survival_seconds)
    _set_phase(PHASE_LOST, "SQUAD ELIMINATED  ·  TEAM WIPE")
    match_lost.emit()


func _spawn_squadmates() -> void:
    if configured_team_size <= 1 or not is_instance_valid(player):
        return
    var parent_node := get_parent()
    if parent_node == null:
        return
    for slot in range(1, configured_team_size):
        var teammate = SquadmateScript.new()
        teammate.name = "OfflineSquadmate_%02d" % slot
        teammate.setup(player, slot)
        teammate.set_command(squad_command)
        teammate.position = player.position + Vector3(float(slot) * 0.7, 0.0, 1.5 + float(slot))
        parent_node.add_child(teammate)
        teammate.teammate_downed.connect(_on_teammate_downed)
        teammate.teammate_eliminated.connect(_on_teammate_eliminated)
        squadmates.append(teammate)


func issue_squad_command(command: String) -> bool:
    if phase not in [PHASE_COUNTDOWN, PHASE_AIRDROP, PHASE_ACTIVE]:
        return false
    if command not in ["FOLLOW", "HOLD", "AGGRESSIVE"]:
        return false
    squad_command = command
    for teammate in squadmates:
        if is_instance_valid(teammate):
            teammate.set_command(command)
    phase_changed.emit(phase, "SQUAD ORDER  ·  " + command)
    return true


func get_squad_command() -> String:
    return squad_command


func _clear_squadmates() -> void:
    squad_command = "FOLLOW"
    for teammate in squadmates:
        if is_instance_valid(teammate):
            teammate.queue_free()
    squadmates.clear()
    revive_target = null
    revive_progress = 0.0
    teammate_rescue_target = null
    teammate_rescue_progress = 0.0
    cancel_player_self_revive()


func begin_revive_nearest() -> bool:
    if phase != PHASE_ACTIVE or not is_instance_valid(player) or is_instance_valid(revive_target):
        return false
    var best_distance := REVIVE_RADIUS
    var best_teammate: Node
    for teammate in squadmates:
        if not is_instance_valid(teammate) or str(teammate.get("state")) != "DOWNED":
            continue
        var distance: float = player.global_position.distance_to(teammate.global_position)
        if distance <= best_distance:
            best_distance = distance
            best_teammate = teammate
    if best_teammate == null:
        return false
    revive_target = best_teammate
    revive_progress = 0.0
    phase_changed.emit(phase, "REVIVING TEAMMATE  ·  HOLD POSITION")
    return true


func share_medkit_nearest() -> bool:
    if phase != PHASE_ACTIVE or not is_instance_valid(player) or configured_team_size <= 1:
        return false
    var inventory = player.get("inventory")
    if inventory == null or int(inventory.call("get_item_count", "med_kit")) <= 0:
        return false
    var best_distance := 4.0
    var best_teammate: Node
    for teammate in squadmates:
        if not is_instance_valid(teammate) or str(teammate.get("state")) != "FOLLOW":
            continue
        var distance: float = player.global_position.distance_to(teammate.global_position)
        if distance <= best_distance:
            best_distance = distance
            best_teammate = teammate
    if best_teammate == null:
        return false
    var potency := float(inventory.call("take_item", "med_kit"))
    if potency <= 0.0:
        return false
    if not bool(best_teammate.call("receive_medkit", potency)):
        inventory.call("add_item", "med_kit", potency)
        return false
    phase_changed.emit(phase, "MED KIT SHARED  ·  TEAMMATE CAN AUTO-HEAL")
    return true


func begin_player_self_revive() -> bool:
    if phase != PHASE_ACTIVE or self_revive_active or not is_instance_valid(player):
        return false
    var stats = player.get("combat_stats")
    var inventory = player.get("inventory")
    if stats == null or inventory == null or not bool(stats.get("is_downed")):
        return false
    if int(inventory.call("get_item_count", "med_kit")) <= 0:
        return false
    self_revive_active = true
    self_revive_progress = 0.0
    self_revive_origin = player.global_position
    phase_changed.emit(phase, "SELF REVIVE  ·  HOLD POSITION")
    return true


func cancel_player_self_revive() -> void:
    self_revive_active = false
    self_revive_progress = 0.0


func _update_self_revive(delta: float) -> void:
    if not self_revive_active:
        return
    if phase != PHASE_ACTIVE or not is_instance_valid(player):
        cancel_player_self_revive()
        return
    if player.global_position.distance_to(self_revive_origin) > SELF_REVIVE_MOVE_LIMIT:
        cancel_player_self_revive()
        phase_changed.emit(phase, "SELF REVIVE CANCELLED  ·  STAY STILL")
        return
    var stats = player.get("combat_stats")
    var inventory = player.get("inventory")
    if stats == null or inventory == null or not bool(stats.get("is_downed")):
        cancel_player_self_revive()
        return
    self_revive_progress += delta
    phase_changed.emit(phase, "SELF REVIVE  ·  %d%%" % int(minf(1.0, self_revive_progress / SELF_REVIVE_DURATION) * 100.0))
    if self_revive_progress >= SELF_REVIVE_DURATION:
        var potency := float(inventory.call("take_item", "med_kit"))
        var revived := potency > 0.0 and bool(stats.call("self_revive", potency))
        cancel_player_self_revive()
        if revived:
            assists += 1
            phase_changed.emit(phase, "SELF REVIVED  ·  %d HP RESTORED" % int(stats.get("health")))


func cancel_revive() -> void:
    revive_target = null
    revive_progress = 0.0


func _update_revive(delta: float) -> void:
    if not is_instance_valid(revive_target):
        return
    if phase != PHASE_ACTIVE or not is_instance_valid(player) or str(revive_target.get("state")) != "DOWNED":
        cancel_revive()
        return
    if player.global_position.distance_to(revive_target.global_position) > REVIVE_RADIUS + 0.5:
        cancel_revive()
        phase_changed.emit(phase, "REVIVE CANCELLED  ·  STAY CLOSE")
        return
    revive_progress += delta
    phase_changed.emit(phase, "REVIVING  ·  %d%%" % int(minf(1.0, revive_progress / REVIVE_DURATION) * 100.0))
    if revive_progress >= REVIVE_DURATION:
        var revived := bool(revive_target.call("revive"))
        if revived:
            assists += 1
        cancel_revive()
        if revived:
            phase_changed.emit(phase, "TEAMMATE REVIVED  ·  45 HP RESTORED")


func _update_teammate_rescue(delta: float) -> void:
    if phase != PHASE_ACTIVE or not is_instance_valid(player) or squadmates.is_empty():
        teammate_rescue_target = null
        teammate_rescue_progress = 0.0
        return
    var stats = player.get("combat_stats")
    if stats == null or not bool(stats.get("is_downed")):
        teammate_rescue_target = null
        teammate_rescue_progress = 0.0
        return
    if not is_instance_valid(teammate_rescue_target):
        var nearest_distance := TEAMMATE_RESCUE_RADIUS
        for teammate in squadmates:
            if not is_instance_valid(teammate) or str(teammate.get("state")) != "FOLLOW":
                continue
            if _hostile_near_position(teammate.global_position, 12.0):
                continue
            var distance: float = teammate.global_position.distance_to(player.global_position)
            if distance <= nearest_distance:
                nearest_distance = distance
                teammate_rescue_target = teammate
        if is_instance_valid(teammate_rescue_target):
            teammate_rescue_progress = 0.0
            phase_changed.emit(phase, "TEAMMATE RESCUE  ·  HOLD POSITION")
    if not is_instance_valid(teammate_rescue_target):
        return
    if str(teammate_rescue_target.get("state")) != "FOLLOW" or teammate_rescue_target.global_position.distance_to(player.global_position) > TEAMMATE_RESCUE_RADIUS:
        teammate_rescue_target = null
        teammate_rescue_progress = 0.0
        return
    if _hostile_near_position(teammate_rescue_target.global_position, 12.0):
        teammate_rescue_target = null
        teammate_rescue_progress = 0.0
        phase_changed.emit(phase, "RESCUE PAUSED  ·  AREA UNDER FIRE")
        return
    teammate_rescue_progress += delta
    if teammate_rescue_progress >= TEAMMATE_RESCUE_DURATION:
        var revived := bool(stats.call("revive_from_teammate", 45.0))
        teammate_rescue_target = null
        teammate_rescue_progress = 0.0
        if revived:
            assists += 1
            phase_changed.emit(phase, "TEAMMATE RESCUED  ·  45 HP RESTORED")


func _hostile_near_position(origin: Vector3, radius: float) -> bool:
    for enemy in get_tree().get_nodes_in_group("enemy_bot"):
        if is_instance_valid(enemy) and enemy is Node3D and origin.distance_to(enemy.global_position) <= radius:
            return true
    return false


func get_squadmate_count() -> int:
    var count := 0
    for teammate in squadmates:
        if is_instance_valid(teammate):
            count += 1
    return count


func get_downed_squadmate_count() -> int:
    var count := 0
    for teammate in squadmates:
        if is_instance_valid(teammate) and str(teammate.get("state")) == "DOWNED":
            count += 1
    return count


func _on_player_eliminated() -> void:
    if phase == PHASE_WON or phase == PHASE_LOST:
        return
    plane_root.visible = false
    cancel_player_self_revive()
    if phase == PHASE_ACTIVE and get_active_squadmate_count() > 0:
        player_out_of_match = true
        phase_changed.emit(phase, "PLAYER ELIMINATED  ·  SQUAD STILL ALIVE")
        return
    final_placement = 2 if phase == PHASE_ACTIVE else 0
    local_score = MatchRules.calculate_local_score(final_placement, eliminations, assists, survival_seconds)
    _set_phase(PHASE_LOST, "ELIMINATED  ·  MATCH OVER")
    match_lost.emit()


func _declare_winner() -> void:
    if phase != PHASE_ACTIVE:
        return
    final_placement = 1
    local_score = MatchRules.calculate_local_score(final_placement, eliminations, assists, survival_seconds)
    _set_phase(PHASE_WON, "SQUAD CHAMPION  ·  BIHTA SURVIVOR")
    match_won.emit()


func _set_phase(next_phase: String, detail: String) -> void:
    phase = next_phase
    if next_phase == PHASE_AIRDROP or next_phase == PHASE_ACTIVE:
        AudioManager.call("play_music", "match")
    elif next_phase == PHASE_WON:
        AudioManager.call("stop_music")
        AudioManager.call("play_sfx", "victory_sting")
    elif next_phase == PHASE_LOST:
        AudioManager.call("stop_music")
        AudioManager.call("play_sfx", "defeat_sting")
    phase_changed.emit(phase, detail)


func get_result_summary() -> String:
    return "%s  ·  TEAM SIZE %d  ·  TEAMMATES %d  ·  KILLS %d  ·  LOCAL SCORE %d" % [queue_mode, configured_team_size, get_squadmate_count(), eliminations, local_score]


func get_status_text() -> String:
    match phase:
        PHASE_WAITING:
            return "READY  ·  START MATCH"
        PHASE_COUNTDOWN:
            return "SPAWN ISLAND  ·  MATCH STARTS IN %02d" % int(ceil(countdown_remaining))
        PHASE_AIRDROP:
            return "AIRCRAFT  ·  JUMP TO DROP" if not player_has_jumped else ("PARACHUTE  ·  STEER TO LAND" if bool(player.get("parachute_deployed")) else "FREEFALL  ·  PARACHUTE AUTO-OPENS")
        PHASE_ACTIVE:
            return "%s  ·  HOSTILES %02d / %02d" % [queue_mode, remaining_bots, total_bots]
        PHASE_WON:
            return "WINNER WINNER  ·  BIHTA SURVIVOR"
        PHASE_LOST:
            return "ELIMINATED  ·  MATCH OVER"
        _:
            return phase
