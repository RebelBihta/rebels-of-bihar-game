extends Control
## Live tactical map for the offline battleground. Tap the minimap to expand it.
## World bounds match the current 200 x 200 metre Bihta training ground.

signal expanded_changed(expanded: bool)

var player: Node3D
var safe_zone: Node3D
var expanded := false
var satellite_mode := false
var satellite_texture: Texture2D
var satellite_zoom := 1
var satellite_center := Vector2.ZERO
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
    if ResourceLoader.exists("res://assets/maps/bihar/bihta_satellite.png"):
        satellite_texture = load("res://assets/maps/bihar/bihta_satellite.png") as Texture2D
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


func _handle_map_tap(point: Vector2) -> void:
    if expanded and point.x > size.x - 90.0 and point.y < 90.0:
        _toggle_expanded()
    elif expanded and point.x > size.x - 245.0 and point.x < size.x - 90.0 and point.y < 90.0:
        satellite_mode = not satellite_mode
        satellite_zoom = 1
        queue_redraw()
    elif expanded and satellite_mode and point.y > map_rect.end.y + 8.0 and point.y < map_rect.end.y + 64.0:
        if point.x > size.x - 120.0:
            satellite_zoom = mini(4, satellite_zoom * 2)
        elif point.x > size.x - 190.0:
            satellite_zoom = maxi(1, satellite_zoom / 2)
        queue_redraw()
    elif not expanded:
        satellite_mode = false
        _toggle_expanded()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_map_tap(event.position)
        accept_event()
    elif event is InputEventScreenTouch and event.pressed:
        _handle_map_tap(event.position)
        accept_event()


func _map_point(world_x: float, world_z: float) -> Vector2:
    var center := satellite_center if expanded and satellite_mode else Vector2.ZERO
    return Vector2(
        map_rect.position.x + (world_x - center.x + world_extent) / (world_extent * 2.0) * map_rect.size.x,
        map_rect.position.y + (world_z - center.y + world_extent) / (world_extent * 2.0) * map_rect.size.y
    )


func _draw() -> void:
    var outer := Rect2(Vector2.ZERO, size)
    draw_rect(outer, Color(0.015, 0.02, 0.025, 0.97), true)
    draw_rect(outer, Color(0.72, 0.78, 0.74, 0.9), false, 2.0)

    if expanded:
        if satellite_mode and satellite_texture != null:
            _draw_satellite_map()
        else:
            _draw_bihar_overview()
    else:
        _draw_bihta_minimap()


func _iso_point(world_x: float, world_z: float, elevation: float = 0.0) -> Vector2:
    # Isometric projection gives the compact HUD map a raised 3D battlefield look.
    var center := map_rect.get_center()
    var scale_x := map_rect.size.x / 250.0
    var scale_y := map_rect.size.y / 250.0
    return center + Vector2((world_x - world_z) * 0.707 * scale_x, (world_x + world_z) * 0.354 * scale_y - elevation * 0.9)


func _draw_iso_road(a: Vector2, b: Vector2, color: Color, width: float) -> void:
    draw_line(_iso_point(a.x, a.y), _iso_point(b.x, b.y), Color(0.015, 0.02, 0.02, 0.65), width + 2.0, true)
    draw_line(_iso_point(a.x, a.y, 0.8), _iso_point(b.x, b.y, 0.8), color, width, true)


