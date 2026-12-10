extends CharacterBody3D
## Local squad companion prototype. No networked party or server authority.

signal teammate_downed(teammate: Node)
signal teammate_eliminated(teammate: Node)
signal teammate_revived(teammate: Node)

const MAX_HEALTH := 100.0
const REVIVE_HEALTH := 45.0
const DOWNED_TIMEOUT := 30.0
const FOLLOW_SPEED := 3.8
const FIRE_RANGE := 18.0
const FIRE_INTERVAL := 1.65
const SHOT_DAMAGE := 5.0
const GRAVITY := 9.8

var player: Node3D
var formation_index := 0
var formation_offset := Vector3.ZERO
var health := MAX_HEALTH
var state := "FOLLOW"
var command_mode := "FOLLOW"
var downed_remaining := 0.0
var fire_cooldown := 0.8
var combat_enabled := false
var visual_root: Node3D
var status_label: Label3D
var support_medkit_count := 0
var support_medkit_potency := 35.0
var support_heal_cooldown := 0.0
var revive_pulse_timer := 0.0


func setup(owner_player: Node3D, slot: int) -> void:
    player = owner_player
    formation_index = slot
    var side := -1.0 if slot % 2 == 1 else 1.0
    var row := 1.0 + float((slot - 1) / 2) * 1.6
    formation_offset = Vector3(side * 1.8, 0.0, row)


func _ready() -> void:
    add_to_group("squadmate")
    collision_layer = 4
    collision_mask = 1
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.31
    capsule.height = 1.75
    var collision := CollisionShape3D.new()
    collision.shape = capsule
    collision.position.y = 0.88
    add_child(collision)
    _build_visual()


func _build_visual() -> void:
    visual_root = Node3D.new()
    visual_root.name = "SquadmateVisual"
    add_child(visual_root)
    var armor := StandardMaterial3D.new()
    armor.albedo_color = Color(0.10, 0.32, 0.27)
    armor.roughness = 0.82
    var accent := StandardMaterial3D.new()
    accent.albedo_color = Color(0.25, 0.95, 0.68)
    accent.emission_enabled = true
    accent.emission = Color(0.08, 0.45, 0.25)
    var torso := MeshInstance3D.new()
    var torso_mesh := BoxMesh.new()
    torso_mesh.size = Vector3(0.48, 0.62, 0.30)
    torso.mesh = torso_mesh
    torso.material_override = armor
    torso.position.y = 1.18
    visual_root.add_child(torso)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.18
    head_mesh.height = 0.36
    head.mesh = head_mesh
    head.material_override = armor
    head.position.y = 1.62
    visual_root.add_child(head)
    var marker := MeshInstance3D.new()
    var marker_mesh := BoxMesh.new()
    marker_mesh.size = Vector3(0.32, 0.07, 0.035)
    marker.mesh = marker_mesh
    marker.material_override = accent
    marker.position = Vector3(0.0, 1.34, -0.17)
    visual_root.add_child(marker)
    status_label = Label3D.new()
    status_label.name = "SquadmateStatus"
    status_label.text = "REBEL TEAM"
    status_label.font_size = 28
    status_label.pixel_size = 0.008
    status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    status_label.modulate = Color(0.25, 1.0, 0.65)
    status_label.position.y = 2.05
    add_child(status_label)


func set_combat_active(enabled: bool) -> void:
    combat_enabled = enabled


func set_command(mode: String) -> void:
    if mode not in ["FOLLOW", "HOLD", "AGGRESSIVE"]:
        return
    command_mode = mode
    if status_label != null and state != "DOWNED":
        status_label.text = mode


