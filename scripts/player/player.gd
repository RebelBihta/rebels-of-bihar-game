extends CharacterBody3D

signal drop_landed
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
const PRONE_HEIGHT := 0.72
const PRONE_SPEED := 1.15
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.14
const RADIUS := 0.35
const CAM_DISTANCE := 3.4
const PARACHUTE_SINK_SPEED := -5.2
const PARACHUTE_FLARE_SPEED := -1.8
const PARACHUTE_FLARE_HEIGHT := 8.0
const PARACHUTE_VERTICAL_BRAKE := 26.0
const WeaponSystemScript := preload("res://scripts/combat/weapon_system.gd")
const CombatStatsScript := preload("res://scripts/combat/combat_stats.gd")
const PlayerInventoryScript := preload("res://scripts/inventory/player_inventory.gd")

var spawn_point := Vector3(0.0, 1.0, 10.0)
var gravity: float = 9.8
var yaw: float = 0.0  # radians
var pitch_deg: float = -12.0
var crouching: bool = false
var prone: bool = false
var anim_time: float = 0.0
var footstep_timer: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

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
var drop_active: bool = false
var aircraft_mode: bool = false
var parachute_deployed: bool = false
var landing_recovery_timer: float = 0.0
var parachute_visual: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var hand_nodes: Array[Node3D] = []
var torso_visual: MeshInstance3D
var helmet_visual: MeshInstance3D
var placeholder_visual: Node3D
var imported_soldier: Node3D
var imported_animation_player: AnimationPlayer
var imported_skeleton: Skeleton3D
var imported_static_soldier: bool = false
var imported_bone_indices: Dictionary = {}
var imported_animation_name: String = ""
var weapon_socket: Node3D
var weapon_socket_mode: String = "MODEL_FALLBACK"
var weapon_hand_bone_name: String = ""
var combat_aim_pose: bool = false
var combat_reload_pose: bool = false
var combat_fire_pose_time: float = 0.0
var combat_pose_blend: float = 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    add_to_group("player")
    gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
    _ensure_prone_input_action()
    collision_layer = 2
    collision_mask = 1
    # Stabilize CharacterBody3D grounding on uneven DEM terrain and small seams.
    floor_snap_length = 0.55
    floor_max_angle = deg_to_rad(55.0)
    floor_stop_on_slope = true
    floor_constant_speed = true
    max_slides = 8
    safe_margin = 0.05
    _build_collider()
    _build_model()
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
        m.emission_energy_multiplier = 0.45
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
    model.name = "CharacterVisualRoot"
    add_child(model)
    placeholder_visual = Node3D.new()
    placeholder_visual.name = "FallbackSoldier"
    model.add_child(placeholder_visual)
    var armor := Color(0.12, 0.16, 0.13)
    var dark := Color(0.055, 0.065, 0.055)
    var neon := Color(0.22, 0.29, 0.19)

    # Legs (pivot at the hip so they can swing)
    for side in [-1, 1]:
        var hip := Node3D.new()
        hip.position = Vector3(0.14 * side, 0.85, 0.0)
        placeholder_visual.add_child(hip)
        _part(hip, _capsule(0.115, 0.52), Vector3(0, -0.26, 0), dark)
        var knee := Node3D.new()
        knee.position = Vector3(0.0, -0.50, 0.0)
        hip.add_child(knee)
        # Lower leg and boot terminate at the visual ground plane (y=0).
        # The previous shin length pushed the boot below the terrain and made
        # the soldier silhouette look detached from its floor contact.
        _part(knee, _capsule(0.105, 0.36), Vector3(0.0, -0.18, 0.0), dark)
        _part(knee, _box(Vector3(0.17, 0.10, 0.24)), Vector3(0.0, -0.30, -0.055), dark)
        legs.append(hip)
        knees.append(knee)

    # Torso, belt, chest neon strip
    torso_visual = _part(placeholder_visual, _box(Vector3(0.52, 0.62, 0.3)), Vector3(0, 1.2, 0), armor)
    _part(placeholder_visual, _box(Vector3(0.54, 0.08, 0.32)), Vector3(0, 0.9, 0), dark)
    _part(placeholder_visual, _box(Vector3(0.34, 0.04, 0.02)), Vector3(0, 1.32, -0.16), neon, true)

    # Helmet and visor (front of the character is -Z)
    helmet_visual = _part(placeholder_visual, _sphere(0.19), Vector3(0, 1.62, 0), armor)
    _part(placeholder_visual, _box(Vector3(0.26, 0.07, 0.06)), Vector3(0, 1.6, -0.18), neon, true)

    # Backpack
    _part(placeholder_visual, _box(Vector3(0.36, 0.5, 0.18)), Vector3(0, 1.2, 0.24), dark)
    _part(placeholder_visual, _box(Vector3(0.06, 0.06, 0.02)), Vector3(0, 1.35, 0.34), neon, true)

    # Arms (pivot at the shoulder)
    for side in [-1, 1]:
        var shoulder := Node3D.new()
        shoulder.position = Vector3(0.34 * side, 1.45, 0.0)
        placeholder_visual.add_child(shoulder)
        _part(shoulder, _capsule(0.075, 0.52), Vector3(0.0, -0.25, 0.0), armor)
        var elbow := Node3D.new()
        elbow.position = Vector3(0.0, -0.29, -0.015)
        shoulder.add_child(elbow)
        _part(elbow, _capsule(0.065, 0.40), Vector3(0.0, -0.19, -0.015), armor)
        var hand := Node3D.new()
        hand.position = Vector3(0.0, -0.28, -0.035)
        elbow.add_child(hand)
        _part(hand, _sphere(0.065), Vector3.ZERO, dark)
        arms.append(shoulder)
        elbows.append(elbow)
        hand_nodes.append(hand)
    # Original tactical silhouette: plate carrier, pouches, knee pads, boots and helmet details.
    var fabric := Color(0.24, 0.27, 0.22)
    var trim := Color(0.38, 0.40, 0.32)
    for side in [-1, 1]:
        _part(placeholder_visual, _box(Vector3(0.22, 0.22, 0.12)), Vector3(0.14 * side, 0.48, -0.01), dark)
        _part(placeholder_visual, _box(Vector3(0.19, 0.12, 0.13)), Vector3(0.14 * side, 0.10, -0.05), fabric)
        _part(placeholder_visual, _box(Vector3(0.12, 0.18, 0.08)), Vector3(0.14 * side, 0.88, -0.17), trim)
        _part(placeholder_visual, _box(Vector3(0.16, 0.20, 0.12)), Vector3(0.29 * side, 1.48, 0.0), dark)
        _part(placeholder_visual, _box(Vector3(0.12, 0.12, 0.08)), Vector3(0.29 * side, 1.46, -0.075), trim)
    _part(placeholder_visual, _box(Vector3(0.38, 0.34, 0.10)), Vector3(0.0, 1.18, -0.19), fabric)
    for pouch_x in [-0.16, 0.0, 0.16]:
        _part(placeholder_visual, _box(Vector3(0.11, 0.14, 0.09)), Vector3(pouch_x, 1.02, -0.245), dark)
    _part(placeholder_visual, _box(Vector3(0.34, 0.06, 0.34)), Vector3(0.0, 1.78, 0.0), dark)
    _part(placeholder_visual, _box(Vector3(0.28, 0.05, 0.10)), Vector3(0.0, 1.70, -0.12), trim)
    _part(placeholder_visual, _box(Vector3(0.18, 0.07, 0.04)), Vector3(0.0, 1.62, -0.215), Color(0.04, 0.08, 0.10))
    _part(placeholder_visual, _box(Vector3(0.12, 0.05, 0.03)), Vector3(0.0, 1.34, -0.22), neon, true)


    # Use the imported soldier only if it has a real skeletal locomotion rig.
    # The current soldier_human.glb is a static mesh without a skin or animation
    # clips; showing it hides the moving fallback and creates a floating walk.
    var soldier_resource := load("res://soldier_human.glb")
    if soldier_resource is PackedScene:
        var candidate := (soldier_resource as PackedScene).instantiate()
        if candidate is Node3D:
            model.add_child(candidate)
            var candidate_skeleton := _find_skeleton(candidate)
            var candidate_player := _find_animation_player(candidate)
            var has_locomotion := false
            if candidate_player != null:
                for clip_name in candidate_player.get_animation_list():
                    var clip_lower := str(clip_name).to_lower()
                    if clip_lower.contains("idle") or clip_lower.contains("walk") or clip_lower.contains("run") or clip_lower.contains("locomotion"):
                        has_locomotion = true
                        break
            if has_locomotion or candidate_skeleton != null:
                imported_soldier = candidate as Node3D
                imported_soldier.name = "HumanSoldier"
                imported_animation_player = candidate_player
                imported_skeleton = candidate_skeleton
                placeholder_visual.visible = false
                _apply_realistic_soldier_materials(imported_soldier)
                if imported_animation_player != null and has_locomotion:
                    _play_soldier_animation(["idle", "idle_armed", "mixamo.com"])
                elif imported_skeleton != null:
                    _cache_soldier_bones()
                    push_warning("Soldier rig found without locomotion clips; using procedural bone posing.")
            else:
                # Prefer the actual textured human mesh over the capsule/box
                # mannequin. This asset is static, so root motion adds a subtle
                # grounded gait until a fully animated rigged soldier is added.
                imported_soldier = candidate as Node3D
                imported_soldier.name = "StaticHumanSoldier"
                imported_static_soldier = true
                placeholder_visual.visible = false
                _apply_realistic_soldier_materials(imported_soldier)
                push_warning("soldier_human.glb has no skin rig; showing textured human mesh with restrained root-motion gait.")
        else:
            candidate.queue_free()
            push_warning("soldier_human.glb root is not Node3D; using fallback soldier.")
    else:
        push_warning("soldier_human.glb unavailable; using fallback soldier.")

    # Rifle socket follows the real right-hand bone, or the procedural right arm.
    var soldier_skeleton := _find_skeleton(imported_soldier) if imported_soldier != null else null
    var right_hand_index := _find_right_hand_bone(soldier_skeleton) if soldier_skeleton != null else -1
    if right_hand_index >= 0:
        var hand_attachment := BoneAttachment3D.new()
        hand_attachment.name = "RightHandWeaponSocket"
        weapon_hand_bone_name = soldier_skeleton.get_bone_name(right_hand_index)
        hand_attachment.bone_name = weapon_hand_bone_name
        soldier_skeleton.add_child(hand_attachment)
        hand_attachment.position = Vector3(0.02, 0.0, -0.06)
        weapon_socket = hand_attachment
        weapon_socket_mode = "SKELETON_RIGHT_HAND"
    elif imported_soldier == null and hand_nodes.size() >= 2:
        weapon_socket = Node3D.new()
        weapon_socket.name = "RightHandWeaponSocket"
        hand_nodes[1].add_child(weapon_socket)
        weapon_socket.position = Vector3(0.0, 0.0, -0.035)
        weapon_socket_mode = "PROCEDURAL_RIGHT_HAND"
    else:
        weapon_socket = Node3D.new()
        weapon_socket.name = "RightHandWeaponSocket"
        # Static imported human mesh has no hand bone; keep the weapon at the
        # right-hand grip location instead of reverting to a primitive body.
        if imported_soldier != null:
            imported_soldier.add_child(weapon_socket)
            weapon_socket.position = _estimate_static_human_grip(imported_soldier)
            weapon_socket.rotation = Vector3(deg_to_rad(-5.0), 0.0, deg_to_rad(4.0))
            weapon_socket_mode = "STATIC_HUMAN_GRIP"
        else:
            weapon_socket.position = Vector3(0.30, 1.18, -0.28)
            model.add_child(weapon_socket)
            weapon_socket_mode = "MODEL_FALLBACK"

