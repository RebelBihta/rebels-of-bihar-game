extends Node
## Offline hitscan weapon controller. Exactly two main slots plus one pistol sidearm.
## No network, bots, or ranked state is simulated here.

signal state_changed(text: String)
signal hit_confirmed(target_name: String)
signal shot_fired

const WEAPONS: Dictionary = {
    "carbine": {
        "label": "R-12 CARBINE",
        "damage": 24.0,
        "interval": 0.115,
        "mag_size": 30,
        "reload_time": 1.75,
        "pellets": 1,
        "spread": 0.006,
        "automatic": true,
        "recoil": 0.32,
        "reserve_start": 120
    },
    "shotgun": {
        "label": "BREACH-8 SHOTGUN",
        "damage": 10.0,
        "interval": 0.72,
        "mag_size": 8,
        "reload_time": 2.1,
        "pellets": 8,
        "spread": 0.042,
        "automatic": false,
        "recoil": 1.0,
        "reserve_start": 40
    },
    "pistol": {
        "label": "P-9 SIDEARM",
        "damage": 22.0,
        "interval": 0.24,
        "mag_size": 15,
        "reload_time": 1.25,
        "pellets": 1,
        "spread": 0.012,
        "automatic": false,
        "recoil": 0.2,
        "reserve_start": 60
    }
}

const DAMAGE_FALLOFF: Dictionary = {
    "carbine": {"start":55.0,"end":180.0,"minimum":0.62},
    "shotgun": {"start":12.0,"end":42.0,"minimum":0.10},
    "pistol": {"start":22.0,"end":90.0,"minimum":0.45},
    "smg": {"start":24.0,"end":105.0,"minimum":0.42},
    "assault_rifle": {"start":62.0,"end":190.0,"minimum":0.60},
    "dmr": {"start":95.0,"end":240.0,"minimum":0.72},
    "sniper": {"start":135.0,"end":300.0,"minimum":0.82},
    "lmg": {"start":70.0,"end":205.0,"minimum":0.58}
}

const ATTACHMENTS: Dictionary = {
    "red_dot": {"label":"RED DOT", "kind":"optic"},
    "4x_scope": {"label":"4X SCOPE", "kind":"optic"},
    "vertical_grip": {"label":"VERTICAL GRIP", "kind":"grip"},
    "muzzle_brake": {"label":"MUZZLE BRAKE", "kind":"muzzle"},
    "suppressor": {"label":"SUPPRESSOR", "kind":"muzzle"},
    "extended_mag": {"label":"EXTENDED MAG", "kind":"magazine"}
}

var weapon_attachments: Dictionary = {}
var main_slots: Array[String] = ["carbine", "shotgun"]
var selected_slot: int = 0
var ammo_in_mag: Dictionary = {"carbine": 30, "shotgun": 8, "pistol": 15, "smg": 35, "assault_rifle": 30, "dmr": 20, "sniper": 5, "lmg": 60}
var reserve_ammo: Dictionary = {"carbine": 120, "shotgun": 40, "pistol": 60, "smg": 140, "assault_rifle": 150, "dmr": 80, "sniper": 35, "lmg": 180}
var player
var view_camera: Camera3D
var cooldown: float = 0.0
var reloading: bool = false
var weapon_visual: Node3D
var muzzle_flash: MeshInstance3D
var muzzle_flash_timer: Timer
var magazine_visual: MeshInstance3D
var weapon_home_position := Vector3(0.34, 1.22, -0.32)
var visual_recoil: float = 0.0
var visual_time: float = 0.0
var reload_visual_elapsed: float = 0.0
var reload_visual_duration: float = 1.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE


func setup(owner_player: CharacterBody3D, camera: Camera3D) -> void:
    player = owner_player
    view_camera = camera
    _build_weapon_visual()
    shot_fired.connect(_on_shot_fired_visual)
    _emit_state()


