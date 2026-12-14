extends Node
## Offline hitscan weapon controller. Exactly two main slots plus one pistol sidearm.
## No network, bots, or ranked state is simulated here.

signal state_changed(text: String)
signal hit_confirmed(target_name: String)
signal shot_fired
# The weapon origin is offset so the modelled pistol-grip centre lands on the hand socket.
const WEAPON_GRIP_SOCKET_OFFSET := Vector3(0.0, 0.24, -0.23)

const WEAPONS: Dictionary = {
    "carbine": {
        "label": "R-12 CARBINE",
        "damage": 23.0,
        "interval": 0.115,
        "mag_size": 30,
        "reload_time": 1.75,
        "pellets": 1,
        "spread": 0.006,
        "automatic": true,
        "recoil": 0.35,
        "reserve_start": 120
    },
    "shotgun": {
        "label": "BREACH-8 SHOTGUN",
        "damage": 9.0,
        "interval": 0.72,
        "mag_size": 8,
        "reload_time": 2.1,
        "pellets": 8,
        "spread": 0.042,
        "automatic": false,
        "recoil": 0.95,
        "reserve_start": 40
    },
    "pistol": {
        "label": "P-9 SIDEARM",
        "damage": 20.0,
        "interval": 0.24,
        "mag_size": 15,
        "reload_time": 1.25,
        "pellets": 1,
        "spread": 0.012,
        "automatic": false,
        "recoil": 0.2,
        "reserve_start": 60
    },
    "smg": {
        "label": "V-9 COMPACT SMG",
        "damage": 17.0,
        "interval": 0.075,
        "mag_size": 32,
        "reload_time": 1.55,
        "pellets": 1,
        "spread": 0.011,
        "automatic": true,
        "recoil": 0.42,
        "reserve_start": 128
    },
    "dmr": {
        "label": "S-14 MARKSMAN",
        "damage": 38.0,
        "interval": 0.38,
        "mag_size": 12,
        "reload_time": 2.0,
        "pellets": 1,
        "spread": 0.0035,
        "automatic": false,
        "recoil": 0.68,
        "reserve_start": 48
    }
}

var main_slots: Array[String] = ["carbine", "shotgun"]
var selected_slot: int = 0
var ammo_in_mag: Dictionary = {"carbine": 30, "shotgun": 8, "pistol": 15}
var reserve_ammo: Dictionary = {"carbine": 120, "shotgun": 40, "pistol": 60, "smg": 128, "dmr": 48}
var weapon_rarity: Dictionary = {"carbine": 0, "shotgun": 0, "pistol": 0}
var player
var view_camera: Camera3D
var cooldown: float = 0.0
var reloading: bool = false
var reload_token: int = 0
var weapon_visual: Node3D
var muzzle_flash: MeshInstance3D
var muzzle_flash_timer: Timer
var magazine_visual: MeshInstance3D
var bolt_visual: MeshInstance3D
var weapon_home_position := Vector3.ZERO
var visual_recoil: float = 0.0
var visual_time: float = 0.0
var reload_visual_elapsed: float = 0.0
var reload_visual_duration: float = 1.0
var spread_bloom: float = 0.0
var aiming: bool = false
var touch_aim_enabled: bool = false
var default_camera_fov: float = 75.0
const ATTACHMENTS: Dictionary = {
    "red_dot": {"slot": "optic", "label": "RED DOT", "aim_fov": 50.0, "spread_mult": 1.0, "recoil_mult": 1.0},
    "scope_2x": {"slot": "optic", "label": "2X SCOPE", "aim_fov": 42.0, "spread_mult": 0.9, "recoil_mult": 1.0},
    "compensator": {"slot": "muzzle", "label": "COMPENSATOR", "aim_fov": 58.0, "spread_mult": 1.0, "recoil_mult": 0.82},
    "angled_grip": {"slot": "underbarrel", "label": "ANGLED GRIP", "aim_fov": 58.0, "spread_mult": 0.84, "recoil_mult": 0.94}
}
var installed_attachments: Dictionary = {"carbine": {}, "shotgun": {}, "pistol": {}}
var attachment_inventory: Dictionary = {}
var weapon_switch_time: float = 0.0
var previous_weapon_slot: int = 0
var ejected_casings: Array[Node3D] = []
var muzzle_light: OmniLight3D
var weapon_detail_nodes: Dictionary = {}
var active_tracers: Array[Node] = []


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE


func setup(owner_player: CharacterBody3D, camera: Camera3D) -> void:
    player = owner_player
    view_camera = camera
    default_camera_fov = camera.fov
    _build_weapon_visual()
    shot_fired.connect(_on_shot_fired_visual)
    shot_fired.connect(func() -> void:
        if is_instance_valid(player):
            AudioManager.play_sfx_3d("gunfire", player.global_position + Vector3.UP * 1.25, 58.0))
    _emit_state()


