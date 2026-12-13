extends Control
## Live 3D tactical map. Expanded mode renders the actual active World3D.
signal expanded_changed(expanded: bool)

var player: Node3D
var safe_zone: Node3D
var expanded := false
var satellite_mode := false
var satellite_texture: Texture2D
var relief_texture: Texture2D
var satellite_world_size_m := 6000.0
var satellite_region_name := "BIHTA / AMHARA"
var satellite_zoom := 1
var satellite_center := Vector2.ZERO
var satellite_pan := Vector2.ZERO
var minimap_3d_viewport: SubViewport
var minimap_3d_camera: Camera3D
var fullscreen_3d_viewport: SubViewport
var fullscreen_3d_camera: Camera3D
var minimap_refresh_accum := 0.0
var world_extent := 100.0
var map_rect := Rect2()
var map_camera_center := Vector3.ZERO
var map_zoom := 1.0
var map_dragging := false

const BG := Color(0.055, 0.075, 0.07, 0.96)
const GRID := Color(0.45, 0.58, 0.48, 0.20)
const ROAD := Color(0.20, 0.22, 0.22, 1.0)
const ACCENT := Color(1.0, 0.20, 0.24, 1.0)

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    process_mode = Node.PROCESS_MODE_ALWAYS
    custom_minimum_size = Vector2(154, 154)
    _load_region_map_assets()
    _build_relief_texture()
    _set_minimap_layout()
    _setup_3d_viewports()
    queue_redraw()

func _process(delta: float) -> void:
    if is_instance_valid(player):
        if minimap_3d_camera != null:
            minimap_3d_camera.global_position = player.global_position + Vector3(0.0, 62.0, 42.0)
            minimap_3d_camera.look_at(player.global_position, Vector3.UP)
        if expanded and not satellite_mode and fullscreen_3d_camera != null:
            var target := map_camera_center
            var distance := maxf(2400.0, satellite_world_size_m * 1.12 / map_zoom)
            fullscreen_3d_camera.global_position = target + Vector3(0.0, distance, distance * 0.68)
            fullscreen_3d_camera.look_at(target, Vector3.UP)
        minimap_refresh_accum += delta
        if minimap_refresh_accum >= 0.12:
            minimap_refresh_accum = 0.0
            if minimap_3d_viewport != null:
                minimap_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
            if fullscreen_3d_viewport != null and expanded and not satellite_mode:
                # Keep the fullscreen map's render target proportional to the
                # device aspect ratio, but cap its longest edge for mobile GPUs.
                var longest_edge := maxf(1.0, maxf(size.x, size.y))
                var render_scale := minf(1.0, 1024.0 / longest_edge)
                var target_size := Vector2i(
                    maxi(384, int(round(size.x * render_scale))),
                    maxi(384, int(round(size.y * render_scale)))
                )
                if fullscreen_3d_viewport.size != target_size:
                    fullscreen_3d_viewport.size = target_size
                fullscreen_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
            # The live map overlay only needs to redraw at the same cadence as
            # its 3D texture; avoid a full Control redraw on every rendered frame.
            queue_redraw()

