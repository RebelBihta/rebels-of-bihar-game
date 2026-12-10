extends CharacterBody3D
## Placeholder third-person soldier (primitive shapes, original design).
## Walk / sprint / crouch / jump, over-the-shoulder camera with collision (SpringArm3D).
## Final art and real animations come later (Blender); this is the gameplay foundation.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 8.0
const CROUCH_SPEED := 2.2
const JUMP_VELOCITY := 5.2
const GROUND_ACCEL := 30.0
const AIR_ACCEL := 8.0
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.2
const RADIUS := 0.35
const CAM_DISTANCE := 3.4
const SOLDIER_SCENE_PATH := "res://assets/characters/infantry_soldier.glb"
const WeaponSystemScript := preload("res://scripts/combat/weapon_system.gd")
const CombatStatsScript := preload("res://scripts/combat/combat_stats.gd")
const PlayerInventoryScript := preload("res://scripts/inventory/player_inventory.gd")
const PlayerAppearanceScript := preload("res://scripts/cosmetics/player_appearance.gd")

var spawn_point := Vector3(0.0, 1.0, 10.0)
var gravity: float = 9.8
var yaw: float = 0.0  # radians
var pitch_deg: float = -12.0
var crouching: bool = false
var anim_time: float = 0.0

var model: Node3D
var collider: CollisionShape3D
var capsule: CapsuleShape3D
var cam_rig: Node3D
var pitch_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var weapon_system
var combat_stats
var inventory
var appearance_system
var drop_active: bool = false
var parachute_deployed: bool = false
var parachute_visual: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var torso_visual: MeshInstance3D
var helmet_visual: MeshInstance3D
var character_animation_player: AnimationPlayer
var use_rigged_character: bool = false
var active_character_animation: String = ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    add_to_group("player")
    gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
    collision_layer = 2
    collision_mask = 1
    _build_collider()
    _build_model()
    appearance_system = PlayerAppearanceScript.new()
    appearance_system.name = "PlayerAppearance"
    add_child(appearance_system)
    appearance_system.setup(model)
    _build_camera()
    weapon_system = WeaponSystemScript.new()
    weapon_system.name = "WeaponSystem"
    add_child(weapon_system)
    weapon_system.setup(self, camera)
    combat_stats = CombatStatsScript.new()
    combat_stats.name = "CombatStats"
    add_child(combat_stats)
    inventory = PlayerInventoryScript.new()
    inventory.name = "PlayerInventory"
    add_child(inventory)
    inventory.setup(self)
    apply_look(Vector2.ZERO)


# ---------------------------------------------------------------- build

func _build_collider() -> void:
    capsule = CapsuleShape3D.new()
    capsule.radius = RADIUS
    capsule.height = STAND_HEIGHT
    collider = CollisionShape3D.new()
    collider.shape = capsule
    collider.position.y = STAND_HEIGHT * 0.5
    add_child(collider)


