extends Area3D
## Collectible for the offline range: consumables are stored; ammo is added to reserve.

signal pickup_collected(label_text: String)

enum PickupType { HEALTH, ARMOR, AMMO, ATTACHMENT, WEAPON }

@export var pickup_type: int = PickupType.AMMO
@export var amount: int = 25
@export var label_text: String = "AMMO"
@export var ammo_weapon_id: String = "carbine"
@export var attachment_id: String = "red_dot"
@export var weapon_id: String = "smg"
@export_range(-1, 1) var weapon_slot_index: int = -1
@export var weapon_magazine: int = -1
@export var weapon_reserve: int = -1
@export_range(0, 3) var rarity: int = 0

var visual: MeshInstance3D


func _ready() -> void:
    collision_layer = 0
    collision_mask = 2
    monitoring = true
    var shape_node := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 1.05
    shape_node.shape = sphere
    add_child(shape_node)

    visual = MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.32
    mesh.bottom_radius = 0.32
    mesh.height = 0.5
    mesh.radial_segments = 12
    visual.mesh = mesh
    visual.material_override = _material(_rarity_color() if pickup_type in [PickupType.ATTACHMENT, PickupType.WEAPON] else _pickup_color())
    visual.position.y = 0.45
    add_child(visual)

    var core := MeshInstance3D.new()
    var core_mesh := SphereMesh.new()
    core_mesh.radius = 0.16
    core_mesh.height = 0.32
    core.mesh = core_mesh
    core.material_override = _material(Color.WHITE, true)
    core.position.y = 0.48
    add_child(core)

    var title := Label3D.new()
    title.text = ("%s  ·  %s" % [get_rarity_label(), label_text]) if pickup_type in [PickupType.ATTACHMENT, PickupType.WEAPON] else label_text
    title.position.y = 1.05
    title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    title.font_size = 36
    title.pixel_size = 0.012
    title.outline_size = 7
    add_child(title)
    body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
    rotate_y(delta * 1.2)
    if visual != null:
        visual.position.y = 0.45 + sin(Time.get_ticks_msec() * 0.003) * 0.08


func _pickup_color() -> Color:
    match pickup_type:
        PickupType.HEALTH:
            return Color(0.18, 0.9, 0.42)
        PickupType.ARMOR:
            return Color(0.2, 0.62, 1.0)
        PickupType.ATTACHMENT:
            return Color(0.72, 0.32, 1.0)
        PickupType.WEAPON:
            return _rarity_color()
        _:
            return Color(1.0, 0.72, 0.16)


func _rarity_color() -> Color:
    match rarity:
        1:
            return Color(0.22, 0.62, 1.0)
        2:
            return Color(0.72, 0.32, 1.0)
        3:
            return Color(1.0, 0.66, 0.12)
        _:
            return Color(0.55, 0.58, 0.62)


func get_rarity_label() -> String:
    return ["COMMON", "RARE", "EPIC", "LEGENDARY"][clampi(rarity, 0, 3)]


func _material(color: Color, glow: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.35
    material.roughness = 0.28
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = 1.4
    return material


func _on_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player"):
        return
    var collected := false
    match pickup_type:
        PickupType.HEALTH:
            var inventory = body.get("inventory")
            if inventory != null:
                collected = bool(inventory.call("add_item", "med_kit", float(amount)))
        PickupType.ARMOR:
            var inventory = body.get("inventory")
            if inventory != null:
                collected = bool(inventory.call("add_item", "armor_plate", float(amount)))
        PickupType.AMMO:
            var weapons = body.get("weapon_system")
            if weapons != null:
                collected = bool(weapons.call("add_reserve_ammo", ammo_weapon_id, amount))
        PickupType.ATTACHMENT:
            var weapons = body.get("weapon_system")
            if weapons != null:
                collected = bool(weapons.call("pickup_attachment", attachment_id, amount))
        PickupType.WEAPON:
            var weapons = body.get("weapon_system")
            if weapons != null and weapon_slot_index >= 0:
                var swap_result: Dictionary = weapons.call("pickup_ground_weapon", weapon_id, weapon_slot_index, rarity, weapon_magazine, weapon_reserve)
                collected = bool(swap_result.get("accepted", false))
                if collected:
                    _spawn_displaced_weapon(swap_result)
    if collected:
        pickup_collected.emit(label_text)
        queue_free()



func _spawn_displaced_weapon(weapon_data: Dictionary) -> void:
    var world := get_parent()
    if world == null or not weapon_data.has("weapon_id"):
        return
    var dropped = get_script().new()
    dropped.name = "Dropped_" + str(weapon_data["weapon_id"]).to_upper()
    dropped.pickup_type = PickupType.WEAPON
    dropped.weapon_id = str(weapon_data["weapon_id"])
    dropped.weapon_slot_index = int(weapon_data.get("slot_index", 0))
    dropped.rarity = int(weapon_data.get("rarity", 0))
    dropped.weapon_magazine = int(weapon_data.get("magazine", 0))
    dropped.weapon_reserve = int(weapon_data.get("reserve", 0))
    dropped.label_text = {
        "carbine": "R-12 CARBINE",
        "shotgun": "BREACH-8 SHOTGUN",
        "smg": "V-9 COMPACT SMG",
        "dmr": "S-14 MARKSMAN"
    }.get(dropped.weapon_id, dropped.weapon_id)
    world.add_child(dropped)
    dropped.global_position = global_position + Vector3(0.9, 0.0, 0.0)
    if world.has_method("_on_pickup_collected"):
        dropped.pickup_collected.connect(Callable(world, "_on_pickup_collected"))