func _setup_3d_viewports() -> void:
    var main_viewport := get_viewport()
    if main_viewport == null or main_viewport.world_3d == null:
        return
    minimap_3d_viewport = SubViewport.new()
    minimap_3d_viewport.name = "Terrain3DMinimapViewport"
    minimap_3d_viewport.size = Vector2i(192, 192)
    minimap_3d_viewport.transparent_bg = true
    minimap_3d_viewport.world_3d = main_viewport.world_3d
    minimap_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(minimap_3d_viewport)
    minimap_3d_camera = Camera3D.new()
    minimap_3d_camera.name = "Terrain3DMinimapCamera"
    minimap_3d_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    minimap_3d_camera.fov = 58.0
    minimap_3d_camera.near = 0.2
    minimap_3d_camera.far = 12000.0
    minimap_3d_camera.cull_mask = 0xFFFFFFFF
    minimap_3d_viewport.add_child(minimap_3d_camera)
    minimap_3d_camera.make_current()

    fullscreen_3d_viewport = SubViewport.new()
    fullscreen_3d_viewport.name = "FullscreenBattlefield3DMap"
    fullscreen_3d_viewport.size = Vector2i(1024, 1024)
    fullscreen_3d_viewport.transparent_bg = false
    fullscreen_3d_viewport.world_3d = main_viewport.world_3d
    fullscreen_3d_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(fullscreen_3d_viewport)
    fullscreen_3d_camera = Camera3D.new()
    fullscreen_3d_camera.name = "FullscreenBattlefieldMapCamera"
    fullscreen_3d_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    fullscreen_3d_camera.fov = 55.0
    fullscreen_3d_camera.near = 0.5
    fullscreen_3d_camera.far = 12000.0
    fullscreen_3d_camera.cull_mask = 0xFFFFFFFF
    fullscreen_3d_viewport.add_child(fullscreen_3d_camera)
    fullscreen_3d_camera.make_current()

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
        # Start with the complete regional terrain footprint; live player position
        # remains visible as a HUD marker while users can pan/zoom into combat.
        map_camera_center = Vector3.ZERO
        map_zoom = 1.0
        if fullscreen_3d_viewport != null:
            fullscreen_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
    else:
        _set_minimap_layout()
    expanded_changed.emit(expanded)
    queue_redraw()

func _handle_map_tap(point: Vector2) -> void:
    if expanded and point.x > size.x - 82.0 and point.y < 82.0:
        _toggle_expanded()
    elif expanded and point.x > size.x - 260.0 and point.x < size.x - 90.0 and point.y < 82.0:
        satellite_mode = not satellite_mode
        if fullscreen_3d_viewport != null:
            fullscreen_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if not satellite_mode else SubViewport.UPDATE_DISABLED
        queue_redraw()
    elif expanded and point.y > size.y - 94.0:
        if point.x > size.x - 112.0:
            map_zoom = maxf(0.55, map_zoom * 0.75)
        elif point.x > size.x - 190.0:
            map_zoom = minf(2.5, map_zoom * 1.25)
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
        _pan_map(event.relative, event.position)
        accept_event()
    elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        _pan_map(event.relative, event.position)
        accept_event()

func _pan_map(delta: Vector2, pointer: Vector2) -> void:
    if not expanded:
        return
    if satellite_mode:
        if not map_rect.has_point(pointer):
            return
        var metres_per_pixel := (world_extent * 2.0) / maxf(1.0, map_rect.size.x)
        satellite_pan -= delta * metres_per_pixel
        satellite_pan.x = clampf(satellite_pan.x, -2800.0, 2800.0)
        satellite_pan.y = clampf(satellite_pan.y, -2800.0, 2800.0)
    else:
        var scale := 4.0 / map_zoom
        map_camera_center += Vector3(-delta.x * scale, 0.0, -delta.y * scale)
        var pan_limit := satellite_world_size_m * 0.48
        map_camera_center.x = clampf(map_camera_center.x, -pan_limit, pan_limit)
        map_camera_center.z = clampf(map_camera_center.z, -pan_limit, pan_limit)
        if fullscreen_3d_viewport != null:
            fullscreen_3d_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
    queue_redraw()

func _map_point(world_x: float, world_z: float) -> Vector2:
    var center := satellite_center if expanded and satellite_mode else Vector2.ZERO
    if not expanded and is_instance_valid(player):
        center = Vector2(player.global_position.x, player.global_position.z)
    var u := clampf((world_x - center.x + world_extent) / (world_extent * 2.0), 0.0, 1.0)
    var v := clampf((world_z - center.y + world_extent) / (world_extent * 2.0), 0.0, 1.0)
    if not expanded:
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
            _draw_fullscreen_3d_map()
    else:
        _draw_bihta_minimap()

