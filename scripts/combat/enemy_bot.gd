extends CharacterBody3D
## Lightweight offline enemy bot for local combat prototyping.
## No navigation server, network opponent, or ranked matchmaking is simulated.

signal health_changed(current: float, maximum: float)
signal eliminated
signal footsteps_emitted(world_position: Vector3)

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
var shot_inaccuracy := 0.035
var tactical_cooldown := 0.0
var cover_target := Vector3.ZERO
var flank_side := 1.0
var body_visual: Node3D
var imported_soldier: Node3D
var enemy_weapon_socket: Node3D
var enemy_rifle_muzzle_light: OmniLight3D
var imported_animation_player: AnimationPlayer
var imported_animation_name := ""
var imported_skeleton: Skeleton3D
var fallback_leg_pivots: Array[Node3D] = []
var fallback_arm_pivots: Array[Node3D] = []
var locomotion_clock := 0.0
var squad_role := "ASSAULT"
var last_known_target_position := Vector3.ZERO
var target_memory_timer := 0.0
var damage_reaction_timer := 0.0
var attack_animation_timer := 0.0
var status_label: Label3D
var footstep_cooldown := 0.0
var combat_enabled := false


func set_combat_active(enabled: bool) -> void:
    combat_enabled = enabled
    if enabled and not is_instance_valid(target):
        var players := get_tree().get_nodes_in_group("player")
        if not players.is_empty():
            target = players[0] as Node3D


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
    var squad := get_tree().get_nodes_in_group("enemy_bot")
    var squad_index := maxi(0, squad.size() - 1)
    flank_side = -1.0 if squad_index % 2 == 0 else 1.0
    squad_role = "SUPPORT" if squad_index % 2 == 0 else "FLANKER"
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
    for side in [-1.0, 1.0]:
        var arm_pivot := Node3D.new()
        arm_pivot.position = Vector3(0.31 * side, 1.48, -0.015)
        body_visual.add_child(arm_pivot)
        _add_box(arm_pivot, Vector3(0.10, 0.50, 0.10), Vector3(0.0, -0.25, 0.0), fabric)
        fallback_arm_pivots.append(arm_pivot)
        var leg_pivot := Node3D.new()
        leg_pivot.position = Vector3(0.13 * side, 0.72, 0.0)
        body_visual.add_child(leg_pivot)
        _add_box(leg_pivot, Vector3(0.14, 0.68, 0.14), Vector3(0.0, -0.34, 0.0), dark)
        _add_box(leg_pivot, Vector3(0.16, 0.12, 0.22), Vector3(0.0, -0.64, -0.045), dark)
        fallback_leg_pivots.append(leg_pivot)
    _add_box(body_visual, Vector3(0.12, 0.08, 0.42), Vector3(0.18, 1.25, -0.32), dark)

    var soldier_resource := load("res://soldier_human.glb")
    if soldier_resource is PackedScene:
        var soldier_instance := (soldier_resource as PackedScene).instantiate()
        if soldier_instance is Node3D:
            var candidate := soldier_instance as Node3D
            var candidate_skeleton := _find_skeleton(candidate)
            var candidate_player := _find_animation_player(candidate)
            var has_locomotion := false
            if candidate_player != null:
                for clip_name in candidate_player.get_animation_list():
                    var clip_lower := str(clip_name).to_lower()
                    if clip_lower.contains("idle") or clip_lower.contains("walk") or clip_lower.contains("run") or clip_lower.contains("locomotion"):
                        has_locomotion = true
                        break
            if candidate_skeleton != null and candidate_player != null and has_locomotion:
                imported_soldier = candidate
                imported_soldier.name = "EnemyAnimatedSoldier"
                body_visual.add_child(imported_soldier)
                imported_skeleton = candidate_skeleton
                imported_animation_player = candidate_player
                for child in body_visual.get_children():
                    if child != imported_soldier:
                        child.visible = false
                _play_enemy_animation(["idle", "idle_armed", "mixamo.com"])
            else:
                # Keep the repository's textured human GLB for offline enemies too.
                # The asset is static, so do not pretend it has limb animation;
                # retain the existing movement/AI while avoiding the cartoon proxy.
                imported_soldier = candidate
                imported_soldier.name = "EnemyStaticHumanSoldier"
                body_visual.add_child(imported_soldier)
                for visual_child in body_visual.get_children():
                    if visual_child != imported_soldier:
                        visual_child.visible = false
                _apply_enemy_soldier_materials(imported_soldier)
                _attach_static_enemy_rifle(imported_soldier)
                push_warning("Enemy soldier GLB has no animated locomotion rig; showing textured human mesh.")

    status_label = Label3D.new()
    status_label.name = "EnemyStateLabel"
    status_label.text = "HOSTILE"
    status_label.font_size = 32
    status_label.pixel_size = 0.008
    status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    status_label.modulate = Color(1.0, 0.28, 0.2)
    status_label.position = Vector3(0, 2.05, 0)
    add_child(status_label)