func _process(delta: float) -> void:
    if player == null or view_camera == null or get_tree().paused:
        return
    cooldown = maxf(0.0, cooldown - delta)
    spread_bloom = move_toward(spread_bloom, 0.0, delta * (5.5 if aiming else 3.2))
    set_aiming(Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or touch_aim_enabled or (InputMap.has_action("aim_hold") and Input.is_action_pressed("aim_hold")))
    _update_weapon_motion(delta)
    if player.has_method("set_combat_pose"):
        player.set_combat_pose(aiming, reloading)

    if Input.is_action_just_pressed("weapon_slot_1"):
        select_slot(0)
    elif Input.is_action_just_pressed("weapon_slot_2"):
        select_slot(1)
    elif Input.is_action_just_pressed("weapon_pistol"):
        select_slot(2)
    elif Input.is_action_just_pressed("weapon_next"):
        select_slot((selected_slot + 1) % 3)

    if Input.is_action_just_pressed("reload"):
        begin_reload()

    var spec: Dictionary = _current_spec()
    var wants_fire := Input.is_action_just_pressed("fire")
    if bool(spec.get("automatic", false)):
        wants_fire = Input.is_action_pressed("fire")
    if wants_fire:
        _try_fire()


func _update_weapon_motion(delta: float) -> void:
    if weapon_visual == null:
        return
    visual_time += delta
    visual_recoil = move_toward(visual_recoil, 0.0, delta * 4.8)
    weapon_switch_time = maxf(0.0, weapon_switch_time - delta)
    var switch_blend := weapon_switch_time / 0.22
    var movement_speed := 0.0
    if player != null:
        var velocity_value: Vector3 = player.velocity
        movement_speed = Vector2(velocity_value.x, velocity_value.z).length()
    var bob_amount := clampf(movement_speed / 8.0, 0.0, 1.0)
    var bob := sin(visual_time * 10.0) * 0.012 * bob_amount
    var aim_offset := Vector3(-0.12, 0.055, -0.10) if aiming else Vector3.ZERO
    weapon_visual.position = weapon_home_position + aim_offset + Vector3(0.0, bob - visual_recoil * 0.045, visual_recoil * 0.10)
    weapon_visual.rotation.x = -visual_recoil * 0.11 - switch_blend * 0.28
    weapon_visual.rotation.y = switch_blend * (0.12 if selected_slot > previous_weapon_slot else -0.12)
    weapon_visual.position.y -= switch_blend * 0.12
    if view_camera != null:
        var target_fov := get_aim_fov() if aiming else default_camera_fov
        view_camera.fov = lerpf(view_camera.fov, target_fov, clampf(delta * 10.0, 0.0, 1.0))
    if magazine_visual != null:
        var reload_phase := 0.0
        var reload_progress := 0.0
        if reloading:
            reload_visual_elapsed = minf(reload_visual_elapsed + delta, reload_visual_duration)
            reload_progress = reload_visual_elapsed / maxf(reload_visual_duration, 0.01)
            # Staged visual: magazine drops, pauses, then seats back in.
            if reload_progress < 0.34:
                reload_phase = reload_progress / 0.34
            elif reload_progress < 0.68:
                reload_phase = 1.0
            else:
                reload_phase = 1.0 - ((reload_progress - 0.68) / 0.32)
        magazine_visual.position.y = -0.18 - reload_phase * 0.22
        magazine_visual.rotation.x = deg_to_rad(-8.0) + reload_phase * 0.22
        if bolt_visual != null:
            var bolt_pull := 0.0
            if reloading and reload_progress > 0.72:
                bolt_pull = sin(clampf((reload_progress - 0.72) / 0.28, 0.0, 1.0) * PI)
            bolt_visual.position.z = 0.015 + bolt_pull * 0.10
        if player.has_method("set_combat_pose"):
            player.set_combat_pose(aiming, reloading)


func _on_shot_fired_visual() -> void:
    visual_recoil = minf(1.0, visual_recoil + float(_current_spec().get("recoil", 0.25)) * 0.22)
    if player != null and player.has_method("notify_combat_shot"):
        player.notify_combat_shot()
    _show_muzzle_flash()
    _eject_casing()


func set_aiming(enabled: bool) -> void:
    aiming = enabled


func toggle_touch_aim() -> void:
    touch_aim_enabled = not touch_aim_enabled
    set_aiming(touch_aim_enabled)
    _emit_state()


func get_recoil_strength() -> float:
    var recoil_multiplier := _get_attachment_multiplier("recoil_mult")
    return float(_current_spec().get("recoil", 0.25)) * recoil_multiplier * (0.58 if aiming else 1.0)

func get_aim_fov() -> float:
    var optic_fov := 58.0
    var parts: Dictionary = installed_attachments.get(current_weapon_id(), {})
    for attachment_id in parts.values():
        var attachment: Dictionary = ATTACHMENTS.get(str(attachment_id), {})
        if str(attachment.get("slot", "")) == "optic":
            optic_fov = float(attachment.get("aim_fov", 58.0))
    return optic_fov

func get_active_optic() -> String:
    var parts: Dictionary = installed_attachments.get(current_weapon_id(), {})
    return str(parts.get("optic", ""))


func has_scope_overlay() -> bool:
    return aiming and get_active_optic() in ["red_dot", "scope_2x"]


func _get_attachment_multiplier(stat: String) -> float:
    var multiplier := 1.0
    var parts: Dictionary = installed_attachments.get(current_weapon_id(), {})
    for attachment_id in parts.values():
        var attachment: Dictionary = ATTACHMENTS.get(str(attachment_id), {})
        multiplier *= float(attachment.get(stat, 1.0))
    return multiplier

