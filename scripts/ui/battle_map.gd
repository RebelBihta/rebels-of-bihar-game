extends Control
## Live tactical map for the offline battleground. Tap the minimap to expand it.
## World bounds match the current 200 x 200 metre Bihta training ground.

signal expanded_changed(expanded: bool)

var player: Node3D
var safe_zone: Node3D
var expanded := false
var world_extent := 100.0
var map_rect := Rect2()

const BG := Color(0.055, 0.075, 0.07, 0.96)
const GRID := Color(0.45, 0.58, 0.48, 0.20)
const ROAD := Color(0.20, 0.22, 0.22, 1.0)
const ACCENT := Color(1.0, 0.20, 0.24, 1.0)


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    process_mode = Node.PROCESS_MODE_ALWAYS
    custom_minimum_size = Vector2(154, 154)
    _set_minimap_layout()
    queue_redraw()


func _process(_delta: float) -> void:
    if is_instance_valid(player):
        queue_redraw()


func _set_minimap_layout() -> void:
    set_anchors_preset(Control.PRESET_TOP_RIGHT)
    anchor_left = 1.0
    anchor_right = 1.0
    anchor_top = 0.0
    anchor_bottom = 0.0
    offset_left = -174.0
    offset_right = -16.0
    offset_top = 72.0
    offset_bottom = 230.0


func _toggle_expanded() -> void:
    expanded = not expanded
    if expanded:
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        offset_left = 0.0
        offset_top = 0.0
        offset_right = 0.0
        offset_bottom = 0.0
    else:
        _set_minimap_layout()
    expanded_changed.emit(expanded)
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        if expanded and event.position.x > size.x - 90.0 and event.position.y < 90.0:
            _toggle_expanded()
        elif not expanded:
            _toggle_expanded()
        accept_event()
    elif event is InputEventScreenTouch and event.pressed:
        if expanded and event.position.x > size.x - 110.0 and event.position.y < 110.0:
            _toggle_expanded()
        elif not expanded:
            _toggle_expanded()
        accept_event()


func _map_point(world_x: float, world_z: float) -> Vector2:
    return Vector2(
        map_rect.position.x + (world_x + world_extent) / (world_extent * 2.0) * map_rect.size.x,
        map_rect.position.y + (world_z + world_extent) / (world_extent * 2.0) * map_rect.size.y
    )


func _draw() -> void:
    var outer := Rect2(Vector2.ZERO, size)
    draw_rect(outer, Color(0.015, 0.02, 0.025, 0.94), true)
    draw_rect(outer, Color(0.72, 0.78, 0.74, 0.9), false, 2.0)

    if expanded:
        draw_string(ThemeDB.fallback_font, Vector2(22, 34), "REBELS OF BIHAR  /  TACTICAL MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
        draw_string(ThemeDB.fallback_font, Vector2(22, 58), "LIVE POSITION  •  SAFE ZONE  •  LANDMARKS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.72, 0.82, 0.76))
        var map_side := minf(size.x - 36.0, size.y - 170.0)
        map_rect = Rect2(Vector2((size.x - map_side) * 0.5, 78), Vector2(map_side, map_side))
    else:
        map_rect = Rect2(Vector2(5, 5), size - Vector2(10, 10))

    draw_rect(map_rect, BG, true)
    for i in range(1, 8):
        var p := float(i) / 8.0
        var x := map_rect.position.x + map_rect.size.x * p
        var y := map_rect.position.y + map_rect.size.y * p
        draw_line(Vector2(x, map_rect.position.y), Vector2(x, map_rect.end.y), GRID, 1.0)
        draw_line(Vector2(map_rect.position.x, y), Vector2(map_rect.end.x, y), GRID, 1.0)

    # Main road, railway and canal match the current world layout.
    draw_line(_map_point(-100, 0), _map_point(100, 0), ROAD, 5.0 if expanded else 2.0)
    draw_line(_map_point(-100, -26), _map_point(100, -26), Color(0.64, 0.60, 0.48), 2.0 if expanded else 1.0)
    draw_line(_map_point(-100, -80), _map_point(100, -80), Color(0.18, 0.52, 0.76), 4.0 if expanded else 2.0)

    _draw_location("BIHTA STATION", -30, -38, Color(0.95, 0.78, 0.40))
    _draw_location("BIHTA MARKET", -60, 68, Color(0.96, 0.68, 0.32))
    _draw_location("VILLAGE", -66, 35, Color(0.64, 0.82, 0.52))
    _draw_location("INDUSTRIAL YARD", 48, -56, Color(0.68, 0.76, 0.88))
    _draw_location("TECH BASE", 60, 36, Color(0.96, 0.36, 0.40))
    _draw_location("CANAL BRIDGE", 24, -80, Color(0.36, 0.72, 0.94))

    if is_instance_valid(safe_zone):
        var radius: float = float(safe_zone.get("current_radius"))
        var center := _map_point(0.0, 0.0)
        var rx := radius / (world_extent * 2.0) * map_rect.size.x
        var ry := radius / (world_extent * 2.0) * map_rect.size.y
        draw_arc(center, (rx + ry) * 0.5, 0.0, TAU, 96, Color(0.2, 0.86, 0.48, 0.95), 2.0 if expanded else 1.5, true)

    if is_instance_valid(player):
        var pos := _map_point(player.global_position.x, player.global_position.z)
        draw_circle(pos, 7.0 if expanded else 4.0, Color.WHITE)
        draw_circle(pos, 4.0 if expanded else 2.5, ACCENT)
        var heading := -player.global_rotation.y
        var tip := pos + Vector2(sin(heading), -cos(heading)) * (15.0 if expanded else 8.0)
        draw_line(pos, tip, Color.WHITE, 2.0)

    if expanded:
        draw_string(ThemeDB.fallback_font, Vector2(22, size.y - 42), "RED = YOU     GREEN RING = SAFE ZONE     TAP X TO CLOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.86, 0.9, 0.86))
        draw_rect(Rect2(size.x - 62, 14, 46, 42), Color(0.55, 0.08, 0.12, 0.95), true)
        draw_string(ThemeDB.fallback_font, Vector2(size.x - 49, 43), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
    else:
        draw_string(ThemeDB.fallback_font, Vector2(10, 19), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)


func _draw_location(label: String, x: float, z: float, color: Color) -> void:
    var p := _map_point(x, z)
    draw_circle(p, 3.5 if expanded else 2.0, color)
    if expanded:
        draw_string(ThemeDB.fallback_font, p + Vector2(7, -5), label, HORIZONTAL_ALIGNMENT_LEFT, 150, 11, Color(0.92, 0.94, 0.88))