func _attach_static_enemy_rifle(root: Node3D) -> void:
    # The repository GLB is currently unrigged. Attach the rifle at an estimated
    # right-hand grip point instead of drawing a floating weapon across the chest.
    enemy_weapon_socket = Node3D.new()
    enemy_weapon_socket.name = "StaticRightHandWeaponSocket"
    root.add_child(enemy_weapon_socket)
    enemy_weapon_socket.position = _estimate_static_enemy_grip(root)
    enemy_weapon_socket.rotation = Vector3(deg_to_rad(-5.0), 0.0, deg_to_rad(4.0))

    var rifle := Node3D.new()
    rifle.name = "EnemyRifle"
    enemy_weapon_socket.add_child(rifle)
    var receiver := BoxMesh.new()
    receiver.size = Vector3(0.12, 0.13, 0.58)
    _add_rifle_part(rifle, receiver, Vector3(0.0, 0.0, 0.0), Color(0.045, 0.055, 0.065))
    var barrel := CylinderMesh.new()
    barrel.top_radius = 0.022
    barrel.bottom_radius = 0.028
    barrel.height = 0.42
    _add_rifle_part(rifle, barrel, Vector3(0.0, 0.015, -0.48), Color(0.10, 0.12, 0.13), Vector3(PI * 0.5, 0.0, 0.0))
    var stock := BoxMesh.new()
    stock.size = Vector3(0.10, 0.11, 0.22)
    _add_rifle_part(rifle, stock, Vector3(0.0, -0.005, 0.36), Color(0.07, 0.08, 0.075))
    var grip := BoxMesh.new()
    grip.size = Vector3(0.09, 0.19, 0.11)
    _add_rifle_part(rifle, grip, Vector3(0.0, -0.16, 0.16), Color(0.035, 0.042, 0.045))
    enemy_rifle_muzzle_light = OmniLight3D.new()
    enemy_rifle_muzzle_light.name = "EnemyMuzzleFlash"
    enemy_rifle_muzzle_light.position = Vector3(0.0, 0.015, -0.70)
    enemy_rifle_muzzle_light.light_color = Color(1.0, 0.58, 0.22)
    enemy_rifle_muzzle_light.light_energy = 2.8
    enemy_rifle_muzzle_light.omni_range = 3.2
    enemy_rifle_muzzle_light.visible = false
    rifle.add_child(enemy_rifle_muzzle_light)


func _estimate_static_enemy_grip(root: Node3D) -> Vector3:
    var found_bounds := false
    var combined := AABB()
    var pending: Array[Node] = [root]
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        for child in node.get_children():
            pending.append(child)
        if not node is MeshInstance3D:
            continue
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        # The imported GLB is inspected before it is attached to the enemy scene.
        # global_transform is invalid off-tree; compose local transforms up to root.
        var relative_transform := Transform3D.IDENTITY
        var cursor: Node = mesh_instance
        while cursor != root and cursor is Node3D:
            relative_transform = (cursor as Node3D).transform * relative_transform
            cursor = cursor.get_parent()
        var mesh_bounds := mesh_instance.get_aabb() * relative_transform
        if not found_bounds:
            combined = mesh_bounds
            found_bounds = true
        else:
            combined = combined.merge(mesh_bounds)
    if not found_bounds or combined.size.length() < 0.05:
        return Vector3(0.30, 1.18, -0.28)
    return Vector3(
        combined.position.x + combined.size.x * 0.66,
        combined.position.y + combined.size.y * 0.66,
        combined.position.z + combined.size.z * 0.38
    )


func _add_rifle_part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.position = at
    part.rotation = rotation
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.72
    material.metallic = 0.18
    part.material_override = material
    parent.add_child(part)


func _apply_enemy_soldier_materials(root: Node3D) -> void:
    var pending: Array[Node] = [root]
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        for child in node.get_children():
            pending.append(child)
        if not node is MeshInstance3D:
            continue
        var mesh_instance := node as MeshInstance3D
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        if mesh_instance.mesh == null:
            continue
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var source := mesh_instance.get_active_material(surface_index)
            if source is StandardMaterial3D:
                var material := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
                material.roughness = maxf(material.roughness, 0.72)
                material.metallic = minf(material.metallic, 0.18)
                mesh_instance.set_surface_override_material(surface_index, material)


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


func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null


func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child in node.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null