func pickup_attachment(attachment_id: String, amount: int = 1) -> bool:
    if not ATTACHMENTS.has(attachment_id) or amount <= 0:
        return false
    attachment_inventory[attachment_id] = mini(99, int(attachment_inventory.get(attachment_id, 0)) + amount)
    _emit_state()
    return true


func equip_attachment_from_inventory(attachment_id: String) -> bool:
    if int(attachment_inventory.get(attachment_id, 0)) <= 0:
        return false
    if not install_attachment(attachment_id):
        return false
    var remaining := int(attachment_inventory[attachment_id]) - 1
    if remaining <= 0:
        attachment_inventory.erase(attachment_id)
    else:
        attachment_inventory[attachment_id] = remaining
    _emit_state()
    return true


func get_attachment_inventory_text() -> String:
    if attachment_inventory.is_empty():
        return "ATTACHMENT BAG: EMPTY"
    var lines: Array[String] = []
    for attachment_id in attachment_inventory.keys():
        var data: Dictionary = ATTACHMENTS.get(str(attachment_id), {})
        lines.append("%s × %d" % [str(data.get("label", attachment_id)).to_upper(), int(attachment_inventory[attachment_id])])
    return "ATTACHMENT BAG\n" + "\n".join(lines)


func install_attachment(attachment_id: String) -> bool:
    if not ATTACHMENTS.has(attachment_id):
        return false
    var id := current_weapon_id()
    var attachment: Dictionary = ATTACHMENTS[attachment_id]
    var slot := str(attachment.get("slot", ""))
    var parts: Dictionary = installed_attachments.get(id, {}).duplicate()
    parts[slot] = attachment_id
    installed_attachments[id] = parts
    _emit_state()
    return true

func remove_attachment(slot: String) -> bool:
    var id := current_weapon_id()
    var parts: Dictionary = installed_attachments.get(id, {}).duplicate()
    if not parts.has(slot):
        return false
    parts.erase(slot)
    installed_attachments[id] = parts
    _emit_state()
    return true

func get_attachment_summary() -> String:
    var parts: Dictionary = installed_attachments.get(current_weapon_id(), {})
    if parts.is_empty():
        return "ATTACHMENTS: NONE"
    var labels: Array[String] = []
    for attachment_id in parts.values():
        labels.append(str(ATTACHMENTS[str(attachment_id)]["label"]))
    return "ATTACHMENTS: " + " / ".join(labels)


func current_weapon_id() -> String:
    return "pistol" if selected_slot == 2 else main_slots[selected_slot]


func pickup_ground_weapon(weapon_id: String, slot_index: int, rarity: int = 0, magazine: int = -1, reserve: int = -1) -> Dictionary:
    if not WEAPONS.has(weapon_id) or weapon_id == "pistol" or slot_index < 0 or slot_index > 1:
        return {"accepted": false, "reason": "INVALID WEAPON OR SLOT"}
    if weapon_id in main_slots:
        return {"accepted": false, "reason": "ALREADY CARRYING"}
    var old_id := main_slots[slot_index]
    var old_state := {
        "weapon_id": old_id,
        "rarity": int(weapon_rarity.get(old_id, 0)),
        "magazine": int(ammo_in_mag.get(old_id, 0)),
        "reserve": int(reserve_ammo.get(old_id, 0)),
        "slot_index": slot_index
    }
    main_slots[slot_index] = weapon_id
    weapon_rarity[weapon_id] = clampi(rarity, 0, 3)
    if magazine >= 0:
        ammo_in_mag[weapon_id] = mini(int(WEAPONS[weapon_id]["mag_size"]), magazine)
    else:
        ammo_in_mag[weapon_id] = int(WEAPONS[weapon_id]["mag_size"])
    if reserve >= 0:
        reserve_ammo[weapon_id] = mini(int(WEAPONS[weapon_id]["reserve_start"]) * 2, reserve)
    elif not reserve_ammo.has(weapon_id):
        reserve_ammo[weapon_id] = int(WEAPONS[weapon_id]["reserve_start"])
    reload_token += 1
    reloading = false
    cooldown = 0.0
    if selected_slot == slot_index:
        _update_weapon_visual()
    _emit_state()
    old_state["accepted"] = true
    return old_state


func get_weapon_rarity_label(weapon_id: String) -> String:
    return ["COMMON", "RARE", "EPIC", "LEGENDARY"][clampi(int(weapon_rarity.get(weapon_id, 0)), 0, 3)]


func get_current_damage() -> float:
    var tier := clampi(int(weapon_rarity.get(current_weapon_id(), 0)), 0, 3)
    var tier_bonus: float = float([0.0, 0.01, 0.025, 0.04][tier])
    return float(_current_spec().get("damage", 20.0)) * (1.0 + tier_bonus)


func select_slot(slot: int) -> void:
    previous_weapon_slot = selected_slot
    selected_slot = clampi(slot, 0, 2)
    weapon_switch_time = 0.22
    spread_bloom = minf(spread_bloom, 0.35)
    _update_weapon_visual()
    _emit_state()