func _process(delta: float) -> void:
    if player == null or view_camera == null or get_tree().paused:
        return
    cooldown = maxf(0.0, cooldown - delta)
    _update_weapon_motion(delta)
    _update_aim_fov(delta)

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
    var movement_speed := 0.0
    if player != null:
        var velocity_value: Vector3 = player.velocity
        movement_speed = Vector2(velocity_value.x, velocity_value.z).length()
    var bob_amount := clampf(movement_speed / 8.0, 0.0, 1.0)
    var bob := sin(visual_time * 10.0) * 0.012 * bob_amount
    weapon_visual.position = weapon_home_position + Vector3(0.0, bob - visual_recoil * 0.045, visual_recoil * 0.10)
    weapon_visual.rotation.x = -visual_recoil * 0.11
    if magazine_visual != null:
        var reload_phase := 0.0
        if reloading:
            reload_visual_elapsed = minf(reload_visual_elapsed + delta, reload_visual_duration)
            var progress := reload_visual_elapsed / maxf(reload_visual_duration, 0.01)
            reload_phase = sin(progress * PI)
        magazine_visual.position.y = -0.18 - reload_phase * 0.22
        magazine_visual.rotation.x = deg_to_rad(-8.0) + reload_phase * 0.22


func _on_shot_fired_visual() -> void:
    visual_recoil = minf(1.0, visual_recoil + float(_current_spec().get("recoil", 0.25)) * 0.22)
    _show_muzzle_flash()


func equip_weapon_in_selected_slot(weapon_id: String) -> bool:
    if not WEAPONS.has(weapon_id) or weapon_id == "pistol":
        return false
    var target_slot := selected_slot if selected_slot < 2 else 0
    if main_slots[target_slot] == weapon_id:
        return false
    main_slots[target_slot] = weapon_id
    selected_slot = target_slot
    if not ammo_in_mag.has(weapon_id):
        ammo_in_mag[weapon_id] = int(WEAPONS[weapon_id]["mag_size"])
        reserve_ammo[weapon_id] = int(WEAPONS[weapon_id]["reserve_start"])
    _update_weapon_visual()
    _emit_state()
    return true


func current_weapon_id() -> String:
    return "pistol" if selected_slot == 2 else main_slots[selected_slot]


func select_slot(slot: int) -> void:
    selected_slot = clampi(slot, 0, 2)
    _update_weapon_visual()
    _emit_state()


func _current_spec() -> Dictionary:
    var spec: Dictionary = WEAPONS[current_weapon_id()].duplicate(true)
    var fitted: Array = weapon_attachments.get(current_weapon_id(), [])
    for attachment_id in fitted:
        match str(attachment_id):
            "red_dot":
                spec["spread"] = float(spec["spread"]) * 0.92
            "4x_scope":
                spec["spread"] = float(spec["spread"]) * 0.74
            "vertical_grip":
                spec["recoil"] = float(spec["recoil"]) * 0.78
            "muzzle_brake":
                spec["recoil"] = float(spec["recoil"]) * 0.86
            "suppressor":
                spec["damage"] = float(spec["damage"]) * 0.97
            "extended_mag":
                spec["mag_size"] = int(spec["mag_size"]) + 10
    return spec


func add_attachment(attachment_id: String) -> bool:
    if not ATTACHMENTS.has(attachment_id):
        return false
    var weapon_id := current_weapon_id()
    var fitted: Array = weapon_attachments.get(weapon_id, [])
    var kind := str(ATTACHMENTS[attachment_id]["kind"])
    for existing in fitted:
        if str(ATTACHMENTS[existing]["kind"]) == kind:
            return false
    fitted.append(attachment_id)
    weapon_attachments[weapon_id] = fitted
    _emit_state()
    return true