func _estimate_static_human_grip(root: Node3D) -> Vector3:
    # Derive the socket from the imported mesh bounds instead of assuming the
    # asset origin/scale. This keeps the rifle near the right chest/hand region
    # if the GLB is re-exported with a different unit scale or pivot.
    var found_bounds := false
    var combined := AABB()
    var pending: Array[Node] = [root]
    var inverse_root := root.global_transform.affine_inverse()
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        for child in node.get_children():
            pending.append(child)
        if not node is MeshInstance3D:
            continue
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var relative_transform := inverse_root * mesh_instance.global_transform
        var mesh_bounds := mesh_instance.get_aabb() * relative_transform
        if not found_bounds:
            combined = mesh_bounds
            found_bounds = true
        else:
            combined = combined.merge(mesh_bounds)
    if not found_bounds or combined.size.length() < 0.05:
        return Vector3(0.30, 1.18, -0.28)
    # Rifle grip sits around lower-chest height, offset toward the right side
    # and forward of the torso. WeaponSystem's grip offset aligns the receiver.
    return Vector3(
        combined.position.x + combined.size.x * 0.66,
        combined.position.y + combined.size.y * 0.66,
        combined.position.z + combined.size.z * 0.38
    )


func _apply_realistic_soldier_materials(root: Node) -> void:
    if root == null:
        return
    var pending: Array[Node] = [root]
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        for child in node.get_children():
            pending.append(child)
        if not node is MeshInstance3D:
            continue
        var mesh_instance := node as MeshInstance3D
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        if mesh_instance.material_override is StandardMaterial3D:
            var override_material := (mesh_instance.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
            _tune_soldier_surface_material(override_material, str(mesh_instance.name))
            mesh_instance.material_override = override_material
        if mesh_instance.mesh == null:
            continue
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var source_material := mesh_instance.get_active_material(surface_index)
            if source_material is StandardMaterial3D:
                var tuned := (source_material as StandardMaterial3D).duplicate() as StandardMaterial3D
                _tune_soldier_surface_material(tuned, str(mesh_instance.mesh.surface_get_name(surface_index)))
                mesh_instance.set_surface_override_material(surface_index, tuned)


func _tune_soldier_surface_material(material: StandardMaterial3D, label: String) -> void:
    var surface_name := label.to_lower()
    # Preserve the source albedo/normal/roughness textures; only remove the
    # overly plastic sheen that makes tactical cloth and skin look toy-like.
    if surface_name.contains("metal") or surface_name.contains("buckle") or surface_name.contains("barrel"):
        material.roughness = maxf(material.roughness, 0.48)
        material.metallic = minf(material.metallic, 0.62)
    elif surface_name.contains("skin") or surface_name.contains("face") or surface_name.contains("hand"):
        material.roughness = maxf(material.roughness, 0.78)
        material.metallic = 0.0
    else:
        material.roughness = maxf(material.roughness, 0.82)
        material.metallic = minf(material.metallic, 0.18)


func _cache_soldier_bones() -> void:
    imported_bone_indices.clear()
    if imported_skeleton == null:
        return
    for bone_index in range(imported_skeleton.get_bone_count()):
        var bone_name := imported_skeleton.get_bone_name(bone_index).to_lower()
        var normalized := bone_name.replace("mixamorig", "").replace("_", "").replace(".", "").replace(":", "").replace("-", "")
        if normalized.contains("leftupleg") or normalized.contains("leftthigh"):
            imported_bone_indices["left_thigh"] = bone_index
        elif normalized.contains("rightupleg") or normalized.contains("rightthigh"):
            imported_bone_indices["right_thigh"] = bone_index
        elif normalized.contains("leftleg") or normalized.contains("leftcalf"):
            imported_bone_indices["left_calf"] = bone_index
        elif normalized.contains("rightleg") or normalized.contains("rightcalf"):
            imported_bone_indices["right_calf"] = bone_index
        elif normalized.contains("leftarm") and not normalized.contains("forearm"):
            imported_bone_indices["left_arm"] = bone_index
        elif normalized.contains("rightarm") and not normalized.contains("forearm"):
            imported_bone_indices["right_arm"] = bone_index
        elif normalized.contains("leftforearm"):
            imported_bone_indices["left_forearm"] = bone_index
        elif normalized.contains("rightforearm"):
            imported_bone_indices["right_forearm"] = bone_index
        elif normalized.ends_with("spine") or normalized.ends_with("spine1"):
            imported_bone_indices["spine"] = bone_index
        elif normalized.ends_with("hips"):
            imported_bone_indices["hips"] = bone_index


func _set_procedural_bone_pose(key: String, axis: Vector3, angle: float) -> void:
    if imported_skeleton == null or not imported_bone_indices.has(key):
        return
    var bone_index := int(imported_bone_indices[key])
    imported_skeleton.set_bone_pose_rotation(bone_index, Quaternion(axis, angle))


func _apply_procedural_soldier_pose(speed: float) -> void:
    if imported_skeleton == null:
        return
    imported_skeleton.reset_bone_poses()
    var moving := is_on_floor() and speed > 0.18 and not prone
    var sprint_weight := clampf(speed / SPRINT_SPEED, 0.0, 1.0) if moving else 0.0
    var stride_rate := 5.0 + sprint_weight * 4.0
    var swing := sin(anim_time * stride_rate) * 0.52 * sprint_weight
    var opposite_swing := -swing
    if prone:
        swing = sin(anim_time * 3.0) * 0.10
        opposite_swing = -swing
    _set_procedural_bone_pose("left_thigh", Vector3.RIGHT, swing)
    _set_procedural_bone_pose("right_thigh", Vector3.RIGHT, opposite_swing)
    _set_procedural_bone_pose("left_calf", Vector3.RIGHT, maxf(0.0, -swing) * 0.72)
    _set_procedural_bone_pose("right_calf", Vector3.RIGHT, maxf(0.0, swing) * 0.72)

    # Maintain a two-handed rifle-ready pose while adding restrained counter-swing.
    # This prevents the imported static/rigged soldier from looking like it glides.
    var aim_blend := 1.0 if combat_aim_pose or combat_reload_pose or combat_fire_pose_time > 0.0 else 0.78
    var arm_counter := swing * 0.10
    _set_procedural_bone_pose("right_arm", Vector3.RIGHT, -1.05 * aim_blend + arm_counter)
    _set_procedural_bone_pose("left_arm", Vector3.RIGHT, -0.82 * aim_blend - arm_counter)
    _set_procedural_bone_pose("right_forearm", Vector3.RIGHT, -0.30 * aim_blend)
    _set_procedural_bone_pose("left_forearm", Vector3.RIGHT, -0.64 * aim_blend)
    _set_procedural_bone_pose("spine", Vector3.RIGHT, -0.07 * aim_blend - sprint_weight * 0.035)

    # Slight shoulder recoil on a shot, decaying through the existing fire-pose timer.
    var recoil := clampf(combat_fire_pose_time / 0.14, 0.0, 1.0)
    if recoil > 0.0:
        _set_procedural_bone_pose("spine", Vector3.RIGHT, -0.07 * aim_blend - sprint_weight * 0.035 - recoil * 0.035)
        _set_procedural_bone_pose("right_arm", Vector3.RIGHT, -1.05 * aim_blend + arm_counter + recoil * 0.045)
    if not moving and imported_bone_indices.has("hips"):
        _set_procedural_bone_pose("hips", Vector3.RIGHT, sin(anim_time * 1.8) * 0.012)


func _find_skeleton(node: Node) -> Skeleton3D:
    if node == null:
        return null
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null


func _find_right_hand_bone(skeleton: Skeleton3D) -> int:
    if skeleton == null:
        return -1
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower()
        var normalized := bone_name.replace("_", "").replace(".", "").replace(":", "").replace("-", "")
        if normalized.ends_with("righthand") or normalized == "handr" or normalized.ends_with("hand_r"):
            return bone_index
    return -1


func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child in node.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null


func _play_soldier_animation(candidates: Array) -> bool:
    if imported_animation_player == null:
        return false
    var animations := imported_animation_player.get_animation_list()
    for candidate in candidates:
        var wanted := str(candidate).to_lower()
        for animation_name in animations:
            if str(animation_name).to_lower().contains(wanted):
                if imported_animation_name != str(animation_name):
                    imported_animation_player.play(str(animation_name), 0.18)
                    imported_animation_name = str(animation_name)
                return true
    return false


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

func _ensure_prone_input_action() -> void:
    if not InputMap.has_action("prone"):
        InputMap.add_action("prone")
        var key := InputEventKey.new()
        key.physical_keycode = KEY_Z
        InputMap.action_add_event("prone", key)


func _set_stance(next_prone: bool, next_crouch: bool) -> void:
    var target_height := PRONE_HEIGHT if next_prone else (CROUCH_HEIGHT if next_crouch else STAND_HEIGHT)
    if target_height > capsule.height:
        # Do not stand/crouch into a ceiling or low obstacle.
        if test_move(global_transform, Vector3.UP * (target_height - capsule.height)):
            return
    prone = next_prone
    crouching = next_crouch and not next_prone
    capsule.height = target_height
    collider.position.y = capsule.height * 0.5


func _set_crouch(on: bool) -> void:
    if prone and on:
        return
    _set_stance(false, on)


func _set_prone(on: bool) -> void:
    _set_stance(on, false)


func _physics_process(delta: float) -> void:
    if aircraft_mode:
        velocity = Vector3.ZERO
        return
    if drop_active:
        _process_drop(delta)
        return
    if combat_stats != null and bool(combat_stats.get("is_downed")):
        _process_downed_crawl(delta)
        return
    if model != null:
        model.rotation.z = move_toward(model.rotation.z, 0.0, 5.0 * delta)
    if Input.is_action_just_pressed("prone"):
        _set_prone(not prone)
    elif prone and Input.is_action_just_pressed("crouch"):
        _set_prone(false)
    if not prone:
        _set_crouch(Input.is_action_pressed("crouch"))

    if Input.is_action_just_pressed("jump"):
        jump_buffer_timer = JUMP_BUFFER_TIME
    else:
        jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

    if is_on_floor():
        coyote_timer = COYOTE_TIME
        # Clear accumulated downward velocity on confirmed ground contact.
        # CharacterBody3D then keeps floor snap active across small DEM seams.
        if velocity.y < 0.0:
            velocity.y = 0.0
    else:
        coyote_timer = maxf(0.0, coyote_timer - delta)
        velocity.y -= gravity * delta

    # Short input grace windows make touch controls reliable on uneven ground:
    # buffered jump survives a slightly early tap; coyote time survives tiny ledges.
    if jump_buffer_timer > 0.0 and coyote_timer > 0.0 and not crouching and not prone:
        velocity.y = JUMP_VELOCITY
        jump_buffer_timer = 0.0
        coyote_timer = 0.0

    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)

    var speed := WALK_SPEED
    if prone:
        speed = PRONE_SPEED
    elif crouching:
        speed = CROUCH_SPEED
    elif Input.is_action_pressed("sprint") and input_dir.y <= 0.1:
        speed = SPRINT_SPEED

    var target := Vector2(move.x, move.z) * speed
    var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
    var hv := Vector2(velocity.x, velocity.z).move_toward(target, accel * delta)
    velocity.x = hv.x
    velocity.z = hv.y

    var wants_combat_facing: bool = weapon_system != null and (weapon_system.aiming or combat_aim_pose)
    if wants_combat_facing:
        # When ADS/firing, turn the soldier toward the camera aim direction
        # even while standing still; otherwise shots travel sideways from the body.
        model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, 10.0 * delta))
    elif hv.length() > 0.2:
        var face := atan2(-hv.x, -hv.y)
        model.rotation.y = lerp_angle(model.rotation.y, face, minf(1.0, 12.0 * delta))

    move_and_slide()
    if is_on_floor() and velocity.y < 0.0:
        velocity.y = 0.0

    # Fell off the map: respawn.
    if global_position.y < -30.0:
        global_position = spawn_point
        velocity = Vector3.ZERO


