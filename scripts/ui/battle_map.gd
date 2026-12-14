extends Control
## Live tactical map for the offline battleground. Tap the minimap to expand it.
## World bounds match the current 200 x 200 metre Bihta training ground.

signal expanded_changed(expanded: bool)

var player: Node3D
var safe_zone: Node3D
var expanded := false
var satellite_mode := false
var satellite_texture: Texture2D
var terrain_3d_mode := false
var terrain_viewport: SubViewport
var terrain_camera: Camera3D
var regional_terrain_viewport: SubViewport
var regional_terrain_camera: Camera3D
var regional_player_marker: Node3D
var regional_player_terrain: Node3D
var regional_3d_mode := false
var terrain_viewport_active := false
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
    print("MAP_DIAG: local_terrain_preview_begin")
    _build_3d_terrain_preview()
    print("MAP_DIAG: local_terrain_preview_complete")
    _set_minimap_layout()
    _sync_terrain_viewport()
    queue_redraw()


func _process(_delta: float) -> void:
    if is_instance_valid(player):
        _update_regional_player_marker()
        queue_redraw()


## Convert the 6 km Bihta DEM's local X/Z coordinates into its WGS84 footprint.
## Local +X moves east; local +Z moves south, matching the DEM raster orientation.
func _bihta_local_to_geo(local_position: Vector3) -> Vector2:
    return Vector2(84.87 + local_position.x / 6000.0 * 0.06, 25.557 - local_position.z / 6000.0 * 0.054)


func _regional_geo_to_screen(longitude: float, latitude: float) -> Vector2:
    return map_rect.position + Vector2((longitude - 83.0) / 5.0, (28.0 - latitude) / 4.0) * map_rect.size


func _draw_live_player_telemetry(anchor: Vector2) -> void:
    if not is_instance_valid(player):
        return
    var elevation := player.global_position.y
    var heading := fposmod(rad_to_deg(-player.global_rotation.y), 360.0)
    draw_string(ThemeDB.fallback_font, anchor, "LOCAL Y %+.1f M   •   HDG %03d°" % [elevation, int(round(heading)) % 360], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.94, 0.97, 0.94))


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
    _sync_terrain_viewport()
    queue_redraw()


func _handle_map_tap(point: Vector2) -> void:
    if expanded and point.x > size.x - 90.0 and point.y < 90.0:
        _toggle_expanded()
    elif expanded and satellite_mode and point.x < 150.0 and point.y < 64.0:
        regional_3d_mode = not regional_3d_mode
        terrain_3d_mode = false
        _sync_terrain_viewport()
        queue_redraw()
    elif expanded and satellite_mode and point.x > size.x - 390.0 and point.x < size.x - 245.0 and point.y < 90.0:
        terrain_3d_mode = not terrain_3d_mode
        _sync_terrain_viewport()
        if terrain_camera != null:
            terrain_camera.size = 9000.0 / float(satellite_zoom)
        queue_redraw()
    elif expanded and point.x > size.x - 245.0 and point.x < size.x - 90.0 and point.y < 90.0:
        satellite_mode = not satellite_mode
        satellite_zoom = 1
        terrain_3d_mode = false
        _sync_terrain_viewport()
        queue_redraw()
    elif expanded and satellite_mode and point.y > map_rect.end.y + 8.0 and point.y < map_rect.end.y + 64.0:
        if point.x > size.x - 120.0:
            satellite_zoom = mini(4, satellite_zoom * 2)
        elif point.x > size.x - 190.0:
            satellite_zoom = maxi(1, satellite_zoom / 2)
        if terrain_camera != null:
            terrain_camera.size = 6000.0 / float(satellite_zoom)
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


func _sync_terrain_viewport() -> void:
    var local_should_render := terrain_viewport != null and (not expanded or (satellite_mode and terrain_3d_mode and not regional_3d_mode))
    var region_should_render := expanded and satellite_mode and regional_3d_mode and regional_terrain_viewport != null
    terrain_viewport_active = local_should_render or region_should_render
    if terrain_viewport != null:
        terrain_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if local_should_render else SubViewport.UPDATE_DISABLED
    if regional_terrain_viewport != null:
        regional_terrain_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if region_should_render else SubViewport.UPDATE_DISABLED


func _build_3d_terrain_preview() -> void:
    var terrain_script := load("res://scripts/world/bihar_heightmap_terrain.gd")
    if terrain_script == null or not ResourceLoader.exists("res://assets/maps/bihar/bihta_dem.png"):
        push_warning("3D map preview requires the installed Bihta DEM assets.")
        return
    terrain_viewport = SubViewport.new()
    terrain_viewport.name = "Bihar3DTerrainMapViewport"
    terrain_viewport.size = Vector2i(384, 384)
    terrain_viewport.own_world_3d = true
    terrain_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(terrain_viewport)

    var world_root := Node3D.new()
    world_root.name = "Bihar3DMapWorld"
    terrain_viewport.add_child(world_root)

    var terrain := Node3D.new()
    terrain.name = "BihtaElevationTerrain"
    terrain.set_script(terrain_script)
    terrain.set("world_size_m", 6000.0)
    terrain.set("grid_resolution", 257)
    terrain.set("chunks_per_axis", 2)
    terrain.set("generate_collision", false)
    # Visual-only vertical exaggeration for the map preview. Gameplay terrain
    # keeps the measured DEM elevations and collision unchanged.
    terrain.scale = Vector3(1.0, 12.0, 1.0)
    world_root.add_child(terrain)
    print("MAP_DIAG: local_dem_terrain_added")

    var map_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.025, 0.045, 0.055)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.82)
    environment.ambient_light_energy = 0.8
    map_environment.environment = environment
    world_root.add_child(map_environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    world_root.add_child(sun)

    terrain_camera = Camera3D.new()
    terrain_camera.name = "BiharMap3DCamera"
    terrain_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    terrain_camera.size = 9000.0
    terrain_camera.far = 12000.0
    terrain_camera.position = Vector3(0.0, 3200.0, 2600.0)
    world_root.add_child(terrain_camera)
    terrain_camera.look_at(Vector3.ZERO, Vector3.UP)
    terrain_camera.current = true
    print("MAP_DIAG: before_regional_preview")
    _build_regional_terrain_preview()
    print("MAP_DIAG: after_regional_preview")


func _build_regional_terrain_preview() -> void:
    var dem_path := "res://assets/maps/bihar/bihar_region_dem.png"
    var metadata_path := "res://assets/maps/bihar/bihar_region_dem_metadata.json"
    var terrain_script := load("res://scripts/world/bihar_heightmap_terrain.gd")
    if terrain_script == null or not ResourceLoader.exists(dem_path):
        push_warning("Regional Bihar 3D overview awaits the regional DEM raster.")
        return
    regional_terrain_viewport = SubViewport.new()
    regional_terrain_viewport.name = "BiharRegional3DTerrainViewport"
    regional_terrain_viewport.size = Vector2i(1024, 1024)
    regional_terrain_viewport.own_world_3d = true
    regional_terrain_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(regional_terrain_viewport)
    var world_root := Node3D.new()
    world_root.name = "BiharRegional3DMapWorld"
    regional_terrain_viewport.add_child(world_root)
    var terrain := Node3D.new()
    terrain.name = "BiharRegionalElevationTerrain"
    terrain.set_script(terrain_script)
    terrain.set("heightmap_path", dem_path)
    terrain.set("satellite_texture_path", "")
    terrain.set("metadata_path", metadata_path)
    terrain.set("world_size_m", 500000.0)
    terrain.set("vertical_scale_m", 2500.0)
    terrain.set("grid_resolution", 257)
    terrain.set("chunks_per_axis", 2)
    terrain.set("generate_collision", false)
    terrain.scale = Vector3(1.0, 1.0, 0.888)
    world_root.add_child(terrain)
    print("MAP_DIAG: regional_dem_terrain_added")
    _build_regional_3d_landmarks(world_root, terrain)
    print("MAP_DIAG: regional_landmarks_complete")
    _build_regional_full_layout(world_root, terrain)
    print("MAP_DIAG: regional_full_layout_complete")
    regional_player_terrain = terrain
    _build_regional_live_player_marker(world_root)
    var environment_node := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.025, 0.045, 0.055)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72, 0.78, 0.82)
    env.ambient_light_energy = 0.85
    environment_node.environment = env
    world_root.add_child(environment_node)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
    sun.light_energy = 1.3
    sun.shadow_enabled = true
    world_root.add_child(sun)
    regional_terrain_camera = Camera3D.new()
    regional_terrain_camera.name = "BiharRegionalOverviewCamera"
    regional_terrain_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    regional_terrain_camera.size = 540000.0
    regional_terrain_camera.far = 700000.0
    regional_terrain_camera.position = Vector3(0.0, 300000.0, 220000.0)
    world_root.add_child(regional_terrain_camera)
    regional_terrain_camera.look_at(Vector3.ZERO, Vector3.UP)
    regional_terrain_camera.current = true


## A persistent beacon is placed directly on the regional DEM at the live player's
## converted Bihta coordinate. The slim forward bar rotates with player heading.
func _build_regional_live_player_marker(world_root: Node3D) -> void:
    regional_player_marker = Node3D.new()
    regional_player_marker.name = "RegionalLivePlayerMarker"
    world_root.add_child(regional_player_marker)

    var beacon_material := StandardMaterial3D.new()
    beacon_material.albedo_color = Color(1.0, 0.12, 0.16)
    beacon_material.emission_enabled = true
    beacon_material.emission = Color(1.0, 0.035, 0.045)
    beacon_material.emission_energy_multiplier = 1.8
    beacon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

    var pole_mesh := CylinderMesh.new()
    pole_mesh.top_radius = 320.0
    pole_mesh.bottom_radius = 520.0
    pole_mesh.height = 10000.0
    var pole := MeshInstance3D.new()
    pole.name = "PlayerBeaconPole"
    pole.mesh = pole_mesh
    pole.material_override = beacon_material
    pole.position.y = 5000.0
    pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    regional_player_marker.add_child(pole)

    var orb_mesh := SphereMesh.new()
    orb_mesh.radius = 1900.0
    orb_mesh.height = 3800.0
    var orb := MeshInstance3D.new()
    orb.name = "PlayerBeaconOrb"
    orb.mesh = orb_mesh
    orb.material_override = beacon_material
    orb.position.y = 10800.0
    orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    regional_player_marker.add_child(orb)

    var direction_mesh := BoxMesh.new()
    direction_mesh.size = Vector3(620.0, 420.0, 6500.0)
    var direction := MeshInstance3D.new()
    direction.name = "PlayerBeaconDirection"
    direction.mesh = direction_mesh
    direction.material_override = beacon_material
    direction.position = Vector3(0.0, 900.0, -4200.0)
    direction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    regional_player_marker.add_child(direction)

    var label := Label3D.new()
    label.name = "PlayerBeaconLabel"
    label.text = "YOU"
    label.position.y = 15000.0
    label.pixel_size = 12.0
    label.font_size = 256
    label.modulate = Color.WHITE
    label.outline_size = 32
    label.outline_modulate = Color(0.04, 0.01, 0.015, 0.98)
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.no_depth_test = true
    regional_player_marker.add_child(label)


