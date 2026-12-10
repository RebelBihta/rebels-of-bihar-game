extends Area3D
## Collectible for the offline range: consumables are stored; ammo is added to reserve.

signal pickup_collected(label_text: String)

enum PickupType { HEALTH, ARMOR, AMMO, WEAPON, ATTACHMENT }

@export var pickup_type: int = PickupType.AMMO
@export var amount: int = 25
@export var label_text: String = "AMMO"
@export var ammo_weapon_id: String = "carbine"
@export var weapon_pickup_id: String = "assault_rifle"
@export var attachment_id: String = "red_dot"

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
    visual.material_override = _material(_pickup_color())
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
    title.text = label_text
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
        PickupType.WEAPON:
            return Color(0.82, 0.22, 0.16)
        PickupType.ATTACHMENT:
            return Color(0.82, 0.72, 0.24)
        _:
            return Color(1.0, 0.72, 0.16)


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
        PickupType.WEAPON:
            var weapons = body.get("weapon_system")
            if weapons != null:
                collected = bool(weapons.call("equip_weapon_in_selected_slot", weapon_pickup_id))
        PickupType.ATTACHMENT:
            var weapons = body.get("weapon_system")
            if weapons != null:
                collected = bool(weapons.call("add_attachment", attachment_id))
    if collected:
        pickup_collected.emit(label_text)
        queue_free()
