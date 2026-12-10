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
const FIRE_INTERVAL := 1.25
const SHOT_DAMAGE := 7.5
const GRAVITY := 9.8

var health: float = MAX_HEALTH
var target: Node3D
var home_position := Vector3.ZERO
var fire_cooldown := 1.0
var think_cooldown := 0.0
var patrol_phase := 0.0
var state := "PATROL"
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


func _physics_process(delta: float) -> void:
    if not is_instance_valid(target):
        var players := get_tree().get_nodes_in_group("player")
        if players.is_empty():
            return
        target = players[0] as Node3D

    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    think_cooldown = maxf(0.0, think_cooldown - delta)
    patrol_phase += delta * 0.45

    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    else:
        velocity.y = 0.0

    var to_target := target.global_position - global_position
    var distance := to_target.length()
    var sees_target := distance <= DETECT_RANGE and _has_line_of_sight()
    var move_direction := Vector3.ZERO
    var move_speed := WALK_SPEED

    if sees_target:
        state = "ENGAGE" if distance <= FIRE_RANGE else "ALERT"
        move_speed = CHASE_SPEED
        if distance > STOP_RANGE:
            move_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
        if distance <= FIRE_RANGE and fire_cooldown <= 0.0:
            _fire_at_target()
    else:
        state = "PATROL"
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
    if status_label != null:
        status_label.text = state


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
    fire_cooldown = FIRE_INTERVAL
    var origin := global_position + Vector3.UP * 1.48
    var destination := target.global_position + Vector3.UP * 0.95
    var direction := (destination - origin).normalized()
    direction += Vector3(randf_range(-0.035, 0.035), randf_range(-0.025, 0.025), randf_range(-0.035, 0.035))
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * FIRE_RANGE)
    query.collision_mask = 3
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty() and hit.get("collider") == target and target.has_method("apply_damage"):
        target.call("apply_damage", SHOT_DAMAGE)


func apply_damage(amount: float) -> void:
    if health <= 0.0:
        return
    health = maxf(0.0, health - maxf(0.0, amount))
    health_changed.emit(health, MAX_HEALTH)
    if health <= 0.0:
        eliminated.emit()
        queue_free()
