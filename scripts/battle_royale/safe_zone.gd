extends Node3D
## Local offline safe-zone controller. It never represents online match state.

signal status_changed(text: String)

const CENTER := Vector3.ZERO
const START_RADIUS := 90.0
const FINAL_RADIUS := 20.0
const WAIT_SECONDS := 15.0
const SHRINK_SECONDS := 180.0
const DAMAGE_PER_SECOND := 5.0

var player
var elapsed: float = 0.0
var current_radius: float = START_RADIUS
var damage_clock: float = 0.0
var ring_mesh: TorusMesh
var ring_instance: MeshInstance3D
var label: Label3D
var last_status: String = ""
var last_mesh_radius: float = START_RADIUS


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    _build_visual()


func setup(target_player: Node3D) -> void:
    player = target_player
    _update_status()


func _build_visual() -> void:
    ring_mesh = TorusMesh.new()
    ring_mesh.inner_radius = 0.16
    ring_mesh.outer_radius = START_RADIUS
    ring_mesh.rings = 8
    ring_mesh.ring_segments = 160

    var material := StandardMaterial3D.new()
    material.albedo_color = Color(1.0, 0.12, 0.2, 0.72)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.04, 0.12)
    material.emission_energy_multiplier = 1.2
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    ring_instance = MeshInstance3D.new()
    ring_instance.name = "SafeZoneBoundary"
    ring_instance.mesh = ring_mesh
    ring_instance.material_override = material
    ring_instance.position = Vector3(CENTER.x, 0.18, CENTER.z)
    add_child(ring_instance)

    label = Label3D.new()
    label.text = "SAFE ZONE"
    label.position = Vector3(CENTER.x, 2.2, CENTER.z)
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size = 52
    label.pixel_size = 0.012
    label.outline_size = 10
    label.modulate = Color(1.0, 0.42, 0.5)
    add_child(label)


func _process(delta: float) -> void:
    if player == null:
        return
    elapsed += delta
    var shrink_progress := clampf((elapsed - WAIT_SECONDS) / SHRINK_SECONDS, 0.0, 1.0)
    current_radius = lerpf(START_RADIUS, FINAL_RADIUS, shrink_progress)
    if absf(current_radius - last_mesh_radius) >= 0.25:
        ring_mesh.outer_radius = current_radius
        last_mesh_radius = current_radius

    var offset := Vector2(player.global_position.x - CENTER.x, player.global_position.z - CENTER.z)
    var outside := offset.length() > current_radius
    if outside:
        damage_clock += delta
        if damage_clock >= 1.0:
            player.call("apply_damage", DAMAGE_PER_SECOND * damage_clock)
            damage_clock = 0.0
    else:
        damage_clock = 0.0
    _update_status(outside, shrink_progress)


func _update_status(outside: bool = false, shrink_progress: float = 0.0) -> void:
    var text: String
    if outside:
        text = "OUTSIDE SAFE ZONE  ·  TAKING DAMAGE"
    elif shrink_progress >= 1.0:
        text = "FINAL ZONE  ·  HOLD POSITION"
    elif elapsed < WAIT_SECONDS:
        text = "SAFE ZONE  ·  SHRINK STARTS IN %02d" % int(ceil(WAIT_SECONDS - elapsed))
    else:
        text = "SAFE ZONE  ·  RADIUS %d M" % int(round(current_radius))
    if text != last_status:
        last_status = text
        status_changed.emit(text)