func _update_regional_player_marker() -> void:
    if not is_instance_valid(player) or not is_instance_valid(regional_player_marker) or not is_instance_valid(regional_player_terrain):
        return
    var player_geo := _bihta_local_to_geo(player.global_position)
    var world_x := ((player_geo.x - 83.0) / 5.0) * 500000.0 - 250000.0
    var local_z := ((28.0 - player_geo.y) / 4.0) * 500000.0 - 250000.0
    var ground_y := float(regional_player_terrain.call("get_height_at_local_position", world_x, local_z))
    regional_player_marker.position = Vector3(world_x, ground_y, local_z * 0.888)
    regional_player_marker.rotation.y = player.global_rotation.y


## Adds approximate 3D orientation markers to the regional relief view.
## These are city/landmark reference points, not building footprints.
func _build_regional_3d_landmarks(world_root: Node3D, terrain: Node3D) -> void:
    var landmarks: Array[Dictionary] = [
        {"name": "PATNA", "longitude": 85.1376, "latitude": 25.5941, "color": Color(1.0, 0.72, 0.30)},
        {"name": "PATNA SECRETARIAT", "longitude": 85.13, "latitude": 25.61, "color": Color(0.95, 0.86, 0.60)},
        {"name": "GANGA RIVERFRONT", "longitude": 85.1450, "latitude": 25.6250, "color": Color(0.36, 0.72, 0.94)},
        {"name": "BIHTA / AMHARA", "longitude": 84.87, "latitude": 25.56, "color": Color(1.0, 0.34, 0.32)},
        {"name": "VAISHALI", "longitude": 85.13, "latitude": 25.99, "color": Color(0.92, 0.76, 0.38)},
        {"name": "NALANDA", "longitude": 85.44, "latitude": 25.135, "color": Color(0.82, 0.72, 0.48)},
        {"name": "RAJGIR HILLS", "longitude": 85.42, "latitude": 25.03, "color": Color(0.76, 0.72, 0.58)},
        {"name": "BODH GAYA", "longitude": 84.99, "latitude": 24.696, "color": Color(0.70, 0.78, 0.60)},
        {"name": "SASARAM", "longitude": 84.03, "latitude": 24.95, "color": Color(0.86, 0.68, 0.42)},
        {"name": "GANDHI MAIDAN", "longitude": 85.1417, "latitude": 25.6205, "color": Color(0.96, 0.83, 0.48)},
        {"name": "MAHATMA GANDHI SETU", "longitude": 85.205, "latitude": 25.625, "color": Color(0.42, 0.78, 0.94)},
        {"name": "IIT PATNA AMHARA", "longitude": 84.85, "latitude": 25.53, "color": Color(0.82, 0.86, 0.92)},
        {"name": "VAISHALI ASHOKA PILLAR", "longitude": 85.13, "latitude": 25.99, "color": Color(0.94, 0.78, 0.40)},
        {"name": "NALANDA RUINS", "longitude": 85.444, "latitude": 25.135, "color": Color(0.83, 0.69, 0.48)},
        {"name": "RAJGIR ROPEWAY", "longitude": 85.42, "latitude": 25.015, "color": Color(0.75, 0.78, 0.62)},
        {"name": "MAHABODHI TEMPLE", "longitude": 84.991, "latitude": 24.696, "color": Color(0.72, 0.83, 0.66)},
        {"name": "ROHTASGARH FORT", "longitude": 83.92, "latitude": 24.615, "color": Color(0.88, 0.66, 0.40)}
    ]
    for landmark in landmarks:
        var longitude := float(landmark["longitude"])
        var latitude := float(landmark["latitude"])
        var world_x := ((longitude - 83.0) / 5.0) * 500000.0 - 250000.0
        var local_z := ((28.0 - latitude) / 4.0) * 500000.0 - 250000.0
        var world_z := local_z * 0.888
        var ground_y := float(terrain.call("get_height_at_local_position", world_x, local_z))
        var marker_color: Color = landmark["color"]

        var marker_mesh := SphereMesh.new()
        marker_mesh.radius = 1800.0
        marker_mesh.height = 3600.0
        var marker_material := StandardMaterial3D.new()
        marker_material.albedo_color = marker_color
        marker_material.emission_enabled = true
        marker_material.emission = marker_color
        marker_material.emission_energy_multiplier = 0.45
        var marker := MeshInstance3D.new()
        marker.name = "RegionalPOI_" + str(landmark["name"]).replace(" ", "_")
        marker.mesh = marker_mesh
        marker.material_override = marker_material
        marker.position = Vector3(world_x, ground_y + 2200.0, world_z)
        marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        world_root.add_child(marker)

        var label := Label3D.new()
        label.name = "RegionalLabel_" + str(landmark["name"]).replace(" ", "_")
        label.text = str(landmark["name"])
        label.position = Vector3(world_x, ground_y + 6500.0, world_z)
        label.pixel_size = 8.0
        label.font_size = 256
        label.modulate = Color.WHITE
        label.outline_size = 28
        label.outline_modulate = Color(0.015, 0.025, 0.03, 0.96)
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        label.no_depth_test = true
        world_root.add_child(label)


## Schematic regional layout: Ganga corridor, connecting road spines, city masses
## and Rajgir relief. These are map-scale visual references, not surveyed footprints.
func _regional_world_position(longitude: float, latitude: float, terrain: Node3D) -> Vector3:
    var local_x := ((longitude - 83.0) / 5.0) * 500000.0 - 250000.0
    var local_z := ((28.0 - latitude) / 4.0) * 500000.0 - 250000.0
    return Vector3(local_x, float(terrain.call("get_height_at_local_position", local_x, local_z)), local_z * 0.888)


func _build_regional_full_layout(world_root: Node3D, terrain: Node3D) -> void:
    print("MAP_DIAG: full_layout_river_begin")
    _build_regional_river(world_root, terrain)
    print("MAP_DIAG: full_layout_river_complete")
    print("MAP_DIAG: full_layout_main_routes_begin")
    _build_regional_route(world_root, terrain, "RegionalNHRoute", [
        Vector2(84.03, 24.95), Vector2(84.87, 25.56), Vector2(85.1376, 25.5941),
        Vector2(85.44, 25.135), Vector2(85.42, 25.03)
    ], Color(0.82, 0.68, 0.42), 850.0)
    _build_regional_route(world_root, terrain, "RegionalNorthRoute", [
        Vector2(84.87, 25.56), Vector2(85.13, 25.99), Vector2(85.1376, 25.5941)
    ], Color(0.72, 0.76, 0.68), 520.0)
    _build_regional_route(world_root, terrain, "RegionalGayaRajgirRoute", [
        Vector2(84.99, 24.696), Vector2(85.18, 24.82), Vector2(85.42, 25.03), Vector2(85.44, 25.135)
    ], Color(0.78, 0.72, 0.52), 680.0)
    _build_regional_route(world_root, terrain, "RegionalRohtasGayaRoute", [
        Vector2(84.03, 24.95), Vector2(84.40, 24.82), Vector2(84.72, 24.72), Vector2(84.99, 24.696)
    ], Color(0.76, 0.68, 0.48), 560.0)
    _build_regional_route(world_root, terrain, "RegionalVaishaliPatnaRoute", [
        Vector2(85.13, 25.99), Vector2(85.205, 25.80), Vector2(85.205, 25.625), Vector2(85.1376, 25.5941)
    ], Color(0.74, 0.78, 0.70), 600.0)
    _build_regional_route(world_root, terrain, "MahatmaGandhiSetuDeck", [
        Vector2(85.1376, 25.625), Vector2(85.205, 25.625)
    ], Color(0.48, 0.52, 0.55), 420.0)
    print("MAP_DIAG: full_layout_city_clusters_begin")
    _build_regional_city_cluster(world_root, terrain, "PATNA", 85.1376, 25.5941, 1.0)
    _build_regional_city_cluster(world_root, terrain, "BIHTA", 84.87, 25.56, 0.55)
    _build_regional_city_cluster(world_root, terrain, "GAYA", 84.99, 24.696, 0.62)
    _build_regional_city_cluster(world_root, terrain, "NALANDA", 85.44, 25.135, 0.42)
    _build_regional_city_cluster(world_root, terrain, "SASARAM", 84.03, 24.95, 0.42)
    _build_regional_city_cluster(world_root, terrain, "VAISHALI", 85.13, 25.99, 0.35)
    print("MAP_DIAG: full_layout_city_clusters_complete")
    _build_regional_local_streets(world_root, terrain)
    print("MAP_DIAG: full_layout_local_streets_complete")
    _build_regional_hill_mass(world_root, terrain)
    print("MAP_DIAG: full_layout_hills_complete")
    _build_regional_landmark_props(world_root, terrain)
    print("MAP_DIAG: full_layout_landmark_props_complete")



## Landmark silhouettes are schematic visual callouts placed at their geographic coordinates.
func _build_regional_landmark_props(world_root: Node3D, terrain: Node3D) -> void:
    _build_regional_poi_campus(world_root, terrain, "POI_IITPatnaAmhara", 84.85, 25.53)
    _build_regional_poi_ruins(world_root, terrain, "POI_NalandaRuins", 85.444, 25.135)
    _build_regional_poi_temple(world_root, terrain, "POI_MahabodhiTemple", 84.991, 24.696)
    _build_regional_poi_pillar(world_root, terrain, "POI_VaishaliAshokaPillar", 85.13, 25.99)
    _build_regional_poi_fort(world_root, terrain, "POI_RohtasgarhFort", 83.92, 24.615)


func _regional_poi_root(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> Node3D:
    var root := Node3D.new()
    root.name = poi_name
    root.position = _regional_world_position(longitude, latitude, terrain)
    world_root.add_child(root)
    return root


func _regional_poi_box(parent: Node3D, item_name: String, pos: Vector3, dimensions: Vector3, color: Color) -> void:
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.86
    var visual := MeshInstance3D.new()
    visual.name = item_name
    visual.mesh = mesh
    visual.position = pos
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)


