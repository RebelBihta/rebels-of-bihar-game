extends Node3D
## Local offline safe-zone controller. It never represents online match state.

signal status_changed(text: String)

const START_RADIUS := 90.0
const FINAL_RADIUS := 20.0
const STAGE_RADII: Array[float] = [90.0, 62.0, 38.0, 20.0]
const STAGE_CENTERS: Array[Vector3] = [
    Vector3(0.0, 0.0, 0.0),
    Vector3(8.0, 0.0, -6.0),
    Vector3(-4.0, 0.0, -2.0),
    Vector3(0.0, 0.0, 0.0)
]
const STAGE_WAIT_SECONDS: Array[float] = [15.0, 12.0, 10.0]
const STAGE_SHRINK_SECONDS: Array[float] = [45.0, 40.0, 35.0]
const DAMAGE_PER_SECOND := 5.0
const DAMAGE_TICK_SECONDS := 1.0

var player
var match_active: bool = false
var elapsed: float = 0.0
var phase_elapsed: float = 0.0
var stage_index: int = 0
var current_radius: float = START_RADIUS
var zone_center: Vector3 = Vector3.ZERO
var damage_clock: float = 0.0
var ring_mesh: TorusMesh
var ring_instance: MeshInstance3D
var ring_material: StandardMaterial3D
var label: Label3D
var last_status: String = ""
var last_mesh_radius: float = START_RADIUS
var last_mesh_center: Vector3 = Vector3.ZERO
var ring_ground_y: float = 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    _build_visual()


func setup(target_player: Node3D) -> void:
    player = target_player
    if is_instance_valid(player):
        ring_ground_y = player.global_position.y
    _update_status()


func set_match_active(active: bool) -> void:
    match_active = active
    if not active:
        damage_clock = 0.0


func _build_visual() -> void:
    ring_mesh = TorusMesh.new()
    # TorusMesh radii describe the hole and outer edge, not tube thickness.
    # Keep the safe-zone boundary as a thin band instead of a filled 90 m disc.
    ring_mesh.inner_radius = START_RADIUS - 0.35
    ring_mesh.outer_radius = START_RADIUS
    ring_mesh.rings = 8
    ring_mesh.ring_segments = 160

    ring_material = StandardMaterial3D.new()
    ring_material.albedo_color = Color(0.18, 0.92, 0.48, 0.72)
    ring_material.emission_enabled = true
    ring_material.emission = Color(0.08, 1.0, 0.36)
    ring_material.emission_energy_multiplier = 1.2
    ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    ring_instance = MeshInstance3D.new()
    ring_instance.name = "SafeZoneBoundary"
    ring_instance.mesh = ring_mesh
    ring_instance.material_override = ring_material
    # Godot TorusMesh is already aligned around the world Y axis (XZ ground
    # plane). Rotating it 90 degrees stood the boundary upright, making a huge
    # green fan/beam across the camera view instead of a ground ring.
    ring_instance.position = Vector3(zone_center.x, ring_ground_y + 0.18, zone_center.z)
    add_child(ring_instance)

    label = Label3D.new()
    label.name = "SafeZonePhaseLabel"
    label.text = "SAFE ZONE  ·  PHASE 1"
    label.position = Vector3(zone_center.x, 2.2, zone_center.z)
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size = 52
    label.pixel_size = 0.012
    label.outline_size = 10
    label.modulate = Color(1.0, 0.42, 0.5)
    add_child(label)


func _process(delta: float) -> void:
    if player == null or not match_active:
        return
    elapsed += delta
    _advance_zone(delta)
    if absf(current_radius - last_mesh_radius) >= 0.2:
        ring_mesh.inner_radius = maxf(0.1, current_radius - 0.35)
        ring_mesh.outer_radius = current_radius
        last_mesh_radius = current_radius
    if zone_center.distance_to(last_mesh_center) >= 0.1:
        ring_instance.position = Vector3(zone_center.x, ring_ground_y + 0.18, zone_center.z)
        label.position = Vector3(zone_center.x, ring_ground_y + 2.2, zone_center.z)
        last_mesh_center = zone_center

    var offset := Vector2(player.global_position.x - zone_center.x, player.global_position.z - zone_center.z)
    var outside := offset.length() > current_radius
    if outside:
        damage_clock += delta
        while damage_clock >= DAMAGE_TICK_SECONDS:
            if is_instance_valid(player) and player.has_method("apply_damage"):
                player.call("apply_damage", DAMAGE_PER_SECOND * DAMAGE_TICK_SECONDS)
            damage_clock -= DAMAGE_TICK_SECONDS
    else:
        damage_clock = 0.0
    _update_zone_visuals(outside)
    _update_status(outside)


func _update_zone_visuals(outside: bool) -> void:
    var snapshot := get_zone_snapshot()
    var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
    var base_color := Color(1.0, 0.16, 0.12) if outside else (Color(1.0, 0.48, 0.12) if bool(snapshot["closing"]) else Color(0.18, 0.92, 0.48))
    ring_material.albedo_color = Color(base_color.r, base_color.g, base_color.b, 0.62 + pulse * 0.28)
    ring_material.emission = base_color
    ring_material.emission_energy_multiplier = 1.0 + pulse * (2.2 if outside or bool(snapshot["closing"]) else 0.8)
    label.modulate = base_color.lightened(0.22)
    if bool(snapshot["final"]):
        label.text = "FINAL SAFE ZONE  ·  20M"
    elif bool(snapshot["closing"]):
        label.text = "ZONE %d CLOSING  ·  %02dS" % [int(snapshot["phase"]), int(ceil(float(snapshot["seconds_to_next"]))) ]
    else:
        label.text = "ZONE %d  ·  SHRINK IN %02dS" % [int(snapshot["phase"]), int(ceil(float(snapshot["seconds_to_next"]))) ]