func _mat(color: Color, emissive: bool = false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.8
    if emissive:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = 2.0
    return m


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, emissive: bool = false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = _mat(color, emissive)
    mi.position = pos
    parent.add_child(mi)
    return mi


func _box(size: Vector3) -> BoxMesh:
    var m := BoxMesh.new()
    m.size = size
    return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
    var m := CapsuleMesh.new()
    m.radius = radius
    m.height = height
    return m


func _sphere(radius: float) -> SphereMesh:
    var m := SphereMesh.new()
    m.radius = radius
    m.height = radius * 2.0
    return m


func _build_model() -> void:
    model = Node3D.new()
    model.name = "CharacterVisual"
    add_child(model)

    # Prefer the licensed skinned soldier scene when the GLB asset is installed.
    # Keep a procedural fallback so the project remains runnable without the optional asset.
    if ResourceLoader.exists(SOLDIER_SCENE_PATH):
        var soldier_scene := load(SOLDIER_SCENE_PATH) as PackedScene
        if soldier_scene != null:
            var soldier_instance := soldier_scene.instantiate() as Node3D
            if soldier_instance != null:
                soldier_instance.name = "RiggedInfantrySoldier"
                soldier_instance.rotation.y = PI # Source faces +Z; gameplay character faces -Z.
                model.add_child(soldier_instance)
                character_animation_player = _find_animation_player(soldier_instance)
                use_rigged_character = true
                _play_character_animation("Idle")
                return

    _build_procedural_model()


func _find_animation_player(root: Node) -> AnimationPlayer:
    if root is AnimationPlayer:
        return root as AnimationPlayer
    for child in root.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null


func _play_character_animation(preferred_name: String) -> void:
    if character_animation_player == null:
        return
    var wanted := preferred_name.to_lower()
    for animation_name in character_animation_player.get_animation_list():
        if animation_name.to_lower() == wanted:
            if active_character_animation != animation_name:
                character_animation_player.play(animation_name, 0.18)
                active_character_animation = animation_name
            return


func _update_rigged_character_animation(speed: float) -> void:
    if not use_rigged_character:
        return
    if not is_on_floor():
        _play_character_animation("Run")
    elif speed > SPRINT_SPEED * 0.58:
        _play_character_animation("Run")
    elif speed > 0.25:
        _play_character_animation("Walk")
    else:
        _play_character_animation("Idle")


func _build_procedural_model() -> void:
    var armor := Color(0.105, 0.125, 0.13)
    var fabric := Color(0.19, 0.22, 0.17)
    var fabric_dark := Color(0.105, 0.125, 0.105)
    var trim := Color(0.28, 0.30, 0.24)
    var skin := Color(0.48, 0.34, 0.25)
    var rubber := Color(0.055, 0.06, 0.06)
    var rebel_red := Color(0.48, 0.035, 0.045)

    # Anatomical proportions and layered tactical equipment for the temporary fallback.
    for side in [-1, 1]:
        var hip := Node3D.new()
        hip.position = Vector3(0.14 * side, 0.86, 0.0)
        model.add_child(hip)
        _part(hip, _capsule(0.115, 0.86), Vector3(0, -0.43, 0), fabric)
        _part(hip, _sphere(0.105), Vector3(0, -0.61, -0.015), fabric_dark)
        _part(hip, _box(Vector3(0.17, 0.13, 0.19)), Vector3(0, -0.78, -0.055), rubber)
        legs.append(hip)

    torso_visual = _part(model, _capsule(0.235, 0.70), Vector3(0, 1.20, 0), fabric)
    torso_visual.scale = Vector3(1.12, 1.0, 0.82)
    var neck_mesh := CylinderMesh.new()
    neck_mesh.top_radius = 0.075
    neck_mesh.bottom_radius = 0.09
    neck_mesh.height = 0.16
    _part(model, neck_mesh, Vector3(0, 1.58, 0), skin)
    _part(model, _capsule(0.205, 0.60), Vector3(0, 1.22, -0.035), armor).scale = Vector3(1.08, 0.92, 0.72)
    _part(model, _box(Vector3(0.43, 0.075, 0.34)), Vector3(0, 0.91, 0), fabric_dark)

    _part(model, _sphere(0.145), Vector3(0, 1.68, -0.015), skin)
    helmet_visual = _part(model, _sphere(0.205), Vector3(0, 1.755, 0.005), armor)
    helmet_visual.scale = Vector3(1.0, 0.76, 1.02)
    _part(model, _box(Vector3(0.34, 0.045, 0.30)), Vector3(0, 1.70, 0.015), fabric_dark)
    _part(model, _box(Vector3(0.235, 0.055, 0.035)), Vector3(0, 1.69, -0.137), rubber)
    _part(model, _box(Vector3(0.12, 0.025, 0.018)), Vector3(0, 1.33, -0.205), rebel_red)

    _part(model, _capsule(0.19, 0.46), Vector3(0, 1.22, -0.115), armor).scale = Vector3(1.0, 1.0, 0.55)
    for pouch_x in [-0.145, 0.0, 0.145]:
        _part(model, _box(Vector3(0.105, 0.13, 0.075)), Vector3(pouch_x, 1.02, -0.205), fabric_dark)
    _part(model, _box(Vector3(0.075, 0.22, 0.075)), Vector3(-0.205, 1.22, -0.12), trim)
    _part(model, _box(Vector3(0.075, 0.22, 0.075)), Vector3(0.205, 1.22, -0.12), trim)
    _part(model, _box(Vector3(0.34, 0.48, 0.19)), Vector3(0, 1.22, 0.235), fabric_dark)
    _part(model, _box(Vector3(0.13, 0.25, 0.06)), Vector3(-0.205, 1.20, 0.19), fabric)
    _part(model, _box(Vector3(0.13, 0.25, 0.06)), Vector3(0.205, 1.20, 0.19), fabric)

    for side in [-1, 1]:
        _part(model, _sphere(0.135), Vector3(0.32 * side, 1.43, 0), fabric)
        var shoulder := Node3D.new()
        shoulder.position = Vector3(0.34 * side, 1.43, 0)
        model.add_child(shoulder)
        _part(shoulder, _capsule(0.095, 0.43), Vector3(0, -0.23, 0), fabric)
        _part(shoulder, _sphere(0.09), Vector3(0, -0.43, -0.005), fabric_dark)
        _part(shoulder, _capsule(0.078, 0.34), Vector3(0, -0.61, -0.015), armor)
        _part(shoulder, _sphere(0.075), Vector3(0, -0.79, -0.035), rubber)
        _part(shoulder, _box(Vector3(0.13, 0.12, 0.12)), Vector3(0, -0.24, -0.025), trim)
        arms.append(shoulder)

    for side in [-1, 1]:
        _part(model, _box(Vector3(0.16, 0.13, 0.055)), Vector3(0.14 * side, 0.47, -0.12), fabric_dark)
        _part(model, _box(Vector3(0.12, 0.07, 0.035)), Vector3(0.14 * side, 0.48, -0.153), trim)
    _part(model, _box(Vector3(0.08, 0.12, 0.035)), Vector3(0.235, 1.30, -0.14), rebel_red)


func _build_camera() -> void:
    cam_rig = Node3D.new()
    cam_rig.position = Vector3(0, 1.55, 0)
    add_child(cam_rig)

    pitch_pivot = Node3D.new()
    pitch_pivot.position = Vector3(0.45, 0, 0)  # over-the-shoulder offset
    cam_rig.add_child(pitch_pivot)

    spring_arm = SpringArm3D.new()
    spring_arm.spring_length = CAM_DISTANCE
    spring_arm.margin = 0.15
    spring_arm.collision_mask = 1
    pitch_pivot.add_child(spring_arm)
    spring_arm.add_excluded_object(get_rid())

    camera = Camera3D.new()
    camera.fov = 72.0
    camera.far = 500.0
    spring_arm.add_child(camera)
    camera.make_current()


# ---------------------------------------------------------------- input

func apply_look(delta_deg: Vector2) -> void:
    yaw -= deg_to_rad(delta_deg.x)
    pitch_deg = clampf(pitch_deg - delta_deg.y, -70.0, 55.0)
    cam_rig.rotation.y = yaw
    pitch_pivot.rotation.x = deg_to_rad(pitch_deg)


func apply_look_pixels(delta_px: Vector2) -> void:
    apply_look(delta_px * GameSettings.touch_sensitivity)


func _unhandled_input(event: InputEvent) -> void:
    if get_tree().paused:
        return
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        apply_look(event.relative * GameSettings.mouse_sensitivity)
    elif event is InputEventMouseButton and event.pressed and not GameSettings.uses_touch_controls():
        if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- movement

func _set_crouch(on: bool) -> void:
    if on == crouching:
        return
    if not on:
        # Only stand up if there is headroom.
        if test_move(global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)):
            return
    crouching = on
    capsule.height = CROUCH_HEIGHT if crouching else STAND_HEIGHT
    collider.position.y = capsule.height * 0.5


