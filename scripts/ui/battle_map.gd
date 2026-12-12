extends Control
## Live tactical map for the offline battleground. Tap the minimap to expand it.
## World bounds match the current 200 x 200 metre Bihta training ground.

signal expanded_changed(expanded: bool)

var player: Node3D
var safe_zone: Node3D
var expanded := false
var satellite_mode := false
var satellite_texture: Texture2D
var relief_texture: Texture2D
var satellite_zoom := 1
var satellite_center := Vector2.ZERO
var satellite_pan := Vector2.ZERO
var minimap_3d_viewport: SubViewport
var minimap_3d_camera: Camera3D
var minimap_refresh_accum := 0.0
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
    _build_relief_texture()
    _set_minimap_layout()
    _setup_3d_minimap()
    queue_redraw()


func _process(delta: float) -> void:
    if is_instance_valid(player):
        if minimap_3d_camera != null:
            minimap_3d_camera.global_position = player.global_position + Vector3(0.0, 62.0, 42.0)
            minimap_3d_camera.look_at(player.global_position, Vector3.UP)
        minimap_refresh_accum += delta
        if minimap_3d_viewport != null and minimap_refresh_accum >= 0.12:
            minimap_refresh_accum = 0.0
            minimap_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
        queue_redraw()


func _setup_3d_minimap() -> void:
    var main_viewport := get_viewport()
    if main_viewport == null or main_viewport.world_3d == null:
        return
    minimap_3d_viewport = SubViewport.new()
    minimap_3d_viewport.name = "Terrain3DMinimapViewport"
    minimap_3d_viewport.size = Vector2i(160, 160)
    minimap_3d_viewport.transparent_bg = true
    minimap_3d_viewport.disable_3d = false
    minimap_3d_viewport.world_3d = main_viewport.world_3d
    minimap_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(minimap_3d_viewport)

    minimap_3d_camera = Camera3D.new()
    minimap_3d_camera.name = "Terrain3DMinimapCamera"
    minimap_3d_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    minimap_3d_camera.fov = 58.0
    minimap_3d_camera.near = 0.2
    minimap_3d_camera.far = 260.0
    minimap_3d_camera.cull_mask = 1
    minimap_3d_viewport.add_child(minimap_3d_camera)
    minimap_3d_camera.make_current()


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
        satellite_pan = Vector2.ZERO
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
    elif event is InputEventScreenDrag:
        _pan_satellite_map(event.relative, event.position)
        accept_event()
    elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        _pan_satellite_map(event.relative, event.position)
        accept_event()


func _pan_satellite_map(screen_delta: Vector2, pointer: Vector2) -> void:
    if not expanded or not satellite_mode or not map_rect.has_point(pointer):
        return
    if map_rect.size.x <= 1.0:
        return
    var metres_per_pixel := (world_extent * 2.0) / map_rect.size.x
    satellite_pan -= screen_delta * metres_per_pixel
    satellite_pan.x = clampf(satellite_pan.x, -2800.0, 2800.0)
    satellite_pan.y = clampf(satellite_pan.y, -2800.0, 2800.0)
    queue_redraw()


func _map_point(world_x: float, world_z: float) -> Vector2:
    var center := satellite_center if expanded and satellite_mode else Vector2.ZERO
    var u := clampf((world_x - center.x + world_extent) / (world_extent * 2.0), 0.0, 1.0)
    var v := clampf((world_z - center.y + world_extent) / (world_extent * 2.0), 0.0, 1.0)
    if not expanded:
        # Oblique terrain-card projection: the far edge is narrower, giving the
        # DEM relief minimap a readable 2.5D battlefield-map perspective.
        var top_inset := map_rect.size.x * 0.17
        var bottom_inset := map_rect.size.x * 0.035
        var left := lerpf(map_rect.position.x + top_inset, map_rect.position.x + bottom_inset, v)
        var right := lerpf(map_rect.end.x - top_inset, map_rect.end.x - bottom_inset, v)
        return Vector2(lerpf(left, right, u), map_rect.position.y + v * map_rect.size.y)
    return Vector2(map_rect.position.x + u * map_rect.size.x, map_rect.position.y + v * map_rect.size.y)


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



