extends Control
## Brief directional pings for audible enemy footsteps; no permanent enemy wallhack.

var player: Node3D
var cues: Array[Dictionary] = []
const CUE_LIFETIME := 1.15
const EDGE_MARGIN := 74.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(player_node: Node3D) -> void:
    player = player_node
    for enemy in get_tree().get_nodes_in_group("enemy_bot"):
        if enemy.has_signal("footsteps_emitted"):
            enemy.footsteps_emitted.connect(_on_enemy_footstep)

func _on_enemy_footstep(world_position: Vector3) -> void:
    cues.append({"position": world_position, "age": 0.0})
    while cues.size() > 4:
        cues.pop_front()
    queue_redraw()

func _process(delta: float) -> void:
    for i in range(cues.size() - 1, -1, -1):
        cues[i]["age"] = float(cues[i]["age"]) + delta
        if float(cues[i]["age"]) >= CUE_LIFETIME:
            cues.remove_at(i)
    if not cues.is_empty():
        queue_redraw()

func _draw() -> void:
    if not is_instance_valid(player):
        return
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    var center := size * 0.5
    for cue in cues:
        var age := float(cue["age"])
        var world_position: Vector3 = cue["position"]
        var offset := world_position - player.global_position
        var distance := Vector2(offset.x, offset.z).length()
        if distance > 28.0:
            continue
        var direction := offset.normalized()
        var camera_forward := -camera.global_transform.basis.z
        var camera_right := camera.global_transform.basis.x
        var screen_direction := Vector2(direction.dot(camera_right), -direction.dot(camera_forward))
        if screen_direction.length_squared() < 0.001:
            continue
        screen_direction = screen_direction.normalized()
        var edge_radius := minf(size.x, size.y) * 0.5 - EDGE_MARGIN
        var marker := center + screen_direction * edge_radius
        var alpha := clampf(1.0 - age / CUE_LIFETIME, 0.0, 1.0) * clampf((28.0 - distance) / 8.0, 0.2, 1.0)
        var color := Color(1.0, 0.72, 0.25, alpha)
        var tip := marker + screen_direction * 13.0
        var side := Vector2(-screen_direction.y, screen_direction.x) * 8.0
        draw_colored_polygon(PackedVector2Array([tip, marker - screen_direction * 9.0 + side, marker - screen_direction * 9.0 - side]), color)
        draw_string(ThemeDB.fallback_font, marker + Vector2(-37.0, 27.0), "FOOTSTEPS", HORIZONTAL_ALIGNMENT_CENTER, 74.0, 10, color)