func _update_aim_fov(delta: float) -> void:
    if view_camera == null:
        return
    var aimed := Input.is_action_pressed("aim")
    var target_fov := 72.0
    if aimed:
        target_fov = 42.0 if weapon_attachments.get(current_weapon_id(), []).has("4x_scope") else 58.0
    view_camera.fov = lerpf(view_camera.fov, target_fov, minf(1.0, delta * 12.0))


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
    var aim_scale := 0.55 if Input.is_action_pressed("aim") else 1.0
    var weapon_spread := float(_current_spec().get("spread", 0.006)) * 180.0 * aim_scale
    return clampf(6.0 + movement_spread + air_spread + stance_spread + weapon_spread + visual_recoil * 13.0, 5.0, 34.0)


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
    for _i in range(pellets):
        _shoot_ray(float(spec["damage"]), float(spec["spread"]))

    if player != null:
        player.apply_look(Vector2(0.0, -float(spec["recoil"])))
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
    if result.is_empty():
        return

    var hit_position: Vector3 = result.get("position", origin + direction * 240.0)
    var hit_normal: Vector3 = result.get("normal", Vector3.UP)
    _spawn_hit_spark(hit_position, hit_normal)

    var collider: Object = result.get("collider")
    if collider is Node and (collider as Node).is_in_group("damageable"):
        var target := collider as Node
        var distance := origin.distance_to(hit_position)
        var falloff: Dictionary = DAMAGE_FALLOFF.get(current_weapon_id(), {"start":60.0,"end":180.0,"minimum":0.6})
        var falloff_progress := clampf((distance - float(falloff["start"])) / maxf(1.0, float(falloff["end"]) - float(falloff["start"])), 0.0, 1.0)
        var final_damage := lerpf(damage, damage * float(falloff["minimum"]), falloff_progress)
        var is_headshot := false
        if target.has_method("apply_hit"):
            is_headshot = bool(target.call("apply_hit", final_damage, hit_position))
        elif target.has_method("apply_damage"):
            target.call("apply_damage", final_damage)
        hit_confirmed.emit(target.name + ("  ·  HEADSHOT" if is_headshot else ""))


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
    reload_visual_elapsed = 0.0
    reload_visual_duration = float(spec["reload_time"])
    state_changed.emit("RELOADING  ·  " + str(spec["label"]))
    await get_tree().create_timer(float(spec["reload_time"]), false).timeout
    if not is_inside_tree():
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
    weapon_visual.position = Vector3(0.34, 1.22, -0.32)
    player.model.add_child(weapon_visual)

    var receiver := MeshInstance3D.new()
    var receiver_mesh := BoxMesh.new()
    receiver_mesh.size = Vector3(0.13, 0.14, 0.62)
    receiver.name = "Receiver"
    receiver.mesh = receiver_mesh
    receiver.material_override = _weapon_material(Color(0.055, 0.065, 0.08))
    weapon_visual.add_child(receiver)

    var barrel := MeshInstance3D.new()
    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.025
    barrel_mesh.bottom_radius = 0.035
    barrel_mesh.height = 0.42
    barrel.name = "Barrel"
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI * 0.5
    barrel.position.z = -0.46
    barrel.material_override = _weapon_material(Color(0.12, 0.14, 0.17), true)
    weapon_visual.add_child(barrel)

    var stock := MeshInstance3D.new()
    var stock_mesh := BoxMesh.new()
    stock_mesh.size = Vector3(0.11, 0.12, 0.24)
    stock.name = "Stock"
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
    optic.name = "Optic"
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
    magazine.name = "Magazine"
    magazine.mesh = magazine_mesh
    magazine.position = Vector3(0.0, -0.18, 0.06)
    magazine_visual = magazine
    magazine.rotation.x = deg_to_rad(-8.0)
    magazine.material_override = _weapon_material(Color(0.075, 0.085, 0.09))
    weapon_visual.add_child(magazine)

    var foregrip := MeshInstance3D.new()
    var grip_mesh := BoxMesh.new()
    grip_mesh.size = Vector3(0.085, 0.19, 0.10)
    foregrip.name = "Foregrip"
    foregrip.mesh = grip_mesh
    foregrip.position = Vector3(0.0, -0.13, -0.27)
    foregrip.material_override = _weapon_material(Color(0.07, 0.08, 0.085))
    weapon_visual.add_child(foregrip)

    var muzzle := MeshInstance3D.new()
    var muzzle_mesh := CylinderMesh.new()
    muzzle_mesh.top_radius = 0.035
    muzzle_mesh.bottom_radius = 0.045
    muzzle_mesh.height = 0.12
    muzzle.name = "Muzzle"
    muzzle.mesh = muzzle_mesh
    muzzle.rotation.x = PI * 0.5
    muzzle.position.z = -0.72
    muzzle.material_override = _weapon_material(Color(0.045, 0.05, 0.055), true)
    weapon_visual.add_child(muzzle)

    muzzle_flash = MeshInstance3D.new()
    var flash_mesh := SphereMesh.new()
    flash_mesh.radius = 0.12
    flash_mesh.height = 0.28
    muzzle_flash.mesh = flash_mesh
    muzzle_flash.position = Vector3(0.0, 0.0, -0.82)
    var flash_material := _weapon_material(Color(1.0, 0.48, 0.12), true)
    flash_material.emission_enabled = true
    flash_material.emission = Color(1.0, 0.25, 0.035)
    flash_material.emission_energy_multiplier = 4.0
    muzzle_flash.material_override = flash_material
    muzzle_flash.visible = false
    weapon_visual.add_child(muzzle_flash)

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
    muzzle_flash.scale = Vector3.ONE * randf_range(0.8, 1.25)
    muzzle_flash_timer.start()