func _build_regional_poi_campus(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> void:
    var root := _regional_poi_root(world_root, terrain, poi_name, longitude, latitude)
    for row in range(3):
        for column in range(4):
            var height := 120.0 + float((row * 7 + column * 11) % 4) * 55.0
            _regional_poi_box(root, "AcademicBlock_%d_%d" % [row, column],
                Vector3((float(column) - 1.5) * 260.0, height * 0.5, (float(row) - 1.0) * 310.0),
                Vector3(180.0, height, 210.0), Color(0.58, 0.65, 0.68))


func _build_regional_poi_ruins(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> void:
    var root := _regional_poi_root(world_root, terrain, poi_name, longitude, latitude)
    _regional_poi_box(root, "MonasteryCourtyard", Vector3(0.0, 12.0, 0.0), Vector3(1180.0, 24.0, 980.0), Color(0.38, 0.35, 0.29))
    for row in range(4):
        for column in range(5):
            var x := (float(column) - 2.0) * 205.0
            var z := (float(row) - 1.5) * 190.0
            _regional_poi_box(root, "AncientBrickBlock_%d_%d" % [row, column],
                Vector3(x, 64.0, z), Vector3(145.0, 120.0, 128.0), Color(0.55, 0.30, 0.19))


func _build_regional_poi_temple(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> void:
    var root := _regional_poi_root(world_root, terrain, poi_name, longitude, latitude)
    for tier in range(5):
        var width := 340.0 - float(tier) * 54.0
        _regional_poi_box(root, "TempleTowerTier_%d" % tier,
            Vector3(0.0, 60.0 + float(tier) * 105.0, 0.0), Vector3(width, 100.0, width), Color(0.68, 0.59, 0.43))
    _regional_poi_box(root, "TempleSpire", Vector3(0.0, 650.0, 0.0), Vector3(55.0, 180.0, 55.0), Color(0.78, 0.69, 0.52))


func _build_regional_poi_pillar(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> void:
    var root := _regional_poi_root(world_root, terrain, poi_name, longitude, latitude)
    var pillar_mesh := CylinderMesh.new()
    pillar_mesh.top_radius = 30.0
    pillar_mesh.bottom_radius = 48.0
    pillar_mesh.height = 760.0
    var pillar := MeshInstance3D.new()
    pillar.name = "AshokaPillar"
    pillar.mesh = pillar_mesh
    pillar.position.y = 380.0
    var pillar_material := StandardMaterial3D.new()
    pillar_material.albedo_color = Color(0.78, 0.67, 0.48)
    pillar.material_override = pillar_material
    root.add_child(pillar)


func _build_regional_poi_fort(world_root: Node3D, terrain: Node3D, poi_name: String, longitude: float, latitude: float) -> void:
    var root := _regional_poi_root(world_root, terrain, poi_name, longitude, latitude)
    var stone := Color(0.42, 0.39, 0.33)
    _regional_poi_box(root, "FortNorthWall", Vector3(0.0, 90.0, -430.0), Vector3(1120.0, 180.0, 55.0), stone)
    _regional_poi_box(root, "FortSouthWall", Vector3(0.0, 90.0, 430.0), Vector3(1120.0, 180.0, 55.0), stone)
    _regional_poi_box(root, "FortWestWall", Vector3(-535.0, 90.0, 0.0), Vector3(55.0, 180.0, 860.0), stone)
    _regional_poi_box(root, "FortEastWall", Vector3(535.0, 90.0, 0.0), Vector3(55.0, 180.0, 860.0), stone)

## Schematic local street spines around Patna and Bihta, following regional DEM.
func _build_regional_local_streets(world_root: Node3D, terrain: Node3D) -> void:
    _build_regional_junction(world_root, terrain, "PatnaInnerStreetJunction", Vector2(85.14, 25.592), 175.0, Color(0.43, 0.45, 0.43))
    _build_regional_junction(world_root, terrain, "BihtaLocalStreetJunction", Vector2(84.87, 25.557), 155.0, Color(0.43, 0.45, 0.43))
    _build_regional_route(world_root, terrain, "PatnaInnerStreetEastWest", [
        Vector2(85.095, 25.575), Vector2(85.125, 25.586), Vector2(85.155, 25.598),
        Vector2(85.185, 25.610)
    ], Color(0.47, 0.49, 0.46), 260.0)
    _build_regional_route(world_root, terrain, "PatnaInnerStreetNorthSouth", [
        Vector2(85.135, 25.555), Vector2(85.138, 25.585), Vector2(85.142, 25.615),
        Vector2(85.148, 25.645)
    ], Color(0.50, 0.51, 0.48), 240.0)
    _build_regional_route(world_root, terrain, "BihtaLocalStreetWestEast", [
        Vector2(84.835, 25.545), Vector2(84.865, 25.555), Vector2(84.895, 25.565),
        Vector2(84.925, 25.575)
    ], Color(0.47, 0.49, 0.46), 220.0)
    _build_regional_route(world_root, terrain, "BihtaLocalStreetNorthSouth", [
        Vector2(84.865, 25.525), Vector2(84.870, 25.550), Vector2(84.875, 25.575),
        Vector2(84.880, 25.600)
    ], Color(0.50, 0.51, 0.48), 210.0)

    _build_regional_street_blocks(world_root, terrain, "Patna", Vector2(85.14, 25.592), 3, 3, 760.0, 1.0)
    _build_regional_street_blocks(world_root, terrain, "Bihta", Vector2(84.87, 25.557), 3, 3, 680.0, 0.78)
    _build_regional_green_space(world_root, terrain, "PatnaNeighbourhoodPark", Vector2(85.158, 25.603), 520.0)
    _build_regional_green_space(world_root, terrain, "BihtaNeighbourhoodPark", Vector2(84.889, 25.565), 430.0)

    _build_regional_sidewalk_pair(world_root, terrain, "PatnaInnerStreetEastWest", [
        Vector2(85.095, 25.575), Vector2(85.125, 25.586), Vector2(85.155, 25.598),
        Vector2(85.185, 25.610)
    ], 155.0, 58.0)
    _build_regional_sidewalk_pair(world_root, terrain, "PatnaInnerStreetNorthSouth", [
        Vector2(85.135, 25.555), Vector2(85.138, 25.585), Vector2(85.142, 25.615),
        Vector2(85.148, 25.645)
    ], 145.0, 54.0)
    _build_regional_sidewalk_pair(world_root, terrain, "BihtaLocalStreetWestEast", [
        Vector2(84.835, 25.545), Vector2(84.865, 25.555), Vector2(84.895, 25.565),
        Vector2(84.925, 25.575)
    ], 132.0, 48.0)
    _build_regional_sidewalk_pair(world_root, terrain, "BihtaLocalStreetNorthSouth", [
        Vector2(84.865, 25.525), Vector2(84.870, 25.550), Vector2(84.875, 25.575),
        Vector2(84.880, 25.600)
    ], 126.0, 46.0)

    _build_regional_road_kerb_pair(world_root, terrain, "PatnaInnerStreetEastWest", [
        Vector2(85.095, 25.575), Vector2(85.125, 25.586), Vector2(85.155, 25.598), Vector2(85.185, 25.610)
    ], 105.0, 34.0)
    _build_regional_road_kerb_pair(world_root, terrain, "PatnaInnerStreetNorthSouth", [
        Vector2(85.135, 25.555), Vector2(85.138, 25.585), Vector2(85.142, 25.615), Vector2(85.148, 25.645)
    ], 98.0, 32.0)
    _build_regional_road_kerb_pair(world_root, terrain, "BihtaLocalStreetWestEast", [
        Vector2(84.835, 25.545), Vector2(84.865, 25.555), Vector2(84.895, 25.565), Vector2(84.925, 25.575)
    ], 92.0, 28.0)
    _build_regional_road_kerb_pair(world_root, terrain, "BihtaLocalStreetNorthSouth", [
        Vector2(84.865, 25.525), Vector2(84.870, 25.550), Vector2(84.875, 25.575), Vector2(84.880, 25.600)
    ], 88.0, 26.0)
    _build_regional_crossing(world_root, terrain, "PatnaPedestrianCrossing", Vector2(85.14, 25.592), Vector2(1.0, 0.32), 8)
    _build_regional_crossing(world_root, terrain, "BihtaPedestrianCrossing", Vector2(84.87, 25.557), Vector2(1.0, 0.32), 8)
    _build_regional_streetlight_row(world_root, terrain, "PatnaStreetlight", [Vector2(85.095, 25.575), Vector2(85.125, 25.586), Vector2(85.155, 25.598), Vector2(85.185, 25.610)], 190.0, 4)
    _build_regional_streetlight_row(world_root, terrain, "BihtaStreetlight", [Vector2(84.835, 25.545), Vector2(84.865, 25.555), Vector2(84.895, 25.565), Vector2(84.925, 25.575)], 165.0, 4)
    _build_regional_bus_shelter(world_root, terrain, "PatnaBusShelter", Vector2(85.145, 25.594), 145.0)
    _build_regional_bus_shelter(world_root, terrain, "BihtaBusShelter", Vector2(84.875, 25.560), 125.0)
    _build_regional_wayfinding_sign(world_root, terrain, "PatnaWayfindingSign", Vector2(85.156, 25.599), "PATNA  /  CITY")
    _build_regional_wayfinding_sign(world_root, terrain, "BihtaWayfindingSign", Vector2(84.894, 25.566), "BIHTA  /  AMHARA")
    _build_regional_wayfinding_sign(world_root, terrain, "NorthWayfindingSign", Vector2(85.138, 25.615), "NORTH  /  VAISHALI")
    _build_regional_wayfinding_sign(world_root, terrain, "SouthWayfindingSign", Vector2(85.142, 25.555), "SOUTH  /  GAYA")




## Roadside poles and compact emissive lamp heads for local urban navigation readability.
## Fixtures are schematic visual markers; they do not yet provide dynamic nighttime illumination.
func _build_regional_streetlight_row(world_root: Node3D, terrain: Node3D, prefix: String, points: Array, side_offset: float, fixture_count: int) -> void:
    var pole_material := StandardMaterial3D.new()
    pole_material.albedo_color = Color(0.19, 0.22, 0.23)
    pole_material.metallic = 0.62
    pole_material.roughness = 0.54
    var lamp_material := StandardMaterial3D.new()
    lamp_material.albedo_color = Color(0.88, 0.72, 0.43)
    lamp_material.emission_enabled = true
    lamp_material.emission = Color(0.95, 0.62, 0.26)
    lamp_material.emission_energy_multiplier = 1.35
    for fixture_index in range(fixture_count):
        var path_t := float(fixture_index + 1) / float(fixture_count + 1)
        var scaled := path_t * float(points.size() - 1)
        var segment := mini(int(floor(scaled)), points.size() - 2)
        var geo: Vector2 = points[segment].lerp(points[segment + 1], scaled - float(segment))
        var center := _regional_world_position(geo.x, geo.y, terrain)
        var pole_x := center.x + side_offset
        var pole_z := center.z
        var ground_y: float = float(terrain.call("get_height_at_local_position", pole_x, pole_z / 0.888))
        var fixture := Node3D.new()
        fixture.name = prefix + "_" + str(fixture_index)
        fixture.position = Vector3(pole_x, ground_y + 120.0, pole_z)
        var pole := MeshInstance3D.new()
        pole.name = "Pole"
        var pole_mesh := CylinderMesh.new()
        pole_mesh.top_radius = 10.0
        pole_mesh.bottom_radius = 17.0
        pole_mesh.height = 420.0
        pole.mesh = pole_mesh
        pole.position.y = 210.0
        pole.material_override = pole_material
        pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        fixture.add_child(pole)
        var arm := MeshInstance3D.new()
        arm.name = "LampArm"
        var arm_mesh := BoxMesh.new()
        arm_mesh.size = Vector3(145.0, 12.0, 12.0)
        arm.mesh = arm_mesh
        arm.position = Vector3(68.0, 405.0, 0.0)
        arm.material_override = pole_material
        arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        fixture.add_child(arm)
        var lamp := MeshInstance3D.new()
        lamp.name = "LampHead"
        var lamp_mesh := BoxMesh.new()
        lamp_mesh.size = Vector3(78.0, 24.0, 48.0)
        lamp.mesh = lamp_mesh
        lamp.position = Vector3(128.0, 395.0, 0.0)
        lamp.material_override = lamp_material
        lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        fixture.add_child(lamp)
        world_root.add_child(fixture)


## Compact bus-stop shelters and directional signboards for local route readability.
## These are schematic props, not real transit stops or verified road directions.
func _build_regional_bus_shelter(world_root: Node3D, terrain: Node3D, shelter_name: String, geo: Vector2, side_offset: float) -> void:
    var center := _regional_world_position(geo.x, geo.y, terrain)
    var x := center.x + side_offset
    var z := center.z
    var y: float = float(terrain.call("get_height_at_local_position", x, z / 0.888))
    var shelter := Node3D.new()
    shelter.name = shelter_name
    shelter.position = Vector3(x, y + 8.0, z)
    var frame_material := StandardMaterial3D.new()
    frame_material.albedo_color = Color(0.22, 0.27, 0.28)
    frame_material.metallic = 0.48
    frame_material.roughness = 0.72
    var roof_material := StandardMaterial3D.new()
    roof_material.albedo_color = Color(0.31, 0.38, 0.39)
    roof_material.roughness = 0.82
    for post_index in range(4):
        var post := MeshInstance3D.new()
        post.name = "SupportPost_" + str(post_index)
        var post_mesh := BoxMesh.new()
        post_mesh.size = Vector3(12.0, 190.0, 12.0)
        post.mesh = post_mesh
        post.position = Vector3(-95.0 if post_index < 2 else 95.0, 95.0, -55.0 if post_index % 2 == 0 else 55.0)
        post.material_override = frame_material
        shelter.add_child(post)
    var roof := MeshInstance3D.new()
    roof.name = "ShelterRoof"
    var roof_mesh := BoxMesh.new()
    roof_mesh.size = Vector3(220.0, 18.0, 145.0)
    roof.mesh = roof_mesh
    roof.position.y = 198.0
    roof.material_override = roof_material
    shelter.add_child(roof)
    var bench := MeshInstance3D.new()
    bench.name = "Bench"
    var bench_mesh := BoxMesh.new()
    bench_mesh.size = Vector3(130.0, 16.0, 34.0)
    bench.mesh = bench_mesh
    bench.position = Vector3(0.0, 52.0, -36.0)
    bench.material_override = frame_material
    shelter.add_child(bench)
    world_root.add_child(shelter)


func _build_regional_wayfinding_sign(world_root: Node3D, terrain: Node3D, sign_name: String, geo: Vector2, sign_text: String) -> void:
    var center := _regional_world_position(geo.x, geo.y, terrain)
    var y: float = float(terrain.call("get_height_at_local_position", center.x, center.z / 0.888))
    var sign_root := Node3D.new()
    sign_root.name = sign_name
    sign_root.position = Vector3(center.x, y + 8.0, center.z)
    var post := MeshInstance3D.new()
    post.name = "SignPost"
    var post_mesh := CylinderMesh.new()
    post_mesh.top_radius = 7.0
    post_mesh.bottom_radius = 10.0
    post_mesh.height = 185.0
    post.mesh = post_mesh
    post.position.y = 92.5
    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color(0.20, 0.25, 0.25)
    metal.metallic = 0.5
    post.material_override = metal
    sign_root.add_child(post)
    var board := MeshInstance3D.new()
    board.name = "SignBoard"
    var board_mesh := BoxMesh.new()
    board_mesh.size = Vector3(210.0, 74.0, 12.0)
    board.mesh = board_mesh
    board.position = Vector3(0.0, 168.0, 0.0)
    var board_material := StandardMaterial3D.new()
    board_material.albedo_color = Color(0.12, 0.31, 0.25)
    board_material.roughness = 0.78
    board.material_override = board_material
    sign_root.add_child(board)
    var label := Label3D.new()
    label.name = "SignText"
    label.text = sign_text
    label.position = Vector3(0.0, 168.0, -8.0)
    label.font_size = 34
    label.pixel_size = 0.9
    label.modulate = Color(0.96, 0.91, 0.72)
    label.outline_size = 4
    label.outline_modulate = Color(0.02, 0.04, 0.035)
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    sign_root.add_child(label)
    world_root.add_child(sign_root)


## Low raised kerb ribbons on both road edges; schematic, not surveyed kerb lines.
func _build_regional_road_kerb_pair(world_root: Node3D, terrain: Node3D, kerb_name: String, points: Array, offset: float, width: float) -> void:
    for side_sign in [-1.0, 1.0]:
        for segment in range(points.size() - 1):
            var start_geo: Vector2 = points[segment]
            var end_geo: Vector2 = points[segment + 1]
            var surface := SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            for step in range(9):
                var geo: Vector2 = start_geo.lerp(end_geo, float(step) / 8.0)
                var center: Vector3 = _regional_world_position(geo.x, geo.y, terrain)
                var prev_geo: Vector2 = start_geo.lerp(end_geo, float(maxi(0, step - 1)) / 8.0)
                var next_geo: Vector2 = start_geo.lerp(end_geo, float(mini(8, step + 1)) / 8.0)
                var prev: Vector3 = _regional_world_position(prev_geo.x, prev_geo.y, terrain)
                var next: Vector3 = _regional_world_position(next_geo.x, next_geo.y, terrain)
                var tangent: Vector2 = Vector2(next.x - prev.x, next.z - prev.z).normalized()
                var side: Vector2 = Vector2(-tangent.y, tangent.x)
                var edge: Vector2 = Vector2(center.x, center.z) + side * offset * side_sign
                var inner: Vector2 = edge - side * width * 0.5 * side_sign
                var outer: Vector2 = edge + side * width * 0.5 * side_sign
                var inner_z: float = inner.y / 0.888
                var outer_z: float = outer.y / 0.888
                var inner_y: float = float(terrain.call("get_height_at_local_position", inner.x, inner_z))
                var outer_y: float = float(terrain.call("get_height_at_local_position", outer.x, outer_z))
                surface.add_vertex(Vector3(inner.x, inner_y + 145.0, inner.y))
                surface.add_vertex(Vector3(outer.x, outer_y + 145.0, outer.y))
            for row in range(8):
                var a := row * 2
                surface.add_index(a)
                surface.add_index(a + 2)
                surface.add_index(a + 1)
                surface.add_index(a + 1)
                surface.add_index(a + 2)
                surface.add_index(a + 3)
            surface.generate_normals()
            var kerb_mesh := surface.commit()
            if kerb_mesh == null or kerb_mesh.get_surface_count() == 0:
                push_warning("Skipping empty regional kerb mesh: " + kerb_name)
                continue
            var kerb := MeshInstance3D.new()
            kerb.name = kerb_name + "_Kerb_" + str(int(side_sign)) + "_" + str(segment)
            kerb.mesh = kerb_mesh
            var material := StandardMaterial3D.new()
            material.albedo_color = Color(0.66, 0.65, 0.58)
            material.roughness = 0.96
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
            kerb.material_override = material
            kerb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            world_root.add_child(kerb)


## High-contrast crosswalk bars sampled to local DEM height.
## The bars are visual lane markings; collision remains on the road/terrain.
func _build_regional_crossing(world_root: Node3D, terrain: Node3D, crossing_name: String, geo_center: Vector2, orientation: Vector2, bar_count: int) -> void:
    var center: Vector3 = _regional_world_position(geo_center.x, geo_center.y, terrain)
    var forward := orientation.normalized()
    var lateral := Vector2(-forward.y, forward.x)
    for bar_index in range(bar_count):
        var lateral_offset := (float(bar_index) - float(bar_count - 1) * 0.5) * 72.0
        var bar_center := Vector2(center.x, center.z) + lateral * lateral_offset
        var half_length := forward * 115.0
        var half_width := lateral * 22.0
        var corners: Array[Vector2] = [
            bar_center - half_length - half_width,
            bar_center + half_length - half_width,
            bar_center + half_length + half_width,
            bar_center - half_length + half_width
        ]
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        for corner in corners:
            var y: float = float(terrain.call("get_height_at_local_position", corner.x, corner.y / 0.888))
            surface.add_vertex(Vector3(corner.x, y + 158.0, corner.y))
        surface.add_index(0)
        surface.add_index(1)
        surface.add_index(2)
        surface.add_index(0)
        surface.add_index(2)
        surface.add_index(3)
        surface.generate_normals()
        var bar_mesh := surface.commit()
        if bar_mesh == null or bar_mesh.get_surface_count() == 0:
            push_warning("Skipping empty regional crossing bar: " + crossing_name)
            continue
        var bar := MeshInstance3D.new()
        bar.name = crossing_name + "_Bar_" + str(bar_index)
        bar.mesh = bar_mesh
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(0.88, 0.87, 0.78)
        material.roughness = 0.9
        material.cull_mode = BaseMaterial3D.CULL_DISABLED
        bar.material_override = material
        bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        world_root.add_child(bar)


## Paired raised sidewalk ribbons beside the local street spines.
## Offsets are schematic blockout spacing, not surveyed footpath alignments.
func _build_regional_sidewalk_pair(world_root: Node3D, terrain: Node3D, sidewalk_name: String, points: Array, offset: float, width: float) -> void:
    for side_sign in [-1.0, 1.0]:
        for segment in range(points.size() - 1):
            var start_geo: Vector2 = points[segment]
            var end_geo: Vector2 = points[segment + 1]
            var surface := SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            for step in range(9):
                var geo: Vector2 = start_geo.lerp(end_geo, float(step) / 8.0)
                var center: Vector3 = _regional_world_position(geo.x, geo.y, terrain)
                var previous_geo: Vector2 = start_geo.lerp(end_geo, float(maxi(0, step - 1)) / 8.0)
                var next_geo: Vector2 = start_geo.lerp(end_geo, float(mini(8, step + 1)) / 8.0)
                var previous: Vector3 = _regional_world_position(previous_geo.x, previous_geo.y, terrain)
                var next: Vector3 = _regional_world_position(next_geo.x, next_geo.y, terrain)
                var tangent := Vector2(next.x - previous.x, next.z - previous.z).normalized()
                var side: Vector2 = Vector2(-tangent.y, tangent.x)
                var sidewalk_center: Vector2 = Vector2(center.x, center.z) + side * offset * side_sign
                var half_width: Vector2 = side * width * 0.5
                var left_x: float = sidewalk_center.x - half_width.x
                var right_x: float = sidewalk_center.x + half_width.x
                var left_z: float = (sidewalk_center.y - half_width.y) / 0.888
                var right_z: float = (sidewalk_center.y + half_width.y) / 0.888
                var left_y: float = float(terrain.call("get_height_at_local_position", left_x, left_z))
                var right_y: float = float(terrain.call("get_height_at_local_position", right_x, right_z))
                surface.add_vertex(Vector3(left_x, left_y + 112.0, sidewalk_center.y - half_width.y))
                surface.add_vertex(Vector3(right_x, right_y + 112.0, sidewalk_center.y + half_width.y))
            for row in range(8):
                var a := row * 2
                surface.add_index(a)
                surface.add_index(a + 2)
                surface.add_index(a + 1)
                surface.add_index(a + 1)
                surface.add_index(a + 2)
                surface.add_index(a + 3)
            surface.generate_normals()
            var sidewalk_mesh := surface.commit()
            if sidewalk_mesh == null or sidewalk_mesh.get_surface_count() == 0:
                push_warning("Skipping empty regional sidewalk mesh: " + sidewalk_name)
                continue
            var sidewalk := MeshInstance3D.new()
            sidewalk.name = sidewalk_name + "_Sidewalk_" + str(int(side_sign)) + "_" + str(segment)
            sidewalk.mesh = sidewalk_mesh
            var material := StandardMaterial3D.new()
            material.albedo_color = Color(0.54, 0.55, 0.51)
            material.roughness = 0.98
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
            sidewalk.material_override = material
            sidewalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            world_root.add_child(sidewalk)
            var walkable_body := StaticBody3D.new()
            walkable_body.name = sidewalk.name + "_WalkableCollision"
            var walkable_shape := CollisionShape3D.new()
            walkable_shape.name = "WalkableSurface"
            walkable_shape.shape = sidewalk.mesh.create_trimesh_shape()
            walkable_body.add_child(walkable_shape)
            world_root.add_child(walkable_body)


## Small DEM-grounded building blockout around the Patna and Bihta street grids.
## Buildings are low-poly orientation masses, not surveyed footprints or final assets.
func _build_regional_street_blocks(world_root: Node3D, terrain: Node3D, district_name: String, geo_center: Vector2, columns: int, rows: int, spacing: float, district_scale: float) -> void:
    var center := _regional_world_position(geo_center.x, geo_center.y, terrain)
    var block_materials: Array[Color] = [
        Color(0.43, 0.49, 0.49), Color(0.50, 0.51, 0.47),
        Color(0.48, 0.45, 0.40), Color(0.39, 0.46, 0.48)
    ]
    for row in range(rows):
        for column in range(columns):
            var index := row * columns + column
            var local_x := center.x + (float(column) - float(columns - 1) * 0.5) * spacing * district_scale
            var local_z := center.z + (float(row) - float(rows - 1) * 0.5) * spacing * district_scale
            var terrain_z := local_z / 0.888
            var ground_y: float = float(terrain.call("get_height_at_local_position", local_x, terrain_z))
            var height := (260.0 + float((index * 137) % 480)) * district_scale
            var footprint_x := (300.0 + float((index * 53) % 150)) * district_scale
            var footprint_z := (280.0 + float((index * 71) % 170)) * district_scale
            var building := MeshInstance3D.new()
            building.name = district_name + "StreetBlock_" + str(index)
            var box := BoxMesh.new()
            box.size = Vector3(footprint_x, height, footprint_z)
            building.mesh = box
            building.position = Vector3(local_x, ground_y + height * 0.5 + 115.0, local_z)
            var material := StandardMaterial3D.new()
            material.albedo_color = block_materials[index % block_materials.size()]
            material.roughness = 0.9
            building.material_override = material
            building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            world_root.add_child(building)
            var building_body := StaticBody3D.new()
            building_body.name = building.name + "Collision"
            building_body.position = building.position
            building_body.collision_layer = 1
            building_body.collision_mask = 1
            var building_shape := CollisionShape3D.new()
            var building_box := BoxShape3D.new()
            building_box.size = box.size
            building_shape.shape = building_box
            building_body.add_child(building_shape)
            world_root.add_child(building_body)
            _add_regional_roof_details(building, index, footprint_x, footprint_z, height, district_scale)
            _add_regional_facade_windows(building, footprint_x, footprint_z, height, district_scale)
            _add_regional_building_entry(building, footprint_x, footprint_z, height, district_scale)


## Recessed-looking entry door, side trims and a shallow canopy for district blockout readability.
## The entry is visual only; the parent building collision is still solid and not enterable.
func _add_regional_building_entry(building: MeshInstance3D, footprint_x: float, footprint_z: float, height: float, district_scale: float) -> void:
    var door_width: float = minf(82.0 * district_scale, footprint_x * 0.22)
    var door_height: float = minf(168.0 * district_scale, height * 0.34)
    var door_depth := 14.0
    var door_z: float = footprint_z * 0.5 + door_depth * 0.5 + 4.0
    var door_y: float = -height * 0.5 + door_height * 0.5 + 8.0
    var door_material := StandardMaterial3D.new()
    door_material.albedo_color = Color(0.12, 0.20, 0.22)
    door_material.metallic = 0.22
    door_material.roughness = 0.68
    var trim_material := StandardMaterial3D.new()
    trim_material.albedo_color = Color(0.63, 0.58, 0.46)
    trim_material.roughness = 0.86
    var door := MeshInstance3D.new()
    door.name = "EntryDoorVisual"
    var door_mesh := BoxMesh.new()
    door_mesh.size = Vector3(door_width, door_height, door_depth)
    door.mesh = door_mesh
    door.position = Vector3(0.0, door_y, door_z)
    door.material_override = door_material
    door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    building.add_child(door)
    for side in [-1.0, 1.0]:
        var trim := MeshInstance3D.new()
        trim.name = "EntrySideTrim_" + ("L" if side < 0.0 else "R")
        var trim_mesh := BoxMesh.new()
        trim_mesh.size = Vector3(10.0 * district_scale, door_height + 18.0, 22.0)
        trim.mesh = trim_mesh
        trim.position = Vector3(side * (door_width * 0.5 + 7.0), door_y, door_z + 2.0)
        trim.material_override = trim_material
        trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        building.add_child(trim)
    var canopy := MeshInstance3D.new()
    canopy.name = "EntryCanopy"
    var canopy_mesh := BoxMesh.new()
    canopy_mesh.size = Vector3(door_width + 54.0 * district_scale, 16.0, 72.0 * district_scale)
    canopy.mesh = canopy_mesh
    canopy.position = Vector3(0.0, door_y + door_height * 0.5 + 20.0, door_z + 22.0)
    canopy.material_override = trim_material
    canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    building.add_child(canopy)


## Batches front- and side-facing window panels into one MultiMesh per building.
## The repeated glazing is a distant-readable facade treatment, not enterable interior geometry.
func _add_regional_facade_windows(building: MeshInstance3D, footprint_x: float, footprint_z: float, height: float, district_scale: float) -> void:
    var window_width: float = minf(52.0 * district_scale, footprint_x * 0.12)
    var window_height: float = maxf(32.0, 54.0 * district_scale)
    var window_depth := 12.0
    var window_mesh := BoxMesh.new()
    window_mesh.size = Vector3(window_width, window_height, window_depth)
    var window_batch := MultiMesh.new()
    window_batch.transform_format = MultiMesh.TRANSFORM_3D
    window_batch.mesh = window_mesh
    window_batch.instance_count = 10
    var window_index := 0
    for row in range(2):
        var local_y: float = (float(row) - 0.5) * height * 0.28
        for column in range(3):
            var local_x: float = (float(column) - 1.0) * footprint_x * 0.27
            var front_transform := Transform3D(Basis.IDENTITY, Vector3(local_x, local_y, footprint_z * 0.5 + window_depth * 0.5 + 2.0))
            window_batch.set_instance_transform(window_index, front_transform)
            window_index += 1
        for column in range(2):
            var local_z: float = (float(column) - 0.5) * footprint_z * 0.3
            var side_basis := Basis.IDENTITY.rotated(Vector3.UP, PI * 0.5)
            var side_transform := Transform3D(side_basis, Vector3(footprint_x * 0.5 + window_depth * 0.5 + 2.0, local_y, local_z))
            window_batch.set_instance_transform(window_index, side_transform)
            window_index += 1
    var windows := MultiMeshInstance3D.new()
    windows.name = "FacadeWindows"
    windows.multimesh = window_batch
    var glass_material := StandardMaterial3D.new()
    glass_material.albedo_color = Color(0.10, 0.20, 0.25)
    glass_material.metallic = 0.18
    glass_material.roughness = 0.38
    windows.material_override = glass_material
    windows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    building.add_child(windows)


## Adds simple rooftop access rooms and periodic water tanks to break up uniform block silhouettes.
## Details are attached to the building visual; the coarse building collision remains unchanged.
func _add_regional_roof_details(building: MeshInstance3D, building_index: int, footprint_x: float, footprint_z: float, height: float, district_scale: float) -> void:
    var access_room := MeshInstance3D.new()
    access_room.name = "RoofAccessRoom"
    var access_mesh := BoxMesh.new()
    access_mesh.size = Vector3(maxf(100.0, footprint_x * 0.34), maxf(95.0, height * 0.19), maxf(100.0, footprint_z * 0.32))
    access_room.mesh = access_mesh
    access_room.position = Vector3(-footprint_x * 0.16, height * 0.5 + access_mesh.size.y * 0.5, footprint_z * 0.12)
    var access_material := StandardMaterial3D.new()
    access_material.albedo_color = Color(0.62, 0.60, 0.53)
    access_material.roughness = 0.92
    access_room.material_override = access_material
    access_room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    building.add_child(access_room)

    if building_index % 3 == 0:
        var tank := MeshInstance3D.new()
        tank.name = "RoofWaterTank"
        var tank_mesh := CylinderMesh.new()
        tank_mesh.top_radius = 48.0 * district_scale
        tank_mesh.bottom_radius = 54.0 * district_scale
        tank_mesh.height = 118.0 * district_scale
        tank.mesh = tank_mesh
        tank.position = Vector3(footprint_x * 0.22, height * 0.5 + tank_mesh.height * 0.5, -footprint_z * 0.2)
        var tank_material := StandardMaterial3D.new()
        tank_material.albedo_color = Color(0.24, 0.39, 0.43)
        tank_material.roughness = 0.72
        tank.material_override = tank_material
        tank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        building.add_child(tank)


## Small terrain-conforming green-space pads with low-poly tree markers.
## These are visual district placeholders, not surveyed parks or vegetation data.
func _build_regional_green_space(world_root: Node3D, terrain: Node3D, park_name: String, geo_center: Vector2, radius: float) -> void:
    var center := _regional_world_position(geo_center.x, geo_center.y, terrain)
    var center_local_z: float = center.z / 0.888
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var center_y: float = float(terrain.call("get_height_at_local_position", center.x, center_local_z))
    surface.add_vertex(Vector3(center.x, center_y + 125.0, center.z))
    const SEGMENTS := 12
    for segment in range(SEGMENTS + 1):
        var angle := TAU * float(segment) / float(SEGMENTS)
        var x := center.x + cos(angle) * radius
        var z := center_local_z + sin(angle) * radius / 0.888
        var y: float = float(terrain.call("get_height_at_local_position", x, z))
        surface.add_vertex(Vector3(x, y + 125.0, z * 0.888))
    for segment in range(SEGMENTS):
        surface.add_index(0)
        surface.add_index(segment + 2)
        surface.add_index(segment + 1)
    surface.generate_normals()
    var lawn_mesh := surface.commit()
    if lawn_mesh == null or lawn_mesh.get_surface_count() == 0:
        push_warning("Skipping empty regional park ground mesh: " + park_name)
        return
    var lawn := MeshInstance3D.new()
    lawn.name = park_name + "Ground"
    lawn.mesh = lawn_mesh
    var lawn_material := StandardMaterial3D.new()
    lawn_material.albedo_color = Color(0.16, 0.28, 0.17)
    lawn_material.roughness = 1.0
    lawn_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    lawn.material_override = lawn_material
    lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    world_root.add_child(lawn)

    for tree_index in range(5):
        var angle := TAU * float(tree_index) / 5.0
        var tree_x := center.x + cos(angle) * radius * 0.58
        var tree_z := center_local_z + sin(angle) * radius * 0.58 / 0.888
        var tree_y: float = float(terrain.call("get_height_at_local_position", tree_x, tree_z))
        var tree_root := Node3D.new()
        tree_root.name = park_name + "Tree_" + str(tree_index)
        tree_root.position = Vector3(tree_x, tree_y + 130.0, tree_z * 0.888)
        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()
        trunk_mesh.top_radius = 22.0
        trunk_mesh.bottom_radius = 34.0
        trunk_mesh.height = 190.0
        trunk.mesh = trunk_mesh
        trunk.position.y = 95.0
        var trunk_material := StandardMaterial3D.new()
        trunk_material.albedo_color = Color(0.25, 0.17, 0.11)
        trunk.material_override = trunk_material
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 125.0
        crown_mesh.height = 250.0
        crown.mesh = crown_mesh
        crown.position.y = 270.0
        var crown_material := StandardMaterial3D.new()
        crown_material.albedo_color = Color(0.13, 0.31, 0.17)
        crown_material.roughness = 1.0
        crown.material_override = crown_material
        tree_root.add_child(trunk)
        tree_root.add_child(crown)
        world_root.add_child(tree_root)


## Terrain-conforming paved patches at the schematic local-road crossings.
func _build_regional_junction(world_root: Node3D, terrain: Node3D, junction_name: String, geo_center: Vector2, radius: float, junction_color: Color) -> void:
    var center := _regional_world_position(geo_center.x, geo_center.y, terrain)
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var center_local_z: float = center.z / 0.888
    var center_ground: float = float(terrain.call("get_height_at_local_position", center.x, center_local_z))
    surface.add_vertex(Vector3(center.x, center_ground + 105.0, center.z))
    const RADIAL_SEGMENTS := 12
    for segment in range(RADIAL_SEGMENTS + 1):
        var angle := TAU * float(segment) / float(RADIAL_SEGMENTS)
        var local_x: float = center.x + cos(angle) * radius
        var local_z: float = center_local_z + sin(angle) * radius / 0.888
        var ground_y: float = float(terrain.call("get_height_at_local_position", local_x, local_z))
        surface.add_vertex(Vector3(local_x, ground_y + 105.0, local_z * 0.888))
    for segment in range(RADIAL_SEGMENTS):
        var a := segment + 1
        surface.add_index(0)
        surface.add_index(a + 1)
        surface.add_index(a)
    surface.generate_normals()
    var junction_mesh := surface.commit()
    if junction_mesh == null or junction_mesh.get_surface_count() == 0:
        push_warning("Skipping empty regional junction mesh: " + junction_name)
        return
    var junction := MeshInstance3D.new()
    junction.name = junction_name
    junction.mesh = junction_mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = junction_color
    material.roughness = 0.96
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    junction.material_override = material
    junction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    world_root.add_child(junction)


func _build_regional_river(world_root: Node3D, terrain: Node3D) -> void:
    var points := [Vector2(83.15, 25.72), Vector2(83.85, 25.68), Vector2(84.45, 25.66),
        Vector2(84.95, 25.68), Vector2(85.35, 25.70), Vector2(86.0, 25.73),
        Vector2(86.8, 25.77), Vector2(87.75, 25.82)]
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(points.size()):
        var p: Vector3 = _regional_world_position(points[i].x, points[i].y, terrain)
        var previous: Vector3 = _regional_world_position(points[maxi(0, i - 1)].x, points[maxi(0, i - 1)].y, terrain)
        var next: Vector3 = _regional_world_position(points[mini(points.size() - 1, i + 1)].x, points[mini(points.size() - 1, i + 1)].y, terrain)
        var tangent := Vector2(next.x - previous.x, next.z - previous.z).normalized()
        var side := Vector3(-tangent.y, 0.0, tangent.x) * 2300.0
        surface.add_vertex(p - side + Vector3.UP * 90.0)
        surface.add_vertex(p + side + Vector3.UP * 90.0)
    for i in range(points.size() - 1):
        var a := i * 2
        surface.add_index(a)
        surface.add_index(a + 2)
        surface.add_index(a + 1)
        surface.add_index(a + 1)
        surface.add_index(a + 2)
        surface.add_index(a + 3)
    surface.generate_normals()
    var river_mesh := surface.commit()
    if river_mesh == null or river_mesh.get_surface_count() == 0:
        push_warning("Skipping empty regional Ganga river mesh")
        return
    var river := MeshInstance3D.new()
    river.name = "RegionalGangaRiverCorridor"
    river.mesh = river_mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.08, 0.34, 0.52)
    mat.roughness = 0.24
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    river.material_override = mat
    river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    world_root.add_child(river)
    _build_regional_riverbank(world_root, terrain, points, -1.0)
    _build_regional_riverbank(world_root, terrain, points, 1.0)


## Terrain-conforming shoreline accents along the schematic Ganga corridor.
## These visual strips are not surveyed floodplain or bank boundaries.
func _build_regional_riverbank(world_root: Node3D, terrain: Node3D, points: Array, bank_side: float) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for sample_index in range(points.size()):
        var geo: Vector2 = points[sample_index]
        var center: Vector3 = _regional_world_position(geo.x, geo.y, terrain)
        var previous_geo: Vector2 = points[maxi(0, sample_index - 1)]
        var next_geo: Vector2 = points[mini(points.size() - 1, sample_index + 1)]
        var previous: Vector3 = _regional_world_position(previous_geo.x, previous_geo.y, terrain)
        var next: Vector3 = _regional_world_position(next_geo.x, next_geo.y, terrain)
        var tangent := Vector2(next.x - previous.x, next.z - previous.z).normalized()
        var side: Vector2 = Vector2(-tangent.y, tangent.x) * bank_side
        var inner_x: float = center.x + side.x * 2500.0
        var outer_x: float = center.x + side.x * 3500.0
        var inner_z: float = (center.z + side.y * 2500.0) / 0.888
        var outer_z: float = (center.z + side.y * 3500.0) / 0.888
        var inner_y: float = float(terrain.call("get_height_at_local_position", inner_x, inner_z))
        var outer_y: float = float(terrain.call("get_height_at_local_position", outer_x, outer_z))
        surface.add_vertex(Vector3(inner_x, inner_y + 115.0, center.z + side.y * 2500.0))
        surface.add_vertex(Vector3(outer_x, outer_y + 115.0, center.z + side.y * 3500.0))
    for row in range(points.size() - 1):
        var a := row * 2
        surface.add_index(a)
        surface.add_index(a + 2)
        surface.add_index(a + 1)
        surface.add_index(a + 1)
        surface.add_index(a + 2)
        surface.add_index(a + 3)
    surface.generate_normals()
    var bank_mesh := surface.commit()
    if bank_mesh == null or bank_mesh.get_surface_count() == 0:
        push_warning("Skipping empty regional Ganga bank mesh")
        return
    var bank := MeshInstance3D.new()
    bank.name = "RegionalGangaBank_" + ("West" if bank_side < 0.0 else "East")
    bank.mesh = bank_mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.36, 0.34, 0.23) if bank_side < 0.0 else Color(0.28, 0.36, 0.25)
    material.roughness = 0.98
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    bank.material_override = material
    bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    world_root.add_child(bank)


func _build_regional_route(world_root: Node3D, terrain: Node3D, route_name: String, points: Array, route_color: Color, width: float) -> void:
    for segment in range(points.size() - 1):
        var start_geo: Vector2 = points[segment]
        var end_geo: Vector2 = points[segment + 1]
        var samples: Array[Vector2] = []
        for step in range(9):
            samples.append(start_geo.lerp(end_geo, float(step) / 8.0))

        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        for sample_index in range(samples.size()):
            var geo := samples[sample_index]
            var center: Vector3 = _regional_world_position(geo.x, geo.y, terrain)
            var previous_geo: Vector2 = samples[maxi(0, sample_index - 1)]
            var next_geo: Vector2 = samples[mini(samples.size() - 1, sample_index + 1)]
            var previous: Vector3 = _regional_world_position(previous_geo.x, previous_geo.y, terrain)
            var next: Vector3 = _regional_world_position(next_geo.x, next_geo.y, terrain)
            var tangent := Vector2(next.x - previous.x, next.z - previous.z).normalized()
            var side: Vector2 = Vector2(-tangent.y, tangent.x) * width * 0.5
            var left_x: float = center.x - side.x
            var right_x: float = center.x + side.x
            var left_z: float = (center.z - side.y) / 0.888
            var right_z: float = (center.z + side.y) / 0.888
            var left_y: float = float(terrain.call("get_height_at_local_position", left_x, left_z))
            var right_y: float = float(terrain.call("get_height_at_local_position", right_x, right_z))
            surface.add_vertex(Vector3(left_x, left_y + 95.0, center.z - side.y))
            surface.add_vertex(Vector3(right_x, right_y + 95.0, center.z + side.y))

        for row in range(samples.size() - 1):
            var a := row * 2
            surface.add_index(a)
            surface.add_index(a + 2)
            surface.add_index(a + 1)
            surface.add_index(a + 1)
            surface.add_index(a + 2)
            surface.add_index(a + 3)
        surface.generate_normals()
        var road_mesh := surface.commit()
        if road_mesh == null or road_mesh.get_surface_count() == 0:
            push_warning("Skipping empty regional route mesh: " + route_name)
            continue

        var road := MeshInstance3D.new()
        road.name = route_name + "_" + str(segment)
        road.mesh = road_mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = route_color
        mat.roughness = 0.95
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        road.material_override = mat
        road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        world_root.add_child(road)


func _build_regional_city_cluster(world_root: Node3D, terrain: Node3D, city_name: String, longitude: float, latitude: float, density: float) -> void:
    var root := Node3D.new()
    root.name = "RegionalCity_" + city_name
    root.position = _regional_world_position(longitude, latitude, terrain)
    world_root.add_child(root)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.40, 0.48, 0.49)
    mat.roughness = 0.88
    for i in range(9):
        var angle := TAU * float(i) / 9.0
        var radius := (1800.0 + float(i % 3) * 1100.0) * density
        var height := (420.0 + float((i * 173) % 620)) * density
        var block := MeshInstance3D.new()
        block.name = city_name + "_Block_" + str(i)
        var mesh := BoxMesh.new()
        mesh.size = Vector3(520.0 * density, height, 620.0 * density)
        block.mesh = mesh
        block.position = Vector3(cos(angle) * radius, height * 0.5 + 80.0, sin(angle) * radius)
        block.material_override = mat
        block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(block)


func _build_regional_hill_mass(world_root: Node3D, terrain: Node3D) -> void:
    var root := Node3D.new()
    root.name = "RegionalRajgirHillMass"
    world_root.add_child(root)

    # Approximate ridgelines around the Rajgir hill basin. The paths are
    # orientation geometry over the regional DEM, not surveyed ridge vectors.
    _build_regional_ridge(root, terrain, "RajgirNorthRidge", [
        Vector2(85.355, 25.075), Vector2(85.385, 25.065), Vector2(85.415, 25.052),
        Vector2(85.445, 25.055), Vector2(85.475, 25.070)
    ], 4200.0, 680.0, Color(0.34, 0.40, 0.31))
    _build_regional_ridge(root, terrain, "RajgirCentralRidge", [
        Vector2(85.345, 25.025), Vector2(85.375, 25.018), Vector2(85.405, 25.025),
        Vector2(85.435, 25.038), Vector2(85.465, 25.035)
    ], 5200.0, 980.0, Color(0.29, 0.36, 0.28))
    _build_regional_ridge(root, terrain, "RajgirSouthRidge", [
        Vector2(85.365, 24.985), Vector2(85.395, 24.995), Vector2(85.425, 25.005),
        Vector2(85.455, 25.000), Vector2(85.485, 25.012)
    ], 3600.0, 620.0, Color(0.37, 0.41, 0.32))


func _build_regional_ridge(parent: Node3D, terrain: Node3D, ridge_name: String, geo_points: Array[Vector2], ridge_width: float, ridge_height: float, ridge_color: Color) -> void:
    if geo_points.size() < 2:
        return

    # Interpolate each geographic segment so the ridge mesh follows a smooth
    # polyline instead of a chain of isolated spherical hill props.
    var samples: Array[Vector2] = []
    for segment in range(geo_points.size() - 1):
        for step in range(4):
            samples.append(geo_points[segment].lerp(geo_points[segment + 1], float(step) / 4.0))
    samples.append(geo_points[geo_points.size() - 1])

    var cross_section := [-1.0, -0.55, 0.0, 0.55, 1.0]
    var crest_profile := [0.0, 0.42, 1.0, 0.42, 0.0]
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

    for i in range(samples.size()):
        var center := _regional_world_position(samples[i].x, samples[i].y, terrain)
        var previous := _regional_world_position(samples[maxi(0, i - 1)].x, samples[maxi(0, i - 1)].y, terrain)
        var next := _regional_world_position(samples[mini(samples.size() - 1, i + 1)].x, samples[mini(samples.size() - 1, i + 1)].y, terrain)
        var tangent := Vector2(next.x - previous.x, next.z - previous.z).normalized()
        var side: Vector2 = Vector2(-tangent.y, tangent.x)
        var taper := minf(1.0, minf(float(i + 1) / 3.0, float(samples.size() - i) / 3.0))
        for cross_index in range(cross_section.size()):
            var cross_value: float = float(cross_section[cross_index])
            var crest_value: float = float(crest_profile[cross_index])
            var offset: Vector2 = side * cross_value * ridge_width * 0.5
            var local_x: float = center.x + offset.x
            var local_z: float = (center.z + offset.y) / 0.888
            var ground_y: float = float(terrain.call("get_height_at_local_position", local_x, local_z))
            var raised_crest: float = ridge_height * crest_value * taper
            surface.add_vertex(Vector3(local_x, ground_y + raised_crest + 35.0, center.z + offset.y))

    var columns := cross_section.size()
    for row in range(samples.size() - 1):
        for column in range(columns - 1):
            var a := row * columns + column
            var b := a + 1
            var d := a + columns
            var e := d + 1
            # Godot's generated face normals use this winding for the
            # top-facing ridge surface (cross-section before forward row).
            surface.add_index(a)
            surface.add_index(d)
            surface.add_index(b)
            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(e)
    surface.generate_normals()

    var ridge_mesh := surface.commit()
    if ridge_mesh == null or ridge_mesh.get_surface_count() == 0:
        push_warning("Skipping empty regional ridge mesh: " + ridge_name)
        return
    var ridge := MeshInstance3D.new()
    ridge.name = ridge_name
    ridge.mesh = ridge_mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = ridge_color
    material.roughness = 1.0
    ridge.material_override = material
    ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(ridge)


func _map_point(world_x: float, world_z: float) -> Vector2:
    var center := satellite_center if (not expanded or satellite_mode) else Vector2.ZERO
    return Vector2(
        map_rect.position.x + (world_x - center.x + world_extent) / (world_extent * 2.0) * map_rect.size.x,
        map_rect.position.y + (world_z - center.y + world_extent) / (world_extent * 2.0) * map_rect.size.y
    )


func _draw() -> void:
    var outer := Rect2(Vector2.ZERO, size)
    draw_rect(outer, Color(0.015, 0.02, 0.025, 0.97), true)
    draw_rect(outer, Color(0.72, 0.78, 0.74, 0.9), false, 2.0)

    if expanded:
        if satellite_mode:
            _draw_satellite_map()
        else:
            _draw_bihar_overview()
    else:
        _draw_bihta_minimap()


func _draw_local_safe_zone_overlay() -> void:
    if not is_instance_valid(safe_zone) or not safe_zone.has_method("get_zone_snapshot"):
        return
    var snapshot: Dictionary = safe_zone.call("get_zone_snapshot")
    var center_world: Vector3 = snapshot["center"]
    var radius := float(snapshot["radius"])
    var center := _map_point(center_world.x, center_world.z)
    var rx := radius / (world_extent * 2.0) * map_rect.size.x
    var ry := radius / (world_extent * 2.0) * map_rect.size.y
    var points := PackedVector2Array()
    for i in range(64):
        var angle := TAU * float(i) / 64.0
        points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
    draw_colored_polygon(points, Color(0.12, 0.82, 0.42, 0.10))
    draw_polyline(points, Color(0.24, 1.0, 0.58, 0.96), 2.0, true)
    draw_circle(center, 3.0, Color(0.32, 1.0, 0.62, 0.95))
    var phase_text := "FINAL" if bool(snapshot["final"]) else "ZONE %d" % int(snapshot["phase"])
    draw_string(ThemeDB.fallback_font, center + Vector2(6.0, -7.0), "%s  %dM" % [phase_text, int(round(radius))], HORIZONTAL_ALIGNMENT_LEFT, 100, 9, Color(0.72, 1.0, 0.82))


func _draw_bihta_minimap() -> void:
    world_extent = 100.0
    map_rect = Rect2(Vector2(5, 5), size - Vector2(10, 10))
    var focus := Vector3.ZERO
    if is_instance_valid(player):
        focus = player.global_position
        satellite_center = Vector2(focus.x, focus.z)
    else:
        satellite_center = Vector2.ZERO
    world_extent = 140.0
    if terrain_viewport != null and terrain_camera != null:
        var exaggerated_focus_y := focus.y * 12.0
        terrain_camera.size = 280.0
        terrain_camera.position = Vector3(focus.x, exaggerated_focus_y + 300.0, focus.z + 210.0)
        terrain_camera.look_at(Vector3(focus.x, exaggerated_focus_y, focus.z), Vector3.UP)
        draw_texture_rect(terrain_viewport.get_texture(), map_rect, false, Color.WHITE)
        draw_rect(map_rect, Color(0.80, 0.90, 0.86, 0.9), false, 1.5)
    else:
        draw_rect(map_rect, BG, true)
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

    _draw_local_safe_zone_overlay()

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
    draw_string(ThemeDB.fallback_font, Vector2(22, 32), ("BIHAR / REGIONAL 3D TERRAIN" if regional_3d_mode else "BIHTA / AMHARA  •  SATELLITE MAP"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(22, 55), ("COPERNICUS DEM  •  BIHAR REGIONAL RELIEF" if regional_3d_mode else ("COPERNICUS DEM  •  6 KM BIHTA AREA  •  RELIEF ENHANCED FOR DISPLAY" if terrain_3d_mode else "COPERNICUS SENTINEL-2  •  6 KM AREA  •  NORTH UP")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.78, 0.88, 0.82))
    var map_side := minf(size.x - 36.0, size.y - 210.0)
    map_rect = Rect2(Vector2((size.x - map_side) * 0.5, 70), Vector2(map_side, map_side))
    # Centre the image crop on the live player and expose 1x / 2x / 4x zoom.
    satellite_center = Vector2.ZERO
    if is_instance_valid(player):
        satellite_center = Vector2(player.global_position.x, player.global_position.z)
    world_extent = (250000.0 if regional_3d_mode else 3000.0) / float(satellite_zoom)
    if regional_3d_mode and regional_terrain_camera != null:
        regional_terrain_camera.size = 540000.0 / float(satellite_zoom)
    elif terrain_camera != null:
        terrain_camera.size = 6000.0 / float(satellite_zoom)
        var focus_height := 0.0
        if is_instance_valid(player):
            focus_height = player.global_position.y * 12.0
        terrain_camera.position = Vector3(satellite_center.x, focus_height + 3200.0, satellite_center.y + 2600.0)
        terrain_camera.look_at(Vector3(satellite_center.x, focus_height, satellite_center.y), Vector3.UP)
    if regional_3d_mode and regional_terrain_viewport != null:
        draw_texture_rect(regional_terrain_viewport.get_texture(), map_rect, false, Color.WHITE)
    elif terrain_3d_mode and terrain_viewport != null:
        draw_texture_rect(terrain_viewport.get_texture(), map_rect, false, Color.WHITE)
    elif satellite_texture != null:
        var source_size := Vector2(float(satellite_texture.get_width()), float(satellite_texture.get_height())) / float(satellite_zoom)
        var source_origin := Vector2(
            (satellite_center.x + 3000.0) / 6000.0 * satellite_texture.get_width() - source_size.x * 0.5,
            (satellite_center.y + 3000.0) / 6000.0 * satellite_texture.get_height() - source_size.y * 0.5
        )
        source_origin.x = clampf(source_origin.x, 0.0, float(satellite_texture.get_width()) - source_size.x)
        source_origin.y = clampf(source_origin.y, 0.0, float(satellite_texture.get_height()) - source_size.y)
        draw_texture_rect_region(satellite_texture, map_rect, Rect2(source_origin, source_size), Color.WHITE, false)
    else:
        draw_rect(map_rect, Color(0.12, 0.16, 0.14, 1.0), true)
        draw_string(ThemeDB.fallback_font, map_rect.position + Vector2(20, 40), "SATELLITE IMAGE NOT INSTALLED", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
    draw_rect(map_rect, Color(0.92, 0.96, 0.92, 0.9), false, 2.0)
    if not regional_3d_mode:
        _draw_local_safe_zone_overlay()
    # North arrow and a scale bar are tied to the current zoom level.
    draw_string(ThemeDB.fallback_font, map_rect.position + Vector2(12, 24), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
    draw_line(map_rect.position + Vector2(19, 32), map_rect.position + Vector2(19, 53), Color.WHITE, 2.0)
    draw_colored_polygon(PackedVector2Array([map_rect.position + Vector2(19, 27), map_rect.position + Vector2(13, 38), map_rect.position + Vector2(25, 38)]), Color.WHITE)
    var scale_distance := 50000.0 if regional_3d_mode else 1000.0
    var scale_width := map_rect.size.x * scale_distance / (world_extent * 2.0)
    var scale_start := map_rect.position + Vector2(12, map_rect.size.y - 14)
    draw_line(scale_start, scale_start + Vector2(scale_width, 0), Color.WHITE, 3.0)
    draw_line(scale_start + Vector2(0, -5), scale_start + Vector2(0, 5), Color.WHITE, 2.0)
    draw_line(scale_start + Vector2(scale_width, -5), scale_start + Vector2(scale_width, 5), Color.WHITE, 2.0)
    draw_string(ThemeDB.fallback_font, scale_start + Vector2(0, -8), ("50 KM" if regional_3d_mode else "1 KM"), HORIZONTAL_ALIGNMENT_LEFT, 60, 10, Color.WHITE)

    # The imagery is the real Bihta-Amhara satellite crop. The gameplay pin is
    # deliberately marked as an approximate local start area, not a surveyed POI.
    var player_pos := _map_point(satellite_center.x, satellite_center.y)
    if regional_3d_mode:
        var player_geo := _bihta_local_to_geo(player.global_position) if is_instance_valid(player) else Vector2(84.87, 25.557)
        player_pos = _regional_geo_to_screen(player_geo.x, player_geo.y)
        _draw_regional_poi("BIHTA / AMHARA", 84.87, 25.557, Color(1.0, 0.34, 0.32))
    if not regional_3d_mode:
        draw_circle(player_pos, 8.0, Color(0.04, 0.04, 0.04, 0.9))
        draw_circle(player_pos, 5.0, ACCENT)
        draw_string(ThemeDB.fallback_font, player_pos + Vector2(10, -8), ("YOU" if is_instance_valid(player) else "BIHTA START AREA"), HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color.WHITE)
        if is_instance_valid(player):
            var heading := -player.global_rotation.y
            var heading_tip := player_pos + Vector2(sin(heading), -cos(heading)) * 14.0
            draw_line(player_pos, heading_tip, Color.WHITE, 2.5)
    if regional_3d_mode:
        _draw_regional_poi("PATNA", 85.1376, 25.5941, Color(1.0, 0.72, 0.30))
        _draw_regional_poi("VAISHALI", 85.13, 25.99, Color(0.92, 0.76, 0.38))
        _draw_regional_poi("NALANDA", 85.44, 25.135, Color(0.82, 0.72, 0.48))
        _draw_regional_poi("RAJGIR", 85.42, 25.03, Color(0.76, 0.72, 0.58))
        _draw_regional_poi("BODH GAYA", 84.99, 24.696, Color(0.70, 0.78, 0.60))
        _draw_regional_poi("SASARAM", 84.03, 24.95, Color(0.86, 0.68, 0.42))
    if is_instance_valid(player) and not regional_3d_mode:
        var live_pos := _map_point(player.global_position.x, player.global_position.z)
        draw_circle(live_pos, 4.0, Color.WHITE)
        draw_circle(live_pos, 2.5, ACCENT)
        var heading := -player.global_rotation.y
        var tip := live_pos + Vector2(sin(heading), -cos(heading)) * 9.0
        draw_line(live_pos, tip, Color.WHITE, 2.0)

    draw_string(ThemeDB.fallback_font, Vector2(22, size.y - 48), ("BIHAR REGIONAL 3D RELIEF  •  OVERVIEW ONLY" if regional_3d_mode else ("LOCAL BIHTA 3D RELIEF  •  NOT FULL BIHAR DEM" if terrain_3d_mode else "SENTINEL-2 SATELLITE IMAGERY")) + "  •  1x / 2x / 4x", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.95, 0.92))
    if is_instance_valid(player):
        _draw_live_player_telemetry(Vector2(22, size.y - 24))
    draw_rect(Rect2(size.x - 190, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 175, map_rect.end.y + 41), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_rect(Rect2(size.x - 120, map_rect.end.y + 14, 58, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 103, map_rect.end.y + 41), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 250, map_rect.end.y + 41), "%dx" % satellite_zoom, HORIZONTAL_ALIGNMENT_LEFT, 60, 12, Color.WHITE)
    draw_rect(Rect2(12, 12, 130, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(22, 39), ("REGION 3D" if regional_3d_mode else "BIHAR 3D"), HORIZONTAL_ALIGNMENT_LEFT, 115, 13, Color.WHITE)
    draw_rect(Rect2(size.x - 390, 12, 138, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 380, 39), ("SATELLITE" if terrain_3d_mode else "3D TERRAIN"), HORIZONTAL_ALIGNMENT_LEFT, 125, 13, Color.WHITE)
    draw_rect(Rect2(size.x - 236, 12, 158, 42), Color(0.12, 0.22, 0.18, 0.96), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 222, 39), "BIHAR OVERVIEW", HORIZONTAL_ALIGNMENT_LEFT, 145, 14, Color.WHITE)
    draw_rect(Rect2(size.x - 62, 12, 46, 42), Color(0.55, 0.08, 0.12, 0.95), true)
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 49, 41), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)


func _draw_regional_poi(label: String, longitude: float, latitude: float, color: Color) -> void:
    # Regional DEM bounds: 83–88 E, 24–28 N. These are orientation markers.
    var p := map_rect.position + Vector2((longitude - 83.0) / 5.0, (28.0 - latitude) / 4.0) * map_rect.size
    draw_circle(p, 4.0, color)
    draw_string(ThemeDB.fallback_font, p + Vector2(7, -5), label, HORIZONTAL_ALIGNMENT_LEFT, 100, 10, Color.WHITE)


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

    _draw_bihar_map_layers()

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


func _draw_bihar_map_layers() -> void:
    # Stylized topographic contour bands.
    for band in range(5):
        var y := -0.78 + float(band) * 0.36
        var contour := PackedVector2Array()
        for step in range(9):
            var x := -0.82 + float(step) * 0.205
            contour.append(_overview_point(x, y + sin(float(step) * 0.9 + float(band)) * 0.035))
        draw_polyline(contour, Color(0.34, 0.52, 0.39, 0.22), 1.0, true)

    # District separators.
    var separators := [
        [Vector2(-0.34, -0.82), Vector2(-0.26, -0.42), Vector2(-0.24, -0.02), Vector2(-0.34, 0.40), Vector2(-0.38, 0.78)],
        [Vector2(0.12, -0.82), Vector2(0.08, -0.42), Vector2(0.16, -0.08), Vector2(0.28, 0.30), Vector2(0.22, 0.76)],
        [Vector2(-0.72, -0.28), Vector2(-0.30, -0.22), Vector2(0.12, -0.28), Vector2(0.60, -0.34)]
    ]
    for separator in separators:
        var line := PackedVector2Array()
        for point in separator:
            line.append(_overview_point(point.x, point.y))
        draw_polyline(line, Color(0.65, 0.78, 0.62, 0.30), 1.0, true)

    # Main roads: dark casing with a warm paved centre.
    _draw_bihar_road([Vector2(-0.78, 0.20), Vector2(-0.52, 0.08), Vector2(-0.24, -0.02), Vector2(0.12, 0.06), Vector2(0.48, 0.22), Vector2(0.72, 0.44)], 4.0)
    _draw_bihar_road([Vector2(-0.62, -0.72), Vector2(-0.42, -0.42), Vector2(-0.24, -0.02), Vector2(0.06, -0.28), Vector2(0.40, 0.12), Vector2(0.50, 0.70)], 3.0)
    _draw_bihar_road([Vector2(-0.76, 0.58), Vector2(-0.42, 0.36), Vector2(-0.12, 0.18), Vector2(0.30, 0.12), Vector2(0.60, 0.30)], 2.0)

    # Bihta-Patna rail corridor.
    var rail := PackedVector2Array([_overview_point(-0.78, 0.30), _overview_point(-0.52, 0.17), _overview_point(-0.24, 0.02), _overview_point(0.10, 0.00)])
    draw_polyline(rail, Color(0.10, 0.11, 0.12, 0.95), 3.0, true)
    draw_polyline(rail, Color(0.78, 0.78, 0.68, 0.9), 1.0, true)

    # Forest patches.
    for patch in [Vector2(-0.66, -0.62), Vector2(-0.54, -0.52), Vector2(0.62, -0.58), Vector2(-0.82, 0.42), Vector2(0.70, 0.58)]:
        var center := _overview_point(patch.x, patch.y)
        draw_circle(center, 13.0, Color(0.12, 0.32, 0.20, 0.45))
        draw_circle(center + Vector2(8, -5), 7.0, Color(0.18, 0.40, 0.23, 0.48))
        draw_circle(center + Vector2(-7, 6), 6.0, Color(0.20, 0.43, 0.25, 0.42))

    # Rajgir and Rohtas hill symbols.
    for hill in [Vector2(0.52, 0.30), Vector2(0.58, 0.38), Vector2(0.44, 0.34), Vector2(-0.72, 0.52), Vector2(-0.62, 0.58)]:
        var p := _overview_point(hill.x, hill.y)
        var peak := PackedVector2Array([p + Vector2(-10, 7), p + Vector2(0, -10), p + Vector2(11, 7)])
        draw_colored_polygon(peak, Color(0.48, 0.48, 0.39, 0.85))
        draw_polyline(peak, Color(0.78, 0.76, 0.62), 1.0, true)

    # Settlement blocks around the larger towns.
    for city in [Vector2(-0.24, -0.02), Vector2(-0.55, 0.02), Vector2(0.40, 0.12), Vector2(0.50, 0.70)]:
        var center := _overview_point(city.x, city.y)
        for row in range(3):
            for column in range(4):
                var block := Rect2(center + Vector2(float(column - 2) * 6.0, float(row - 1) * 6.0), Vector2(3.0, 3.0))
                draw_rect(block, Color(0.70, 0.65, 0.48, 0.65), true)


func _draw_bihar_road(points: Array, width: float) -> void:
    var path := PackedVector2Array()
    for point in points:
        path.append(_overview_point(point.x, point.y))
    draw_polyline(path, Color(0.10, 0.12, 0.11, 0.95), width + 2.0, true)
    draw_polyline(path, Color(0.72, 0.61, 0.40, 0.92), width, true)
    draw_polyline(path, Color(0.93, 0.82, 0.60, 0.65), 1.0, true)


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