func _physics_process(delta: float) -> void:
    if drop_active:
        _process_drop(delta)
        return
    _set_crouch(Input.is_action_pressed("crouch"))

    if not is_on_floor():
        velocity.y -= gravity * delta
    elif Input.is_action_just_pressed("jump") and not crouching:
        velocity.y = JUMP_VELOCITY

    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)

    var speed := WALK_SPEED
    if crouching:
        speed = CROUCH_SPEED
    elif Input.is_action_pressed("sprint") and input_dir.y <= 0.1:
        speed = SPRINT_SPEED

    var target := Vector2(move.x, move.z) * speed
    var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
    var hv := Vector2(velocity.x, velocity.z).move_toward(target, accel * delta)
    velocity.x = hv.x
    velocity.z = hv.y

    if hv.length() > 0.2:
        var face := atan2(-hv.x, -hv.y)
        model.rotation.y = lerp_angle(model.rotation.y, face, minf(1.0, 12.0 * delta))

    move_and_slide()

    # Fell off the map: respawn.
    if global_position.y < -30.0:
        global_position = spawn_point
        velocity = Vector3.ZERO


func _process(delta: float) -> void:
    var speed := Vector2(velocity.x, velocity.z).length()
    var amp: float = clampf(speed / SPRINT_SPEED, 0.0, 1.0) if is_on_floor() else 0.15
    anim_time += delta * (speed * 1.6 + 0.001)
    if use_rigged_character:
        _update_rigged_character_animation(speed)
    elif legs.size() >= 2 and arms.size() >= 2:
        var swing := sin(anim_time) * 0.8 * amp
        legs[0].rotation.x = swing
        legs[1].rotation.x = -swing
        arms[0].rotation.x = -swing
        arms[1].rotation.x = swing

        var idle_weight: float = 1.0 - amp if is_on_floor() else 0.25
        if torso_visual != null:
            torso_visual.scale.y = 1.0 + sin(anim_time * 2.1) * 0.012 * idle_weight
        if helmet_visual != null:
            helmet_visual.position.y = 1.755 + sin(anim_time * 2.1 + 0.35) * 0.009 * idle_weight
        if speed < 0.2:
            arms[0].rotation.z = sin(anim_time * 1.05) * 0.012
            arms[1].rotation.z = -sin(anim_time * 1.05) * 0.012
        else:
            arms[0].rotation.z = 0.0
            arms[1].rotation.z = 0.0

        var target_scale := CROUCH_HEIGHT / STAND_HEIGHT if crouching else 1.0
        model.scale.y = lerpf(model.scale.y, target_scale, minf(1.0, 12.0 * delta))
    var target_cam := 1.1 if crouching else 1.55
    cam_rig.position.y = lerpf(cam_rig.position.y, target_cam, minf(1.0, 10.0 * delta))
    if camera != null:
        var target_fov := 48.0 if Input.is_action_pressed("aim") else (68.0 if crouching else (79.0 if speed > WALK_SPEED * 1.35 and is_on_floor() else 72.0))
        if drop_active:
            target_fov = 76.0
        camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 3.5))


