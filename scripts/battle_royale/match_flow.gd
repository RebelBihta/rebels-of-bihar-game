extends Node3D
## Offline match-flow prototype. This is not online matchmaking or a ranked result.

signal phase_changed(phase: String, detail: String)
signal match_won
signal match_lost

const MatchRules = preload("res://scripts/battle_royale/match_rules.gd")

const PHASE_WAITING := "WAITING"
const PHASE_COUNTDOWN := "COUNTDOWN"
const PHASE_AIRDROP := "AIRDROP"
const PHASE_ACTIVE := "ACTIVE"
const PHASE_WON := "WON"
const PHASE_LOST := "LOST"
const COUNTDOWN_SECONDS := 5.0
const PLANE_SPEED := 30.0
const PLANE_START_X := -130.0
const PLANE_END_X := 130.0
const PLANE_ALTITUDE := 84.0

var phase := PHASE_WAITING
var countdown_remaining := 0.0
var player: Node3D
var remaining_bots := 0
var total_bots := 0
var plane_root: Node3D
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


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    _build_transport_plane()
    plane_root.visible = false


func _build_transport_plane() -> void:
    plane_root = Node3D.new()
    plane_root.name = "OfflineTransportPlane"
    add_child(plane_root)
    plane_material = StandardMaterial3D.new()
    plane_material.albedo_color = Color(0.19, 0.22, 0.27)
    plane_material.roughness = 0.82
    _plane_box("Fuselage", Vector3(10.0, 1.0, 1.25), Vector3.ZERO)
    _plane_box("MainWing", Vector3(3.0, 0.18, 17.0), Vector3(0.0, 0.05, 0.0))
    _plane_box("TailWing", Vector3(1.5, 0.14, 6.0), Vector3(4.1, 0.48, 0.0))
    _plane_box("TailFin", Vector3(2.0, 1.5, 0.18), Vector3(4.1, 1.0, 0.0))
    var nose := MeshInstance3D.new()
    var nose_mesh := SphereMesh.new()
    nose_mesh.radius = 0.62
    nose_mesh.height = 1.2
    nose.mesh = nose_mesh
    nose.material_override = plane_material
    nose.position = Vector3(-5.0, 0.0, 0.0)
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
    configured_team_size = MatchRules.team_size(queue_mode)
    eliminations = 0
    assists = 0
    survival_seconds = 0.0
    local_score = 0
    final_placement = 0
    remaining_bots = 0
    total_bots = 0
    for bot in bots:
        if not is_instance_valid(bot):
            continue
        total_bots += 1
        remaining_bots += 1
        if bot.has_signal("eliminated"):
            bot.eliminated.connect(_on_bot_eliminated)
    if player.has_signal("drop_landed"):
        player.connect("drop_landed", _on_player_landed)
    var player_stats = player.get("combat_stats")
    if player_stats != null and player_stats.has_signal("eliminated"):
        player_stats.connect("eliminated", _on_player_eliminated)
    countdown_remaining = COUNTDOWN_SECONDS
    _set_phase(PHASE_COUNTDOWN, "MATCH STARTS IN %02d" % int(ceil(countdown_remaining)))
    return true


func _process(delta: float) -> void:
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
    plane_root.position = Vector3(PLANE_START_X, PLANE_ALTITUDE, 0.0)
    plane_root.visible = true
    player.start_drop()
    _set_phase(PHASE_AIRDROP, "AIRCRAFT INBOUND  ·  JUMP AND DEPLOY PARACHUTE")
    return true


func _update_plane(delta: float) -> void:
    plane_progress = minf(1.0, plane_progress + delta / maxf(plane_duration, 0.1))
    var x := lerpf(PLANE_START_X, PLANE_END_X, plane_progress)
    plane_root.position = Vector3(x, PLANE_ALTITUDE + sin(plane_progress * PI) * 1.2, 0.0)
    plane_root.rotation.z = sin(plane_progress * TAU) * 0.008
    if plane_progress >= 1.0:
        plane_root.visible = false


func _on_player_landed() -> void:
    if phase != PHASE_AIRDROP:
        return
    plane_root.visible = false
    _set_phase(PHASE_ACTIVE, "MATCH LIVE  ·  ELIMINATE ALL HOSTILES")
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


func _on_player_eliminated() -> void:
    if phase == PHASE_WON or phase == PHASE_LOST:
        return
    plane_root.visible = false
    final_placement = 2 if phase == PHASE_ACTIVE else 0
    local_score = MatchRules.calculate_local_score(final_placement, eliminations, assists, survival_seconds)
    _set_phase(PHASE_LOST, "ELIMINATED  ·  MATCH OVER")
    match_lost.emit()


func _declare_winner() -> void:
    if phase != PHASE_ACTIVE:
        return
    final_placement = 1
    local_score = MatchRules.calculate_local_score(final_placement, eliminations, assists, survival_seconds)
    _set_phase(PHASE_WON, "WINNER WINNER  ·  BIHTA SURVIVOR")
    match_won.emit()


func _set_phase(next_phase: String, detail: String) -> void:
    phase = next_phase
    phase_changed.emit(phase, detail)


func get_result_summary() -> String:
    return "%s  ·  TEAM SIZE %d  ·  KILLS %d  ·  LOCAL SCORE %d" % [queue_mode, configured_team_size, eliminations, local_score]


func get_status_text() -> String:
    match phase:
        PHASE_WAITING:
            return "READY  ·  START MATCH"
        PHASE_COUNTDOWN:
            return "MATCH STARTS IN %02d" % int(ceil(countdown_remaining))
        PHASE_AIRDROP:
            return "AIRBORNE  ·  DEPLOY PARACHUTE"
        PHASE_ACTIVE:
            return "%s  ·  HOSTILES %02d / %02d" % [queue_mode, remaining_bots, total_bots]
        PHASE_WON:
            return "WINNER WINNER  ·  BIHTA SURVIVOR"
        PHASE_LOST:
            return "ELIMINATED  ·  MATCH OVER"
        _:
            return phase