func _current_spec() -> Dictionary:
    return WEAPONS[current_weapon_id()]


func get_reticle_gap() -> float:
    var movement_speed := 0.0
    var airborne := false
    if player != null:
        var velocity_value: Vector3 = player.velocity
        movement_speed = Vector2(velocity_value.x, velocity_value.z).length()
        airborne = not player.is_on_floor()
    var movement_spread := clampf(movement_speed * 1.15, 0.0, 13.0)
    var air_spread := 7.0 if airborne else 0.0
    var stance_spread := -2.0 if player != null and player.crouching else 0.0
    var weapon_spread := float(_current_spec().get("spread", 0.006)) * 180.0 * _get_attachment_multiplier("spread_mult")
    var aim_scale := 0.42 if aiming else 1.0
    return clampf((6.0 + movement_spread + air_spread + stance_spread + weapon_spread + spread_bloom * 8.0 + visual_recoil * 13.0) * aim_scale, 3.0, 38.0)


func get_hud_text() -> String:
    var id := current_weapon_id()
    var spec: Dictionary = _current_spec()
    return "%s   %02d / %03d   SLOT %d" % [
        str(spec["label"]),
        int(ammo_in_mag.get(id, 0)),
        int(reserve_ammo.get(id, 0)),
        selected_slot + 1
    ]


func _emit_state() -> void:
    state_changed.emit(get_hud_text())


func _try_fire() -> void:
    if reloading or cooldown > 0.0:
        return
    var id := current_weapon_id()
    var spec: Dictionary = _current_spec()
    var loaded := int(ammo_in_mag.get(id, 0))
    if loaded <= 0:
        begin_reload()
        return

    ammo_in_mag[id] = loaded - 1
    cooldown = float(spec["interval"])
    var pellets := int(spec["pellets"])
    var recoil_strength := get_recoil_strength()
    spread_bloom = minf(2.2, spread_bloom + (0.12 if aiming else 0.24) * recoil_strength + (0.12 if pellets > 1 else 0.0))
    var shot_spread := float(spec["spread"]) * _get_attachment_multiplier("spread_mult") * (0.58 if aiming else 1.0) + spread_bloom * 0.0018
    for _i in range(pellets):
        _shoot_ray(get_current_damage(), shot_spread)

    if player != null:
        player.apply_look(Vector2(0.0, -recoil_strength))
    shot_fired.emit()
    _emit_state()


func _shoot_ray(damage: float, spread: float) -> void:
    var center := get_viewport().get_visible_rect().size * 0.5
    var origin := view_camera.project_ray_origin(center)
    var direction := view_camera.project_ray_normal(center)
    var basis := view_camera.global_transform.basis
    direction = (
        direction
        + basis.x * randf_range(-spread, spread)
        + basis.y * randf_range(-spread, spread)
    ).normalized()

    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 240.0)
    query.collision_mask = 1
    query.exclude = [player.get_rid()]
    var result: Dictionary = view_camera.get_world_3d().direct_space_state.intersect_ray(query)
    var hit_position: Vector3 = result.get("position", origin + direction * 240.0)
    _spawn_bullet_tracer(origin, hit_position)
    if result.is_empty():
        return
    var hit_normal: Vector3 = result.get("normal", Vector3.UP)
    _spawn_hit_spark(hit_position, hit_normal)

    var collider: Object = result.get("collider")
    if collider is Node and (collider as Node).is_in_group("damageable"):
        var target := collider as Node
        if target.has_method("apply_damage"):
            target.call("apply_damage", damage)
            hit_confirmed.emit(target.name)
            AudioManager.play_sfx_3d("impact", hit_position, 22.0)



func _spawn_bullet_tracer(start: Vector3, finish: Vector3) -> void:
    while active_tracers.size() >= 5:
        var oldest: Node = active_tracers.pop_front()
        if is_instance_valid(oldest):
            oldest.queue_free()
    var line_mesh := ImmediateMesh.new()
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(1.0, 0.72, 0.30, 0.92)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.24, 0.045)
    material.emission_energy_multiplier = 2.4
    line_mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
    line_mesh.surface_add_vertex(start)
    line_mesh.surface_add_vertex(finish)
    line_mesh.surface_end()
    var tracer := MeshInstance3D.new()
    tracer.name = "ShotDirectionTracer"
    tracer.mesh = line_mesh
    tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var world := get_tree().current_scene
    if world == null:
        return
    world.add_child(tracer)
    active_tracers.append(tracer)
    var timer := Timer.new()
    timer.one_shot = true
    timer.wait_time = 0.075
    tracer.add_child(timer)
    timer.timeout.connect(func() -> void:
        active_tracers.erase(tracer)
        if is_instance_valid(tracer):
            tracer.queue_free()
    )
    timer.start()