func apply_damage(amount: float) -> void:
    if combat_stats != null:
        combat_stats.apply_damage(amount)



func start_drop() -> void:
    drop_active = true
    parachute_deployed = false
    global_position = Vector3(0.0, 58.0, 0.0)
    velocity = Vector3(0.0, -3.0, 0.0)
    _set_parachute_visible(false)


func deploy_parachute() -> bool:
    if not drop_active or parachute_deployed or global_position.y < 5.0:
        return false
    parachute_deployed = true
    _build_parachute_visual()
    _set_parachute_visible(true)
    return true


func _process_drop(delta: float) -> void:
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
    var glide_speed := 11.0 if parachute_deployed else 8.0
    var target := Vector2(move.x, move.z) * glide_speed
    var horizontal := Vector2(velocity.x, velocity.z).move_toward(target, 7.0 * delta)
    velocity.x = horizontal.x
    velocity.z = horizontal.y

    if parachute_deployed:
        velocity.y = move_toward(velocity.y, -5.2, 10.0 * delta)
    else:
        velocity.y = maxf(velocity.y - gravity * delta, -34.0)

    if horizontal.length() > 0.2:
        var face := atan2(-horizontal.x, -horizontal.y)
        model.rotation.y = lerp_angle(model.rotation.y, face, minf(1.0, 8.0 * delta))
    move_and_slide()

    if is_on_floor():
        drop_active = false
        parachute_deployed = false
        velocity = Vector3.ZERO
        _set_parachute_visible(false)
    elif global_position.y < -20.0:
        drop_active = false
        parachute_deployed = false
        global_position = spawn_point
        velocity = Vector3.ZERO
        _set_parachute_visible(false)


func _build_parachute_visual() -> void:
    if parachute_visual != null:
        return
    parachute_visual = Node3D.new()
    parachute_visual.name = "ParachuteVisual"
    add_child(parachute_visual)

    var canopy := MeshInstance3D.new()
    var canopy_mesh := SphereMesh.new()
    canopy_mesh.radius = 1.7
    canopy_mesh.height = 1.35
    canopy.mesh = canopy_mesh
    canopy.position = Vector3(0.0, 5.0, 0.0)
    canopy.scale = Vector3(1.45, 0.62, 1.05)
    var canopy_material := StandardMaterial3D.new()
    canopy_material.albedo_color = Color(0.78, 0.08, 0.16)
    canopy_material.roughness = 0.72
    canopy_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    canopy.material_override = canopy_material
    parachute_visual.add_child(canopy)

    var ropes := ImmediateMesh.new()
    var rope_material := StandardMaterial3D.new()
    rope_material.albedo_color = Color(0.9, 0.86, 0.74)
    rope_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    ropes.surface_begin(Mesh.PRIMITIVE_LINES, rope_material)
    for side in [-1.0, 1.0]:
        for fore in [-1.0, 1.0]:
            ropes.surface_add_vertex(Vector3(side * 2.0, 4.5, fore * 0.9))
            ropes.surface_add_vertex(Vector3(side * 0.28, 1.5, fore * 0.2))
    ropes.surface_end()
    var rope_instance := MeshInstance3D.new()
    rope_instance.mesh = ropes
    parachute_visual.add_child(rope_instance)


func _set_parachute_visible(value: bool) -> void:
    if parachute_visual != null:
        parachute_visual.visible = value