func _play_enemy_animation(candidates: Array) -> void:
    if imported_animation_player == null:
        return
    var animations := imported_animation_player.get_animation_list()
    for candidate in candidates:
        var wanted := str(candidate).to_lower()
        for animation_name in animations:
            if str(animation_name).to_lower().contains(wanted):
                if imported_animation_name != str(animation_name):
                    imported_animation_player.play(str(animation_name), 0.16)
                    imported_animation_name = str(animation_name)
                return


func _steer_around_obstacles(desired: Vector3) -> Vector3:
    desired.y = 0.0
    if desired.length_squared() < 0.001:
        return Vector3.ZERO
    desired = desired.normalized()
    var origin := global_position + Vector3.UP * 0.9
    var query := PhysicsRayQueryParameters3D.create(origin, origin + desired * 2.2)
    query.collision_mask = 1
    query.exclude = [get_rid()]
    if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
        return desired
    var left := Vector3(-desired.z, 0.0, desired.x)
    var right := -left
    var left_query := PhysicsRayQueryParameters3D.create(origin, origin + left * 2.0 + desired * 0.5)
    left_query.collision_mask = 1
    left_query.exclude = [get_rid()]
    var right_query := PhysicsRayQueryParameters3D.create(origin, origin + right * 2.0 + desired * 0.5)
    right_query.collision_mask = 1
    right_query.exclude = [get_rid()]
    var left_clear := get_world_3d().direct_space_state.intersect_ray(left_query).is_empty()
    var right_clear := get_world_3d().direct_space_state.intersect_ray(right_query).is_empty()
    if left_clear and not right_clear:
        return (desired * 0.35 + left * 0.95).normalized()
    if right_clear and not left_clear:
        return (desired * 0.35 + right * 0.95).normalized()
    if left_clear and right_clear:
        return (desired * 0.45 + (left if flank_side < 0.0 else right)).normalized()
    return Vector3.ZERO