func _advance_zone(delta: float) -> void:
    if stage_index >= STAGE_SHRINK_SECONDS.size():
        current_radius = FINAL_RADIUS
        zone_center = STAGE_CENTERS.back()
        return

    # Carry excess time across every phase. This prevents a long frame hitch or
    # resume-from-pause delta from silently discarding zone progression time.
    var remaining_delta := maxf(delta, 0.0)
    while remaining_delta > 0.0 and stage_index < STAGE_SHRINK_SECONDS.size():
        var wait_time: float = STAGE_WAIT_SECONDS[stage_index]
        var wait_remaining := maxf(0.0, wait_time - phase_elapsed)
        if remaining_delta <= wait_remaining:
            phase_elapsed += remaining_delta
            remaining_delta = 0.0
            break

        remaining_delta -= wait_remaining
        # Preserve any shrink progress already accumulated in earlier frames.
        # Only advance to the warning boundary when this frame crossed it.
        phase_elapsed = maxf(phase_elapsed, wait_time)
        var shrink_time: float = STAGE_SHRINK_SECONDS[stage_index]
        var shrink_elapsed := maxf(0.0, phase_elapsed - wait_time)
        var shrink_remaining := maxf(0.0, shrink_time - shrink_elapsed)
        if remaining_delta < shrink_remaining:
            phase_elapsed += remaining_delta
            remaining_delta = 0.0
            break

        remaining_delta -= shrink_remaining
        stage_index += 1
        phase_elapsed = 0.0
        if stage_index < STAGE_RADII.size():
            current_radius = STAGE_RADII[stage_index]
            zone_center = STAGE_CENTERS[stage_index]
        if is_instance_valid(label):
            label.text = "SAFE ZONE  ·  PHASE %d" % (stage_index + 1)

    if stage_index >= STAGE_SHRINK_SECONDS.size():
        current_radius = FINAL_RADIUS
        zone_center = STAGE_CENTERS.back()
        return

    var active_wait: float = STAGE_WAIT_SECONDS[stage_index]
    if phase_elapsed <= active_wait:
        current_radius = STAGE_RADII[stage_index]
        zone_center = STAGE_CENTERS[stage_index]
        return

    var active_shrink: float = STAGE_SHRINK_SECONDS[stage_index]
    var progress := clampf((phase_elapsed - active_wait) / active_shrink, 0.0, 1.0)
    current_radius = lerpf(STAGE_RADII[stage_index], STAGE_RADII[stage_index + 1], progress)
    zone_center = STAGE_CENTERS[stage_index].lerp(STAGE_CENTERS[stage_index + 1], progress)


func get_zone_snapshot() -> Dictionary:
    var waiting := stage_index < STAGE_SHRINK_SECONDS.size() and phase_elapsed <= STAGE_WAIT_SECONDS[stage_index]
    var closing := stage_index < STAGE_SHRINK_SECONDS.size() and not waiting
    var remaining := 0.0
    var progress := 1.0 if stage_index >= STAGE_SHRINK_SECONDS.size() else 0.0
    var phase_duration := 0.0
    if waiting:
        phase_duration = STAGE_WAIT_SECONDS[stage_index]
        remaining = phase_duration - phase_elapsed
    elif closing:
        phase_duration = STAGE_SHRINK_SECONDS[stage_index]
        remaining = phase_duration - (phase_elapsed - STAGE_WAIT_SECONDS[stage_index])
        progress = clampf((phase_elapsed - STAGE_WAIT_SECONDS[stage_index]) / phase_duration, 0.0, 1.0)
    return {
        "phase": mini(stage_index + 1, STAGE_RADII.size()),
        "radius": current_radius,
        "center": zone_center,
        "waiting": waiting,
        "closing": closing,
        "final": stage_index >= STAGE_SHRINK_SECONDS.size(),
        "progress": progress,
        "phase_duration": phase_duration,
        "seconds_to_next": maxf(0.0, remaining),
        "damage_per_second": DAMAGE_PER_SECOND
    }


func _update_status(outside: bool = false) -> void:
    var snapshot := get_zone_snapshot()
    var phase_number := int(snapshot["phase"])
    var text: String
    if outside:
        text = "OUTSIDE SAFE ZONE  ·  TAKING %d DAMAGE/S" % int(DAMAGE_PER_SECOND)
    elif bool(snapshot["final"]):
        text = "FINAL ZONE  ·  RADIUS %d M" % int(round(current_radius))
    elif bool(snapshot["waiting"]):
        text = "ZONE %d  ·  SHRINK IN %02d" % [phase_number, int(ceil(float(snapshot["seconds_to_next"])))]
    else:
        text = "ZONE %d CLOSING  ·  %d M" % [phase_number, int(round(current_radius))]
    if text != last_status:
        last_status = text
        status_changed.emit(text)