func _load_region_map_assets() -> void:
    var registry_path := "res://assets/maps/bihar/regions.json"
    if not FileAccess.file_exists(registry_path):
        return
    var registry = JSON.parse_string(FileAccess.get_file_as_string(registry_path))
    if not registry is Dictionary:
        return
    var selected: Dictionary = {}
    for entry in registry.get("regions", []):
        if entry is Dictionary and str(entry.get("id", "")) == GameSettings.map_region_id:
            selected = entry
            break
    if selected.is_empty():
        return
    var root := "res://assets/maps/bihar/"
    var satellite_path := root + str(selected.get("satellite", "bihta_satellite.png"))
    var metadata_path := root + str(selected.get("metadata", "bihta_dem_metadata.json"))
    if ResourceLoader.exists(satellite_path):
        satellite_texture = load(satellite_path) as Texture2D
    satellite_region_name = str(selected.get("name", "BIHAR")).to_upper()
    if FileAccess.file_exists(metadata_path):
        var metadata = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
        if metadata is Dictionary:
            satellite_world_size_m = float(metadata.get("world_size_m", satellite_world_size_m))


func _build_relief_texture() -> void:
    var registry_path := "res://assets/maps/bihar/regions.json"
    if not FileAccess.file_exists(registry_path):
        return
    var registry = JSON.parse_string(FileAccess.get_file_as_string(registry_path))
    if not registry is Dictionary:
        return
    var selected: Dictionary = {}
    for entry in registry.get("regions", []):
        if entry is Dictionary and str(entry.get("id", "")) == GameSettings.map_region_id:
            selected = entry
            break
    if selected.is_empty():
        return
    var root := "res://assets/maps/bihar/"
    var dem_path := root + str(selected.get("dem", "bihta_dem.png"))
    var metadata_path := root + str(selected.get("metadata", "bihta_dem_metadata.json"))
    if not ResourceLoader.exists(dem_path):
        return
    var dem_texture := load(dem_path) as Texture2D
    if dem_texture == null:
        return
    var dem := dem_texture.get_image()
    if dem == null or dem.is_empty():
        return
    var world_size := satellite_world_size_m
    var vertical_scale := 260.0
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
        draw_line(Vector2(map_rect.position.x + map_rect.size.x * p, map_rect.position.y), Vector2(map_rect.position.x + map_rect.size.x * p, map_rect.end.y), GRID, 1.0)
        draw_line(Vector2(map_rect.position.x, map_rect.position.y + map_rect.size.y * p), Vector2(map_rect.end.x, map_rect.position.y + map_rect.size.y * p), GRID, 1.0)
    if GameSettings.map_region_id == "bihta":
        draw_line(_map_point(-100, 0), _map_point(100, 0), ROAD, 2.0)
        draw_line(_map_point(-100, -26), _map_point(100, -26), Color(0.64, 0.60, 0.48), 1.0)
        draw_line(_map_point(-100, -80), _map_point(100, -80), Color(0.18, 0.52, 0.76), 2.0)
        _draw_location("BIHTA", -30, -38, Color(0.95, 0.78, 0.40))
        _draw_location("AMHARA", -60, 68, Color(0.64, 0.82, 0.52))
        _draw_location("IIT PATNA", -66, 35, Color(0.96, 0.68, 0.32))
        _draw_location("NIT BIHTA", 48, -56, Color(0.68, 0.76, 0.88))
        _draw_location("NSIT", 60, 36, Color(0.96, 0.36, 0.40))
        _draw_location("CANAL BRIDGE", 24, -80, Color(0.36, 0.72, 0.94))
    else:
        draw_string(ThemeDB.fallback_font, Vector2(10, 19), satellite_region_name + "  •  LIVE 3D", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
    if is_instance_valid(safe_zone):
        var radius: float = float(safe_zone.get("current_radius"))
        var zone_center := safe_zone.global_position
        var center := _map_point(zone_center.x, zone_center.z)
        draw_arc(center, radius / (world_extent * 2.0) * map_rect.size.x, 0.0, TAU, 96, Color(0.2, 0.86, 0.48, 0.95), 1.5, true)
    if is_instance_valid(player):
        var pos := _map_point(player.global_position.x, player.global_position.z)
        draw_circle(pos, 4.0, Color.WHITE)
        draw_circle(pos, 2.5, ACCENT)
        var heading := -player.global_rotation.y
        draw_line(pos, pos + Vector2(sin(heading), -cos(heading)) * 8.0, Color.WHITE, 2.0)
    if GameSettings.map_region_id == "bihta":
        draw_string(ThemeDB.fallback_font, Vector2(10, 19), "BIHTA • 3D", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

func _draw_fullscreen_3d_map() -> void:
    map_rect = Rect2(Vector2(0, 0), size)
    if fullscreen_3d_viewport != null:
        draw_texture_rect(fullscreen_3d_viewport.get_texture(), map_rect, false)
        _draw_world_map_markers()
    else:
        draw_rect(map_rect, Color(0.06, 0.09, 0.08), true)
        draw_string(ThemeDB.fallback_font, Vector2(24, 110), "3D WORLD MAP LOADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
    draw_rect(Rect2(0, 0, size.x, 92), Color(0.015, 0.025, 0.03, 0.88), true)
    draw_string(ThemeDB.fallback_font, Vector2(22, 34), "REBEL BATTLEFIELD  •  LIVE 3D WORLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    var regional_osm_ready := not get_tree().get_nodes_in_group("regional_map_features").is_empty()
    var regional_subtitle := "OPENSTREETMAP  •  ROADS  •  BUILDINGS  •  WATERWAYS  •  LANDMARKS" if regional_osm_ready else "LIVE DEM TERRAIN  •  SENTINEL-2 SURFACE  •  CITY DETAIL LAYERS PENDING"
    var map_subtitle := "TERRAIN  •  HILLS  •  ROADS  •  BUILDINGS" if GameSettings.map_region_id == "bihta" else regional_subtitle
    draw_string(ThemeDB.fallback_font, Vector2(22, 62), map_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.78, 0.88, 0.82))
    # Compact tactical legend keeps 3D terrain landmarks readable without hiding
    # the live battlefield render on touch-sized Android displays.
    var poi_count := get_tree().get_nodes_in_group("bihta_combat_poi").size() + get_tree().get_nodes_in_group("regional_map_poi").size()
    var legend_y := 112.0
    draw_rect(Rect2(18, legend_y, 224, 104), Color(0.015, 0.025, 0.03, 0.78), true)
    draw_circle(Vector2(34, legend_y + 20), 5.0, Color(1.0, 0.25, 0.20, 0.98))
    draw_string(ThemeDB.fallback_font, Vector2(48, legend_y + 24), "LANDMARK / COMBAT POI", HORIZONTAL_ALIGNMENT_LEFT, 185, 10, Color.WHITE)
    draw_circle(Vector2(34, legend_y + 45), 5.0, Color(0.20, 0.82, 1.0, 1.0))
    draw_string(ThemeDB.fallback_font, Vector2(48, legend_y + 49), "LIVE PLAYER POSITION", HORIZONTAL_ALIGNMENT_LEFT, 185, 10, Color.WHITE)
    draw_arc(Vector2(34, legend_y + 70), 6.0, 0.0, TAU, 24, Color(0.2, 0.86, 0.48, 0.98), 2.0, true)
    draw_string(ThemeDB.fallback_font, Vector2(48, legend_y + 74), "SAFE-ZONE BOUNDARY", HORIZONTAL_ALIGNMENT_LEFT, 185, 10, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, legend_y + 96), "VISIBLE POIs: %d" % poi_count, HORIZONTAL_ALIGNMENT_LEFT, 190, 9, Color(0.78, 0.88, 0.82))
    draw_rect(Rect2(size.x - 72, 106, 54, 54), Color(0.015, 0.025, 0.03, 0.78), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 53, 123), "N", HORIZONTAL_ALIGNMENT_LEFT, 20, 11, Color.WHITE)
    draw_line(Vector2(size.x - 45, 151), Vector2(size.x - 45, 130), Color(0.92, 0.96, 0.92), 2.0)
    draw_colored_polygon(PackedVector2Array([Vector2(size.x - 45, 126), Vector2(size.x - 50, 135), Vector2(size.x - 40, 135)]), ACCENT)
    draw_rect(Rect2(size.x - 260, 12, 178, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 244, 39), "SATELLITE LAYER", HORIZONTAL_ALIGNMENT_LEFT, 164, 13, Color.WHITE)
    draw_rect(Rect2(size.x - 66, 12, 50, 42), Color(0.55, 0.08, 0.12, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 50, 41), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
    draw_rect(Rect2(size.x - 194, size.y - 78, 78, 52), Color(0.10, 0.20, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 169, size.y - 43), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
    draw_rect(Rect2(size.x - 104, size.y - 78, 78, 52), Color(0.10, 0.20, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 77, size.y - 43), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
    if is_instance_valid(player):
        draw_rect(Rect2(18, size.y - 58, 200, 38), Color(0.015, 0.025, 0.03, 0.82), true)
        draw_string(ThemeDB.fallback_font, Vector2(30, size.y - 33), "YOU  •  LIVE PLAYER POSITION", HORIZONTAL_ALIGNMENT_LEFT, 185, 11, Color.WHITE)

func _draw_world_map_markers() -> void:
    if fullscreen_3d_camera == null:
        return
    # Project gameplay POIs from the actual 3D scene onto the map overlay.
    var poi_nodes := get_tree().get_nodes_in_group("bihta_combat_poi")
    poi_nodes.append_array(get_tree().get_nodes_in_group("regional_map_poi"))
    for poi in poi_nodes:
        if not is_instance_valid(poi) or not poi is Node3D:
            continue
        var world_point: Vector3 = poi.global_position + Vector3.UP * 2.5
        if fullscreen_3d_camera.is_position_behind(world_point):
            continue
        var viewport_point := fullscreen_3d_camera.unproject_position(world_point)
        var screen_point := Vector2(
            viewport_point.x * size.x / float(maxi(1, fullscreen_3d_viewport.size.x)),
            viewport_point.y * size.y / float(maxi(1, fullscreen_3d_viewport.size.y))
        )
        if not Rect2(Vector2.ZERO, size).has_point(screen_point):
            continue
        draw_circle(screen_point, 6.0, Color(1.0, 0.25, 0.20, 0.95))
        draw_arc(screen_point, 9.0, 0.0, TAU, 24, Color(1.0, 0.82, 0.68, 0.95), 1.5, true)
        var poi_label := str(poi.get_meta("poi_name", str(poi.name).replace("_", " "))).to_upper()
        draw_string(ThemeDB.fallback_font, screen_point + Vector2(12, 4), poi_label, HORIZONTAL_ALIGNMENT_LEFT, 180, 11, Color.WHITE)
    # Project the live safe-zone ring onto the 3D map so the tactical
    # boundary remains visible in the same perspective as terrain and POIs.
    if is_instance_valid(safe_zone):
        var zone_radius := maxf(0.0, float(safe_zone.get("current_radius")))
        if zone_radius > 0.5:
            var zone_center: Vector3 = safe_zone.global_position
            var projected_ring := PackedVector2Array()
            var ring_visible := false
            for ring_index in range(65):
                var angle := TAU * float(ring_index) / 64.0
                var ring_world := zone_center + Vector3(cos(angle) * zone_radius, 1.5, sin(angle) * zone_radius)
                if not fullscreen_3d_camera.is_position_behind(ring_world):
                    var ring_view := fullscreen_3d_camera.unproject_position(ring_world)
                    var ring_screen := Vector2(
                        ring_view.x * size.x / float(maxi(1, fullscreen_3d_viewport.size.x)),
                        ring_view.y * size.y / float(maxi(1, fullscreen_3d_viewport.size.y))
                    )
                    projected_ring.append(ring_screen)
                    ring_visible = true
                else:
                    if projected_ring.size() > 1:
                        draw_polyline(projected_ring, Color(0.20, 0.92, 0.52, 0.96), 2.5, true)
                    projected_ring.clear()
            if ring_visible and projected_ring.size() > 1:
                draw_polyline(projected_ring, Color(0.20, 0.92, 0.52, 0.96), 2.5, true)
    if is_instance_valid(player):
        var player_point: Vector3 = player.global_position + Vector3.UP * 2.0
        if not fullscreen_3d_camera.is_position_behind(player_point):
            var viewport_player := fullscreen_3d_camera.unproject_position(player_point)
            var player_screen := Vector2(
                viewport_player.x * size.x / float(maxi(1, fullscreen_3d_viewport.size.x)),
                viewport_player.y * size.y / float(maxi(1, fullscreen_3d_viewport.size.y))
            )
            if Rect2(Vector2.ZERO, size).has_point(player_screen):
                draw_circle(player_screen, 7.0, Color(0.20, 0.82, 1.0, 1.0))
                draw_arc(player_screen, 12.0, 0.0, TAU, 32, Color.WHITE, 1.5, true)
                draw_string(ThemeDB.fallback_font, player_screen + Vector2(14, -10), "YOU", HORIZONTAL_ALIGNMENT_LEFT, 40, 11, Color.WHITE)


func _draw_satellite_map() -> void:
    draw_string(ThemeDB.fallback_font, Vector2(22, 32), satellite_region_name + "  •  SATELLITE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, 55), "COPERNICUS SENTINEL-2  •  %.1f KM AREA  •  NORTH UP" % (satellite_world_size_m / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.78, 0.88, 0.82))
    var map_side := minf(size.x - 36.0, size.y - 210.0)
    map_rect = Rect2(Vector2((size.x - map_side) * 0.5, 70), Vector2(map_side, map_side))
    satellite_center = Vector2.ZERO
    if is_instance_valid(player):
        satellite_center = Vector2(player.global_position.x, player.global_position.z)
    satellite_center += satellite_pan
    world_extent = satellite_world_size_m * 0.5 / float(satellite_zoom)
    var source_size := Vector2(float(satellite_texture.get_width()), float(satellite_texture.get_height())) / float(satellite_zoom)
    var half_world := satellite_world_size_m * 0.5
    var source_origin := Vector2((satellite_center.x + half_world) / satellite_world_size_m * satellite_texture.get_width() - source_size.x * 0.5, (satellite_center.y + half_world) / satellite_world_size_m * satellite_texture.get_height() - source_size.y * 0.5)
    source_origin.x = clampf(source_origin.x, 0.0, maxf(0.0, float(satellite_texture.get_width()) - source_size.x))
    source_origin.y = clampf(source_origin.y, 0.0, maxf(0.0, float(satellite_texture.get_height()) - source_size.y))
    draw_texture_rect_region(satellite_texture, map_rect, Rect2(source_origin, source_size), Color.WHITE, false)
    draw_rect(map_rect, Color(0.92, 0.96, 0.92, 0.9), false, 2.0)
    draw_string(ThemeDB.fallback_font, map_rect.position + Vector2(12, 24), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, size.y - 48), "SENTINEL-2  •  1x / 2x / 4x  •  PLAYER-CENTRED VIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.95, 0.92))
    draw_rect(Rect2(size.x - 190, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 175, map_rect.end.y + 41), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_rect(Rect2(size.x - 120, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 103, map_rect.end.y + 41), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_rect(Rect2(size.x - 236, 12, 158, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 222, 39), "3D WORLD VIEW", HORIZONTAL_ALIGNMENT_LEFT, 145, 14, Color.WHITE)
    draw_rect(Rect2(size.x - 62, 12, 46, 42), Color(0.55, 0.08, 0.12, 0.95), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 49, 41), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)

func _draw_location(label: String, x: float, z: float, color: Color) -> void:
    var p := _map_point(x, z)
    draw_circle(p, 2.0, color)
    draw_string(ThemeDB.fallback_font, p + Vector2(3, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 80, 6, Color(0.92, 0.94, 0.88))