func _spawn_hit_spark(hit_position: Vector3, hit_normal: Vector3) -> void:
    var spark := MeshInstance3D.new()
    var spark_mesh := SphereMesh.new()
    spark_mesh.radius = 0.075
    spark_mesh.height = 0.15
    spark.mesh = spark_mesh
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(1.0, 0.58, 0.18, 0.9)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.24, 0.035)
    material.emission_energy_multiplier = 3.0
    spark.material_override = material
    var world := get_tree().current_scene
    if world == null:
        return
    world.add_child(spark)
    spark.global_position = hit_position + hit_normal * 0.035
    spark.scale = Vector3.ONE * randf_range(0.75, 1.35)
    var light := OmniLight3D.new()
    light.light_color = Color(1.0, 0.38, 0.12)
    light.light_energy = 0.65
    light.omni_range = 1.6
    spark.add_child(light)
    await get_tree().create_timer(0.075).timeout
    if is_instance_valid(spark):
        spark.queue_free()


func begin_reload() -> void:
    if reloading:
        return
    var id := current_weapon_id()
    var spec: Dictionary = _current_spec()
    var missing := int(spec["mag_size"]) - int(ammo_in_mag.get(id, 0))
    var reserve := int(reserve_ammo.get(id, 0))
    if missing <= 0 or reserve <= 0:
        return

    reloading = true
    reload_token += 1
    var active_reload_token := reload_token
    AudioManager.play_sfx("reload")
    reload_visual_elapsed = 0.0
    reload_visual_duration = float(spec["reload_time"])
    state_changed.emit("RELOADING  ·  " + str(spec["label"]))
    await get_tree().create_timer(float(spec["reload_time"]), false).timeout
    if not is_inside_tree() or active_reload_token != reload_token:
        return

    var transfer := mini(missing, reserve)
    ammo_in_mag[id] = int(ammo_in_mag.get(id, 0)) + transfer
    reserve_ammo[id] = reserve - transfer
    reloading = false
    reload_visual_elapsed = 0.0
    if magazine_visual != null:
        magazine_visual.position = Vector3(0.0, -0.18, 0.06)
        magazine_visual.rotation.x = deg_to_rad(-8.0)
    _emit_state()


