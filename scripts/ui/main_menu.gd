extends Control
## Cinematic boot / launch sequence. Skippable on touch, keyboard or mouse.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const LOBBY_SCENE := "res://scenes/lobby/lobby.tscn"

var _launching := false
var _launch_title: Control
var _launch_subtitle: Control
var _launch_tagline: Control
var _launch_progress: ProgressBar
var _launch_hint: Control
var _launch_line: ColorRect
var _launch_sweep: ColorRect
var _launch_holo: Node3D


func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_launch_screen()
    _play_launch_sequence()


func _build_launch_screen() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.012, 0.018, 0.03)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var glow := ColorRect.new()
    glow.color = Color(0.48, 0.035, 0.055, 0.18)
    glow.position = Vector2(-260, 0)
    glow.size = Vector2(560, 720)
    glow.rotation = -0.16
    glow.name = "LaunchGlow"
    add_child(glow)

    var sweep := ColorRect.new()
    sweep.color = Color(0.82, 0.08, 0.12, 0.10)
    sweep.position = Vector2(-420, 0)
    sweep.size = Vector2(180, 720)
    sweep.rotation = -0.16
    sweep.name = "LaunchSweep"
    _launch_sweep = sweep
    add_child(sweep)

    var top_line := ColorRect.new()
    top_line.color = UIStyle.RED
    top_line.position = Vector2(0, 0)
    top_line.size = Vector2(0, 3)
    top_line.name = "LaunchLine"
    _launch_line = top_line
    add_child(top_line)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var stack := VBoxContainer.new()
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    stack.add_theme_constant_override("separation", 12)
    center.add_child(stack)

    var emblem := UIStyle.make_label("R  /  B", 25, Color(0.92, 0.16, 0.22))
    emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    stack.add_child(_build_launch_hologram())
    stack.add_child(emblem)

    var title := UIStyle.make_label("REBELS OF BIHAR", 44, Color(0.94, 0.96, 1.0))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.modulate.a = 0.0
    title.name = "LaunchTitle"
    _launch_title = title
    stack.add_child(title)

    var subtitle := UIStyle.make_label("BATTLE ROYAL", 21, Color(0.9, 0.16, 0.2))
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.modulate.a = 0.0
    subtitle.name = "LaunchSubtitle"
    _launch_subtitle = subtitle
    stack.add_child(subtitle)

    var tagline := UIStyle.make_label("THE ISLAND IS YOURS. WRITE YOUR LEGEND.", 12, Color(0.55, 0.62, 0.72))
    tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tagline.modulate.a = 0.0
    tagline.name = "LaunchTagline"
    _launch_tagline = tagline
    stack.add_child(tagline)

    var progress := ProgressBar.new()
    progress.custom_minimum_size = Vector2(260, 4)
    progress.show_percentage = false
    progress.modulate.a = 0.0
    progress.name = "LaunchProgress"
    _launch_progress = progress
    stack.add_child(progress)

    var hint := UIStyle.make_label("TAP / PRESS ANY KEY TO SKIP", 11, Color(0.42, 0.48, 0.58))
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.modulate.a = 0.0
    hint.name = "LaunchHint"
    _launch_hint = hint
    stack.add_child(hint)