func configure_difficulty(level: String) -> void:
    difficulty_level = level.to_upper()
    match difficulty_level:
        "EASY":
            detection_range = 22.0
            fire_interval = 1.8
            shot_damage = 4.0
            shot_inaccuracy = 0.075
        "HARD":
            detection_range = 38.0
            fire_interval = 0.85
            shot_damage = 10.0
            shot_inaccuracy = 0.018
        _:
            difficulty_level = "NORMAL"
            detection_range = 30.0
            fire_interval = BASE_FIRE_INTERVAL
            shot_damage = BASE_SHOT_DAMAGE
            shot_inaccuracy = 0.035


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
    if not combat_enabled:
        velocity = Vector3.ZERO
        return
    if not is_instance_valid(target):
        var players := get_tree().get_nodes_in_group("player")
        if players.is_empty():
            return
        target = players[0] as Node3D

    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    damage_reaction_timer = maxf(0.0, damage_reaction_timer - delta)
    attack_animation_timer = maxf(0.0, attack_animation_timer - delta)
    if body_visual != null:
        var reaction_scale := 1.0 + 0.07 * (damage_reaction_timer / 0.14)
        body_visual.scale = Vector3(reaction_scale, 1.0 - (reaction_scale - 1.0) * 0.5, reaction_scale)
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
    if sees_target:
        last_known_target_position = target.global_position
        target_memory_timer = 5.0
    else:
        target_memory_timer = maxf(0.0, target_memory_timer - delta)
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
            var to_player := Vector3(to_target.x, 0.0, to_target.z).normalized()
            var tactical_point: Vector3
            if squad_role == "FLANKER":
                state = "FLANK"
                tactical_point = target.global_position + Vector3(-to_player.z, 0.0, to_player.x) * flank_side * 6.5
            else:
                state = "SUPPORT"
                tactical_point = target.global_position - to_player * 12.0 + Vector3(-to_player.z, 0.0, to_player.x) * flank_side * 2.0
            var tactical_delta := tactical_point - global_position
            move_direction = Vector3(tactical_delta.x, 0.0, tactical_delta.z).normalized()
            move_speed = WALK_SPEED
            tactical_cooldown = 2.5
        else:
            state = "ENGAGE"
            if distance > STOP_RANGE:
                move_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
        # Keep firing independent from the movement/tactical branch. Previously
        # FLANK and SUPPORT movement could suppress shots until bots were within
        # 9 metres, despite the intended 22 metre weapon range.
        if distance <= FIRE_RANGE and fire_cooldown <= 0.0 and not is_reloading and magazine_ammo > 0:
            _fire_at_target()
        if not is_reloading and magazine_ammo <= 0 and reserve_ammo > 0:
            _begin_reload()
    else:
        cover_target = Vector3.ZERO
        if target_memory_timer > 0.0:
            state = "INVESTIGATE"
            var investigate_delta := last_known_target_position - global_position
            if investigate_delta.length() > 1.2:
                move_direction = Vector3(investigate_delta.x, 0.0, investigate_delta.z).normalized()
        else:
            state = "PATROL"
            var patrol_target := home_position + Vector3(sin(patrol_phase) * 4.0, 0.0, cos(patrol_phase * 0.7) * 3.0)
            var patrol_delta := patrol_target - global_position
            if patrol_delta.length() > 0.6:
                move_direction = Vector3(patrol_delta.x, 0.0, patrol_delta.z).normalized()

    move_direction = _steer_around_obstacles(move_direction)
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
    # The imported soldier mesh is static, but its weapon still tracks the
    # target's vertical angle so shots do not look like a level-floating rifle.
    if enemy_weapon_socket != null and is_instance_valid(target):
        var aim_delta := target.global_position + Vector3.UP * 0.95 - (global_position + Vector3.UP * 1.48)
        var flat_distance := Vector2(aim_delta.x, aim_delta.z).length()
        var desired_pitch := clampf(atan2(aim_delta.y, maxf(flat_distance, 0.05)), deg_to_rad(-24.0), deg_to_rad(28.0))
        enemy_weapon_socket.rotation.x = lerpf(enemy_weapon_socket.rotation.x, desired_pitch, minf(1.0, delta * 9.0))
    if enemy_rifle_muzzle_light != null:
        enemy_rifle_muzzle_light.visible = attack_animation_timer > 0.12
    footstep_cooldown = maxf(0.0, footstep_cooldown - delta)
    var horizontal_speed := Vector2(velocity.x, velocity.z).length()
    if is_on_floor() and horizontal_speed > 0.65 and footstep_cooldown <= 0.0:
        footstep_cooldown = 0.48 if horizontal_speed > 3.2 else 0.68
        footsteps_emitted.emit(global_position)
        AudioManager.play_sfx_3d("footstep", global_position, 24.0)
    # Keep the collision root planted. Animate articulated limbs instead of
    # bobbing the entire visual body, which made bots appear to hover.
    locomotion_clock += delta * (6.0 if horizontal_speed > 3.2 else 4.0)
    if imported_animation_player != null:
        if is_reloading:
            _play_enemy_animation(["reload", "reloading"])
        elif attack_animation_timer > 0.0:
            _play_enemy_animation(["attack", "fire", "shoot", "rifle_shoot"])
        elif not is_on_floor():
            _play_enemy_animation(["jump", "fall", "air"])
        elif horizontal_speed > 3.2:
            _play_enemy_animation(["run", "sprint", "jog"])
        elif horizontal_speed > 0.25:
            _play_enemy_animation(["walk", "locomotion"])
        elif state == "ENGAGE" or state == "FLANK":
            _play_enemy_animation(["aim", "rifle", "combat", "idle"])
        else:
            _play_enemy_animation(["idle", "Idle"])
    else:
        var stride := sin(locomotion_clock) * clampf(horizontal_speed / CHASE_SPEED, 0.0, 1.0) * 0.62 if is_on_floor() else 0.0
        for i in range(fallback_leg_pivots.size()):
            fallback_leg_pivots[i].rotation.x = stride if i == 0 else -stride
        for i in range(fallback_arm_pivots.size()):
            var arm_swing := -stride * 0.55 if i == 0 else stride * 0.55
            var rifle_ready := state in ["ENGAGE", "FLANK", "SUPPORT", "RELOAD"]
            fallback_arm_pivots[i].rotation.x = lerpf(arm_swing, -0.92 if i == 0 else -1.08, 0.82 if rifle_ready else 0.0)
    if status_label != null:
        status_label.text = "%s · %s · %02d/%02d" % [squad_role, state, magazine_ammo, reserve_ammo]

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
    attack_animation_timer = 0.24
    magazine_ammo = maxi(0, magazine_ammo - 1)
    var origin := global_position + Vector3.UP * 1.48
    var destination := target.global_position + Vector3.UP * 0.95
    var direction := (destination - origin).normalized()
    direction += Vector3(randf_range(-shot_inaccuracy, shot_inaccuracy), randf_range(-shot_inaccuracy * 0.7, shot_inaccuracy * 0.7), randf_range(-shot_inaccuracy, shot_inaccuracy))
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
    damage_reaction_timer = 0.14
    if status_label != null:
        status_label.text = "HIT  ·  %d HP" % int(health)
    if health <= 60.0 and cover_target == Vector3.ZERO:
        cover_target = _find_cover_position()
    health_changed.emit(health, MAX_HEALTH)
    if health <= 0.0:
        eliminated.emit()
        queue_free()