func _hide_muzzle_flash() -> void:
    if muzzle_flash != null and is_instance_valid(muzzle_flash):
        muzzle_flash.visible = false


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
    var receiver := weapon_visual.get_node_or_null("Receiver") as MeshInstance3D
    var barrel := weapon_visual.get_node_or_null("Barrel") as MeshInstance3D
    var stock := weapon_visual.get_node_or_null("Stock") as MeshInstance3D
    var optic := weapon_visual.get_node_or_null("Optic") as MeshInstance3D
    var magazine := weapon_visual.get_node_or_null("Magazine") as MeshInstance3D
    var foregrip := weapon_visual.get_node_or_null("Foregrip") as MeshInstance3D
    var barrel_length := 0.42
    var receiver_length := 0.62
    var magazine_height := 0.25
    var overall_scale := Vector3.ONE
    if id == "pistol":
        overall_scale = Vector3(0.62, 0.62, 0.62)
        barrel_length = 0.20
        receiver_length = 0.40
        magazine_height = 0.16
    elif id == "shotgun":
        overall_scale = Vector3(1.0, 1.0, 1.28)
        barrel_length = 0.58
        receiver_length = 0.72
        magazine_height = 0.12
    elif id == "sniper":
        overall_scale = Vector3(1.0, 1.0, 1.38)
        barrel_length = 0.76
        receiver_length = 0.70
        magazine_height = 0.12
    elif id == "dmr":
        overall_scale = Vector3(1.0, 1.0, 1.16)
        barrel_length = 0.56
        receiver_length = 0.68
    elif id == "smg":
        overall_scale = Vector3(0.90, 0.94, 0.82)
        barrel_length = 0.28
        receiver_length = 0.50
        magazine_height = 0.30
    elif id == "lmg":
        overall_scale = Vector3(1.12, 1.08, 1.12)
        barrel_length = 0.62
        receiver_length = 0.72
        magazine_height = 0.34
    elif id == "assault_rifle":
        overall_scale = Vector3(1.02, 1.0, 1.08)
        barrel_length = 0.50
    weapon_visual.scale = overall_scale
    if receiver != null and receiver.mesh is BoxMesh:
        (receiver.mesh as BoxMesh).size = Vector3(0.13, 0.14, receiver_length)
    if barrel != null and barrel.mesh is CylinderMesh:
        (barrel.mesh as CylinderMesh).height = barrel_length
        barrel.position.z = -0.31 - barrel_length * 0.35
    if stock != null:
        stock.visible = id != "pistol"
    if optic != null:
        optic.visible = id != "shotgun" and id != "pistol"
    if magazine != null and magazine.mesh is BoxMesh:
        (magazine.mesh as BoxMesh).size = Vector3(0.105, magazine_height, 0.17)
    if foregrip != null:
        foregrip.visible = id in ["carbine", "assault_rifle", "dmr", "sniper", "lmg"]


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
        lines.append("%s  ·  %s\nMAG %02d  /  RESERVE %03d" % [slot_name, str(spec["label"]), int(ammo_in_mag.get(id, 0)), int(reserve_ammo.get(id, 0))])
    return "\n\n".join(lines)