func _build_weapon_visual() -> void:
    if player == null or not is_instance_valid(player.model):
        return
    weapon_visual = Node3D.new()
    weapon_visual.name = "WeaponVisual"
    var socket: Node3D = player.get_weapon_socket() if player.has_method("get_weapon_socket") else player.model
    socket.add_child(weapon_visual)
    # Place the trigger/grip area at the discovered right-hand socket rather
    # than leaving the weapon origin (the receiver centre) inside the palm.
    # The weapon points along local -Z; its pistol grip is centred near +Z/-Y.
    weapon_home_position = WEAPON_GRIP_SOCKET_OFFSET
    weapon_visual.position = weapon_home_position

    var receiver := MeshInstance3D.new()
    var receiver_mesh := BoxMesh.new()
    receiver_mesh.size = Vector3(0.13, 0.14, 0.62)
    receiver.mesh = receiver_mesh
    receiver.material_override = _weapon_material(Color(0.055, 0.065, 0.08))
    weapon_visual.add_child(receiver)

    var barrel := MeshInstance3D.new()
    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.025
    barrel_mesh.bottom_radius = 0.035
    barrel_mesh.height = 0.42
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI * 0.5
    barrel.position.z = -0.46
    barrel.material_override = _weapon_material(Color(0.12, 0.14, 0.17), true)
    weapon_visual.add_child(barrel)

    var stock := MeshInstance3D.new()
    var stock_mesh := BoxMesh.new()
    stock_mesh.size = Vector3(0.11, 0.12, 0.24)
    stock.mesh = stock_mesh
    stock.position.z = 0.38
    stock.material_override = _weapon_material(Color(0.09, 0.1, 0.12))
    weapon_visual.add_child(stock)

    # Original weapon furniture: top rail, compact optic, foregrip and magazine.
    var rail := MeshInstance3D.new()
    var rail_mesh := BoxMesh.new()
    rail_mesh.size = Vector3(0.075, 0.035, 0.46)
    rail.mesh = rail_mesh
    rail.position = Vector3(0.0, 0.092, -0.13)
    rail.material_override = _weapon_material(Color(0.16, 0.18, 0.20), true)
    weapon_visual.add_child(rail)

    var optic := MeshInstance3D.new()
    var optic_mesh := BoxMesh.new()
    optic_mesh.size = Vector3(0.105, 0.12, 0.13)
    optic.mesh = optic_mesh
    optic.position = Vector3(0.0, 0.18, -0.12)
    optic.material_override = _weapon_material(Color(0.045, 0.06, 0.065))
    weapon_visual.add_child(optic)

    var optic_glass := MeshInstance3D.new()
    var glass_mesh := BoxMesh.new()
    glass_mesh.size = Vector3(0.075, 0.065, 0.012)
    optic_glass.mesh = glass_mesh
    optic_glass.position = Vector3(0.0, 0.19, -0.19)
    optic_glass.material_override = _weapon_material(Color(0.12, 0.34, 0.38), true)
    weapon_visual.add_child(optic_glass)

    var magazine := MeshInstance3D.new()
    var magazine_mesh := BoxMesh.new()
    magazine_mesh.size = Vector3(0.105, 0.25, 0.17)
    magazine.mesh = magazine_mesh
    magazine.position = Vector3(0.0, -0.18, 0.06)
    magazine_visual = magazine
    magazine.rotation.x = deg_to_rad(-8.0)
    magazine.material_override = _weapon_material(Color(0.075, 0.085, 0.09))
    weapon_visual.add_child(magazine)

    var bolt := MeshInstance3D.new()
    var bolt_mesh := BoxMesh.new()
    bolt_mesh.size = Vector3(0.045, 0.045, 0.12)
    bolt.mesh = bolt_mesh
    bolt.position = Vector3(0.0, 0.075, 0.10)
    bolt.material_override = _weapon_material(Color(0.20, 0.22, 0.24), true)
    bolt_visual = bolt
    weapon_visual.add_child(bolt)

    var foregrip := MeshInstance3D.new()
    var grip_mesh := BoxMesh.new()
    grip_mesh.size = Vector3(0.085, 0.19, 0.10)
    foregrip.mesh = grip_mesh
    foregrip.position = Vector3(0.0, -0.13, -0.27)
    foregrip.material_override = _weapon_material(Color(0.07, 0.08, 0.085))
    weapon_visual.add_child(foregrip)

    # Additional low-cost firearm details: handguard vents, receiver controls,
    # trigger guard, pistol grip, iron sights and textured magazine ribs.
    for vent_index in range(5):
        var vent := MeshInstance3D.new()
        var vent_mesh := BoxMesh.new()
        vent_mesh.size = Vector3(0.012, 0.045, 0.075)
        vent.mesh = vent_mesh
        vent.position = Vector3(0.071, -0.005, -0.38 + vent_index * 0.075)
        vent.material_override = _weapon_material(Color(0.012, 0.016, 0.019))
        weapon_visual.add_child(vent)

    var trigger_guard := MeshInstance3D.new()
    var guard_mesh := BoxMesh.new()
    guard_mesh.size = Vector3(0.018, 0.105, 0.16)
    trigger_guard.mesh = guard_mesh
    trigger_guard.position = Vector3(0.0, -0.16, 0.19)
    trigger_guard.material_override = _weapon_material(Color(0.025, 0.03, 0.035), true)
    weapon_visual.add_child(trigger_guard)

    var trigger := MeshInstance3D.new()
    var trigger_mesh := BoxMesh.new()
    trigger_mesh.size = Vector3(0.018, 0.065, 0.025)
    trigger.mesh = trigger_mesh
    trigger.position = Vector3(0.0, -0.17, 0.16)
    trigger.material_override = _weapon_material(Color(0.48, 0.49, 0.46), true)
    weapon_visual.add_child(trigger)

    var pistol_grip := MeshInstance3D.new()
    pistol_grip.name = "PistolGrip"
    var grip_detail_mesh := BoxMesh.new()
    grip_detail_mesh.size = Vector3(0.105, 0.23, 0.13)
    pistol_grip.mesh = grip_detail_mesh
    pistol_grip.position = Vector3(0.0, -0.24, 0.23)
    pistol_grip.rotation.x = deg_to_rad(-12.0)
    pistol_grip.material_override = _weapon_material(Color(0.045, 0.052, 0.055))
    weapon_visual.add_child(pistol_grip)

    var rear_sight := MeshInstance3D.new()
    var sight_mesh := BoxMesh.new()
    sight_mesh.size = Vector3(0.11, 0.055, 0.035)
    rear_sight.mesh = sight_mesh
    rear_sight.position = Vector3(0.0, 0.16, 0.16)
    rear_sight.material_override = _weapon_material(Color(0.035, 0.04, 0.045), true)
    weapon_visual.add_child(rear_sight)

    var front_sight := MeshInstance3D.new()
    var front_sight_mesh := BoxMesh.new()
    front_sight_mesh.size = Vector3(0.045, 0.075, 0.035)
    front_sight.mesh = front_sight_mesh
    front_sight.position = Vector3(0.0, 0.15, -0.55)
    front_sight.material_override = _weapon_material(Color(0.035, 0.04, 0.045), true)
    weapon_visual.add_child(front_sight)

    var charging_handle := MeshInstance3D.new()
    var handle_mesh := CylinderMesh.new()
    handle_mesh.top_radius = 0.025
    handle_mesh.bottom_radius = 0.025
    handle_mesh.height = 0.10
    charging_handle.mesh = handle_mesh
    charging_handle.rotation.z = PI * 0.5
    charging_handle.position = Vector3(0.09, 0.075, 0.12)
    charging_handle.material_override = _weapon_material(Color(0.18, 0.19, 0.18), true)
    weapon_visual.add_child(charging_handle)

    for rib_index in range(4):
        var rib := MeshInstance3D.new()
        var rib_mesh := BoxMesh.new()
        rib_mesh.size = Vector3(0.11, 0.012, 0.012)
        rib.mesh = rib_mesh
        rib.position = Vector3(0.0, -0.13 - rib_index * 0.035, 0.06)
        rib.material_override = _weapon_material(Color(0.16, 0.17, 0.17))
        weapon_visual.add_child(rib)

    var muzzle := MeshInstance3D.new()
    var muzzle_mesh := CylinderMesh.new()
    muzzle_mesh.top_radius = 0.035
    muzzle_mesh.bottom_radius = 0.045
    muzzle_mesh.height = 0.12
    muzzle.mesh = muzzle_mesh
    muzzle.rotation.x = PI * 0.5
    muzzle.position.z = -0.72
    muzzle.material_override = _weapon_material(Color(0.045, 0.05, 0.055), true)
    weapon_visual.add_child(muzzle)

    muzzle_flash = MeshInstance3D.new()
    var flash_mesh := CylinderMesh.new()
    flash_mesh.top_radius = 0.012
    flash_mesh.bottom_radius = 0.105
    flash_mesh.height = 0.34
    muzzle_flash.mesh = flash_mesh
    muzzle_flash.rotation.x = PI * 0.5
    muzzle_flash.position = Vector3(0.0, 0.0, -0.86)
    var flash_material := _weapon_material(Color(1.0, 0.48, 0.12), true)
    flash_material.emission_enabled = true
    flash_material.emission = Color(1.0, 0.25, 0.035)
    flash_material.emission_energy_multiplier = 4.0
    muzzle_flash.material_override = flash_material
    muzzle_flash.visible = false
    weapon_visual.add_child(muzzle_flash)
    muzzle_light = OmniLight3D.new()
    muzzle_light.name = "MuzzleFlashLight"
    muzzle_light.light_color = Color(1.0, 0.36, 0.12)
    muzzle_light.light_energy = 1.8
    muzzle_light.omni_range = 3.2
    muzzle_light.visible = false
    muzzle_flash.add_child(muzzle_light)

    _build_weapon_variant_details()

    muzzle_flash_timer = Timer.new()
    muzzle_flash_timer.one_shot = true
    muzzle_flash_timer.wait_time = 0.055
    muzzle_flash_timer.timeout.connect(_hide_muzzle_flash)
    add_child(muzzle_flash_timer)
    _update_weapon_visual()


