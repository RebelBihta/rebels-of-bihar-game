extends CharacterBody3D
## Lightweight offline enemy bot for local combat prototyping.
## No navigation server, network opponent, or ranked matchmaking is simulated.

signal health_changed(current: float, maximum: float)
signal eliminated

const MAX_HEALTH := 100.0
const WALK_SPEED := 2.8
const CHASE_SPEED := 4.0
const DETECT_RANGE := 30.0
const FIRE_RANGE := 22.0
const STOP_RANGE := 8.0
const BASE_FIRE_INTERVAL := 1.25
const BASE_SHOT_DAMAGE := 7.5
const MAGAZINE_SIZE := 24
const STARTING_RESERVE_AMMO := 96
const RELOAD_DURATION := 1.8
const GRAVITY := 9.8

var health: float = MAX_HEALTH
var target: Node3D
var home_position := Vector3.ZERO
var fire_cooldown := 1.0
var think_cooldown := 0.0
var patrol_phase := 0.0
var state := "PATROL"
var magazine_ammo := MAGAZINE_SIZE
var reserve_ammo := STARTING_RESERVE_AMMO
var reload_timer := 0.0
var is_reloading := false
var difficulty_level := "NORMAL"
var detection_range := 30.0
var fire_interval := BASE_FIRE_INTERVAL
var shot_damage := BASE_SHOT_DAMAGE
var tactical_cooldown := 0.0
var cover_target := Vector3.ZERO
var flank_side := 1.0
var body_visual: Node3D
var status_label: Label3D


func _ready() -> void:
    add_to_group("enemy_bot")
    add_to_group("damageable")
    collision_layer = 1
    collision_mask = 1
    var body_shape := CapsuleShape3D.new()
    body_shape.radius = 0.32
    body_shape.height = 1.8
    var body_collision := CollisionShape3D.new()
    body_collision.name = "EnemyBodyCollision"
    body_collision.shape = body_shape
    body_collision.position.y = 0.9
    add_child(body_collision)
    home_position = global_position
    flank_side = -1.0 if int(get_instance_id()) % 2 == 0 else 1.0
    _build_visual()
    var players := get_tree().get_nodes_in_group("player")
    if not players.is_empty():
        target = players[0] as Node3D


func _build_visual() -> void:
    body_visual = Node3D.new()
    body_visual.name = "EnemySoldierVisual"
    add_child(body_visual)

    var armor := StandardMaterial3D.new()
    armor.albedo_color = Color(0.16, 0.20, 0.17)
    armor.roughness = 0.88
    var fabric := StandardMaterial3D.new()
    fabric.albedo_color = Color(0.29, 0.31, 0.25)
    fabric.roughness = 0.95
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(0.075, 0.085, 0.08)
    dark.roughness = 0.9

    _add_capsule(body_visual, 0.19, 0.82, Vector3(0, 0.98, 0), fabric)
    _add_box(body_visual, Vector3(0.48, 0.58, 0.28), Vector3(0, 1.28, 0), armor)
    _add_sphere(body_visual, 0.17, Vector3(0, 1.68, 0), dark)
    _add_box(body_visual, Vector3(0.38, 0.18, 0.22), Vector3(0, 1.04, -0.19), dark)
    _add_box(body_visual, Vector3(0.10, 0.50, 0.10), Vector3(-0.31, 1.27, -0.02), fabric)
    _add_box(body_visual, Vector3(0.10, 0.50, 0.10), Vector3(0.31, 1.27, -0.02), fabric)
    _add_box(body_visual, Vector3(0.14, 0.68, 0.14), Vector3(-0.13, 0.38, 0), dark)
    _add_box(body_visual, Vector3(0.14, 0.68, 0.14), Vector3(0.13, 0.38, 0), dark)
    _add_box(body_visual, Vector3(0.12, 0.08, 0.42), Vector3(0.18, 1.25, -0.32), dark)

    status_label = Label3D.new()
    status_label.name = "EnemyStateLabel"
    status_label.text = "HOSTILE"
    status_label.font_size = 32
    status_label.pixel_size = 0.008
    status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    status_label.modulate = Color(1.0, 0.28, 0.2)
    status_label.position = Vector3(0, 2.05, 0)
    add_child(status_label)