func _process_downed_crawl(delta: float) -> void:
    # A knocked player can slowly crawl to nearby cover, but cannot jump or sprint.
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
    var target := Vector2(move.x, move.z) * 1.15
    var horizontal := Vector2(velocity.x, velocity.z).move_toward(target, 5.0 * delta)
    velocity.x = horizontal.x
    velocity.z = horizontal.y
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    if model != null:
        model.rotation.z = move_toward(model.rotation.z, deg_to_rad(62.0), 4.0 * delta)
    move_and_slide()


func _process(delta: float) -> void:
    var speed := Vector2(velocity.x, velocity.z).length()
    if is_on_floor() and speed > 1.0 and not drop_active:
        footstep_timer -= delta
        if footstep_timer <= 0.0:
            AudioManager.play_sfx_3d("footstep", global_position, 18.0)
            footstep_timer = 0.34 if speed > SPRINT_SPEED * 0.72 else (0.48 if crouching else 0.42)
    else:
        footstep_timer = minf(footstep_timer, 0.08)
    var amp: float = clampf(speed / SPRINT_SPEED, 0.0, 1.0) if is_on_floor() else 0.15
    anim_time += delta * (speed * 1.6 + 0.001)
    var swing := sin(anim_time) * 0.8 * amp
    legs[0].rotation.x = swing
    legs[1].rotation.x = -swing
    # Knee flex lifts the trailing boot, preventing the stiff sliding gait.
    if knees.size() == 2:
        knees[0].rotation.x = maxf(0.0, -swing) * 0.82
        knees[1].rotation.x = maxf(0.0, swing) * 0.82
        # Lift the boot during the swing phase, then return it to a flat stance.
        knees[0].rotation.x += maxf(0.0, swing) * 0.10
        knees[1].rotation.x += maxf(0.0, -swing) * 0.10
    arms[0].rotation.x = -swing
    arms[1].rotation.x = swing

    # Lightweight upper-body weapon pose for the procedural fallback rig.
    combat_fire_pose_time = maxf(0.0, combat_fire_pose_time - delta)
    # The rifle stays shouldered during normal movement, with a stronger pose
    # while aiming, firing or reloading.
    var pose_target := 0.58
    if combat_aim_pose or combat_reload_pose or combat_fire_pose_time > 0.0:
        pose_target = 1.0
    combat_pose_blend = move_toward(combat_pose_blend, pose_target, delta * 5.5)
    if placeholder_visual != null and placeholder_visual.visible and arms.size() >= 2:
        var left_target := 0.92 * combat_pose_blend
        var right_target := 1.12 * combat_pose_blend
        if combat_reload_pose:
            left_target = 0.45 * combat_pose_blend
            right_target = 0.78 * combat_pose_blend
        arms[0].rotation.x = lerpf(arms[0].rotation.x, left_target - swing * 0.12, minf(1.0, delta * 9.0))
        arms[1].rotation.x = lerpf(arms[1].rotation.x, right_target + swing * 0.08, minf(1.0, delta * 9.0))
        arms[0].rotation.z = lerpf(arms[0].rotation.z, -0.10 * combat_pose_blend, minf(1.0, delta * 8.0))
        arms[1].rotation.z = lerpf(arms[1].rotation.z, 0.08 * combat_pose_blend, minf(1.0, delta * 8.0))
        if elbows.size() == 2:
            elbows[0].rotation.x = lerpf(elbows[0].rotation.x, -0.48 * combat_pose_blend, minf(1.0, delta * 9.0))
            elbows[1].rotation.x = lerpf(elbows[1].rotation.x, -0.36 * combat_pose_blend, minf(1.0, delta * 9.0))
        # Counter-rotate the rifle socket so the forearm can lift into a grip
        # without pitching the barrel skyward; its position still follows the palm.
        if weapon_socket != null and weapon_socket_mode == "PROCEDURAL_RIGHT_HAND":
            weapon_socket.rotation.x = -arms[1].rotation.x

    # Subtle idle breathing and helmet movement; keeps the procedural soldier alive
    # without adding skeleton/animation overhead on mobile.
    var idle_weight: float = 1.0 - amp if is_on_floor() else 0.25
    if torso_visual != null:
        torso_visual.scale.y = 1.0 + sin(anim_time * 2.1) * 0.012 * idle_weight
    if helmet_visual != null:
        helmet_visual.position.y = 1.62 + sin(anim_time * 2.1 + 0.35) * 0.009 * idle_weight
    if speed < 0.2:
        arms[0].rotation.z = sin(anim_time * 1.05) * 0.012
        arms[1].rotation.z = -sin(anim_time * 1.05) * 0.012
    else:
        arms[0].rotation.z = 0.0
        arms[1].rotation.z = 0.0

    var target_scale := PRONE_HEIGHT / STAND_HEIGHT if prone else (CROUCH_HEIGHT / STAND_HEIGHT if crouching else 1.0)
    model.scale.y = lerpf(model.scale.y, target_scale, minf(1.0, 12.0 * delta))
    if imported_static_soldier and imported_soldier != null:
        if weapon_socket != null and weapon_socket_mode == "STATIC_HUMAN_GRIP":
            # The static GLB has no hand bone, but keep the attached rifle
            # pitched with the over-shoulder camera so elevated/low targets
            # do not leave the barrel visually level while aiming.
            var pitch_target := deg_to_rad(clampf(pitch_deg, -32.0, 24.0))
            if not combat_aim_pose:
                pitch_target *= 0.62
            weapon_socket.rotation.x = lerpf(weapon_socket.rotation.x, pitch_target, minf(1.0, delta * 8.0))
        # Restrained body bob and weight shift keep the textured model grounded
        # without pretending the unrigged GLB has limb animation clips.
        var gait_weight := clampf(speed / SPRINT_SPEED, 0.0, 1.0) if is_on_floor() else 0.08
        var gait_rate := 7.2 if speed > WALK_SPEED * 1.35 else 5.4
        # Keep the static GLB planted: small pelvis-height pulse and lateral
        # weight transfer, rather than the large vertical bob that reads as
        # floating. True limb motion still requires a skinned/rigged asset.
        var gait_phase := anim_time * gait_rate
        var bob := absf(sin(gait_phase)) * 0.012 * gait_weight
        imported_soldier.position.y = bob + sin(anim_time * 1.8) * 0.003 * (1.0 - gait_weight)
        imported_soldier.position.x = sin(gait_phase) * 0.008 * gait_weight
        var sprinting := speed > WALK_SPEED * 1.35
        var forward_lean := -0.018 * gait_weight * (1.0 if sprinting else 0.45)
        # A subtle counter-rotation sells weight transfer without the large
        # vertical bounce that made the unrigged GLB look like it was hovering.
        var shoulder_roll := -sin(gait_phase) * 0.016 * gait_weight
        var combat_sway := 0.004 if combat_aim_pose else 0.010
        imported_soldier.rotation.x = lerpf(imported_soldier.rotation.x, forward_lean, minf(1.0, delta * 5.0))
        imported_soldier.rotation.z = lerpf(imported_soldier.rotation.z, shoulder_roll, minf(1.0, delta * 5.0))
        imported_soldier.rotation.y = lerpf(imported_soldier.rotation.y, sin(gait_phase * 0.5) * combat_sway * gait_weight, minf(1.0, delta * 4.0))
    if imported_soldier != null and not imported_static_soldier:
        var animation_found := false
        if landing_recovery_timer > 0.0:
            landing_recovery_timer = maxf(0.0, landing_recovery_timer - delta)
            animation_found = _play_soldier_animation(["land", "landing", "stand_up", "get_up"])
        elif drop_active and parachute_deployed:
            animation_found = _play_soldier_animation(["parachute", "glide", "skydiv", "fall", "air"])
        elif prone:
            animation_found = _play_soldier_animation(["prone", "lying", "crawling"])
        elif combat_reload_pose:
            animation_found = _play_soldier_animation(["reload", "reloading", "rifle_reload"])
        elif combat_fire_pose_time > 0.0:
            animation_found = _play_soldier_animation(["fire", "shoot", "rifle_shoot", "attack", "special"])
        elif combat_aim_pose:
            animation_found = _play_soldier_animation(["aim_rifle", "rifle_aim", "armed_idle", "aim", "idle"])
        elif not is_on_floor():
            animation_found = _play_soldier_animation(["jump", "fall", "air"])
        elif speed > WALK_SPEED * 1.35:
            animation_found = _play_soldier_animation(["run", "sprint", "jog"])
        elif speed > 0.25:
            animation_found = _play_soldier_animation(["walk", "locomotion"])
        else:
            animation_found = _play_soldier_animation(["idle_armed", "armed_idle", "idle", "Idle", "mixamo.com"])
        # Never leave a static idle clip playing while the CharacterBody moves.
        # If the GLB has no matching locomotion/combat clip, drive its actual
        # skeleton bones procedurally so feet and weapon arms still animate.
        if not animation_found:
            if imported_animation_player != null and imported_animation_player.is_playing():
                imported_animation_player.stop()
                imported_animation_name = ""
            _apply_procedural_soldier_pose(speed)
    var target_cam := 0.62 if prone else (1.1 if crouching else 1.55)
    cam_rig.position.y = lerpf(cam_rig.position.y, target_cam, minf(1.0, 10.0 * delta))
    if camera != null:
        var target_fov := 64.0 if prone else (68.0 if crouching else (79.0 if speed > WALK_SPEED * 1.35 and is_on_floor() else 72.0))
        if drop_active:
            target_fov = 76.0
        camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 3.5))