## Creates a lightweight hill-shaded local DEM tile for the compact tactical map.
## The 3D world remains the authoritative terrain; this is a mobile-friendly relief view.
func _build_relief_texture() -> void:
    var dem_path := "res://assets/maps/bihar/bihta_dem.png"
    var metadata_path := "res://assets/maps/bihar/bihta_dem_metadata.json"
    if not ResourceLoader.exists(dem_path):
        return
    var dem_texture := load(dem_path) as Texture2D
    if dem_texture == null:
        return
    var dem := dem_texture.get_image()
    if dem == null or dem.is_empty():
        return
    var world_size := 6000.0
    var vertical_scale := 8.925
    if FileAccess.file_exists(metadata_path):
        var metadata = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
        if metadata is Dictionary:
            world_size = float(metadata.get("world_size_m", world_size))
            var dem_info = metadata.get("dem", {})
            if dem_info is Dictionary:
                vertical_scale = float(dem_info.get("vertical_scale_m", vertical_scale))
    var output := Image.create(128, 128, false, Image.FORMAT_RGBA8)
    var half := world_size * 0.5
    var light_dir := Vector3(-0.45, 0.82, 0.35).normalized()
    var max_x := dem.get_width() - 1
    var max_y := dem.get_height() - 1
    for y in range(128):
        var world_z := (float(y) / 127.0 - 0.5) * 200.0
        var v := clampf((world_z + half) / world_size, 0.0, 1.0)
        var py := int(round(v * float(max_y)))
        for x in range(128):
            var world_x := (float(x) / 127.0 - 0.5) * 200.0
            var u := clampf((world_x + half) / world_size, 0.0, 1.0)
            var px := int(round(u * float(max_x)))
            var elevation := dem.get_pixel(px, py).r
            var left := dem.get_pixel(maxi(0, px - 1), py).r
            var right := dem.get_pixel(mini(max_x, px + 1), py).r
            var up := dem.get_pixel(px, maxi(0, py - 1)).r
            var down := dem.get_pixel(px, mini(max_y, py + 1)).r
            var metres_per_sample := world_size / float(maxi(1, max_x))
            var slope_x := (right - left) * vertical_scale / maxf(0.01, metres_per_sample * 2.0)
            var slope_z := (down - up) * vertical_scale / maxf(0.01, metres_per_sample * 2.0)
            var normal := Vector3(-slope_x, 1.0, -slope_z).normalized()
            var shade := clampf(0.78 + normal.dot(light_dir) * 0.42, 0.58, 1.12)
            var terrain_color := Color(0.19, 0.31, 0.19).lerp(Color(0.49, 0.43, 0.29), elevation)
            output.set_pixel(x, y, Color(terrain_color.r * shade, terrain_color.g * shade, terrain_color.b * shade, 1.0))
    relief_texture = ImageTexture.create_from_image(output)


func _draw_bihta_minimap() -> void:
    world_extent = 100.0
    map_rect = Rect2(Vector2(5, 5), size - Vector2(10, 10))
    draw_rect(map_rect, BG, true)
    if relief_texture != null:
        # Draw the DEM hillshade as an oblique terrain card instead of a flat
        # square. This is a lightweight 2.5D presentation for mobile HUDs.
        var far_left := map_rect.position + Vector2(map_rect.size.x * 0.17, 0.0)
        var far_right := map_rect.position + Vector2(map_rect.size.x * 0.83, 0.0)
        var near_left := map_rect.position + Vector2(map_rect.size.x * 0.035, map_rect.size.y)
        var near_right := map_rect.position + Vector2(map_rect.size.x * 0.965, map_rect.size.y)
        var terrain_quad := PackedVector2Array([far_left, far_right, near_right, near_left])
        var terrain_uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
        var minimap_texture: Texture2D = minimap_3d_viewport.get_texture() if minimap_3d_viewport != null else relief_texture
        draw_polygon(terrain_quad, PackedColorArray([Color(1, 1, 1, 0.97)]), terrain_uv, minimap_texture)
        draw_polyline(PackedVector2Array([far_left, far_right, near_right, near_left, far_left]), Color(0.72, 0.84, 0.72, 0.9), 1.4, true)
    for i in range(1, 8):
        var p := float(i) / 8.0
        var x := map_rect.position.x + map_rect.size.x * p
        var y := map_rect.position.y + map_rect.size.y * p
        draw_line(Vector2(x, map_rect.position.y), Vector2(x, map_rect.end.y), GRID, 1.0)
        draw_line(Vector2(map_rect.position.x, y), Vector2(map_rect.end.x, y), GRID, 1.0)

    draw_line(_map_point(-100, 0), _map_point(100, 0), ROAD, 2.0)
    draw_line(_map_point(-100, -26), _map_point(100, -26), Color(0.64, 0.60, 0.48), 1.0)
    draw_line(_map_point(-100, -80), _map_point(100, -80), Color(0.18, 0.52, 0.76), 2.0)
    _draw_location("BIHTA", -30, -38, Color(0.95, 0.78, 0.40))
    _draw_location("AMHARA", -60, 68, Color(0.64, 0.82, 0.52))
    _draw_location("IIT PATNA", -66, 35, Color(0.96, 0.68, 0.32))
    _draw_location("NIT BIHTA", 48, -56, Color(0.68, 0.76, 0.88))
    _draw_location("NSIT", 60, 36, Color(0.96, 0.36, 0.40))
    _draw_location("CANAL BRIDGE", 24, -80, Color(0.36, 0.72, 0.94))

    if is_instance_valid(safe_zone):
        var radius: float = float(safe_zone.get("current_radius"))
        var center := _map_point(0.0, 0.0)
        var rx := radius / (world_extent * 2.0) * map_rect.size.x
        var ry := radius / (world_extent * 2.0) * map_rect.size.y
        draw_arc(center, (rx + ry) * 0.5, 0.0, TAU, 96, Color(0.2, 0.86, 0.48, 0.95), 1.5, true)

    if is_instance_valid(player):
        var pos := _map_point(player.global_position.x, player.global_position.z)
        draw_circle(pos, 4.0, Color.WHITE)
        draw_circle(pos, 2.5, ACCENT)
        var heading := -player.global_rotation.y
        var tip := pos + Vector2(sin(heading), -cos(heading)) * 8.0
        draw_line(pos, tip, Color.WHITE, 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(10, 19), "BIHTA", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)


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
    satellite_center += satellite_pan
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