func _add_box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.material_override = material
    part.position = at
    parent.add_child(part)


func _add_capsule(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> void:
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.material_override = material
    part.position = at
    parent.add_child(part)


func _add_sphere(parent: Node3D, radius: float, at: Vector3, material: Material) -> void:
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.material_override = material
    part.position = at
    parent.add_child(part)


func configure_difficulty(level: String) -> void:
    difficulty_level = level.to_upper()
    match difficulty_level:
        "EASY":
            detection_range = 22.0
            fire_interval = 1.8
            shot_damage = 4.0
        "HARD":
            detection_range = 38.0
            fire_interval = 0.85
            shot_damage = 10.0
        _:
            difficulty_level = "NORMAL"
            detection_range = 30.0
            fire_interval = BASE_FIRE_INTERVAL
            shot_damage = BASE_SHOT_DAMAGE


func _begin_reload() -> void:
    if is_reloading or magazine_ammo >= MAGAZINE_SIZE or reserve_ammo <= 0:
        return
    is_reloading = true
    reload_timer = RELOAD_DURATION
    state = "RELOAD"


func _finish_reload() -> void:
    var needed := MAGAZINE_SIZE - magazine_ammo
    var loaded := mini(needed, reserve_ammo)
    magazine_ammo += loaded
    reserve_ammo -= loaded
    is_reloading = false
    reload_timer = 0.0


func _find_cover_position() -> Vector3:
    if not is_instance_valid(target):
        return Vector3.ZERO
    var best_position := Vector3.ZERO
    var best_score := INF
    var away_from_target := global_position - target.global_position
    away_from_target.y = 0.0
    if away_from_target.length_squared() < 0.01:
        away_from_target = Vector3.BACK
    away_from_target = away_from_target.normalized()
    for cover in get_tree().get_nodes_in_group("combat_cover"):
        if not is_instance_valid(cover) or not cover is Node3D:
            continue
        var cover_node := cover as Node3D
        var cover_to_bot := cover_node.global_position.distance_to(global_position)
        var cover_to_player := cover_node.global_position.distance_to(target.global_position)
        if cover_to_bot < 1.5 or cover_to_bot > 16.0 or cover_to_player > 24.0:
            continue
        var player_to_cover := cover_node.global_position - target.global_position
        player_to_cover.y = 0.0
        var alignment := player_to_cover.normalized().dot(away_from_target)
        if alignment < 0.35:
            continue
        var candidate := cover_node.global_position + away_from_target * 1.8
        candidate.y = global_position.y
        var score := cover_to_bot + cover_to_player * 0.25
        if score < best_score:
            best_score = score
            best_position = candidate
    return best_position


func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        var players := get_tree().get_nodes_in_group("player")
        if players.is_empty():
            return
        target = players[0] as Node3D

    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    think_cooldown = maxf(0.0, think_cooldown - delta)
    tactical_cooldown = maxf(0.0, tactical_cooldown - delta)
    if is_reloading:
        reload_timer = maxf(0.0, reload_timer - delta)
        if reload_timer <= 0.0:
            _finish_reload()
    patrol_phase += delta * 0.45

    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    else:
        velocity.y = 0.0

    var to_target := target.global_position - global_position
    var distance := to_target.length()
    var sees_target := distance <= detection_range and _has_line_of_sight()
    var move_direction := Vector3.ZERO
    var move_speed := WALK_SPEED
    var wants_cover := is_reloading or health <= 60.0

    if sees_target:
        if wants_cover and cover_target == Vector3.ZERO and tactical_cooldown <= 0.0:
            cover_target = _find_cover_position()
            tactical_cooldown = 3.0
        if magazine_ammo <= 0 and reserve_ammo > 0 and not is_reloading:
            _begin_reload()

        if is_reloading:
            state = "RELOAD"
            if cover_target != Vector3.ZERO:
                var cover_delta := cover_target - global_position
                if cover_delta.length() > 0.8:
                    move_direction = Vector3(cover_delta.x, 0.0, cover_delta.z).normalized()
                    move_speed = WALK_SPEED
        elif cover_target != Vector3.ZERO and global_position.distance_to(cover_target) > 1.0:
            state = "TAKE COVER"
            var cover_delta := cover_target - global_position
            move_direction = Vector3(cover_delta.x, 0.0, cover_delta.z).normalized()
            move_speed = CHASE_SPEED
        elif distance > FIRE_RANGE:
            state = "ALERT"
            move_speed = CHASE_SPEED
            move_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
        elif distance > 9.0 and tactical_cooldown <= 0.0:
            state = "FLANK"
            var to_player := Vector3(to_target.x, 0.0, to_target.z).normalized()
            var flank_point := target.global_position + Vector3(-to_player.z, 0.0, to_player.x) * flank_side * 5.0
            var flank_delta := flank_point - global_position
            move_direction = Vector3(flank_delta.x, 0.0, flank_delta.z).normalized()
            move_speed = WALK_SPEED
            tactical_cooldown = 2.5
        else:
            state = "ENGAGE"
            if distance > STOP_RANGE:
                move_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
            if distance <= FIRE_RANGE and fire_cooldown <= 0.0 and not is_reloading and magazine_ammo > 0:
                _fire_at_target()
        if not is_reloading and magazine_ammo <= 0 and reserve_ammo > 0:
            _begin_reload()
    else:
        state = "PATROL"
        cover_target = Vector3.ZERO
        var patrol_target := home_position + Vector3(sin(patrol_phase) * 4.0, 0.0, cos(patrol_phase * 0.7) * 3.0)
        var patrol_delta := patrol_target - global_position
        if patrol_delta.length() > 0.6:
            move_direction = Vector3(patrol_delta.x, 0.0, patrol_delta.z).normalized()

    var horizontal := Vector2(move_direction.x, move_direction.z) * move_speed
    velocity.x = move_toward(velocity.x, horizontal.x, 10.0 * delta)
    velocity.z = move_toward(velocity.z, horizontal.y, 10.0 * delta)
    if move_direction.length_squared() > 0.01:
        var face := atan2(-move_direction.x, -move_direction.z)
        body_visual.rotation.y = lerp_angle(body_visual.rotation.y, face, minf(1.0, 7.0 * delta))
    elif sees_target:
        var face_target := atan2(-to_target.x, -to_target.z)
        body_visual.rotation.y = lerp_angle(body_visual.rotation.y, face_target, minf(1.0, 8.0 * delta))

    move_and_slide()
    body_visual.position.y = 0.025 * sin(Time.get_ticks_msec() * 0.004 + float(get_instance_id() % 17))
    if status_label != null:
        status_label.text = "%s  %02d/%02d" % [state, magazine_ammo, reserve_ammo]

func _has_line_of_sight() -> bool:
    if not is_instance_valid(target):
        return false
    var origin := global_position + Vector3.UP * 1.55
    var destination := target.global_position + Vector3.UP * 1.0
    var query := PhysicsRayQueryParameters3D.create(origin, destination)
    query.collision_mask = 3
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return not hit.is_empty() and hit.get("collider") == target


func _fire_at_target() -> void:
    if not is_instance_valid(target):
        return
    fire_cooldown = fire_interval
    magazine_ammo = maxi(0, magazine_ammo - 1)
    var origin := global_position + Vector3.UP * 1.48
    var destination := target.global_position + Vector3.UP * 0.95
    var direction := (destination - origin).normalized()
    direction += Vector3(randf_range(-0.035, 0.035), randf_range(-0.025, 0.025), randf_range(-0.035, 0.035))
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * FIRE_RANGE)
    query.collision_mask = 3
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty() and hit.get("collider") == target and target.has_method("apply_damage"):
        target.call("apply_damage", shot_damage)


func apply_damage(amount: float) -> void:
    if health <= 0.0:
        return
    health = maxf(0.0, health - maxf(0.0, amount))
    if health <= 60.0 and cover_target == Vector3.ZERO:
        cover_target = _find_cover_position()
    health_changed.emit(health, MAX_HEALTH)
    if health <= 0.0:
        eliminated.emit()
        queue_free()