func _show_muzzle_flash() -> void:
    if muzzle_flash == null or not is_instance_valid(muzzle_flash):
        return
    muzzle_flash.visible = true
    muzzle_flash.scale = Vector3(randf_range(0.72, 1.08), randf_range(0.72, 1.08), randf_range(0.82, 1.35))
    if muzzle_light != null:
        muzzle_light.visible = true
        muzzle_light.light_energy = randf_range(0.8, 1.45)
    muzzle_flash_timer.start()


func _hide_muzzle_flash() -> void:
    if muzzle_flash != null and is_instance_valid(muzzle_flash):
        muzzle_flash.visible = false
    if muzzle_light != null and is_instance_valid(muzzle_light):
        muzzle_light.visible = false


func _weapon_material(color: Color, metal: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.38 if metal else 0.72
    material.metallic = 0.65 if metal else 0.12
    return material


func _update_weapon_visual() -> void:
    if weapon_visual == null:
        return
    var id := current_weapon_id()
    for weapon_id in weapon_detail_nodes.keys():
        var detail: Node3D = weapon_detail_nodes[weapon_id]
        detail.visible = str(weapon_id) == id
    if id == "pistol":
        weapon_visual.scale = Vector3(0.62, 0.62, 0.62)
    elif id == "shotgun":
        weapon_visual.scale = Vector3(1.08, 1.0, 1.18)
    elif id == "smg":
        weapon_visual.scale = Vector3(0.88, 0.94, 0.88)
    elif id == "dmr":
        weapon_visual.scale = Vector3(1.06, 1.0, 1.12)
    else:
        weapon_visual.scale = Vector3.ONE
    # Scale the rifle around its pistol-grip contact point, not its receiver
    # origin. Without this compensation the pistol/SMG variants visibly slide
    # out of the right hand when their model scale changes.
    weapon_visual.position = WEAPON_GRIP_SOCKET_OFFSET * weapon_visual.scale


func add_reserve_ammo(weapon_id: String, amount: int) -> bool:
    if not WEAPONS.has(weapon_id) or amount <= 0:
        return false
    var current := int(reserve_ammo.get(weapon_id, 0))
    var maximum := int(WEAPONS[weapon_id]["reserve_start"]) * 2
    var updated := mini(maximum, current + amount)
    if updated <= current:
        return false
    reserve_ammo[weapon_id] = updated
    if weapon_id == current_weapon_id():
        _emit_state()
    return true


func get_loadout_text() -> String:
    var lines: Array[String] = []
    for slot in range(3):
        var id := "pistol" if slot == 2 else main_slots[slot]
        var spec: Dictionary = WEAPONS[id]
        var slot_name := "PISTOL SIDEARM" if slot == 2 else "MAIN SLOT %d" % (slot + 1)
        var tier_label := get_weapon_rarity_label(id)
        lines.append("%s  ·  %s  ·  %s\nMAG %02d  /  RESERVE %03d" % [slot_name, str(spec["label"]), tier_label, int(ammo_in_mag.get(id, 0)), int(reserve_ammo.get(id, 0))])
    return "\n\n".join(lines) + "\n\n" + get_attachment_inventory_text()



func _build_weapon_variant_details() -> void:
    var dark := Color(0.035, 0.045, 0.052)
    var metal := Color(0.16, 0.18, 0.19)
    var polymer := Color(0.075, 0.085, 0.09)
    var variants := {
        "carbine": [
            {"name": "Gas Block", "size": Vector3(0.16, 0.11, 0.12), "at": Vector3(0.0, 0.0, -0.48), "color": metal},
            {"name": "Buffer Tube", "size": Vector3(0.085, 0.085, 0.25), "at": Vector3(0.0, 0.015, 0.39), "color": metal}
        ],
        "shotgun": [
            {"name": "Pump Grip", "size": Vector3(0.14, 0.13, 0.25), "at": Vector3(0.0, -0.105, -0.30), "color": polymer},
            {"name": "Shell Tube", "size": Vector3(0.075, 0.075, 0.48), "at": Vector3(0.0, -0.09, -0.43), "color": metal},
            {"name": "Shell Port", "size": Vector3(0.018, 0.09, 0.16), "at": Vector3(0.075, 0.0, 0.04), "color": metal}
        ],
        "smg": [
            {"name": "Compact Stock", "size": Vector3(0.13, 0.09, 0.14), "at": Vector3(0.0, 0.015, 0.37), "color": polymer},
            {"name": "Extended Handguard", "size": Vector3(0.15, 0.12, 0.24), "at": Vector3(0.0, -0.005, -0.32), "color": dark},
            {"name": "Side Rail", "size": Vector3(0.025, 0.055, 0.25), "at": Vector3(0.085, 0.015, -0.30), "color": metal}
        ],
        "dmr": [
            {"name": "Long Scope Body", "size": Vector3(0.095, 0.105, 0.34), "at": Vector3(0.0, 0.205, -0.15), "color": dark},
            {"name": "Scope Lens", "size": Vector3(0.10, 0.10, 0.025), "at": Vector3(0.0, 0.205, -0.335), "color": Color(0.12, 0.34, 0.40)},
            {"name": "Precision Stock", "size": Vector3(0.13, 0.13, 0.30), "at": Vector3(0.0, -0.005, 0.39), "color": polymer},
            {"name": "Bipod Leg L", "size": Vector3(0.025, 0.24, 0.035), "at": Vector3(-0.055, -0.22, -0.42), "color": metal},
            {"name": "Bipod Leg R", "size": Vector3(0.025, 0.24, 0.035), "at": Vector3(0.055, -0.22, -0.42), "color": metal}
        ],
        "pistol": [
            {"name": "Slide", "size": Vector3(0.11, 0.10, 0.32), "at": Vector3(0.0, 0.075, -0.20), "color": metal},
            {"name": "Grip Texture", "size": Vector3(0.12, 0.12, 0.09), "at": Vector3(0.0, -0.17, 0.12), "color": dark}
        ]
    }
    for weapon_id in variants.keys():
        var group := Node3D.new()
        group.name = "WeaponDetail_" + str(weapon_id).to_upper()
        weapon_visual.add_child(group)
        weapon_detail_nodes[weapon_id] = group
        for part_data in variants[weapon_id]:
            var part := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = part_data["size"]
            part.mesh = mesh
            part.name = str(part_data["name"]).replace(" ", "")
            part.position = part_data["at"]
            part.material_override = _weapon_material(part_data["color"], true)
            group.add_child(part)
    _update_weapon_visual()


func _eject_casing() -> void:
    if weapon_visual == null or not is_instance_valid(weapon_visual):
        return
    while ejected_casings.size() >= 7:
        var oldest: Node3D = ejected_casings.pop_front()
        if is_instance_valid(oldest):
            oldest.queue_free()
    var casing := MeshInstance3D.new()
    casing.name = "EjectedBrass"
    var casing_mesh := CylinderMesh.new()
    casing_mesh.top_radius = 0.012 if current_weapon_id() != "shotgun" else 0.018
    casing_mesh.bottom_radius = casing_mesh.top_radius
    casing_mesh.height = 0.055 if current_weapon_id() != "shotgun" else 0.075
    casing.mesh = casing_mesh
    casing.rotation.z = PI * 0.5
    var brass := StandardMaterial3D.new()
    brass.albedo_color = Color(0.68, 0.43, 0.16) if current_weapon_id() != "shotgun" else Color(0.55, 0.12, 0.075)
    brass.metallic = 0.72
    brass.roughness = 0.28
    casing.material_override = brass
    var world := get_tree().current_scene
    if world == null:
        return
    world.add_child(casing)
    casing.global_position = weapon_visual.to_global(Vector3(0.12, 0.015, 0.045))
    ejected_casings.append(casing)
    var start := casing.global_position
    var side := randf_range(0.20, 0.34)
    var lift := randf_range(0.12, 0.23)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(casing, "global_position", start + Vector3(side, lift, 0.10), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(casing, "rotation", casing.rotation + Vector3(randf_range(2.0, 4.0), 0.0, randf_range(3.0, 6.0)), 0.42)
    tween.set_parallel(false)
    tween.tween_property(casing, "global_position", start + Vector3(side * 1.4, -0.36, 0.24), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tween.tween_callback(func() -> void:
        ejected_casings.erase(casing)
        if is_instance_valid(casing):
            casing.queue_free()
    )


func get_weapon_visual_variant(weapon_id: String) -> Node3D:
    return weapon_detail_nodes.get(weapon_id) as Node3D