func _physics_process(delta: float) -> void:
    if state == "ELIMINATED":
        return
    if state == "DOWNED":
        velocity = Vector3.ZERO
        downed_remaining = maxf(0.0, downed_remaining - delta)
        status_label.text = "DOWNED  %.0f" % ceil(downed_remaining)
        if downed_remaining <= 0.0:
            state = "ELIMINATED"
            teammate_eliminated.emit(self)
            queue_free()
        return

    if not is_instance_valid(player):
        velocity = Vector3.ZERO
        return
    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    else:
        velocity.y = 0.0

    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    revive_pulse_timer = maxf(0.0, revive_pulse_timer - delta)
    if visual_root != null:
        var pulse := 1.0 + 0.12 * (revive_pulse_timer / 0.55)
        visual_root.scale = Vector3(pulse, pulse, pulse)
    support_heal_cooldown = maxf(0.0, support_heal_cooldown - delta)
    if health <= 45.0 and support_medkit_count > 0 and support_heal_cooldown <= 0.0:
        use_support_medkit()
    var range_limit := 28.0 if command_mode == "AGGRESSIVE" else FIRE_RANGE
    var damage := 8.0 if command_mode == "AGGRESSIVE" else SHOT_DAMAGE
    var interval := 1.2 if command_mode == "AGGRESSIVE" else FIRE_INTERVAL
    var enemy := _nearest_enemy(range_limit)
    if combat_enabled and enemy != null and fire_cooldown <= 0.0 and enemy.has_method("apply_damage"):
        enemy.call("apply_damage", damage)
        fire_cooldown = interval
        status_label.text = "COVER FIRE"
    elif command_mode == "HOLD":
        status_label.text = "HOLD POSITION"
    else:
        status_label.text = command_mode

    var destination := global_position
    var rescuing_player := _should_rescue_player()
    var cover_target := _nearest_cover(20.0) if combat_enabled and enemy != null else null
    if rescuing_player:
        destination = player.global_position + Vector3(1.6, 0.0, 0.0)
        status_label.text = "RESCUING PLAYER"
    elif cover_target != null and command_mode != "AGGRESSIVE":
        destination = cover_target.global_position
        status_label.text = "TAKING COVER"
    elif command_mode == "FOLLOW":
        destination = player.global_position + player.global_transform.basis * formation_offset
    elif command_mode == "AGGRESSIVE" and enemy != null:
        destination = enemy.global_position - (enemy.global_position - global_position).normalized() * 8.0
    var offset := destination - global_position
    offset.y = 0.0
    var direction := Vector3.ZERO
    if offset.length() > 1.15:
        direction = offset.normalized()
    var horizontal := Vector2(direction.x, direction.z) * FOLLOW_SPEED
    velocity.x = move_toward(velocity.x, horizontal.x, 11.0 * delta)
    velocity.z = move_toward(velocity.z, horizontal.y, 11.0 * delta)
    if direction.length_squared() > 0.01:
        visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, 7.0 * delta))
    move_and_slide()


func _nearest_enemy(max_range: float = FIRE_RANGE) -> Node3D:
    var best: Node3D
    var best_distance := max_range
    for candidate in get_tree().get_nodes_in_group("enemy_bot"):
        if not is_instance_valid(candidate) or not candidate is Node3D:
            continue
        var distance := global_position.distance_to(candidate.global_position)
        if distance < best_distance:
            best_distance = distance
            best = candidate as Node3D
    return best


func _should_rescue_player() -> bool:
    if not is_instance_valid(player) or not combat_enabled:
        return false
    var stats = player.get("combat_stats")
    if stats == null or not bool(stats.get("is_downed")):
        return false
    if global_position.distance_to(player.global_position) > 24.0:
        return false
    for hostile in get_tree().get_nodes_in_group("enemy_bot"):
        if is_instance_valid(hostile) and hostile is Node3D and global_position.distance_to(hostile.global_position) <= 12.0:
            return false
    return true


func _nearest_cover(max_range: float) -> Node3D:
    var best: Node3D
    var best_distance := max_range
    for cover in get_tree().get_nodes_in_group("combat_cover"):
        if not is_instance_valid(cover) or not cover is Node3D:
            continue
        var distance := global_position.distance_to(cover.global_position)
        if distance < best_distance:
            best_distance = distance
            best = cover as Node3D
    return best


func receive_medkit(potency: float = 35.0) -> bool:
    if state != "FOLLOW" or potency <= 0.0 or support_medkit_count >= 3:
        return false
    support_medkit_count += 1
    support_medkit_potency = maxf(support_medkit_potency, potency)
    if status_label != null:
        status_label.text = "MED KIT RECEIVED"
    return true


func use_support_medkit() -> bool:
    if state != "FOLLOW" or support_medkit_count <= 0 or health >= MAX_HEALTH:
        return false
    health = minf(MAX_HEALTH, health + support_medkit_potency)
    support_medkit_count -= 1
    support_heal_cooldown = 2.0
    if status_label != null:
        status_label.text = "SELF HEAL  ·  %d HP" % int(health)
    return true


func apply_damage(amount: float) -> void:
    if state != "FOLLOW":
        return
    health = maxf(0.0, health - maxf(0.0, amount))
    if health <= 0.0:
        state = "DOWNED"
        downed_remaining = DOWNED_TIMEOUT
        velocity = Vector3.ZERO
        status_label.text = "DOWNED"
        status_label.modulate = Color(1.0, 0.35, 0.25)
        teammate_downed.emit(self)


func revive() -> bool:
    if state != "DOWNED":
        return false
    health = REVIVE_HEALTH
    downed_remaining = 0.0
    state = "FOLLOW"
    revive_pulse_timer = 0.55
    status_label.text = "REVIVED  ·  45 HP"
    status_label.modulate = Color(0.25, 1.0, 0.65)
    teammate_revived.emit(self)
    return true
