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

    # Low-profile ground beacon makes drops easy to spot without a large
    # cartoon marker; the ring stays flat while the crate/core rotates.
    var ground_ring := MeshInstance3D.new()
    ground_ring.name = "LootGroundBeacon"
    var ring_mesh := TorusMesh.new()
    ring_mesh.inner_radius = 0.48
    ring_mesh.outer_radius = 0.56
    ring_mesh.rings = 24
    ring_mesh.ring_segments = 8
    ground_ring.mesh = ring_mesh
    ground_ring.rotation.x = PI * 0.5
    ground_ring.position.y = 0.045
    ground_ring.material_override = _material(_pickup_color())
    add_child(ground_ring)

    var beacon_light := OmniLight3D.new()
    beacon_light.name = "LootBeaconLight"
    beacon_light.light_color = _pickup_color()
    beacon_light.light_energy = 0.42
    beacon_light.omni_range = 3.2
    beacon_light.position.y = 0.62
    add_child(beacon_light)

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
        var pulse := sin(Time.get_ticks_msec() * 0.003)
        visual.position.y = 0.45 + pulse * 0.08
        visual.scale = Vector3.ONE * (1.0 + (pulse + 1.0) * 0.025)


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
                    var world: Node = get_tree().current_scene
                    if world == null:
                        world = body.get_parent()
                    if world != null and world.has_method("spawn_ground_weapon"):
                        world.call_deferred("spawn_ground_weapon", swap_result, global_position + Vector3(0.9, 0.0, 0.0))
                    else:
                        push_warning("Weapon replaced but dropped weapon could not be spawned: " + str(swap_result.get("weapon_id", "")))
    if collected:
        pickup_collected.emit(label_text)
        queue_free()
