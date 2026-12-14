extends CharacterBody3D
## Offline drivable vehicle prototype. W/joystick up accelerates; S/joystick down brakes.

const MAX_SPEED := 24.0
const REVERSE_SPEED := 7.0
const ACCELERATION := 13.0
const BRAKE_FORCE := 24.0
const COAST_FORCE := 4.5
const STEER_RATE := 1.35

var driver
var speed: float = 0.0
var gravity: float = 9.8
var vehicle_camera: Camera3D
var wheels: Array[MeshInstance3D] = []
var front_wheel_mounts: Array[Node3D] = []
var vehicle_visual: Node3D
var visual_time: float = 0.0


func _ready() -> void:
    collision_layer = 1
    collision_mask = 1
    gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
    for action in ["vehicle_accelerate", "vehicle_brake", "vehicle_handbrake"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    _build_collision()
    _build_vehicle_model()
    _build_camera()


func _build_collision() -> void:
    var shape_node := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(2.2, 1.25, 4.7)
    shape_node.shape = shape
    shape_node.position.y = 0.72
    add_child(shape_node)


func _material(color: Color, metallic: float = 0.1) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.58
    material.metallic = metallic
    return material


func _mesh_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.material_override = _material(color)
    instance.position = pos
    parent.add_child(instance)
    return instance


func _build_vehicle_model() -> void:
    var body := Node3D.new()
    body.name = "VehicleVisual"
    vehicle_visual = body
    add_child(body)
    _mesh_box(body, Vector3(2.0, 0.55, 4.2), Vector3(0, 0.72, 0), Color(0.105, 0.125, 0.105))
    _mesh_box(body, Vector3(1.62, 0.72, 2.0), Vector3(0, 1.28, -0.25), Color(0.07, 0.095, 0.08))
    _mesh_box(body, Vector3(1.7, 0.1, 0.12), Vector3(0, 1.62, -1.22), Color(0.035, 0.055, 0.05))
    _mesh_box(body, Vector3(1.7, 0.1, 0.12), Vector3(0, 1.62, 0.75), Color(0.18, 0.75, 0.9))
    _mesh_box(body, Vector3(2.02, 0.14, 0.3), Vector3(0, 0.95, -2.1), Color(0.12, 0.14, 0.18))
    _mesh_box(body, Vector3(2.02, 0.14, 0.3), Vector3(0, 0.95, 2.1), Color(0.12, 0.14, 0.18))

    # Detailed original armored utility SUV bodywork.
    _mesh_box(body, Vector3(1.52, 0.58, 1.82), Vector3(0, 1.30, -0.22), Color(0.11, 0.14, 0.11))
    _mesh_box(body, Vector3(1.36, 0.08, 1.55), Vector3(0, 1.70, -0.20), Color(0.16, 0.18, 0.14))
    for side in [-1.0, 1.0]:
        _mesh_box(body, Vector3(0.08, 0.42, 1.42), Vector3(side * 0.83, 1.30, -0.20), Color(0.035, 0.07, 0.09))
        _mesh_box(body, Vector3(0.12, 0.12, 0.65), Vector3(side * 1.03, 1.12, -0.25), Color(0.16, 0.18, 0.20))
        _mesh_box(body, Vector3(0.14, 0.18, 0.14), Vector3(side * 1.12, 1.46, -1.05), Color(0.72, 0.78, 0.78))
        _mesh_box(body, Vector3(0.12, 0.16, 0.14), Vector3(side * 1.12, 1.42, 1.05), Color(0.75, 0.12, 0.08))
    _mesh_box(body, Vector3(1.55, 0.24, 0.10), Vector3(0, 0.78, -2.16), Color(0.025, 0.03, 0.035))
    _mesh_box(body, Vector3(1.25, 0.10, 0.06), Vector3(0, 0.82, -2.23), Color(0.38, 0.42, 0.44))
    _mesh_box(body, Vector3(0.34, 0.16, 0.07), Vector3(-0.72, 1.02, -2.18), Color(0.92, 0.82, 0.58))
    _mesh_box(body, Vector3(0.34, 0.16, 0.07), Vector3(0.72, 1.02, -2.18), Color(0.92, 0.82, 0.58))
    _mesh_box(body, Vector3(1.2, 0.08, 0.12), Vector3(0, 1.75, 0.0), Color(0.18, 0.20, 0.22))
    _mesh_box(body, Vector3(0.08, 0.28, 0.08), Vector3(0.72, 1.55, -1.0), Color(0.12, 0.14, 0.16))
    _mesh_box(body, Vector3(0.08, 0.28, 0.08), Vector3(-0.72, 1.55, -1.0), Color(0.12, 0.14, 0.16))
    # REBEL red identification strip is deliberately subtle.
    _mesh_box(body, Vector3(1.2, 0.045, 0.035), Vector3(0, 1.02, -2.22), Color(0.48, 0.055, 0.065))

    var tire_material := _material(Color(0.025, 0.03, 0.04), 0.0)
    var hub_material := _material(Color(0.5, 0.56, 0.62), 0.8)
    for side in [-1.0, 1.0]:
        for z in [-1.42, 1.42]:
            var wheel := MeshInstance3D.new()
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.43
            wheel_mesh.bottom_radius = 0.43
            wheel_mesh.height = 0.28
            wheel.mesh = wheel_mesh
            wheel.rotation.z = PI * 0.5
            var wheel_mount := Node3D.new()
            wheel_mount.position = Vector3(side * 1.05, 0.43, z)
            body.add_child(wheel_mount)
            if z < 0.0:
                front_wheel_mounts.append(wheel_mount)
            wheel.position = Vector3.ZERO
            wheel.material_override = tire_material
            wheel_mount.add_child(wheel)
            wheels.append(wheel)
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.2
            hub_mesh.bottom_radius = 0.2
            hub_mesh.height = 0.3
            hub.mesh = hub_mesh
            hub.rotation.z = PI * 0.5
            hub.position = Vector3.ZERO
            hub.material_override = hub_material
            wheel_mount.add_child(hub)
            wheels.append(hub)


func _build_camera() -> void:
    vehicle_camera = Camera3D.new()
    vehicle_camera.name = "VehicleCamera"
    vehicle_camera.position = Vector3(0, 4.4, 8.6)
    vehicle_camera.fov = 78.0
    add_child(vehicle_camera)
    vehicle_camera.look_at(global_position + Vector3(0, 1.0, -6.0), Vector3.UP)


func enter(player_node: Node3D) -> void:
    if driver != null:
        return
    driver = player_node
    driver.visible = false
    driver.set_physics_process(false)
    driver.set_process(false)
    driver.set_process_unhandled_input(false)
    var collider = driver.get("collider")
    if collider != null:
        collider.set_deferred("disabled", true)
    var weapon = driver.get("weapon_system")
    if weapon != null:
        weapon.set_process(false)
    vehicle_camera.make_current()


func exit() -> void:
    if driver == null:
        return
    var old_driver = driver
    driver = null
    old_driver.global_position = global_position + global_transform.basis.x * 2.4 + Vector3.UP * 0.2
    old_driver.set("velocity", Vector3.ZERO)
    old_driver.visible = true
    old_driver.set_process(true)
    old_driver.set_process_unhandled_input(true)
    old_driver.set_physics_process(true)
    var collider = old_driver.get("collider")
    if collider != null:
        collider.set_deferred("disabled", false)
    var weapon = old_driver.get("weapon_system")
    if weapon != null:
        weapon.set_process(true)
    var player_camera = old_driver.get("camera")
    if player_camera != null:
        player_camera.make_current()


func _physics_process(delta: float) -> void:
    if driver == null:
        speed = move_toward(speed, 0.0, COAST_FORCE * delta)
        return

    var throttle := maxf(Input.get_action_strength("move_forward"), Input.get_action_strength("vehicle_accelerate"))
    var brake := maxf(Input.get_action_strength("move_back"), Input.get_action_strength("vehicle_brake"))
    var handbrake := Input.get_action_strength("vehicle_handbrake")
    var steer := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")

    if throttle > 0.0:
        speed = move_toward(speed, MAX_SPEED, ACCELERATION * throttle * delta)
    elif brake > 0.0:
        if speed > 0.5:
            speed = move_toward(speed, 0.0, BRAKE_FORCE * brake * delta)
        else:
            speed = move_toward(speed, -REVERSE_SPEED, ACCELERATION * brake * delta)
    else:
        speed = move_toward(speed, 0.0, COAST_FORCE * delta)
    if handbrake > 0.0:
        speed = move_toward(speed, 0.0, BRAKE_FORCE * 1.65 * handbrake * delta)

    var steer_factor := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
    rotation.y -= steer * STEER_RATE * steer_factor * delta * (1.0 if speed >= 0.0 else -1.0)
    for mount in front_wheel_mounts:
        mount.rotation.y = lerpf(mount.rotation.y, -steer * 0.38, minf(1.0, delta * 9.0))
    var forward := -global_transform.basis.z
    velocity.x = forward.x * speed
    velocity.z = forward.z * speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = -0.4
    move_and_slide()
    for wheel in wheels:
        wheel.rotate_x(speed * delta * 0.09)
    visual_time += delta
    if vehicle_visual != null:
        var lean_target := -steer * steer_factor * 0.045
        vehicle_visual.rotation.z = lerpf(vehicle_visual.rotation.z, lean_target, minf(1.0, delta * 4.0))
        vehicle_visual.position.y = sin(visual_time * 7.0) * 0.012 * steer_factor