func _build_launch_hologram() -> Control:
    var container := SubViewportContainer.new()
    container.name = "Launch3DHologram"
    container.custom_minimum_size = Vector2(220.0, 190.0)
    container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    container.stretch = true

    var viewport := SubViewport.new()
    viewport.size = Vector2i(512, 420)
    viewport.own_world_3d = true
    viewport.transparent_bg = true
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    container.add_child(viewport)

    var world := Node3D.new()
    world.name = "RebelCoreWorld"
    world.scale = Vector3.ZERO
    _launch_holo = world
    viewport.add_child(world)

    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 0.15, 6.8)
    camera.fov = 34.0
    camera.current = true
    world.add_child(camera)
    # Camera3D faces -Z by default; it already points at the origin from this position.

    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-28.0, -35.0, 0.0)
    key.light_energy = 1.8
    key.shadow_enabled = true
    world.add_child(key)
    var red_fill := OmniLight3D.new()
    red_fill.position = Vector3(-2.0, 0.4, 1.0)
    red_fill.light_color = Color(1.0, 0.08, 0.13)
    red_fill.light_energy = 2.2
    red_fill.omni_range = 7.0
    world.add_child(red_fill)
    var blue_rim := OmniLight3D.new()
    blue_rim.position = Vector3(2.0, 1.2, -1.5)
    blue_rim.light_color = Color(0.08, 0.48, 1.0)
    blue_rim.light_energy = 2.0
    blue_rim.omni_range = 7.0
    world.add_child(blue_rim)

    var core := MeshInstance3D.new()
    core.name = "RebelEnergyCore"
    var core_mesh := SphereMesh.new()
    core_mesh.radius = 0.82
    core_mesh.height = 1.64
    core_mesh.radial_segments = 48
    core_mesh.rings = 24
    core.mesh = core_mesh
    var core_material := StandardMaterial3D.new()
    core_material.albedo_color = Color(0.055, 0.075, 0.105)
    core_material.metallic = 0.88
    core_material.roughness = 0.2
    core_material.emission_enabled = true
    core_material.emission = Color(0.12, 0.025, 0.045)
    core_material.emission_energy_multiplier = 0.8
    core.material_override = core_material
    world.add_child(core)

    var ring_specs := [
        {"radius": 1.22, "thickness": 0.035, "color": Color(0.96, 0.08, 0.15), "tilt": Vector3(58.0, 0.0, 22.0), "duration": 7.0},
        {"radius": 1.48, "thickness": 0.018, "color": Color(0.08, 0.48, 0.98), "tilt": Vector3(18.0, 42.0, 74.0), "duration": 10.0},
        {"radius": 0.98, "thickness": 0.012, "color": Color(0.78, 0.86, 0.98), "tilt": Vector3(82.0, 18.0, 8.0), "duration": 13.0}
    ]
    for spec in ring_specs:
        var ring_mesh := TorusMesh.new()
        ring_mesh.inner_radius = float(spec["radius"])
        ring_mesh.outer_radius = float(spec["radius"]) + float(spec["thickness"])
        ring_mesh.ring_segments = 10
        ring_mesh.rings = 96
        var ring := MeshInstance3D.new()
        ring.mesh = ring_mesh
        ring.rotation_degrees = spec["tilt"]
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.albedo_color = spec["color"]
        material.emission_enabled = true
        material.emission = spec["color"]
        material.emission_energy_multiplier = 1.7
        ring.material_override = material
        world.add_child(ring)
        var spin := ring.create_tween()
        spin.set_loops()
        spin.tween_property(ring, "rotation:y", TAU, float(spec["duration"])).as_relative().set_trans(Tween.TRANS_LINEAR)

    var base := MeshInstance3D.new()
    var base_mesh := CylinderMesh.new()
    base_mesh.top_radius = 0.72
    base_mesh.bottom_radius = 0.86
    base_mesh.height = 0.16
    base.mesh = base_mesh
    base.position.y = -1.05
    var base_material := StandardMaterial3D.new()
    base_material.albedo_color = Color(0.045, 0.065, 0.09)
    base_material.metallic = 0.9
    base_material.roughness = 0.25
    base.material_override = base_material
    world.add_child(base)

    var core_spin := world.create_tween()
    core_spin.set_loops()
    core_spin.tween_property(core, "rotation:y", TAU, 8.0).as_relative().set_trans(Tween.TRANS_LINEAR)
    return container


func _play_launch_sequence() -> void:
    var sweep_tween := create_tween()
    sweep_tween.tween_property(_launch_sweep, "position:x", get_viewport_rect().size.x + 300.0, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    var tween := create_tween()
    tween.set_parallel(true)
    var viewport_width := get_viewport_rect().size.x
    tween.tween_property(_launch_line, "size:x", viewport_width, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(_launch_title, "modulate:a", 1.0, 0.75).set_delay(0.2)
    tween.tween_property(_launch_holo, "scale", Vector3.ONE, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(_launch_subtitle, "modulate:a", 1.0, 0.6).set_delay(0.65)
    tween.tween_property(_launch_tagline, "modulate:a", 1.0, 0.6).set_delay(0.95)
    tween.tween_property(_launch_progress, "modulate:a", 1.0, 0.25).set_delay(1.0)
    tween.tween_property(_launch_hint, "modulate:a", 1.0, 0.4).set_delay(1.1)
    tween.tween_property(_launch_title, "scale", Vector2(1.025, 1.025), 1.2).set_delay(0.7)
    tween.set_parallel(false)
    tween.tween_property(_launch_progress, "value", 100.0, 0.8)
    await tween.finished
    if not _launching:
        _open_lobby()

func _input(event: InputEvent) -> void:
    if _launching:
        return
    if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
        if event is InputEventKey and not event.pressed:
            return
        if event is InputEventMouseButton and not event.pressed:
            return
        if event is InputEventScreenTouch and not event.pressed:
            return
        _open_lobby()


func _open_lobby() -> void:
    if _launching:
        return
    _launching = true
    get_tree().change_scene_to_file(LOBBY_SCENE)