func _draw_bihta_minimap() -> void:
    world_extent = 100.0
    map_rect = Rect2(Vector2(5, 5), size - Vector2(10, 10))
    draw_rect(map_rect, Color(0.035, 0.065, 0.055, 1.0), true)

    # Layered isometric terrain tiles create visible depth instead of a flat radar.
    var tile_colors := [
        Color(0.13, 0.25, 0.17), Color(0.16, 0.29, 0.19),
        Color(0.19, 0.31, 0.20), Color(0.12, 0.23, 0.16)
    ]
    for x in range(-4, 4):
        for z in range(-4, 4):
            var x0 := float(x) * 25.0
            var z0 := float(z) * 25.0
            var tile := PackedVector2Array([
                _iso_point(x0, z0), _iso_point(x0 + 25.0, z0),
                _iso_point(x0 + 25.0, z0 + 25.0), _iso_point(x0, z0 + 25.0)
            ])
            var shade: Color = tile_colors[posmod(x * 3 + z * 5, tile_colors.size())]
            draw_colored_polygon(tile, shade)
            draw_polyline(PackedVector2Array([tile[0], tile[1], tile[2], tile[3], tile[0]]), Color(0.42, 0.58, 0.39, 0.28), 0.7, true)

    # Raised corridor details: highway, railway and canal.
    _draw_iso_road(Vector2(-100, 0), Vector2(100, 0), Color(0.34, 0.36, 0.34), 5.0)
    _draw_iso_road(Vector2(-100, -26), Vector2(100, -26), Color(0.62, 0.56, 0.43), 2.0)
    _draw_iso_road(Vector2(-100, -80), Vector2(100, -80), Color(0.12, 0.48, 0.70), 5.0)

    # Landmark blocks are drawn as small extruded buildings for depth cues.
    var landmarks := [
        {"p": Vector2(-30, -38), "h": 7.0, "c": Color(0.72, 0.53, 0.32), "n": "BIHTA"},
        {"p": Vector2(-60, 68), "h": 4.0, "c": Color(0.48, 0.69, 0.42), "n": "AMHARA"},
        {"p": Vector2(-66, 35), "h": 5.0, "c": Color(0.77, 0.62, 0.34), "n": "IIT"},
        {"p": Vector2(48, -56), "h": 6.0, "c": Color(0.54, 0.65, 0.78), "n": "NIT"},
        {"p": Vector2(60, 36), "h": 4.0, "c": Color(0.77, 0.38, 0.39), "n": "NSIT"}
    ]
    for item in landmarks:
        var p: Vector2 = item["p"]
        var base := _iso_point(p.x, p.y)
        var top := _iso_point(p.x, p.y, float(item["h"]))
        var w := 5.0
        var d := 4.0
        var footprint := PackedVector2Array([
            _iso_point(p.x - w, p.y - d), _iso_point(p.x + w, p.y - d),
            _iso_point(p.x + w, p.y + d), _iso_point(p.x - w, p.y + d)
        ])
        var roof := PackedVector2Array([
            _iso_point(p.x - w, p.y - d, float(item["h"])),
            _iso_point(p.x + w, p.y - d, float(item["h"])),
            _iso_point(p.x + w, p.y + d, float(item["h"])),
            _iso_point(p.x - w, p.y + d, float(item["h"]))
        ])
        draw_colored_polygon(PackedVector2Array([footprint[0], footprint[1], roof[1], roof[0]]), Color(0.10, 0.13, 0.11))
        draw_colored_polygon(PackedVector2Array([footprint[1], footprint[2], roof[2], roof[1]]), Color(0.07, 0.10, 0.09))
        draw_colored_polygon(roof, item["c"])
        draw_string(ThemeDB.fallback_font, top + Vector2(5, -3), str(item["n"]), HORIZONTAL_ALIGNMENT_LEFT, 48, 7, Color(0.94, 0.97, 0.91))

    if is_instance_valid(safe_zone):
        var radius: float = float(safe_zone.get("current_radius"))
        var zone_points := PackedVector2Array()
        for i in range(65):
            var angle := TAU * float(i) / 64.0
            zone_points.append(_iso_point(cos(angle) * radius, sin(angle) * radius, 1.0))
        draw_polyline(zone_points, Color(0.20, 0.94, 0.55, 0.95), 1.7, true)

    if is_instance_valid(player):
        var p3: Vector3 = player.global_position
        var pos := _iso_point(p3.x, p3.z, p3.y)
        var heading := -player.global_rotation.y
        var forward := Vector2(sin(heading), -cos(heading))
        var side := Vector2(-forward.y, forward.x)
        var marker := PackedVector2Array([
            pos + forward * 8.0,
            pos - forward * 5.0 + side * 4.5,
            pos - forward * 5.0 - side * 4.5
        ])
        draw_colored_polygon(PackedVector2Array([marker[0] + Vector2(1, 2), marker[1] + Vector2(1, 2), marker[2] + Vector2(1, 2)]), Color(0, 0, 0, 0.8))
        draw_colored_polygon(marker, ACCENT)
        draw_polyline(PackedVector2Array([marker[0], marker[1], marker[2], marker[0]]), Color.WHITE, 1.0, true)
        draw_circle(pos, 2.0, Color.WHITE)

    draw_string(ThemeDB.fallback_font, Vector2(10, 19), "BIHTA  •  3D TACTICAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _overview_point(nx: float, ny: float) -> Vector2:
    return Vector2(map_rect.position.x + (nx + 1.0) * 0.5 * map_rect.size.x, map_rect.position.y + (ny + 1.0) * 0.5 * map_rect.size.y)


func _draw_satellite_map() -> void:
    draw_string(ThemeDB.fallback_font, Vector2(22, 32), "BIHTA / AMHARA  •  SATELLITE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, 55), "COPERNICUS SENTINEL-2  •  6 KM AREA  •  NORTH UP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.78, 0.88, 0.82))
    var map_side := minf(size.x - 36.0, size.y - 210.0)
    map_rect = Rect2(Vector2((size.x - map_side) * 0.5, 70), Vector2(map_side, map_side))
    # Centre the image crop on the live player and expose 1x / 2x / 4x zoom.
    satellite_center = Vector2.ZERO
    if is_instance_valid(player):
        satellite_center = Vector2(player.global_position.x, player.global_position.z)
    world_extent = 3000.0 / float(satellite_zoom)
    var source_size := Vector2(float(satellite_texture.get_width()), float(satellite_texture.get_height())) / float(satellite_zoom)
    var source_origin := Vector2(
        (satellite_center.x + 3000.0) / 6000.0 * satellite_texture.get_width() - source_size.x * 0.5,
        (satellite_center.y + 3000.0) / 6000.0 * satellite_texture.get_height() - source_size.y * 0.5
    )
    source_origin.x = clampf(source_origin.x, 0.0, float(satellite_texture.get_width()) - source_size.x)
    source_origin.y = clampf(source_origin.y, 0.0, float(satellite_texture.get_height()) - source_size.y)
    draw_texture_rect_region(satellite_texture, map_rect, Rect2(source_origin, source_size), Color.WHITE, false)
    draw_rect(map_rect, Color(0.92, 0.96, 0.92, 0.9), false, 2.0)
    # North arrow and a scale bar are tied to the current zoom level.
    draw_string(ThemeDB.fallback_font, map_rect.position + Vector2(12, 24), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
    draw_line(map_rect.position + Vector2(19, 32), map_rect.position + Vector2(19, 53), Color.WHITE, 2.0)
    draw_colored_polygon(PackedVector2Array([map_rect.position + Vector2(19, 27), map_rect.position + Vector2(13, 38), map_rect.position + Vector2(25, 38)]), Color.WHITE)
    var scale_width := map_rect.size.x * 1000.0 / (world_extent * 2.0)
    var scale_start := map_rect.position + Vector2(12, map_rect.size.y - 14)
    draw_line(scale_start, scale_start + Vector2(scale_width, 0), Color.WHITE, 3.0)
    draw_line(scale_start + Vector2(0, -5), scale_start + Vector2(0, 5), Color.WHITE, 2.0)
    draw_line(scale_start + Vector2(scale_width, -5), scale_start + Vector2(scale_width, 5), Color.WHITE, 2.0)
    draw_string(ThemeDB.fallback_font, scale_start + Vector2(0, -8), "1 KM", HORIZONTAL_ALIGNMENT_LEFT, 50, 10, Color.WHITE)

    # The imagery is the real Bihta-Amhara satellite crop. The gameplay pin is
    # deliberately marked as an approximate local start area, not a surveyed POI.
    var player_pos := _map_point(satellite_center.x, satellite_center.y)
    draw_circle(player_pos, 8.0, Color(0.04, 0.04, 0.04, 0.9))
    draw_circle(player_pos, 5.0, ACCENT)
    draw_string(ThemeDB.fallback_font, player_pos + Vector2(10, -8), "BIHTA START AREA", HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color.WHITE)
    if is_instance_valid(player):
        var live_pos := _map_point(player.global_position.x, player.global_position.z)
        draw_circle(live_pos, 4.0, Color.WHITE)
        draw_circle(live_pos, 2.5, ACCENT)
        var heading := -player.global_rotation.y
        var tip := live_pos + Vector2(sin(heading), -cos(heading)) * 9.0
        draw_line(live_pos, tip, Color.WHITE, 2.0)

    draw_string(ThemeDB.fallback_font, Vector2(22, size.y - 48), "SENTINEL-2  •  1x / 2x / 4x  •  PLAYER-CENTRED VIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.95, 0.92))
    draw_rect(Rect2(size.x - 190, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 175, map_rect.end.y + 41), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_rect(Rect2(size.x - 120, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 103, map_rect.end.y + 41), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 250, map_rect.end.y + 41), "%dx" % satellite_zoom, HORIZONTAL_ALIGNMENT_LEFT, 60, 12, Color.WHITE)
    draw_rect(Rect2(size.x - 236, 12, 158, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 222, 39), "BIHAR OVERVIEW", HORIZONTAL_ALIGNMENT_LEFT, 145, 14, Color.WHITE)
    draw_rect(Rect2(size.x - 62, 12, 46, 42), Color(0.55, 0.08, 0.12, 0.95), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 49, 41), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)


func _draw_bihar_overview() -> void:
    draw_string(ThemeDB.fallback_font, Vector2(22, 32), "BIHAR  /  BATTLEFIELD REGION MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, 55), "REAL PLACES  •  BIHTA START AREA  •  NORTH UP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.72, 0.82, 0.76))
    var map_side := minf(size.x - 36.0, size.y - 145.0)
    map_rect = Rect2(Vector2((size.x - map_side) * 0.5, 70), Vector2(map_side, map_side))
    draw_rect(map_rect, Color(0.075, 0.12, 0.105, 1.0), true)

    # Schematic Bihar region silhouette; positions are an overview, not a survey map.
    var state_shape := PackedVector2Array([
        _overview_point(-0.72, -0.90), _overview_point(-0.28, -0.98),
        _overview_point(0.28, -0.86), _overview_point(0.78, -0.65),
        _overview_point(0.88, -0.22), _overview_point(0.72, 0.18),
        _overview_point(0.56, 0.58), _overview_point(0.12, 0.83),
        _overview_point(-0.35, 0.92), _overview_point(-0.78, 0.68),
        _overview_point(-0.94, 0.20), _overview_point(-0.88, -0.40),
        _overview_point(-0.72, -0.90)
    ])
    draw_polyline(state_shape, Color(0.48, 0.67, 0.48, 0.95), 2.0, true)

    # Ganga river and broad road corridors are schematic orientation guides.
    var ganga := PackedVector2Array([
        _overview_point(-0.88, -0.04), _overview_point(-0.52, -0.12),
        _overview_point(-0.18, -0.02), _overview_point(0.18, -0.12),
        _overview_point(0.50, -0.02), _overview_point(0.86, -0.16)
    ])
    draw_polyline(ganga, Color(0.18, 0.55, 0.82, 0.95), 3.0, true)
    draw_line(_overview_point(-0.78, 0.14), _overview_point(0.72, 0.52), Color(0.72, 0.62, 0.38, 0.65), 1.5)

    _draw_bihar_place("VALMIKI NAGAR", -0.62, -0.76, Color(0.38, 0.82, 0.55))
    _draw_bihar_place("MADHUBANI", 0.48, -0.70, Color(0.78, 0.82, 0.48))
    _draw_bihar_place("VAISHALI", 0.06, -0.28, Color(0.92, 0.76, 0.38))
    _draw_bihar_place("PATNA", -0.24, -0.02, Color(1.0, 0.72, 0.30))
    _draw_bihar_place("GANDHI MAIDAN", -0.34, 0.04, Color(0.95, 0.86, 0.60))
    _draw_bihar_place("GANGA RIVERFRONT", -0.06, 0.07, Color(0.36, 0.72, 0.94))
    _draw_bihar_place("BIHTA", -0.55, 0.02, Color(1.0, 0.34, 0.32))
    _draw_bihar_place("IIT PATNA / AMHARA", -0.66, 0.12, Color(0.92, 0.62, 0.34))
    _draw_bihar_place("NIT PATNA - BIHTA", -0.70, 0.23, Color(0.72, 0.76, 0.94))
    _draw_bihar_place("NSIT - AMHARA", -0.53, 0.31, Color(0.90, 0.56, 0.78))
    _draw_bihar_place("NALANDA", 0.40, 0.12, Color(0.82, 0.72, 0.48))
    _draw_bihar_place("RAJGIR", 0.54, 0.30, Color(0.76, 0.72, 0.58))
    _draw_bihar_place("BODH GAYA", 0.50, 0.70, Color(0.70, 0.78, 0.60))
    _draw_bihar_place("SASARAM", -0.78, 0.48, Color(0.86, 0.68, 0.42))
    _draw_bihar_place("ROHTAS FORTRESS", -0.66, 0.59, Color(0.90, 0.54, 0.36))

    # The live player belongs to the current Bihta playable training area.
    if is_instance_valid(player):
        var p := _overview_point(-0.55, 0.02)
        draw_circle(p, 8.0, Color.WHITE)
        draw_circle(p, 5.0, ACCENT)
        draw_string(ThemeDB.fallback_font, p + Vector2(10, -9), "YOU: BIHTA", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

    draw_string(ThemeDB.fallback_font, Vector2(22, size.y - 48), "BLUE = GANGA RIVER   RED = YOUR BIHTA AREA   TAP X TO CLOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.86, 0.9, 0.86))
    draw_rect(Rect2(size.x - 236, 12, 158, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 222, 39), "SATELLITE VIEW", HORIZONTAL_ALIGNMENT_LEFT, 145, 14, Color.WHITE)
    draw_rect(Rect2(size.x - 62, 12, 46, 42), Color(0.55, 0.08, 0.12, 0.95), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 49, 41), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)


func _draw_bihar_place(label: String, nx: float, ny: float, color: Color) -> void:
    var p := _overview_point(nx, ny)
    draw_circle(p, 3.5, color)
    var label_offset := Vector2(7, -5)
    if label == "GANDHI MAIDAN":
        label_offset = Vector2(-88, -8)
    elif label == "GANGA RIVERFRONT":
        label_offset = Vector2(8, 14)
    draw_string(ThemeDB.fallback_font, p + label_offset, label, HORIZONTAL_ALIGNMENT_LEFT, 150, 9, Color(0.94, 0.96, 0.91))


func _draw_location(label: String, x: float, z: float, color: Color) -> void:
    var p := _map_point(x, z)
    draw_circle(p, 2.0, color)
    draw_string(ThemeDB.fallback_font, p + Vector2(3, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 80, 6, Color(0.92, 0.94, 0.88))