func set_combat_pose(aiming: bool, reloading: bool) -> void:
    combat_aim_pose = aiming
    combat_reload_pose = reloading


func notify_combat_shot() -> void:
    combat_fire_pose_time = 0.14


func get_weapon_socket() -> Node3D:
    return weapon_socket


func get_weapon_socket_mode() -> String:
    return weapon_socket_mode


func get_weapon_hand_bone_name() -> String:
    return weapon_hand_bone_name


func get_imported_animation_names() -> PackedStringArray:
    if imported_animation_player == null:
        return PackedStringArray()
    return imported_animation_player.get_animation_list()


func apply_damage(amount: float) -> void:
    if combat_stats != null:
        combat_stats.apply_damage(amount)



func start_drop(aircraft_position: Vector3 = Vector3.ZERO) -> void:
    aircraft_mode = false
    drop_active = true
    parachute_deployed = false
    # The Bihar DEM contains substantial elevation changes. A fixed 58 m
    # airdrop altitude can begin underground on elevated terrain, making the
    # soldier appear to fall through the map before the parachute can deploy.
    # Sample the actual collision surface directly below the drop point.
    # Start above the player's current location, not a hard-coded map origin.
    # This keeps the drop aligned with the selected spawn/aircraft exit point.
    var source_position := aircraft_position if aircraft_position != Vector3.ZERO else global_position
    var drop_xz := Vector2(source_position.x, source_position.z)
    var ground_y := spawn_point.y - 1.0
    var query := PhysicsRayQueryParameters3D.create(
        Vector3(drop_xz.x, 2000.0, drop_xz.y),
        Vector3(drop_xz.x, -2000.0, drop_xz.y),
        1
    )
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        ground_y = float(hit.position.y)
    var start_height := ground_y + 140.0 if aircraft_position == Vector3.ZERO else maxf(aircraft_position.y, ground_y + 65.0)
    global_position = Vector3(drop_xz.x, start_height, drop_xz.y)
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
    if not parachute_deployed and _distance_to_ground_below() <= 42.0:
        deploy_parachute()
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
    var glide_speed := 11.0 if parachute_deployed else 8.0
    var target := Vector2(move.x, move.z) * glide_speed
    var horizontal := Vector2(velocity.x, velocity.z).move_toward(target, 7.0 * delta)
    velocity.x = horizontal.x
    velocity.z = horizontal.y

    if parachute_deployed:
        # Flare near the ground to soften touchdown and avoid a harsh prone-looking impact.
        var ground_distance := _distance_to_ground_below()
        # A canopy must arrest freefall quickly enough after opening at the
        # 42 m safety window; the previous 10 m/s² brake could not slow the
        # player before touchdown when the fall had reached terminal speed.
        var target_sink_speed := PARACHUTE_FLARE_SPEED if ground_distance <= PARACHUTE_FLARE_HEIGHT else PARACHUTE_SINK_SPEED
        velocity.y = move_toward(velocity.y, target_sink_speed, PARACHUTE_VERTICAL_BRAKE * delta)
    else:
        velocity.y = maxf(velocity.y - gravity * delta, -34.0)

    if horizontal.length() > 0.2:
        var face := atan2(-horizontal.x, -horizontal.y)
        model.rotation.y = lerp_angle(model.rotation.y, face, minf(1.0, 8.0 * delta))
    move_and_slide()

    if is_on_floor():
        _complete_drop_landing()
    elif global_position.y < -20.0:
        drop_active = false
        parachute_deployed = false
        global_position = spawn_point
        velocity = Vector3.ZERO
        _set_parachute_visible(false)


func _complete_drop_landing() -> void:
    drop_active = false
    aircraft_mode = false
    parachute_deployed = false
    velocity = Vector3.ZERO
    _set_parachute_visible(false)
    # Always restore a standing combat stance after touchdown.
    prone = false
    crouching = false
    capsule.height = STAND_HEIGHT
    collider.position.y = STAND_HEIGHT * 0.5
    if model != null:
        model.rotation.x = 0.0
        model.rotation.z = 0.0
        model.scale.y = 1.0
    landing_recovery_timer = 0.85
    if imported_animation_player != null:
        imported_animation_name = ""
        if not _play_soldier_animation(["land", "landing", "stand_up", "get_up"]):
            _play_soldier_animation(["idle", "Idle", "mixamo.com"])
    drop_landed.emit()


func _distance_to_ground_below() -> float:
    var query := PhysicsRayQueryParameters3D.create(
        global_position,
        global_position + Vector3.DOWN * 1200.0,
        1
    )
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return INF
    return maxf(0.0, global_position.y - float(hit.position.y))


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
