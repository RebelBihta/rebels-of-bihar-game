extends Node3D
## Phase 1 test map: a small "Bihta-inspired" training ground built entirely from code
## (road, railway + station, village, industrial yard, fictional tech base, test obstacles).
## All shapes are placeholders; final modular map chunks come in Phase 3.

const PlayerScript := preload("res://scripts/player/player.gd")
const TouchControlsScript := preload("res://scripts/ui/touch_controls.gd")
const UIStyle := preload("res://scripts/ui/ui_style.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const TrainingTargetScript := preload("res://scripts/combat/training_target.gd")
const EnemyBotScript := preload("res://scripts/combat/enemy_bot.gd")
const LootPickupScript := preload("res://scripts/inventory/loot_pickup.gd")
const SafeZoneScript := preload("res://scripts/battle_royale/safe_zone.gd")
const MatchFlowScript := preload("res://scripts/battle_royale/match_flow.gd")
const MatchRulesScript := preload("res://scripts/battle_royale/match_rules.gd")
const VehicleControllerScript := preload("res://scripts/vehicles/vehicle_controller.gd")
const CombatReticleScript := preload("res://scripts/ui/combat_reticle.gd")
const EnemyDirectionIndicatorScript := preload("res://scripts/ui/enemy_direction_indicator.gd")
const BattleMapScript := preload("res://scripts/ui/battle_map.gd")
const BiharTerrainScript := preload("res://scripts/world/bihar_heightmap_terrain.gd")
const MENU_SCENE := "res://scenes/boot/main_menu.tscn"
const SPAWN := Vector3(0.0, 1.0, 12.0)

var player
var touch
var info_label: Label
var weapon_label: Label
var hit_label: Label
var stats_label: Label
var zone_label: Label
var battle_map
var terrain_instance
var safe_zone
var match_flow
var match_status_label: Label
var match_button: Button
var queue_mode_option: OptionButton
var revive_button: Button
var squad_command_option: OptionButton
var share_medkit_button: Button
var self_revive_button: Button
var aim_button: Button
var game_over_crown: Label
var game_over_title: Label
var game_over_tagline: Label
var game_over_subtitle: Label
var vehicle
var drive_button: Button
var loadout_button: Button
var loadout_panel: PanelContainer
var loadout_label: Label
var backpack_button: Button
var backpack_panel: PanelContainer
var backpack_label: Label
var medkit_button: Button
var armor_button: Button
var drop_button: Button
var parachute_button: Button
var pause_layer: CanvasLayer
var game_over_layer: CanvasLayer
var occupied: Array[Rect2] = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
    # This node keeps running while paused so Esc can resume; the player is PAUSABLE.
    process_mode = Node.PROCESS_MODE_ALWAYS
    rng.seed = 801103
    AudioManager.start_ambience()
    _build_environment()
    _build_world()
    _build_training_targets()
    _build_loot_pickups()
    _spawn_player()
    _build_enemy_bots()
    _build_vehicle()
    _build_safe_zone()
    _build_match_flow()
    _build_hud()
    _build_pause_menu()
    _apply_mouse_mode()


# ---------------------------------------------------------------- environment

func _build_environment() -> void:
    var q: int = GameSettings.graphics_quality

    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.22, 0.42, 0.72)
    sky_mat.sky_horizon_color = Color(0.78, 0.82, 0.86)
    sky_mat.ground_horizon_color = Color(0.7, 0.72, 0.7)
    sky_mat.ground_bottom_color = Color(0.3, 0.33, 0.28)
    var sky := Sky.new()
    sky.sky_material = sky_mat

    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = [0.65, 0.85, 1.0][q]
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    # Compatibility-renderer friendly atmosphere; avoid Forward+-only effects.
    env.adjustment_enabled = true
    env.adjustment_brightness = [0.96, 1.0, 1.02][q]
    env.adjustment_contrast = [1.04, 1.08, 1.1][q]
    env.adjustment_saturation = [0.92, 1.0, 1.05][q]
    env.glow_enabled = q >= 1
    env.glow_intensity = 0.35 if q == 1 else 0.55
    env.glow_strength = 0.65
    env.glow_bloom = 0.08
    if q >= 1:
        env.fog_enabled = true
        env.fog_light_color = Color(0.68, 0.76, 0.84)
        env.fog_density = 0.0018 if q == 1 else 0.0022
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_color = Color(1.0, 0.96, 0.88)
    sun.light_energy = [1.0, 1.2, 1.35][q]
    sun.shadow_enabled = q > 0
    sun.directional_shadow_max_distance = [45.0, 85.0, 120.0][q]
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
    sun.shadow_bias = 0.06
    sun.shadow_normal_bias = 1.5
    add_child(sun)


# ---------------------------------------------------------------- helpers

func _mat(color: Color, emissive: bool = false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.9
    if emissive:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = 2.0
    return m


func _box(pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, footprint: bool = false, emissive: bool = false) -> Node3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = _mat(color, emissive)
    var root: Node3D
    if collide:
        var body := StaticBody3D.new()
        var cs := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        cs.shape = shape
        body.add_child(cs)
        root = body
    else:
        root = Node3D.new()
    root.add_child(mi)
    var placed_position := pos
    placed_position.y += _terrain_height_at(pos.x, pos.z)
    root.position = placed_position
    root.rotation_degrees = rot_deg
    add_child(root)
    if footprint:
        occupied.append(Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z))
    return root


func _label(text: String, pos: Vector3) -> void:
    var l := Label3D.new()
    l.text = text
    var label_position := pos
    label_position.y += _terrain_height_at(pos.x, pos.z)
    l.position = label_position
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.font_size = 64
    l.pixel_size = 0.01
    l.outline_size = 12
    l.modulate = Color(1, 0.85, 0.85)
    add_child(l)


# ---------------------------------------------------------------- world

func _terrain_height_at(x: float, z: float) -> float:
    if terrain_instance != null and terrain_instance.has_method("get_height_at_local_position"):
        return terrain_instance.get_height_at_local_position(x, z)
    return 0.0


## Builds a subdivided east-west surface whose vertices follow the sampled DEM.
## Used for roads and other long, shallow surfaces that must not remain flat.
func _terrain_strip_x(node_name: String, center_x: float, center_z: float, length: float, width: float, material: Material, y_offset: float = 0.03, segments: int = 64) -> MeshInstance3D:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var safe_segments := maxi(2, segments)
    for i in range(safe_segments + 1):
        var t := float(i) / float(safe_segments)
        var x := center_x - length * 0.5 + t * length
        for side: float in [-1.0, 1.0]:
            var z: float = center_z + side * width * 0.5
            surface.add_vertex(Vector3(x, _terrain_height_at(x, z) + y_offset, z))
    for i in range(safe_segments):
        var a := i * 2
        var b := a + 1
        var c := a + 2
        var d := a + 3
        surface.add_index(a)
        surface.add_index(c)
        surface.add_index(b)
        surface.add_index(b)
        surface.add_index(c)
        surface.add_index(d)
    surface.generate_normals()
    var strip_mesh := surface.commit()
    if strip_mesh == null:
        return null
    var strip := MeshInstance3D.new()
    strip.name = node_name
    strip.mesh = strip_mesh
    strip.material_override = material
    strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(strip)
    return strip


## Builds a terrain-conforming rectangular surface and matching static collision.
## The returned visual and collision share the same generated triangle mesh.
func _terrain_patch_xz(node_name: String, center_x: float, center_z: float, width: float, length: float, material: Material, y_offset: float = 0.05, segments_x: int = 12, segments_z: int = 18) -> MeshInstance3D:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sx := maxi(2, segments_x)
    var sz := maxi(2, segments_z)
    for iz in range(sz + 1):
        var tz := float(iz) / float(sz)
        var z := center_z - length * 0.5 + tz * length
        for ix in range(sx + 1):
            var tx := float(ix) / float(sx)
            var x := center_x - width * 0.5 + tx * width
            surface.add_vertex(Vector3(x, _terrain_height_at(x, z) + y_offset, z))
    for iz in range(sz):
        for ix in range(sx):
            var a := iz * (sx + 1) + ix
            var b := a + 1
            var c := a + sx + 1
            var d := c + 1
            surface.add_index(a)
            surface.add_index(c)
            surface.add_index(b)
            surface.add_index(b)
            surface.add_index(c)
            surface.add_index(d)
    surface.generate_normals()
    var patch_mesh := surface.commit()
    if patch_mesh == null:
        return null
    var visual := MeshInstance3D.new()
    visual.name = node_name
    visual.mesh = patch_mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(visual)

    var collision_body := StaticBody3D.new()
    collision_body.name = node_name + "Collision"
    var collision := CollisionShape3D.new()
    collision.shape = patch_mesh.create_trimesh_shape()
    collision_body.add_child(collision)
    add_child(collision_body)
    return visual


## Adds a DEM-sampled foundation pad under a structure footprint.
## The pad is subdivided so sloped ground does not leave large gaps under the building.
func _terrain_foundation_base_y(center_x: float, center_z: float, width: float, length: float) -> float:
    var highest := -INF
    for z_side in [-0.5, 0.0, 0.5]:
        for x_side in [-0.5, 0.0, 0.5]:
            highest = maxf(highest, _terrain_height_at(center_x + width * x_side, center_z + length * z_side))
    return highest + 0.12


func _add_vertical_support(node_name: String, x: float, z: float, top_y: float, width: float, material: Material) -> void:
    var ground_y := _terrain_height_at(x, z)
    var height := top_y - ground_y
    if height <= 0.08:
        return
    var body := StaticBody3D.new()
    body.name = node_name
    body.position = Vector3(x, ground_y + height * 0.5, z)
    var mesh := BoxMesh.new()
    mesh.size = Vector3(width, height, width)
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    body.add_child(visual)
    var shape := BoxShape3D.new()
    shape.size = mesh.size
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    add_child(body)


func _box_at_foundation_base(pos: Vector3, size: Vector3, color: Color, base_y: float, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, footprint: bool = false, emissive: bool = false) -> Node3D:
    var adjusted := pos
    adjusted.y += base_y - _terrain_height_at(pos.x, pos.z)
    return _box(adjusted, size, color, rot_deg, collide, footprint, emissive)


func _terrain_foundation(node_name: String, center_x: float, center_z: float, width: float, length: float, thickness: float = 0.22, segments: int = 8) -> MeshInstance3D:
    var top := _terrain_patch_xz(node_name, center_x, center_z, width, length, _mat(Color(0.34, 0.33, 0.30)), 0.035, segments, segments)
    if top == null:
        return null
    top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var base_y := _terrain_foundation_base_y(center_x, center_z, width, length)
    top.set_meta("foundation_top_y", base_y)

    # Level cap slab and terrain-cut piers support flat building footprints on slopes.
    var slab := BoxMesh.new()
    slab.size = Vector3(width, maxf(0.12, thickness), length)
    var slab_body := StaticBody3D.new()
    slab_body.name = node_name + "LevelCap"
    slab_body.position = Vector3(center_x, base_y - slab.size.y * 0.5, center_z)
    var slab_visual := MeshInstance3D.new()
    slab_visual.mesh = slab
    slab_visual.material_override = _mat(Color(0.38, 0.37, 0.34))
    slab_body.add_child(slab_visual)
    var slab_shape := BoxShape3D.new()
    slab_shape.size = slab.size
    var slab_collision := CollisionShape3D.new()
    slab_collision.shape = slab_shape
    slab_body.add_child(slab_collision)
    add_child(slab_body)

    var support_material := _mat(Color(0.39, 0.38, 0.35))
    # Support the full perimeter, not only the four corners. This gives long
    # platforms and buildings intermediate piers wherever the DEM falls away.
    var support_spacing := 4.0
    var x_steps := maxi(1, int(ceil(width / support_spacing)))
    var z_steps := maxi(1, int(ceil(length / support_spacing)))
    for ix in range(x_steps + 1):
        var px := lerpf(center_x - width * 0.5 + 0.35, center_x + width * 0.5 - 0.35, float(ix) / float(x_steps))
        for z_side in [-1.0, 1.0]:
            var pz := center_z + float(z_side) * (length * 0.5 - 0.35)
            _add_vertical_support(node_name + "PerimeterSupport_%d_%d" % [ix, int(z_side + 1.0)], px, pz, base_y - 0.04, 0.55, support_material)
    for iz in range(1, z_steps):
        var pz := lerpf(center_z - length * 0.5 + 0.35, center_z + length * 0.5 - 0.35, float(iz) / float(z_steps))
        for x_side in [-1.0, 1.0]:
            var px := center_x + float(x_side) * (width * 0.5 - 0.35)
            _add_vertical_support(node_name + "PerimeterSupport_%d_%d" % [x_steps + int(x_side + 1.0), iz + 1], px, pz, base_y - 0.04, 0.55, support_material)
    return top


func _build_world() -> void:
    # Ground (200 x 200 m) + invisible boundary walls.
    # World-space procedural shader adds layered grass/soil variation without texture downloads.
    var ground
    var terrain_data_available := ResourceLoader.exists("res://assets/maps/bihar/bihta_dem.png")
    if terrain_data_available:
        var terrain := BiharTerrainScript.new()
        terrain.name = "BiharUnifiedDEMDrivenTerrain"
        # Real geographic span and vertical relief are loaded from the DEM metadata.
        terrain.grid_resolution = 257
        terrain.generate_collision = true
        add_child(terrain)
        terrain_instance = terrain
        # A real DEM controls the ground when the processed raster is present.
    else:
        ground = _box(Vector3(0, -0.5, 0), Vector3(200, 1, 200), Color(0.36, 0.45, 0.22))
        var ground_shader := load("res://shaders/bihta_ground.gdshader") as Shader
        if ground_shader != null:
            var ground_material := ShaderMaterial.new()
            ground_material.shader = ground_shader
            ground.get_child(1).material_override = ground_material
    var invisible := Color(0, 0, 0)
    for s in [-1, 1]:
        var world_edge := 2990.0
        var wall_x := _box(Vector3(world_edge * s, 12, 0), Vector3(20, 24, 6000), invisible)
        wall_x.get_child(1).visible = false
        var wall_z := _box(Vector3(0, 12, world_edge * s), Vector3(6000, 24, 20), invisible)
        wall_z.get_child(1).visible = false

    # Removed flat cosmetic field slabs: on DEM slopes they floated above the
    # sampled ground and looked like detached terrain islands. The terrain
    # shader now supplies natural ground variation without extra overlay planes.

    # One shared battlefield: Bihta is the western deployment district;
    # every other Bihar landmark is placed in the same connected 6 km world.
    _build_road()
    _build_railway_and_station()
    _build_village()
    _build_bihta_market()
    _build_canal_bridge()
    _build_industrial_yard()
    _build_tech_base()
    _build_combat_cover()
    _build_test_obstacles()
    _build_trees()
    _build_environment_details()
    _build_bihta_outskirts()
    _build_bihar_connected_world()


## Builds a distinct local combat arena around the selected Bihar landmark.
## Each arena uses its own 6 km Copernicus DEM + Sentinel-2 crop loaded by the terrain node.
func _build_selected_region_world() -> void:
    var region := str(GameSettings.selected_map_region)
    var asphalt := _mat(Color(0.12, 0.13, 0.14))
    var concrete := Color(0.43, 0.45, 0.44)
    _terrain_strip_x("RegionalMainRoad", 0.0, 0.0, 1600.0, 13.0, asphalt, 0.045, 160)
    _terrain_strip_x("RegionalCrossRoad", 0.0, 0.0, 1100.0, 10.0, asphalt, 0.05, 128)
    _build_combat_cover()
    _build_test_obstacles()
    _build_trees()
    _build_environment_details()
    match region:
        "PATNA":
            _label("PATNA  /  GANDHI MAIDAN DISTRICT", Vector3(0, 8, -260))
            _box(Vector3(0, 0, -240), Vector3(360, 1.2, 280), Color(0.24, 0.34, 0.25), Vector3.ZERO, false)
            # Wide Ganga water body and a traversable river crossing make the riverfront a real combat landmark.
            _box(Vector3(0, 0, 760), Vector3(2300, 2.0, 360), Color(0.08, 0.24, 0.34), Vector3.ZERO, false)
            _box(Vector3(0, 0, 760), Vector3(900, 7.0, 22), Color(0.34, 0.36, 0.38), Vector3.ZERO, true)
            for row in range(3):
                for column in range(5):
                    var x := (float(column) - 2.0) * 150.0
                    var z := -560.0 - float(row) * 145.0
                    _box(Vector3(x, 0, z), Vector3(52, 14 + float((row + column) % 4) * 5, 46), concrete)
            _box(Vector3(0, 0, 240), Vector3(520, 5, 24), Color(0.36, 0.38, 0.39), Vector3.ZERO, true)
            _label("GANGA RIVERFRONT  /  SETU APPROACH", Vector3(0, 18, 480))
        "VAISHALI":
            _label("VAISHALI  /  ASHOKA PILLAR", Vector3(0, 8, -230))
            var pillar_root := Node3D.new()
            pillar_root.position = Vector3(0, _terrain_height_at(0, -220), -220)
            add_child(pillar_root)
            _detail_cylinder(pillar_root, Vector3(0, 6.0, 0), 0.62, 12.0, Color(0.78, 0.68, 0.5), 0.15)
            _detail_cylinder(pillar_root, Vector3(0, 12.45, 0), 1.05, 0.9, Color(0.85, 0.77, 0.6), 0.1)
            for row in range(3):
                for column in range(4):
                    _box(Vector3((float(column) - 1.5) * 110.0, 0, -430.0 - float(row) * 100.0), Vector3(76, 16, 64), Color(0.48, 0.32, 0.22))
        "NALANDA":
            _label("NALANDA  /  ANCIENT MONASTERY COMPLEX", Vector3(0, 8, -280))
            for row in range(5):
                for column in range(6):
                    var height := 18.0 + float((row + column) % 4) * 5.0
                    _box(Vector3((float(column) - 2.5) * 105.0, 0, -360.0 - float(row) * 100.0), Vector3(72, height, 66), Color(0.52, 0.29, 0.19))
            _box(Vector3(0, 0, -560), Vector3(700, 1.0, 480), Color(0.31, 0.29, 0.25), Vector3.ZERO, false)
        "RAJGIR":
            _label("RAJGIR  /  HILLS & ROPEWAY", Vector3(0, 8, -300))
            var tower_root := Node3D.new()
            tower_root.position = Vector3(0, _terrain_height_at(0, -320), -320)
            add_child(tower_root)
            for index in range(5):
                var x := (float(index) - 2.0) * 145.0
                _detail_cylinder(tower_root, Vector3(x, 13.0, 0), 0.85, 26.0, Color(0.34, 0.38, 0.39), 0.4)
                _box(Vector3(x, 0, -320), Vector3(16, 2.0, 16), Color(0.75, 0.18, 0.15))
            _box(Vector3(0, 0, 260), Vector3(800, 2, 420), Color(0.22, 0.31, 0.2), Vector3.ZERO, false)
        "BODH_GAYA":
            _label("BODH GAYA  /  MAHABODHI TEMPLE", Vector3(0, 8, -260))
            for tier in range(6):
                var width := 48.0 - float(tier) * 5.0
                _box(Vector3(0, 4.0 + float(tier) * 8.0, -300), Vector3(width, 8.0, width), Color(0.66, 0.56, 0.42))
            _box(Vector3(0, 0, -300), Vector3(78, 4, 78), Color(0.42, 0.38, 0.31))
            for index in range(8):
                _box(Vector3((float(index) - 3.5) * 28.0, 0, -410), Vector3(12, 8, 12), Color(0.52, 0.47, 0.37))
        "SASARAM":
            _label("SASARAM  /  SHER SHAH SURI TOMB DISTRICT", Vector3(0, 8, -250))
            _box(Vector3(0, 0, -300), Vector3(86, 4, 86), Color(0.38, 0.34, 0.29))
            _box(Vector3(0, 24, -300), Vector3(34, 38, 34), Color(0.62, 0.47, 0.34))
            _box(Vector3(0, 45, -300), Vector3(28, 8, 28), Color(0.68, 0.57, 0.43))
            for side in [-1.0, 1.0]:
                _box(Vector3(side * 22.0, 15, -300), Vector3(5, 28, 5), Color(0.62, 0.47, 0.34))
            _box(Vector3(0, 0, -450), Vector3(180, 3, 42), Color(0.25, 0.33, 0.35), Vector3.ZERO, false)
        "ROHTAS":
            _label("ROHTAS  /  ROHTASGARH FORT", Vector3(0, 8, -250))
            _box(Vector3(0, 9, -430), Vector3(780, 18, 14), Color(0.39, 0.37, 0.33))
            _box(Vector3(0, 9, 350), Vector3(780, 18, 14), Color(0.39, 0.37, 0.33))
            _box(Vector3(-370, 9, -40), Vector3(14, 18, 780), Color(0.39, 0.37, 0.33))
            _box(Vector3(370, 9, -40), Vector3(14, 18, 780), Color(0.39, 0.37, 0.33))
            for side in [-1.0, 1.0]:
                _box(Vector3(side * 300.0, 0, -40), Vector3(36, 24, 36), Color(0.44, 0.41, 0.36))
        _:
            _label("BIHAR REGIONAL TRAINING ARENA", Vector3(0, 8, -240))



## All Bihar districts are combat POIs inside the same terrain, connected by roads.
## Coordinates are gameplay-compressed to fit one continuous 6 km battle-royale island.
func _build_bihar_connected_world() -> void:
    var asphalt := _mat(Color(0.12, 0.13, 0.14))
    var stone := Color(0.48, 0.43, 0.36)
    var concrete := Color(0.43, 0.45, 0.44)
    # Connected arterial roads and cross-links; no scene/map transitions.
    _terrain_strip_x("BiharGrandTrunkRoad", 0.0, 1050.0, 5200.0, 18.0, asphalt, 0.06, 220)
    var north_south := _terrain_strip_x("BiharNorthSouthHighway", 0.0, 0.0, 5200.0, 16.0, asphalt, 0.06, 220)
    north_south.rotation.y = PI * 0.5
    var east_link := _terrain_strip_x("BiharEastConnector", 0.0, -950.0, 3600.0, 12.0, asphalt, 0.05, 160)
    east_link.rotation.y = 0.22
    var west_link := _terrain_strip_x("BiharWestConnector", 0.0, 2050.0, 3600.0, 12.0, asphalt, 0.05, 160)
    west_link.rotation.y = -0.20

    # PATNA: Gandhi Maidan, city blocks, Ganga and bridge.
    _label("PATNA  /  GANDHI MAIDAN", Vector3(-1050, 10, -1050))
    _box(Vector3(-1050, 0, -1050), Vector3(330, 1.4, 260), Color(0.24, 0.34, 0.25), Vector3.ZERO, false)
    _box(Vector3(-1050, 0, -620), Vector3(1200, 2.0, 170), Color(0.08, 0.24, 0.34), Vector3.ZERO, false)
    _box(Vector3(-1050, 5, -620), Vector3(760, 8, 22), concrete)
    for row in range(3):
        for column in range(5):
            var px := -1350.0 + float(column) * 150.0
            var pz := -1330.0 - float(row) * 115.0
            _box(Vector3(px, 0, pz), Vector3(54, 18 + float((row + column) % 3) * 5, 48), concrete)

    # VAISHALI: Ashoka pillar and archaeological settlement.
    _label("VAISHALI  /  ASHOKA PILLAR", Vector3(850, 10, -2050))
    var vaishali := Node3D.new()
    vaishali.position = Vector3(850, _terrain_height_at(850, -2050), -2050)
    add_child(vaishali)
    _detail_cylinder(vaishali, Vector3.ZERO, 0.7, 15.0, Color(0.78, 0.68, 0.5), 0.15)
    _detail_cylinder(vaishali, Vector3(0, 8.0, 0), 1.05, 1.0, Color(0.85, 0.77, 0.6), 0.1)
    for row in range(2):
        for column in range(4):
            _box(Vector3(620.0 + float(column) * 115.0, 0, -2250.0 - float(row) * 105.0), Vector3(70, 13, 58), stone)

    # NALANDA: monastery ruins and courtyards.
    _label("NALANDA  /  ANCIENT UNIVERSITY", Vector3(1250, 10, -450))
    for row in range(4):
        for column in range(5):
            var h := 14.0 + float((row + column) % 4) * 4.0
            _box(Vector3(900.0 + float(column) * 105.0, 0, -650.0 - float(row) * 100.0), Vector3(68, h, 62), Color(0.52, 0.29, 0.19))
    _box(Vector3(1110, 0, -800), Vector3(620, 1.0, 420), Color(0.31, 0.29, 0.25), Vector3.ZERO, false)

    # RAJGIR: rocky hill ridge and ropeway towers.
    _label("RAJGIR  /  HILLS & ROPEWAY", Vector3(2100, 12, 1050))
    for index in range(5):
        var rx := 1750.0 + float(index) * 145.0
        var tower := Node3D.new()
        tower.position = Vector3(rx, _terrain_height_at(rx, 1050), 1050)
        add_child(tower)
        _detail_cylinder(tower, Vector3.ZERO, 0.9, 24.0, Color(0.34, 0.38, 0.39), 0.4)
        _box(Vector3(rx, 0, 1050), Vector3(18, 2, 18), Color(0.75, 0.18, 0.15))
    for hill in range(4):
        _box(Vector3(1950.0 + float(hill) * 170.0, 8, 1320.0 + float(hill % 2) * 90.0), Vector3(220, 20, 180), Color(0.27, 0.34, 0.23), Vector3(0.0, 0.0, 0.08), false)

    # GAYA / BODH GAYA: temple complex and surrounding settlement.
    _label("GAYA  /  BODH GAYA TEMPLE DISTRICT", Vector3(650, 10, 2150))
    for tier in range(6):
        var temple_width := 54.0 - float(tier) * 5.5
        _box(Vector3(650, 4.0 + float(tier) * 8.0, 2050), Vector3(temple_width, 8.0, temple_width), Color(0.66, 0.56, 0.42))
    _box(Vector3(650, 0, 2050), Vector3(88, 4, 88), stone)
    for index in range(8):
        _box(Vector3(510.0 + float(index) * 40.0, 0, 1900), Vector3(16, 8, 16), Color(0.52, 0.47, 0.37))

    # SASARAM: Sher Shah Suri tomb and water tank.
    _label("SASARAM  /  SHER SHAH SURI TOMB", Vector3(-1650, 10, 2050))
    _box(Vector3(-1650, 0, 2050), Vector3(100, 4, 100), stone)
    _box(Vector3(-1650, 22, 2050), Vector3(42, 40, 42), Color(0.62, 0.47, 0.34))
    _box(Vector3(-1650, 45, 2050), Vector3(30, 8, 30), Color(0.68, 0.57, 0.43))
    _box(Vector3(-1650, 0, 2220), Vector3(240, 3, 110), Color(0.08, 0.24, 0.34), Vector3.ZERO, false)

    # ROHTAS: hill-fort walls, towers and rough approaches.
    _label("ROHTASGARH  /  FORT DISTRICT", Vector3(-2450, 12, 700))
    _box(Vector3(-2450, 9, 500), Vector3(620, 18, 14), stone)
    _box(Vector3(-2450, 9, 1120), Vector3(620, 18, 14), stone)
    _box(Vector3(-2760, 9, 810), Vector3(14, 18, 620), stone)
    _box(Vector3(-2140, 9, 810), Vector3(14, 18, 620), stone)
    for side in [-1.0, 1.0]:
        _box(Vector3(-2450.0 + side * 245.0, 0, 810), Vector3(40, 28, 40), Color(0.44, 0.41, 0.36))

    # Bihta stays the western industrial / rail / village deployment district.
    _label("BIHTA  /  INDUSTRIAL & RAILWAY DISTRICT", Vector3(-2200, 12, -300))
    _label("ONE ISLAND  •  ALL BIHAR DISTRICTS CONNECTED", Vector3(0, 24, 0))


func _build_road() -> void:
    var asphalt_material: Material = _mat(Color(0.12, 0.12, 0.13))
    var asphalt_shader := load("res://shaders/nh83_asphalt.gdshader") as Shader
    if asphalt_shader != null:
        var shader_material := ShaderMaterial.new()
        shader_material.shader = asphalt_shader
        asphalt_material = shader_material
    _terrain_strip_x("NH83TerrainRoad", 0.0, 0.0, 200.0, 8.0, asphalt_material, 0.025, 128)

    var marking_material := _mat(Color(0.9, 0.9, 0.85))
    for x in range(-96, 100, 8):
        _terrain_strip_x("NH83LaneMarking", float(x), 0.0, 3.0, 0.25, marking_material, 0.055, 3)
    _label("NH-83 (road)", Vector3(0, 4, 6))


func _build_railway_and_station() -> void:
    # Ballast and both rails follow the same DEM profile as the road.
    _terrain_strip_x("BihtaRailwayBallast", 0.0, -26.0, 200.0, 5.0, _mat(Color(0.35, 0.33, 0.3)), 0.035, 128)
    _terrain_strip_x("BihtaRailLeft", 0.0, -25.2, 200.0, 0.10, _mat(Color(0.5, 0.5, 0.55)), 0.14, 128)
    _terrain_strip_x("BihtaRailRight", 0.0, -26.8, 200.0, 0.10, _mat(Color(0.5, 0.5, 0.55)), 0.14, 128)
    for x in range(-98, 100, 3):
        _box(Vector3(x, 0.08, -26), Vector3(0.35, 0.08, 3.2), Color(0.3, 0.2, 0.12), Vector3.ZERO, false)

    # Station platform, canopy and building
    _terrain_foundation("BihtaStationPlatformFoundation", -30.0, -31.0, 22.0, 4.0)
    var station_base_y := _terrain_foundation_base_y(-30.0, -31.0, 22.0, 4.0)
    _box_at_foundation_base(Vector3(-30, 0.3, -31), Vector3(22, 0.6, 4), Color(0.6, 0.6, 0.62), station_base_y, Vector3.ZERO, true, true)
    for x in [-38, -30, -22]:
        _box_at_foundation_base(Vector3(x, 2.6, -31), Vector3(0.3, 4, 0.3), Color(0.25, 0.25, 0.3), station_base_y)
    _box_at_foundation_base(Vector3(-30, 4.75, -31), Vector3(22, 0.3, 5), Color(0.7, 0.2, 0.15), station_base_y, Vector3.ZERO, false)
    _box(Vector3(-30, 2.5, -38), Vector3(12, 5, 7), Color(0.75, 0.68, 0.55), Vector3.ZERO, true, true)
    _label("BIHTA STATION (placeholder)", Vector3(-30, 8, -38))


func _build_village() -> void:
    var palette := [Color(0.82, 0.6, 0.35), Color(0.75, 0.4, 0.3), Color(0.9, 0.85, 0.7), Color(0.85, 0.7, 0.4)]
    var cols := [-80, -66, -52]
    var rows := [25, 45]
    var i := 0
    for cx in cols:
        for cz in rows:
            _terrain_foundation("VillageHouseFoundation_%d_%d" % [cx, cz], float(cx), float(cz), 6.4, 6.4)
            var house_base_y := _terrain_foundation_base_y(float(cx), float(cz), 6.4, 6.4)
            var c: Color = palette[i % palette.size()]
            if (cx == -80 and cz == 25) or (cx == -80 and cz == 45) or (cx == -66 and cz == 45) or (cx == -52 and cz == 25):
                _build_enterable_village_house(float(cx), float(cz), house_base_y, c)
            else:
                _box_at_foundation_base(Vector3(cx, 1.6, cz), Vector3(6, 3.2, 6), c, house_base_y, Vector3.ZERO, true, true)
                _box_at_foundation_base(Vector3(cx, 3.35, cz), Vector3(7, 0.3, 7), Color(0.4, 0.2, 0.15), house_base_y)
            i += 1
    # Walkable, DEM-conforming paths connect the three enterable houses to two shared village lanes.
    var village_connectors := [
        {"id": "VillageHouseAlleyConnector_West", "x": -80.0, "z": 31.5, "length": 7.0},
        {"id": "VillageHouseAlleyConnector_NorthWest", "x": -80.0, "z": 51.5, "length": 7.0},
        {"id": "VillageHouseAlleyConnector_Central", "x": -66.0, "z": 51.5, "length": 7.0},
        {"id": "VillageHouseAlleyConnector_East", "x": -52.0, "z": 31.5, "length": 7.0}
    ]
    for connector_data in village_connectors:
        var connector := _terrain_patch_xz(
            connector_data.id,
            connector_data.x, connector_data.z, 2.2, connector_data.length,
            _mat(Color(0.43, 0.42, 0.38)), 0.065, 4, 12
        )
        if connector != null:
            connector.add_to_group("village_walkway")
    var lower_village_lane := _terrain_patch_xz(
        "VillageSharedPedestrianLane_Lower",
        -66.0, 35.5, 36.0, 2.6,
        _mat(Color(0.39, 0.39, 0.36)), 0.07, 24, 4
    )
    if lower_village_lane != null:
        lower_village_lane.add_to_group("village_walkway")
    var upper_village_lane := _terrain_patch_xz(
        "VillageSharedPedestrianLane_Upper",
        -66.0, 55.5, 36.0, 2.6,
        _mat(Color(0.39, 0.39, 0.36)), 0.07, 24, 4
    )
    if upper_village_lane != null:
        upper_village_lane.add_to_group("village_walkway")
    _label("VILLAGE (placeholder)", Vector3(-66, 7, 35))


## Three village houses are walk-in shells; remaining plots stay lightweight blocks.
## Front doorways and side window openings stay clear for movement and firing lanes.
func _build_enterable_village_house(cx: float, cz: float, base_y: float, wall_color: Color) -> void:
    var house := Node3D.new()
    house.name = "EnterableVillageHouse" if cx == -80.0 and cz == 25.0 else "EnterableVillageHouse_%d_%d" % [int(cx), int(cz)]
    house.add_to_group("enterable_building")
    add_child(house)

    # Floor and roof.
    _box_at_foundation_base(Vector3(cx, 0.16, cz), Vector3(5.8, 0.22, 5.8), Color(0.48, 0.45, 0.39), base_y, Vector3.ZERO, true)
    _box_at_foundation_base(Vector3(cx, 3.18, cz), Vector3(6.5, 0.28, 6.5), Color(0.34, 0.18, 0.13), base_y, Vector3.ZERO, true)

    var wall_y := 1.58
    var wall_h := 2.8
    var wall_t := 0.22
    # Back wall.
    _box_at_foundation_base(Vector3(cx, wall_y, cz - 2.9), Vector3(6.0, wall_h, wall_t), wall_color.darkened(0.08), base_y)
    # Front wall split around a 1.4 m doorway, with a lintel above it.
    _box_at_foundation_base(Vector3(cx - 2.15, wall_y, cz + 2.9), Vector3(1.7, wall_h, wall_t), wall_color, base_y)
    _box_at_foundation_base(Vector3(cx + 2.15, wall_y, cz + 2.9), Vector3(1.7, wall_h, wall_t), wall_color, base_y)
    _box_at_foundation_base(Vector3(cx, 2.92, cz + 2.9), Vector3(2.6, 0.48, wall_t), wall_color, base_y)
    # Side walls have centred window openings, with solid lower sills and upper lintels.
    for side in [-1.0, 1.0]:
        var sx: float = cx + side * 2.9
        _box_at_foundation_base(Vector3(sx, wall_y, cz - 2.15), Vector3(wall_t, wall_h, 1.5), wall_color, base_y)
        _box_at_foundation_base(Vector3(sx, wall_y, cz + 2.15), Vector3(wall_t, wall_h, 1.5), wall_color, base_y)
        _box_at_foundation_base(Vector3(sx, 0.92, cz), Vector3(wall_t, 0.95, 1.4), wall_color, base_y)
        _box_at_foundation_base(Vector3(sx, 2.62, cz), Vector3(wall_t, 0.72, 1.4), wall_color, base_y)
    # Interior partition: two rooms connected by a central doorway.
    _box_at_foundation_base(Vector3(cx - 2.0, 1.5, cz - 0.15), Vector3(2.0, 2.6, 0.18), wall_color.darkened(0.12), base_y)
    _box_at_foundation_base(Vector3(cx + 2.0, 1.5, cz - 0.15), Vector3(2.0, 2.6, 0.18), wall_color.darkened(0.12), base_y)
    _box_at_foundation_base(Vector3(cx, 2.72, cz - 0.15), Vector3(2.0, 0.32, 0.18), wall_color.darkened(0.12), base_y)
    # Door threshold and two visible window sills.
    _box_at_foundation_base(Vector3(cx, 0.12, cz + 2.92), Vector3(1.35, 0.18, 0.5), Color(0.38, 0.36, 0.32), base_y)
    for side in [-1.0, 1.0]:
        _box_at_foundation_base(Vector3(cx + side * 2.9, 1.36, cz), Vector3(0.34, 0.12, 1.48), Color(0.32, 0.34, 0.34), base_y)

    # Simple interior furniture creates real navigation/cover obstacles.
    _box_at_foundation_base(Vector3(cx - 1.55, 0.55, cz - 1.25), Vector3(1.5, 0.75, 1.0), Color(0.34, 0.22, 0.13), base_y)
    _box_at_foundation_base(Vector3(cx + 1.35, 0.42, cz - 1.35), Vector3(1.0, 0.5, 1.0), Color(0.42, 0.3, 0.18), base_y)
    _box_at_foundation_base(Vector3(cx + 1.5, 0.9, cz + 0.9), Vector3(0.7, 1.8, 0.7), Color(0.28, 0.29, 0.3), base_y)

    # Loot is inside the room, reachable through the front doorway.
    var room_loot = LootPickupScript.new()
    room_loot.name = "VillageHouseAmmoLoot" if cx == -80.0 and cz == 25.0 else "VillageHouseAmmoLoot_%d_%d" % [int(cx), int(cz)]
    room_loot.pickup_type = 2
    room_loot.amount = 30
    room_loot.ammo_weapon_id = "carbine"
    room_loot.label_text = "CARBINE AMMO"
    room_loot.position = Vector3(cx - 0.65, base_y + 0.02, cz - 1.75)
    add_child(room_loot)


    # Exterior stepped roof route and rooftop pistol-ammo pickup on the first house.
    if cx == -80.0 and cz == 25.0:
        for step_index in 8:
            var step_height := 0.38 + float(step_index) * 0.39
            var step_z := cz + 2.35 - float(step_index) * 0.62
            _box_at_foundation_base(Vector3(cx - 4.05, step_height * 0.5, step_z), Vector3(1.35, step_height, 0.72), Color(0.43, 0.43, 0.42), base_y, Vector3.ZERO, true, true)
        _box_at_foundation_base(Vector3(cx - 3.45, 3.18, cz - 2.55), Vector3(1.5, 0.22, 1.5), Color(0.43, 0.43, 0.42), base_y, Vector3.ZERO, true, true)
        var roof_loot = LootPickupScript.new()
        roof_loot.name = "VillageHouseRoofAmmoLoot"
        roof_loot.pickup_type = 2
        roof_loot.amount = 20
        roof_loot.ammo_weapon_id = "pistol"
        roof_loot.label_text = "PISTOL AMMO"
        roof_loot.position = Vector3(cx - 3.4, base_y + 3.35, cz - 2.5)
        add_child(roof_loot)



func _build_bihta_market() -> void:
    var shop_colors := [
        Color(0.78, 0.42, 0.2),
        Color(0.18, 0.42, 0.58),
        Color(0.72, 0.62, 0.34),
        Color(0.48, 0.3, 0.52)
    ]
    var index := 0
    for x in [-78, -66, -54, -42]:
        _terrain_foundation("MarketShopFoundation_%d" % x, float(x), 68.0, 8.6, 6.6)
        var shop_base_y := _terrain_foundation_base_y(float(x), 68.0, 8.6, 6.6)
        var base_color: Color = shop_colors[index % shop_colors.size()]
        _build_enterable_market_shop(x, shop_base_y, index, base_color)
        _box(Vector3(x, 2.35, 64.8), Vector3(7.2, 0.55, 0.18), Color(0.88, 0.72, 0.38), Vector3.ZERO, false, false, true)
        _box(Vector3(x, 1.1, 64.2), Vector3(7.4, 0.18, 1.2), base_color.lightened(0.2), Vector3.ZERO, false)
        _box(Vector3(x - 2.4, 0.45, 63.8), Vector3(0.8, 0.9, 0.8), Color(0.45, 0.28, 0.14), Vector3.ZERO, true)
        _box(Vector3(x + 2.4, 0.45, 63.8), Vector3(0.8, 0.9, 0.8), Color(0.45, 0.28, 0.14), Vector3.ZERO, true)
        index += 1
    # DEM-conforming walkable connectors link every shop threshold to one shared market alley.
    for shop_index in range(4):
        var shop_x: float = [-78.0, -66.0, -54.0, -42.0][shop_index]
        var connector := _terrain_patch_xz(
            "MarketShopAlleyConnector_%02d" % shop_index,
            shop_x, 74.5, 2.2, 7.0,
            _mat(Color(0.43, 0.42, 0.38)), 0.065, 4, 10
        )
        if connector != null:
            connector.add_to_group("market_walkway")
    var shared_alley := _terrain_patch_xz(
        "BihtaMarketSharedPedestrianAlley",
        -60.0, 79.0, 50.0, 2.6,
        _mat(Color(0.39, 0.39, 0.36)), 0.07, 32, 4
    )
    if shared_alley != null:
        shared_alley.add_to_group("market_walkway")
    # Low-profile cover positions flank the shared alley without narrowing its walkable centre.
    var alley_cover_points: Array[Vector3] = [
        Vector3(-72.0, 0.52, 82.0),
        Vector3(-48.0, 0.52, 82.0)
    ]
    for cover_index in alley_cover_points.size():
        var cover_position := alley_cover_points[cover_index]
        var alley_cover := _box(cover_position, Vector3(4.4, 1.0, 0.75), Color(0.53, 0.48, 0.36), Vector3.ZERO, true, true)
        alley_cover.name = "MarketAlleyCombatCover_%02d" % cover_index
        alley_cover.add_to_group("combat_cover")
        alley_cover.add_to_group("market_alley_combat_route")
        alley_cover.set_meta("route_order", cover_index)
    _label("BIHTA MARKET  ·  PLACEHOLDER", Vector3(-60, 7.5, 83))


## Four market stalls use walk-in shells with a clear 1.8 m front doorway.
## The shell has real wall/floor/roof collision; the interior counter remains cover.
func _build_enterable_market_shop(cx: float, base_y: float, shop_index: int, wall_color: Color) -> void:
    var shop := Node3D.new()
    shop.name = "EnterableMarketShop_%02d" % shop_index
    shop.position = Vector3(cx, base_y, 68.0)
    shop.add_to_group("enterable_building")
    shop.add_to_group("market_shop")
    add_child(shop)

    _add_market_shop_piece(shop, "InteriorFloor", Vector3(0.0, 0.12, 0.0), Vector3(8.0, 0.22, 6.0), Color(0.48, 0.45, 0.39))
    _add_market_shop_piece(shop, "Roof", Vector3(0.0, 3.05, 0.0), Vector3(8.6, 0.28, 6.6), Color(0.16, 0.17, 0.2))
    _add_market_shop_piece(shop, "BackWall", Vector3(0.0, 1.5, -2.9), Vector3(8.0, 2.8, 0.22), wall_color.darkened(0.08))
    _add_market_shop_piece(shop, "LeftWall", Vector3(-3.9, 1.5, 0.0), Vector3(0.22, 2.8, 6.0), wall_color)
    _add_market_shop_piece(shop, "RightWall", Vector3(3.9, 1.5, 0.0), Vector3(0.22, 2.8, 6.0), wall_color)
    # Two front wall sections and a lintel leave the central entrance unobstructed.
    _add_market_shop_piece(shop, "FrontLeftWall", Vector3(-2.45, 1.5, 2.9), Vector3(3.1, 2.8, 0.22), wall_color)
    _add_market_shop_piece(shop, "FrontRightWall", Vector3(2.45, 1.5, 2.9), Vector3(3.1, 2.8, 0.22), wall_color)
    _add_market_shop_piece(shop, "FrontDoorLintel", Vector3(0.0, 2.68, 2.9), Vector3(1.8, 0.44, 0.22), wall_color)
    _add_market_shop_piece(shop, "InteriorCounter", Vector3(0.0, 0.62, -1.65), Vector3(5.2, 0.9, 0.75), wall_color.darkened(0.2))
    _add_market_shop_piece(shop, "InteriorShelf", Vector3(-2.55, 1.45, -1.5), Vector3(0.65, 1.8, 1.5), Color(0.34, 0.24, 0.16))
    _add_market_shop_piece(shop, "EntranceThreshold", Vector3(0.0, 0.08, 3.02), Vector3(1.65, 0.16, 0.48), Color(0.38, 0.36, 0.32))
    _add_market_shop_piece(shop, "ShopSignBacking", Vector3(0.0, 2.36, 3.05), Vector3(6.8, 0.48, 0.12), Color(0.88, 0.72, 0.38), false)

    var sign_label := Label3D.new()
    sign_label.name = "ShopSignText"
    sign_label.text = "BIHTA MARKET  /  SHOP %02d" % (shop_index + 1)
    sign_label.position = Vector3(0.0, 2.36, 3.12)
    sign_label.font_size = 42
    sign_label.pixel_size = 0.008
    sign_label.modulate = Color(0.08, 0.08, 0.07)
    sign_label.outline_size = 3
    shop.add_child(sign_label)

    var loot = LootPickupScript.new()
    loot.name = "MarketShopLoot_%02d" % shop_index
    loot.pickup_type = 2
    loot.amount = 24
    loot.ammo_weapon_id = "carbine"
    loot.label_text = "MARKET AMMO"
    loot.position = Vector3(0.0, 0.28, -0.55)
    shop.add_child(loot)


func _add_market_shop_piece(parent: Node3D, piece_name: String, local_position: Vector3, piece_size: Vector3, color: Color, collide: bool = true) -> Node3D:
    var mesh := BoxMesh.new()
    mesh.size = piece_size
    if collide:
        var body := StaticBody3D.new()
        body.name = piece_name
        body.position = local_position
        body.set_meta("collision_size", piece_size)
        var visual := MeshInstance3D.new()
        visual.mesh = mesh
        visual.material_override = _mat(color)
        body.add_child(visual)
        var shape := CollisionShape3D.new()
        var box_shape := BoxShape3D.new()
        box_shape.size = piece_size
        shape.shape = box_shape
        body.add_child(shape)
        parent.add_child(body)
        return body
    var visual_only := MeshInstance3D.new()
    visual_only.name = piece_name
    visual_only.mesh = mesh
    visual_only.material_override = _mat(color, true)
    visual_only.position = local_position
    parent.add_child(visual_only)
    return visual_only


func _build_canal_bridge() -> void:
    # Canal water and concrete banks follow the DEM instead of remaining flat slabs.
    _terrain_strip_x("BihtaCanalWater", 0.0, -80.0, 200.0, 7.0, _mat(Color(0.08, 0.28, 0.42)), 0.045, 128)
    _terrain_strip_x("BihtaCanalNorthBank", 0.0, -84.1, 200.0, 0.8, _mat(Color(0.42, 0.43, 0.42)), 0.23, 128)
    _terrain_strip_x("BihtaCanalSouthBank", 0.0, -75.9, 200.0, 0.8, _mat(Color(0.42, 0.43, 0.42)), 0.23, 128)
    # Raised deck follows the DEM and uses the exact same mesh for collision.
    _terrain_patch_xz("BihtaCanalBridgeDeck", 24.0, -80.0, 12.0, 18.0, _mat(Color(0.34, 0.36, 0.39)), 1.0, 16, 24)
    # Four concrete piers carry the bridge deck down to the sampled canal banks.
    for px in [19.0, 29.0]:
        for pz in [-86.0, -74.0]:
            _add_vertical_support("BihtaCanalBridgePier_%d_%d" % [int(px), int(pz)], px, pz, _terrain_height_at(px, pz) + 0.92, 1.0, _mat(Color(0.42, 0.43, 0.44)))
    # Guardrails and reflective deck markings remain lightweight visual details.
    _box(Vector3(17.9, 1.65, -80), Vector3(0.35, 1.25, 18), Color(0.58, 0.6, 0.62), Vector3.ZERO, true)
    _box(Vector3(30.1, 1.65, -80), Vector3(0.35, 1.25, 18), Color(0.58, 0.6, 0.62), Vector3.ZERO, true)
    for z in [-87, -83, -77, -73]:
        _box(Vector3(24, 1.06, z), Vector3(9.5, 0.035, 0.12), Color(0.9, 0.82, 0.55), Vector3.ZERO, false, false, true)
    _label("CANAL BRIDGE  ·  PLACEHOLDER", Vector3(24, 5, -68))


func _build_industrial_yard() -> void:
    var colors := [Color(0.65, 0.18, 0.15), Color(0.15, 0.3, 0.55), Color(0.2, 0.45, 0.25), Color(0.75, 0.45, 0.12)]
    var n := 0
    for x in [38, 48, 58]:
        for z in [-48, -56, -64]:
            _terrain_foundation("IndustrialContainerFoundation_%d_%d" % [x, z], float(x), float(z), 6.8, 3.0)
            var container_base_y := _terrain_foundation_base_y(float(x), float(z), 6.8, 3.0)
            var rot := Vector3(0, 90 if n % 2 == 0 else 0, 0)
            var c: Color = colors[n % colors.size()]
            if x == 58 and z == -48:
                _build_enterable_industrial_container(float(x), float(z), container_base_y)
            else:
                _box_at_foundation_base(Vector3(x, 1.3, z), Vector3(6, 2.6, 2.4), c, container_base_y, rot, true, true)
            if n % 3 == 0 and not (x == 58 and z == -48):
                _box_at_foundation_base(Vector3(x, 3.9, z), Vector3(6, 2.6, 2.4), colors[(n + 1) % colors.size()], container_base_y, rot, true)
            n += 1
    _label("INDUSTRIAL YARD (placeholder)", Vector3(48, 8, -56))


## One cargo container is a walk-in loot room; its doorway stays open for traversal.
func _build_enterable_industrial_container(cx: float, cz: float, base_y: float) -> void:
    var shell := Node3D.new()
    shell.name = "EnterableIndustrialContainer"
    shell.position = Vector3(cx, base_y, cz)
    shell.add_to_group("enterable_building")
    shell.add_to_group("industrial_interior")
    add_child(shell)

    _add_market_shop_piece(shell, "ContainerFloor", Vector3.ZERO + Vector3(0.0, 0.12, 0.0), Vector3(5.8, 0.22, 2.2), Color(0.28, 0.30, 0.32))
    _add_market_shop_piece(shell, "ContainerRoof", Vector3(0.0, 2.65, 0.0), Vector3(6.0, 0.22, 2.4), Color(0.18, 0.21, 0.24))
    _add_market_shop_piece(shell, "ContainerLeftWall", Vector3(0.0, 1.35, -1.12), Vector3(6.0, 2.5, 0.16), Color(0.36, 0.39, 0.42))
    _add_market_shop_piece(shell, "ContainerRightWall", Vector3(0.0, 1.35, 1.12), Vector3(6.0, 2.5, 0.16), Color(0.36, 0.39, 0.42))
    _add_market_shop_piece(shell, "ContainerBackWall", Vector3(-2.92, 1.35, 0.0), Vector3(0.16, 2.5, 2.4), Color(0.32, 0.35, 0.38))
    _add_market_shop_piece(shell, "ContainerDoorLeft", Vector3(2.92, 1.35, -0.82), Vector3(0.16, 2.5, 0.76), Color(0.32, 0.35, 0.38))
    _add_market_shop_piece(shell, "ContainerDoorRight", Vector3(2.92, 1.35, 0.82), Vector3(0.16, 2.5, 0.76), Color(0.32, 0.35, 0.38))
    _add_market_shop_piece(shell, "InteriorCrateCover", Vector3(-1.0, 0.48, 0.0), Vector3(1.25, 0.85, 0.9), Color(0.38, 0.28, 0.18))

    var loot = LootPickupScript.new()
    loot.name = "IndustrialContainerLoot"
    loot.pickup_type = 2
    loot.amount = 30
    loot.ammo_weapon_id = "carbine"
    loot.label_text = "INDUSTRIAL CARBINE AMMO"
    loot.position = Vector3(0.95, 0.28, 0.0)
    shell.add_child(loot)


func _build_tech_base() -> void:
    var neon := Color(1.0, 0.1, 0.15)
    # Raised platform (top at y = 2.8) reached by a ramp from the south.
    _box(Vector3(60, 2.5, 36), Vector3(20, 0.6, 20), Color(0.18, 0.2, 0.25), Vector3.ZERO, true, true)
    _box(Vector3(60, 1.245, 52), Vector3(6, 0.4, 14), Color(0.3, 0.3, 0.34), Vector3(12, 0, 0))
    # Neon edge strips (cosmetic) and corner pillars
    _box(Vector3(60, 2.85, 26.1), Vector3(20, 0.08, 0.2), neon, Vector3.ZERO, false, false, true)
    _box(Vector3(60, 2.85, 45.9), Vector3(20, 0.08, 0.2), neon, Vector3.ZERO, false, false, true)
    _box(Vector3(50.1, 2.85, 36), Vector3(0.2, 0.08, 20), neon, Vector3.ZERO, false, false, true)
    _box(Vector3(69.9, 2.85, 36), Vector3(0.2, 0.08, 20), neon, Vector3.ZERO, false, false, true)
    for px in [51, 69]:
        for pz in [27, 45]:
            _box(Vector3(px, 5.8, pz), Vector3(1.5, 6, 1.5), Color(0.25, 0.27, 0.33), Vector3.ZERO, true)
    # Energy core stays outside the control-room footprint as a visible landmark.
    _box(Vector3(69, 4.8, 36), Vector3(2.2, 4, 2.2), neon, Vector3.ZERO, true, true, true)
    _build_enterable_tech_control_room(60.0, 36.0, _terrain_height_at(60.0, 36.0) + 2.8)
    _label("TECH BASE (fictional, placeholder)", Vector3(60, 12, 36))


## Compact control room on the raised pad; south-facing entry meets the ramp approach.
func _build_enterable_tech_control_room(cx: float, cz: float, floor_y: float) -> void:
    var room := Node3D.new()
    room.name = "EnterableTechControlRoom"
    room.position = Vector3(cx, floor_y, cz)
    room.add_to_group("enterable_building")
    room.add_to_group("tech_base_interior")
    add_child(room)

    _add_market_shop_piece(room, "TechRoomFloor", Vector3(0.0, 0.12, 0.0), Vector3(8.4, 0.22, 7.4), Color(0.16, 0.19, 0.23))
    _add_market_shop_piece(room, "TechRoomRoof", Vector3(0.0, 3.55, 0.0), Vector3(8.6, 0.24, 7.6), Color(0.10, 0.13, 0.18))
    _add_market_shop_piece(room, "TechRoomBackWall", Vector3(0.0, 1.8, -3.65), Vector3(8.4, 3.4, 0.2), Color(0.22, 0.26, 0.32))
    _add_market_shop_piece(room, "TechRoomLeftWall", Vector3(-4.1, 1.8, 0.0), Vector3(0.2, 3.4, 7.4), Color(0.22, 0.26, 0.32))
    _add_market_shop_piece(room, "TechRoomRightWall", Vector3(4.1, 1.8, 0.0), Vector3(0.2, 3.4, 7.4), Color(0.22, 0.26, 0.32))
    # Front wall leaves a 2.2 m central opening facing the approach ramp.
    _add_market_shop_piece(room, "TechRoomFrontLeft", Vector3(-2.55, 1.8, 3.65), Vector3(3.1, 3.4, 0.2), Color(0.22, 0.26, 0.32))
    _add_market_shop_piece(room, "TechRoomFrontRight", Vector3(2.55, 1.8, 3.65), Vector3(3.1, 3.4, 0.2), Color(0.22, 0.26, 0.32))
    _add_market_shop_piece(room, "TechRoomDoorLintel", Vector3(0.0, 3.12, 3.65), Vector3(2.0, 0.36, 0.2), Color(0.22, 0.26, 0.32))
    _add_market_shop_piece(room, "TechRoomConsole", Vector3(-2.2, 0.85, -2.25), Vector3(2.2, 1.5, 0.8), Color(0.14, 0.2, 0.28))
    _add_market_shop_piece(room, "TechRoomCoverCrate", Vector3(2.1, 0.48, -1.6), Vector3(1.25, 0.85, 1.1), Color(0.25, 0.29, 0.34))
    _add_market_shop_piece(room, "TechRoomExitThreshold", Vector3(0.0, 0.08, 3.82), Vector3(1.9, 0.16, 0.5), Color(0.25, 0.28, 0.32))

    var loot = LootPickupScript.new()
    loot.name = "TechControlRoomLoot"
    loot.pickup_type = 2
    loot.amount = 30
    loot.ammo_weapon_id = "carbine"
    loot.label_text = "TECH BASE CARBINE AMMO"
    loot.position = Vector3(0.9, 0.28, -2.2)
    room.add_child(loot)

    var status_panel := Label3D.new()
    status_panel.name = "TechRoomStatusPanel"
    status_panel.text = "REBEL // CONTROL NODE"
    status_panel.position = Vector3(0.0, 2.65, -3.48)
    status_panel.font_size = 32
    status_panel.pixel_size = 0.008
    status_panel.modulate = Color(0.95, 0.2, 0.22)
    room.add_child(status_panel)



## Adds authored low-profile cover to create readable combat lanes without changing
## weapon damage or matchmaking. All pieces sample the same DEM placement helper.
func _build_combat_cover() -> void:
    var concrete := Color(0.38, 0.40, 0.40)
    var sandbag := Color(0.53, 0.48, 0.36)
    var steel := Color(0.22, 0.25, 0.27)

    # Market approach: staggered waist-high barriers leave deliberate walk gaps.
    var market_barriers: Array[Vector3] = [
        Vector3(-34.0, 0.72, 58.0),
        Vector3(-25.0, 0.72, 58.0),
        Vector3(-34.0, 0.72, 48.0),
        Vector3(-25.0, 0.72, 48.0)
    ]
    for i in market_barriers.size():
        var p := market_barriers[i]
        var barrier := _box(p, Vector3(5.0, 1.35, 0.65), concrete, Vector3(0.0, 0.0, 0.0), true, true)
        barrier.name = "MarketCombatBarrier_%02d" % i
        barrier.add_to_group("combat_cover")

    # Village lane: short sandbag runs with openings between positions.
    for i in 3:
        var x := -42.0 + float(i) * 7.0
        var bag := _box(Vector3(x, 0.48, 34.0), Vector3(4.2, 0.9, 0.9), sandbag, Vector3.ZERO, true, true)
        bag.name = "VillageSandbagCover_%02d" % i
        bag.add_to_group("combat_cover")

    # Industrial yard: steel/concrete cover placed beside, not inside, containers.
    for i in 2:
        var z := -40.0 - float(i) * 13.0
        var block := _box(Vector3(68.0, 0.85, z), Vector3(3.8, 1.6, 1.0), steel, Vector3.ZERO, true, true)
        block.name = "IndustrialCover_%02d" % i
        block.add_to_group("combat_cover")

    # Low cover at the tech-base approach gives players a safe approach angle.
    var tech_cover := _box(Vector3(48.0, 0.65, 52.0), Vector3(7.0, 1.2, 0.7), concrete, Vector3.ZERO, true, true)
    tech_cover.name = "TechBaseApproachCover"
    tech_cover.add_to_group("combat_cover")
    tech_cover.add_to_group("tech_base_route")
    tech_cover.set_meta("route_order", 0)
    # Flanking cover creates two readable approaches without blocking the ramp center.
    var tech_route_points: Array[Vector3] = [
        Vector3(72.0, 0.68, 52.0),
        Vector3(48.0, 0.68, 43.0),
        Vector3(72.0, 0.68, 43.0)
    ]
    for tech_route_index in tech_route_points.size():
        var tech_route_position := tech_route_points[tech_route_index]
        var tech_route_cover := _box(tech_route_position, Vector3(3.8, 1.25, 0.75), steel, Vector3.ZERO, true, true)
        tech_route_cover.name = "TechBaseRouteCover_%02d" % (tech_route_index + 1)
        tech_route_cover.add_to_group("combat_cover")
        tech_route_cover.add_to_group("tech_base_route")
        tech_route_cover.set_meta("route_order", tech_route_index + 1)

    # Connected northbound combat lane from the raised tech base toward the industrial yard.
    var industrial_link_points: Array[Vector3] = [
        Vector3(52.0, 0.68, 16.0),
        Vector3(68.0, 0.68, 2.0),
        Vector3(52.0, 0.68, -12.0),
        Vector3(68.0, 0.68, -27.0)
    ]
    for link_index in industrial_link_points.size():
        var link_cover := _box(industrial_link_points[link_index], Vector3(3.8, 1.25, 0.8), steel, Vector3(0.0, 90.0, 0.0), true, true)
        link_cover.name = "TechIndustrialLinkCover_%02d" % (link_index + 1)
        link_cover.add_to_group("combat_cover")
        link_cover.add_to_group("industrial_tech_link")
        link_cover.set_meta("route_order", link_index)

    var link_loot := LootPickupScript.new()
    link_loot.name = "TechIndustrialLinkAmmoLoot"
    link_loot.pickup_type = 2
    link_loot.amount = 30
    link_loot.ammo_weapon_id = "carbine"
    link_loot.label_text = "INDUSTRIAL LINK CARBINE AMMO"
    link_loot.position = Vector3(60.0, 0.3, -5.0)
    add_child(link_loot)

    # Industrial-yard entry: two staggered barriers guide the final approach
    # without sealing the vehicle/service-lane gap.
    var yard_entry_points: Array[Vector3] = [
        Vector3(52.0, 0.72, -40.0),
        Vector3(84.0, 0.72, -53.0)
    ]
    for yard_index in yard_entry_points.size():
        var yard_cover := _box(yard_entry_points[yard_index], Vector3(4.0, 1.35, 0.85), concrete, Vector3(0.0, 90.0, 0.0), true, true)
        yard_cover.name = "IndustrialYardEntryCover_%02d" % yard_index
        yard_cover.add_to_group("combat_cover")
        yard_cover.add_to_group("industrial_yard_entry")
        yard_cover.set_meta("route_order", yard_index)

    var yard_medkit := LootPickupScript.new()
    yard_medkit.name = "IndustrialYardEntryMedkit"
    yard_medkit.pickup_type = 0
    yard_medkit.amount = 35
    yard_medkit.label_text = "INDUSTRIAL ENTRY MED KIT"
    yard_medkit.position = Vector3(76.0, 0.3, -65.0)
    add_child(yard_medkit)

    # Side loading-bay flank: three low pieces give attackers and defenders
    # alternating hard-cover choices around the container approach.
    var loading_bay_points: Array[Vector3] = [
        Vector3(94.0, 0.62, -70.0),
        Vector3(78.0, 0.62, -88.0),
        Vector3(58.0, 0.62, -76.0)
    ]
    for bay_index in loading_bay_points.size():
        var bay_cover := _box(loading_bay_points[bay_index], Vector3(3.6, 1.15, 0.8), steel, Vector3(0.0, 90.0, 0.0), true, true)
        bay_cover.name = "IndustrialLoadingBayCover_%02d" % bay_index
        bay_cover.add_to_group("combat_cover")
        bay_cover.add_to_group("industrial_loading_bay")
        bay_cover.set_meta("route_order", bay_index)

    var bay_ammo := LootPickupScript.new()
    bay_ammo.name = "IndustrialLoadingBayAmmo"
    bay_ammo.pickup_type = 2
    bay_ammo.amount = 30
    bay_ammo.ammo_weapon_id = "carbine"
    bay_ammo.label_text = "LOADING BAY CARBINE AMMO"
    bay_ammo.position = Vector3(72.0, 0.3, -79.0)
    add_child(bay_ammo)

    # Staggered cover-to-cover route around the three enterable village houses.
    var village_route_points: Array[Vector3] = [
        Vector3(-91.0, 0.55, 42.0),
        Vector3(-73.0, 0.55, 36.0),
        Vector3(-59.0, 0.55, 35.0),
        Vector3(-43.0, 0.55, 42.0)
    ]
    for route_index in village_route_points.size():
        var route_position := village_route_points[route_index]
        var route_cover := _box(route_position, Vector3(4.2, 1.1, 0.65), sandbag, Vector3(0.0, 90.0, 0.0), true, true)
        route_cover.name = "VillageCombatRouteCover_%02d" % route_index
        route_cover.add_to_group("combat_cover")
        route_cover.add_to_group("village_combat_route")
        route_cover.set_meta("route_order", route_index)



func _build_test_obstacles() -> void:
    var wood := Color(0.55, 0.38, 0.2)
    # Crate stack
    _box(Vector3(6, 0.5, 6), Vector3(1, 1, 1), wood, Vector3.ZERO, true, true)
    _box(Vector3(7, 0.5, 6), Vector3(1, 1, 1), wood, Vector3.ZERO, true, true)
    _box(Vector3(6.5, 1.5, 6), Vector3(1, 1, 1), wood, Vector3.ZERO, true)
    # Jump steps
    _box(Vector3(-6, 0.25, 6), Vector3(2, 0.5, 2), Color(0.5, 0.5, 0.55), Vector3.ZERO, true, true)
    _box(Vector3(-8, 0.5, 6), Vector3(2, 1.0, 2), Color(0.5, 0.5, 0.55), Vector3.ZERO, true, true)
    _box(Vector3(-10, 0.75, 6), Vector3(2, 1.5, 2), Color(0.5, 0.5, 0.55), Vector3.ZERO, true, true)
    _label("JUMP STEPS", Vector3(-8, 4, 6))
    # Crouch tunnel (gap is 1.5 m: you must crouch)
    _box(Vector3(10.25, 0.75, 12), Vector3(0.5, 1.5, 1.6), Color(0.4, 0.4, 0.45), Vector3.ZERO, true, true)
    _box(Vector3(13.75, 0.75, 12), Vector3(0.5, 1.5, 1.6), Color(0.4, 0.4, 0.45), Vector3.ZERO, true, true)
    _box(Vector3(12, 1.75, 12), Vector3(4, 0.5, 1.6), Color(0.4, 0.4, 0.45), Vector3.ZERO, true, true)
    _label("CROUCH TEST", Vector3(12, 4, 12))


func _build_trees() -> void:
    var tree_counts: Array[int] = [25, 45, 70]
    var count: int = tree_counts[GameSettings.graphics_quality]
    var placed := 0
    var attempts := 0
    while placed < count and attempts < 600:
        attempts += 1
        var x := rng.randf_range(-95, 95)
        var z := rng.randf_range(-95, 95)
        if absf(z) < 7.0 or absf(z + 26.0) < 7.0 or absf(z + 80.0) < 6.0:
            continue
        if Vector2(x, z - 12.0).length() < 14.0:
            continue
        var test := Rect2(x - 2.0, z - 2.0, 4.0, 4.0)
        var blocked := false
        for r in occupied:
            if r.intersects(test):
                blocked = true
                break
        if blocked:
            continue
        _add_tree(x, z)
        placed += 1


func _add_tree(x: float, z: float) -> void:
    var s := rng.randf_range(0.8, 1.4)
    var body := StaticBody3D.new()
    body.position = Vector3(x, _terrain_height_at(x, z), z)

    var cs := CollisionShape3D.new()
    var shape := CylinderShape3D.new()
    shape.radius = 0.26 * s
    shape.height = 3.0 * s
    cs.shape = shape
    cs.position.y = 1.5 * s
    body.add_child(cs)

    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.18 * s
    trunk_mesh.bottom_radius = 0.26 * s
    trunk_mesh.height = 3.0 * s
    var trunk := MeshInstance3D.new()
    trunk.mesh = trunk_mesh
    trunk.material_override = _mat(Color(0.35, 0.24, 0.14))
    trunk.position.y = 1.5 * s
    body.add_child(trunk)

    var branch_material := _mat(Color(0.28, 0.19, 0.11))
    for branch_index in 3:
        var branch_mesh := CylinderMesh.new()
        branch_mesh.top_radius = 0.035 * s
        branch_mesh.bottom_radius = 0.075 * s
        branch_mesh.height = 1.25 * s
        var branch := MeshInstance3D.new()
        branch.mesh = branch_mesh
        branch.material_override = branch_material
        branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        branch.visibility_range_end = 95.0
        branch.position = Vector3(0.0, (2.4 + branch_index * 0.42) * s, 0.0)
        branch.rotation_degrees = Vector3(0.0, branch_index * 120.0, 48.0)
        body.add_child(branch)

    var leaf_colors := [
        Color(0.12, 0.30, 0.13),
        Color(0.17, 0.39, 0.16),
        Color(0.23, 0.43, 0.18),
        Color(0.28, 0.46, 0.20)
    ]
    for crown_index in 5:
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = rng.randf_range(1.0, 1.45) * s
        crown_mesh.height = rng.randf_range(2.0, 2.8) * s
        var crown := MeshInstance3D.new()
        crown.mesh = crown_mesh
        crown.material_override = _mat(leaf_colors[rng.randi_range(0, leaf_colors.size() - 1)])
        crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        crown.visibility_range_end = 110.0
        crown.position = Vector3(rng.randf_range(-0.85, 0.85) * s, rng.randf_range(3.1, 4.3) * s, rng.randf_range(-0.85, 0.85) * s)
        body.add_child(crown)

    add_child(body)



func _build_training_targets() -> void:
    # Static practice dummies only. They are not bots or simulated online players.
    var positions: Array[Vector3] = [
        Vector3(-8.0, 0.0, -24.0),
        Vector3(0.0, 0.0, -34.0),
        Vector3(8.0, 0.0, -24.0)
    ]
    for i in positions.size():
        var target = TrainingTargetScript.new()
        target.name = "PracticeTarget_%02d" % (i + 1)
        target.position = positions[i] + Vector3.UP * _terrain_height_at(positions[i].x, positions[i].z)

        var collision := CollisionShape3D.new()
        var capsule := CapsuleShape3D.new()
        capsule.radius = 0.42
        capsule.height = 1.85
        collision.shape = capsule
        collision.position.y = 0.92
        target.add_child(collision)

        var body_mesh := MeshInstance3D.new()
        var body_shape := CapsuleMesh.new()
        body_shape.radius = 0.42
        body_shape.height = 1.85
        body_mesh.mesh = body_shape
        body_mesh.position.y = 0.92
        body_mesh.material_override = _mat(Color(0.48, 0.12, 0.16))
        target.add_child(body_mesh)

        var head := MeshInstance3D.new()
        var head_shape := SphereMesh.new()
        head_shape.radius = 0.23
        head_shape.height = 0.46
        head.mesh = head_shape
        head.position.y = 2.02
        head.material_override = _mat(Color(0.82, 0.72, 0.58))
        target.add_child(head)

        var target_label := Label3D.new()
        target_label.text = "PRACTICE TARGET"
        target_label.position = Vector3(0.0, 2.55, 0.0)
        target_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        target_label.font_size = 42
        target_label.pixel_size = 0.012
        target_label.outline_size = 8
        target.add_child(target_label)
        target.label_3d = target_label
        add_child(target)


# ---------------------------------------------------------------- visual world dressing

func _detail_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, emissive: bool = false, rotation: Vector3 = Vector3.ZERO) -> void:
    var mesh := BoxMesh.new()
    mesh.size = size
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.material_override = _mat(color, emissive)
    part.position = pos
    part.position.y += _terrain_height_at(pos.x, pos.z)
    part.rotation_degrees = rotation
    parent.add_child(part)


func _detail_sphere(parent: Node3D, pos: Vector3, scale: Vector3, color: Color) -> void:
    var mesh := SphereMesh.new()
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.scale = scale
    part.position = pos
    part.material_override = _mat(color)
    parent.add_child(part)


func _build_environment_details() -> void:
    _build_road_details()
    _build_building_details()
    _build_industrial_props()
    _build_tech_base_details()
    _build_canal_surface_details()
    _build_scattered_rocks()
    _build_grass_tufts()


func _build_road_details() -> void:
    # DEM-conforming road edge paint and worn shoulders.
    for side in [-1.0, 1.0]:
        _terrain_strip_x("NH83EdgeLine_%s" % str(side), 0.0, side * 4.25, 200.0, 0.12, _mat(Color(0.82, 0.78, 0.62)), 0.055, 128)
        _terrain_strip_x("NH83WornShoulder_%s" % str(side), 0.0, side * 5.15, 200.0, 1.3, _mat(Color(0.32, 0.31, 0.25)), 0.035, 128)
        for x in range(-90, 100, 18):
            _detail_box(self, Vector3(float(x), 0.34, side * 6.2), Vector3(0.22, 0.68, 0.22), Color(0.72, 0.72, 0.65))
            _detail_box(self, Vector3(float(x), 0.55, side * 6.2), Vector3(0.24, 0.12, 0.24), Color(0.85, 0.19, 0.12), true)
    # Rail-side concrete sleepers get steel fastener accents.
    for x in range(-96, 100, 12):
        _detail_box(self, Vector3(float(x), 0.205, -25.2), Vector3(0.5, 0.045, 0.32), Color(0.18, 0.19, 0.2))
        _detail_box(self, Vector3(float(x), 0.205, -26.8), Vector3(0.5, 0.045, 0.32), Color(0.18, 0.19, 0.2))


func _build_building_details() -> void:
    # Village: dark window recesses, frames, doors and weathered roof fascia.
    for x in [-80, -66, -52]:
        for z in [25, 45]:
            _detail_box(self, Vector3(float(x) - 1.45, 2.0, float(z) - 3.06), Vector3(1.15, 1.0, 0.08), Color(0.10, 0.16, 0.19))
            _detail_box(self, Vector3(float(x) - 1.45, 2.0, float(z) - 3.12), Vector3(1.28, 0.09, 0.12), Color(0.72, 0.62, 0.46))
            _detail_box(self, Vector3(float(x) + 1.55, 1.15, float(z) - 3.08), Vector3(0.9, 2.0, 0.1), Color(0.24, 0.14, 0.10))
            _detail_box(self, Vector3(float(x), 3.45, float(z)), Vector3(7.15, 0.12, 7.15), Color(0.25, 0.19, 0.15))
    # Market storefront glass, signs, awnings and shutter ribs.
    for x in [-78, -66, -54, -42]:
        _detail_box(self, Vector3(float(x), 1.75, 64.88), Vector3(5.8, 1.35, 0.06), Color(0.07, 0.13, 0.16))
        _detail_box(self, Vector3(float(x), 2.55, 64.75), Vector3(6.2, 0.12, 0.12), Color(0.83, 0.76, 0.58))
        _detail_box(self, Vector3(float(x), 2.25, 64.72), Vector3(0.10, 1.1, 0.12), Color(0.65, 0.62, 0.55))
        _detail_box(self, Vector3(float(x), 3.22, 64.6), Vector3(8.2, 0.42, 0.22), Color(0.10, 0.13, 0.17))
        _detail_box(self, Vector3(float(x), 3.24, 64.45), Vector3(5.5, 0.035, 0.04), Color(0.9, 0.18, 0.12), true)
    # Industrial containers: corner posts, seam ribs and hazard strip accents.
    for x in [38, 48, 58]:
        for z in [-48, -56, -64]:
            for edge in [-1.0, 1.0]:
                _detail_box(self, Vector3(float(x) + edge * 2.92, 1.3, float(z) - 1.22), Vector3(0.12, 2.5, 0.08), Color(0.78, 0.78, 0.72))
            _detail_box(self, Vector3(float(x), 0.16, float(z) - 1.28), Vector3(5.6, 0.12, 0.12), Color(0.12, 0.12, 0.13))


func _detail_cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, metallic: float = 0.0) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius * 0.92
    mesh.bottom_radius = radius
    mesh.height = height
    var part := MeshInstance3D.new()
    part.mesh = mesh
    var material := _mat(color)
    material.metallic = metallic
    material.roughness = 0.62
    part.material_override = material
    part.position = pos
    parent.add_child(part)


func _build_industrial_props() -> void:
    var barrel_colors := [Color(0.30, 0.34, 0.31), Color(0.42, 0.25, 0.13), Color(0.22, 0.27, 0.31)]
    var index := 0
    for p in [Vector2(68, -48), Vector2(72, -48), Vector2(68, -60), Vector2(76, -60)]:
        var color: Color = barrel_colors[index % barrel_colors.size()]
        _detail_cylinder(self, Vector3(p.x, 0.62, p.y), 0.42, 1.18, color, 0.28)
        _detail_box(self, Vector3(p.x, 0.98, p.y), Vector3(0.82, 0.045, 0.82), Color(0.52, 0.54, 0.50))
        index += 1
    # Low wooden pallets and caution blocks add scale around the container stacks.
    for p in [Vector2(34, -70), Vector2(44, -70), Vector2(64, -70)]:
        _detail_box(self, Vector3(p.x, 0.12, p.y), Vector3(2.2, 0.22, 1.5), Color(0.34, 0.23, 0.13))
        for slat in 3:
            _detail_box(self, Vector3(p.x - 0.72 + slat * 0.72, 0.27, p.y), Vector3(0.12, 0.10, 1.35), Color(0.48, 0.34, 0.20))


func _build_tech_base_details() -> void:
    # Antenna mast, cross arms and beacon on the raised fictional technology platform.
    _detail_box(self, Vector3(67.0, 3.0, 36.0), Vector3(1.1, 0.22, 1.1), Color(0.09, 0.11, 0.14))
    _detail_cylinder(self, Vector3(67.0, 5.55, 36.0), 0.075, 5.0, Color(0.30, 0.34, 0.39), 0.72)
    _detail_box(self, Vector3(67.0, 5.5, 36.0), Vector3(2.2, 0.07, 0.07), Color(0.38, 0.42, 0.46))
    _detail_box(self, Vector3(67.0, 6.3, 36.0), Vector3(1.5, 0.06, 0.06), Color(0.38, 0.42, 0.46))
    _detail_cylinder(self, Vector3(67.0, 8.15, 36.0), 0.16, 0.22, Color(0.92, 0.12, 0.12))
    _detail_box(self, Vector3(60.0, 3.65, 45.72), Vector3(2.8, 1.3, 0.12), Color(0.055, 0.075, 0.09))
    _detail_box(self, Vector3(60.0, 4.0, 45.63), Vector3(1.5, 0.055, 0.035), Color(0.12, 0.68, 0.78), true)
    for px in [57.8, 62.2]:
        _detail_box(self, Vector3(px, 3.55, 45.62), Vector3(0.10, 0.5, 0.05), Color(0.28, 0.32, 0.36))
    # Small external power conduits on the platform edge.
    for px in [52.0, 68.0]:
        _detail_box(self, Vector3(px, 3.12, 36.0), Vector3(0.22, 0.34, 4.0), Color(0.11, 0.13, 0.16))


func _build_canal_surface_details() -> void:
    # Subtle, non-colliding surface glints break up the flat canal color.
    for x in range(-90, 100, 20):
        _detail_box(self, Vector3(float(x), 0.035, -80.0), Vector3(7.5, 0.012, 0.045), Color(0.24, 0.48, 0.58))
    for z in [-87.0, -73.0]:
        for x in range(-88, 100, 12):
            _detail_box(self, Vector3(float(x), 0.52, z), Vector3(0.10, 0.38, 0.10), Color(0.26, 0.29, 0.31))


func _build_scattered_rocks() -> void:
    var count: int = [18, 34, 48][GameSettings.graphics_quality]
    for i in count:
        var x := rng.randf_range(-92.0, 92.0)
        var z := rng.randf_range(-92.0, 92.0)
        if absf(z) < 9.0 or absf(z + 26.0) < 8.0 or absf(z + 80.0) < 8.0:
            continue
        var rock := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = rng.randf_range(0.25, 0.8)
        mesh.height = rng.randf_range(0.3, 0.9)
        rock.mesh = mesh
        rock.scale = Vector3(rng.randf_range(0.8, 1.6), rng.randf_range(0.45, 0.85), rng.randf_range(0.8, 1.5))
        rock.position = Vector3(x, _terrain_height_at(x, z) + 0.12, z)
        rock.rotation_degrees.y = rng.randf_range(0.0, 180.0)
        rock.material_override = _mat(Color(0.30, 0.31, 0.29).lerp(Color(0.48, 0.45, 0.38), rng.randf()))
        add_child(rock)


func _build_grass_tufts() -> void:
    var clusters: int = [28, 52, 80][GameSettings.graphics_quality]
    var blade_mesh := BoxMesh.new()
    blade_mesh.size = Vector3(0.055, 0.42, 0.055)
    var grass_colors := [Color(0.22, 0.34, 0.12), Color(0.31, 0.42, 0.16), Color(0.44, 0.46, 0.19)]
    var transforms_by_color: Array = [[], [], []]
    for i in clusters:
        var x := rng.randf_range(-94.0, 94.0)
        var z := rng.randf_range(-94.0, 94.0)
        if absf(z) < 8.0 or absf(z + 26.0) < 8.0 or absf(z + 80.0) < 8.0:
            continue
        for blade in 3:
            var color_index := rng.randi_range(0, grass_colors.size() - 1)
            var px := x + rng.randf_range(-0.18, 0.18)
            var pz := z + rng.randf_range(-0.18, 0.18)
            var rotation := deg_to_rad(rng.randf_range(-18.0, 18.0))
            var basis := Basis.from_euler(Vector3(0.0, 0.0, rotation))
            var origin := Vector3(px, _terrain_height_at(px, pz) + 0.20, pz)
            transforms_by_color[color_index].append(Transform3D(basis, origin))
    # Three batched MultiMeshes replace hundreds of individual grass nodes.
    for color_index in grass_colors.size():
        var multimesh := MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = blade_mesh
        multimesh.instance_count = transforms_by_color[color_index].size()
        for instance_index in multimesh.instance_count:
            multimesh.set_instance_transform(instance_index, transforms_by_color[color_index][instance_index])
        var grass_batch := MultiMeshInstance3D.new()
        grass_batch.name = "GrassBatch_%d" % color_index
        grass_batch.multimesh = multimesh
        grass_batch.material_override = _mat(grass_colors[color_index])
        grass_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        grass_batch.visibility_range_end = 90.0
        add_child(grass_batch)

# ---------------------------------------------------------------- player + UI


func _build_loot_pickups() -> void:
    var pickups: Array[Dictionary] = [
        {"type": 0, "amount": 35, "label": "MED KIT", "position": Vector3(-4.0, 0.0, 9.0)},
        {"type": 1, "amount": 50, "label": "ARMOR PLATE", "position": Vector3(4.0, 0.0, 9.0)},
        {"type": 2, "weapon": "carbine", "amount": 40, "label": "CARBINE AMMO", "position": Vector3(0.0, 0.0, -9.0)},
        {"type": 2, "weapon": "shotgun", "amount": 16, "label": "SHOTGUN AMMO", "position": Vector3(-10.0, 0.0, -12.0)},
        {"type": 2, "weapon": "pistol", "amount": 30, "label": "PISTOL AMMO", "position": Vector3(10.0, 0.0, -12.0)},
        {"type": 3, "attachment": "red_dot", "amount": 1, "label": "RED DOT OPTIC", "position": Vector3(-12.0, 0.0, 3.0)},
        {"type": 3, "attachment": "compensator", "amount": 1, "label": "COMPENSATOR", "position": Vector3(12.0, 0.0, 3.0)},
        {"type": 3, "attachment": "angled_grip", "amount": 1, "label": "ANGLED GRIP", "position": Vector3(0.0, 0.0, 15.0)},
        {"type": 4, "weapon": "smg", "slot": 0, "rarity": 1, "amount": 1, "label": "V-9 COMPACT SMG", "position": Vector3(-7.0, 0.0, -16.0)},
        {"type": 4, "weapon": "dmr", "slot": 1, "rarity": 2, "amount": 1, "label": "S-14 MARKSMAN", "position": Vector3(7.0, 0.0, -16.0)}
    ]
    for data in pickups:
        var pickup = LootPickupScript.new()
        pickup.name = str(data["label"]).replace(" ", "_")
        pickup.pickup_type = int(data["type"])
        pickup.amount = int(data["amount"])
        pickup.label_text = str(data["label"])
        pickup.ammo_weapon_id = str(data.get("weapon", "carbine"))
        pickup.attachment_id = str(data.get("attachment", "red_dot"))
        pickup.weapon_id = str(data.get("weapon", "smg"))
        pickup.weapon_slot_index = int(data.get("slot", -1))
        pickup.rarity = int(data.get("rarity", 0))
        var pickup_position: Vector3 = data["position"]
        pickup_position.y += _terrain_height_at(pickup_position.x, pickup_position.z)
        pickup.position = pickup_position
        pickup.pickup_collected.connect(_on_pickup_collected)
        add_child(pickup)

    # Three repeatable local supply caches add extra consumable/ammo choices.
    var cache_centers: Array[Vector3] = [
        Vector3(22.0, 0.0, -24.0),
        Vector3(-28.0, 0.0, -25.0),
        Vector3(26.0, 0.0, 28.0)
    ]
    var cache_offsets: Array[Vector3] = [
        Vector3(-1.0, 0.0, -0.7), Vector3(1.0, 0.0, -0.7),
        Vector3(-1.0, 0.0, 0.7), Vector3(1.0, 0.0, 0.7)
    ]
    for cache_index in cache_centers.size():
        var center: Vector3 = cache_centers[cache_index]
        _box(center, Vector3(1.5, 0.9, 1.1), Color(0.22, 0.25, 0.27))
        _label("SUPPLY CACHE %02d" % (cache_index + 1), center + Vector3(0.0, 1.5, 0.0))
        var cache_items: Array[Dictionary] = MatchRulesScript.roll_supply_cache(801103 + cache_index)
        for item_index in cache_items.size():
            var item_data: Dictionary = cache_items[item_index]
            var cache_pickup = LootPickupScript.new()
            cache_pickup.name = "Cache%02d_%s_%02d" % [cache_index + 1, str(item_data["label"]).replace(" ", "_"), item_index]
            cache_pickup.pickup_type = int(item_data["type"])
            cache_pickup.amount = int(item_data["amount"])
            cache_pickup.label_text = str(item_data["label"])
            cache_pickup.ammo_weapon_id = str(item_data.get("weapon", "carbine"))
            cache_pickup.attachment_id = str(item_data.get("attachment", "red_dot"))
            cache_pickup.weapon_id = str(item_data.get("weapon", "smg"))
            cache_pickup.weapon_slot_index = int(item_data.get("slot", -1))
            cache_pickup.rarity = int(item_data.get("rarity", 0))
            var cache_position: Vector3 = center + cache_offsets[item_index]
            cache_position.y += _terrain_height_at(cache_position.x, cache_position.z)
            cache_pickup.position = cache_position
            cache_pickup.pickup_collected.connect(_on_pickup_collected)
            add_child(cache_pickup)

func spawn_ground_weapon(weapon_data: Dictionary, drop_position: Vector3) -> void:
    if not weapon_data.has("weapon_id"):
        return
    var pickup = LootPickupScript.new()
    pickup.name = "Dropped_" + str(weapon_data["weapon_id"]).to_upper()
    pickup.pickup_type = 4
    pickup.weapon_id = str(weapon_data["weapon_id"])
    pickup.weapon_slot_index = int(weapon_data.get("slot_index", 0))
    pickup.rarity = int(weapon_data.get("rarity", 0))
    pickup.weapon_magazine = int(weapon_data.get("magazine", 0))
    pickup.weapon_reserve = int(weapon_data.get("reserve", 0))
    pickup.label_text = {"carbine": "R-12 CARBINE", "shotgun": "BREACH-8 SHOTGUN", "smg": "V-9 COMPACT SMG", "dmr": "S-14 MARKSMAN"}.get(pickup.weapon_id, pickup.weapon_id)
    pickup.position = drop_position
    pickup.pickup_collected.connect(_on_pickup_collected)
    add_child(pickup)


func _spawn_player() -> void:
    player = PlayerScript.new()
    var spawn_position := SPAWN
    if terrain_instance != null and terrain_instance.has_method("get_height_at_local_position"):
        spawn_position.y = terrain_instance.get_height_at_local_position(SPAWN.x, SPAWN.z) + 1.0
    player.position = spawn_position
    player.spawn_point = spawn_position
    add_child(player)







## Adds a small offline hostile patrol for local combat iteration.
## Positions are sampled from the Bihta DEM; this is not ranked matchmaking.
func _build_enemy_bots() -> void:
    # Eight local hostiles create a short but complete first offline match.
    # They stay dormant until the airdrop landing activates the combat phase.
    var patrol_points: Array[Vector2] = [
        Vector2(-12.0, -8.0),
        Vector2(12.0, -8.0),
        Vector2(-36.0, -34.0),
        Vector2(36.0, -34.0),
        Vector2(-52.0, 8.0),
        Vector2(52.0, 8.0),
        Vector2(-32.0, 42.0),
        Vector2(32.0, 42.0)
    ]
    for index in patrol_points.size():
        var point := patrol_points[index]
        var bot = EnemyBotScript.new()
        bot.name = "BihtaEnemyBot_%02d" % index
        bot.position = Vector3(point.x, _terrain_height_at(point.x, point.y) + 0.05, point.y)
        add_child(bot)

func _start_drop_test() -> void:
    if vehicle != null and vehicle.driver == player:
        if hit_label != null:
            hit_label.text = "EXIT VEHICLE BEFORE STARTING DROP"
        return
    player.start_drop()
    drop_button.text = "RESET DROP"
    parachute_button.visible = true
    parachute_button.disabled = false
    parachute_button.text = "DEPLOY CHUTE"
    if hit_label != null:
        hit_label.text = "FREEFALL  ·  DEPLOY BEFORE LANDING"


func _deploy_parachute() -> void:
    if player.deploy_parachute():
        parachute_button.text = "CHUTE DEPLOYED"
        parachute_button.disabled = true
        if hit_label != null:
            hit_label.text = "PARACHUTE OPEN  ·  STEER TO LAND"

func _build_vehicle() -> void:
    vehicle = VehicleControllerScript.new()
    vehicle.name = "PracticeSUV"
    vehicle.position = Vector3(6.0, _terrain_height_at(6.0, 12.0), 12.0)
    add_child(vehicle)


func _toggle_vehicle() -> void:
    if vehicle == null or player == null:
        return
    if vehicle.driver == player:
        vehicle.exit()
        if hit_label != null:
            hit_label.text = "EXITED VEHICLE"
        if drive_button != null:
            drive_button.text = "ENTER VEHICLE"
        if touch != null:
            touch.set_vehicle_mode(false)
        return
    if vehicle.driver == null and player.global_position.distance_to(vehicle.global_position) <= 8.0:
        vehicle.enter(player)
        if touch != null:
            touch.set_vehicle_mode(true)
        if hit_label != null:
            hit_label.text = "DRIVING  ·  HOLD W / JOYSTICK UP"
        if drive_button != null:
            drive_button.text = "EXIT VEHICLE"
    elif hit_label != null:
        hit_label.text = "MOVE CLOSER TO THE VEHICLE  ·  PRESS E"

func _build_match_flow() -> void:
    match_flow = MatchFlowScript.new()
    match_flow.name = "OfflineMatchFlow"
    add_child(match_flow)
    match_flow.phase_changed.connect(_on_match_phase_changed)
    match_flow.match_won.connect(func() -> void: _show_match_result(true))
    match_flow.match_lost.connect(func() -> void: _show_match_result(false))


func _start_offline_match() -> void:
    if match_flow == null or match_flow.phase != MatchFlowScript.PHASE_WAITING:
        return
    var bots: Array = get_tree().get_nodes_in_group("enemy_bot")
    var selected_queue := MatchRulesScript.QUEUE_SOLO
    if queue_mode_option != null and queue_mode_option.item_count > 0:
        selected_queue = queue_mode_option.get_item_text(queue_mode_option.selected)
    if match_flow.start_match(player, bots, selected_queue):
        if queue_mode_option != null:
            queue_mode_option.disabled = true
        if match_button != null:
            match_button.disabled = true
            match_button.text = "MATCH STARTING..."
        if hit_label != null:
            hit_label.text = "MATCH COUNTDOWN  ·  GET READY"


func _on_match_phase_changed(_phase: String, detail: String) -> void:
    if is_instance_valid(safe_zone):
        safe_zone.call("set_match_active", _phase == MatchFlowScript.PHASE_ACTIVE)
    if match_status_label != null:
        match_status_label.text = detail
    if hit_label != null and _phase in [MatchFlowScript.PHASE_AIRDROP, MatchFlowScript.PHASE_ACTIVE]:
        hit_label.text = detail
    _refresh_revive_button()


func _share_team_medkit() -> void:
    if match_flow != null and match_flow.share_medkit_nearest():
        if hit_label != null:
            hit_label.text = "MED KIT SHARED WITH NEAREST TEAMMATE"
    elif hit_label != null:
        hit_label.text = "NEED MED KIT + TEAMMATE WITHIN 4M"


func _begin_player_self_revive() -> void:
    if match_flow != null and match_flow.begin_player_self_revive():
        if hit_label != null:
            hit_label.text = "SELF REVIVE STARTED  ·  HOLD STILL"
    elif hit_label != null:
        hit_label.text = "SELF REVIVE NEEDS A MED KIT"


func _on_squad_command_selected(index: int) -> void:
    if match_flow == null:
        return
    var commands := ["FOLLOW", "HOLD", "AGGRESSIVE"]
    if index >= 0 and index < commands.size():
        if not match_flow.issue_squad_command(commands[index]) and hit_label != null:
            hit_label.text = "SQUAD ORDERS AVAILABLE AFTER MATCH START"


func _begin_teammate_revive() -> void:
    if match_flow != null and match_flow.begin_revive_nearest():
        if revive_button != null:
            revive_button.text = "REVIVING..."
            revive_button.disabled = true
    elif hit_label != null:
        hit_label.text = "GET CLOSER TO A DOWNED TEAMMATE"


func _refresh_revive_button() -> void:
    if revive_button == null or match_flow == null:
        return
    var has_squad: bool = match_flow.configured_team_size > 1
    revive_button.visible = has_squad
    if squad_command_option != null:
        squad_command_option.visible = has_squad
        squad_command_option.disabled = match_flow.phase not in [MatchFlowScript.PHASE_COUNTDOWN, MatchFlowScript.PHASE_AIRDROP, MatchFlowScript.PHASE_ACTIVE]
    var reviving := is_instance_valid(match_flow.revive_target)
    revive_button.disabled = not has_squad or match_flow.phase != MatchFlowScript.PHASE_ACTIVE or match_flow.get_downed_squadmate_count() <= 0 or reviving
    revive_button.text = "REVIVING..." if reviving else "REVIVE TEAMMATE"
    if share_medkit_button != null:
        share_medkit_button.visible = has_squad
        share_medkit_button.disabled = not has_squad or match_flow.phase != MatchFlowScript.PHASE_ACTIVE or player.inventory.get_item_count("med_kit") <= 0
    if self_revive_button != null:
        var stats = player.get("combat_stats")
        var downed := stats != null and bool(stats.get("is_downed"))
        self_revive_button.visible = downed
        self_revive_button.disabled = not downed or player.inventory.get_item_count("med_kit") <= 0 or match_flow.self_revive_active
        self_revive_button.text = "SELF REVIVING..." if match_flow.self_revive_active else "SELF REVIVE  ·  MED KIT"


func _on_queue_mode_selected(_index: int) -> void:
    if revive_button != null:
        revive_button.visible = queue_mode_option.selected > 0


func _show_match_result(won: bool) -> void:
    if game_over_layer == null:
        return
    game_over_crown.visible = won
    game_over_crown.scale = Vector2(0.25, 0.25) if won else Vector2.ONE
    game_over_title.text = "BIHAR KE BAADSHAAH" if won else "ELIMINATED"
    game_over_title.scale = Vector2(0.92, 0.92)
    game_over_title.add_theme_font_size_override("font_size", 32 if won else 38)
    game_over_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28) if won else UIStyle.RED)
    game_over_tagline.text = "REBELS NEVER FALLS" if won else "THE BATTLE ENDS HERE"
    game_over_tagline.visible = true
    game_over_tagline.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84) if won else Color(0.72, 0.76, 0.84))
    game_over_subtitle.text = match_flow.get_result_summary() + "  ·  OFFLINE TEST DATA"
    game_over_layer.visible = true
    if won:
        var victory_tween := create_tween()
        victory_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
        victory_tween.tween_property(game_over_crown, "scale", Vector2.ONE, 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        victory_tween.parallel().tween_property(game_over_title, "scale", Vector2.ONE, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if match_button != null:
        match_button.disabled = true
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_safe_zone() -> void:
    safe_zone = SafeZoneScript.new()
    safe_zone.name = "OfflineSafeZone"
    add_child(safe_zone)
    safe_zone.setup(player)
    safe_zone.status_changed.connect(_on_zone_status_changed)


func _build_hud() -> void:
    var hud := CanvasLayer.new()
    add_child(hud)

    info_label = UIStyle.make_label("", 15)
    info_label.position = Vector2(16, 12)
    info_label.add_theme_color_override("font_shadow_color", Color.BLACK)
    info_label.add_theme_constant_override("shadow_offset_x", 1)
    info_label.add_theme_constant_override("shadow_offset_y", 1)
    hud.add_child(info_label)

    aim_button = Button.new()
    aim_button.name = "AimToggleButton"
    aim_button.text = "AIM  ·  OFF"
    aim_button.toggle_mode = true
    aim_button.anchor_left = 1.0
    aim_button.anchor_right = 1.0
    aim_button.offset_left = -190.0
    aim_button.offset_right = -16.0
    aim_button.offset_top = 366.0
    aim_button.offset_bottom = 410.0
    aim_button.toggled.connect(_on_aim_toggled)
    hud.add_child(aim_button)

    weapon_label = UIStyle.make_label("", 18, UIStyle.RED)
    weapon_label.position = Vector2(16, 68)
    hud.add_child(weapon_label)

    hit_label = UIStyle.make_label("PRACTICE RANGE  ·  STATIONARY TARGETS", 12, Color(0.8, 0.82, 0.88))
    hit_label.position = Vector2(16, 98)
    hud.add_child(hit_label)

    stats_label = UIStyle.make_label("", 14, Color(0.35, 0.95, 0.62))
    stats_label.position = Vector2(16, 122)
    hud.add_child(stats_label)
    zone_label = UIStyle.make_label("", 12, Color(1.0, 0.35, 0.45))
    zone_label.position = Vector2(16, 146)
    hud.add_child(zone_label)
    match_status_label = UIStyle.make_label("MATCH  ·  WAITING", 13, Color(0.95, 0.72, 0.28))
    match_status_label.position = Vector2(16, 170)
    hud.add_child(match_status_label)
    queue_mode_option = OptionButton.new()
    queue_mode_option.name = "OfflineQueueMode"
    queue_mode_option.add_item("SOLO")
    queue_mode_option.add_item("DUO")
    queue_mode_option.add_item("SQUAD")
    queue_mode_option.position = Vector2(16, 194)
    queue_mode_option.custom_minimum_size = Vector2(150, 38)
    queue_mode_option.tooltip_text = "Offline prototype team sizes. Duo and Squad spawn local AI companions; no online party is created."
    queue_mode_option.item_selected.connect(_on_queue_mode_selected)
    hud.add_child(queue_mode_option)
    revive_button = Button.new()
    revive_button.name = "ReviveTeammateButton"
    revive_button.text = "REVIVE TEAMMATE"
    revive_button.position = Vector2(16, 238)
    revive_button.custom_minimum_size = Vector2(174, 38)
    revive_button.visible = false
    revive_button.disabled = true
    revive_button.pressed.connect(_begin_teammate_revive)
    hud.add_child(revive_button)
    squad_command_option = OptionButton.new()
    squad_command_option.name = "SquadCommandSelector"
    squad_command_option.add_item("FOLLOW")
    squad_command_option.add_item("HOLD POSITION")
    squad_command_option.add_item("AGGRESSIVE")
    squad_command_option.position = Vector2(16, 282)
    squad_command_option.custom_minimum_size = Vector2(174, 38)
    squad_command_option.visible = false
    squad_command_option.tooltip_text = "Offline AI orders: Follow, hold position or advance and engage nearby hostiles."
    squad_command_option.item_selected.connect(_on_squad_command_selected)
    hud.add_child(squad_command_option)
    share_medkit_button = Button.new()
    share_medkit_button.name = "ShareTeamMedkitButton"
    share_medkit_button.text = "GIVE TEAM MED KIT"
    share_medkit_button.position = Vector2(16, 326)
    share_medkit_button.custom_minimum_size = Vector2(174, 38)
    share_medkit_button.visible = false
    share_medkit_button.pressed.connect(_share_team_medkit)
    hud.add_child(share_medkit_button)
    self_revive_button = Button.new()
    self_revive_button.name = "PlayerSelfReviveButton"
    self_revive_button.text = "SELF REVIVE  ·  MED KIT"
    self_revive_button.position = Vector2(16, 370)
    self_revive_button.custom_minimum_size = Vector2(190, 38)
    self_revive_button.visible = false
    self_revive_button.pressed.connect(_begin_player_self_revive)
    hud.add_child(self_revive_button)
    player.combat_stats.stats_changed.connect(_on_stats_changed)
    player.combat_stats.eliminated.connect(_on_player_eliminated)
    _on_stats_changed(player.combat_stats.health, player.combat_stats.armor)

    var reticle := CombatReticleScript.new()
    reticle.name = "CombatReticle"
    reticle.setup(player.weapon_system)
    hud.add_child(reticle)

    var enemy_direction_indicator := EnemyDirectionIndicatorScript.new()
    enemy_direction_indicator.name = "EnemyFootstepDirection"
    hud.add_child(enemy_direction_indicator)
    enemy_direction_indicator.setup(player)

    drive_button = Button.new()
    drive_button.text = "ENTER VEHICLE"
    drive_button.anchor_left = 1.0
    drive_button.anchor_right = 1.0
    drive_button.offset_left = -190.0
    drive_button.offset_right = -16.0
    drive_button.offset_top = 68.0
    drive_button.offset_bottom = 112.0
    drive_button.pressed.connect(_toggle_vehicle)
    hud.add_child(drive_button)

    loadout_button = Button.new()
    loadout_button.text = "WEAPON LOADOUT"
    loadout_button.anchor_left = 1.0
    loadout_button.anchor_right = 1.0
    loadout_button.offset_left = -190.0
    loadout_button.offset_right = -16.0
    loadout_button.offset_top = 118.0
    loadout_button.offset_bottom = 160.0
    loadout_button.pressed.connect(_toggle_loadout)
    hud.add_child(loadout_button)

    loadout_panel = PanelContainer.new()
    loadout_panel.position = Vector2(16, 176)
    loadout_panel.custom_minimum_size = Vector2(310, 350)
    loadout_panel.visible = false
    var loadout_box := VBoxContainer.new()
    loadout_box.add_child(UIStyle.make_label("TWO MAIN SLOTS  +  PISTOL", 14, UIStyle.RED))
    loadout_box.add_child(UIStyle.make_label("GROUND WEAPONS AUTO-SWAP INTO THEIR MARKED SLOT", 10, Color(0.72, 0.76, 0.84)))
    loadout_label = UIStyle.make_label("", 12, Color(0.9, 0.92, 0.96))
    loadout_box.add_child(loadout_label)
    loadout_box.add_child(UIStyle.make_label("ATTACHMENT BAG  ·  EQUIP TO CURRENT WEAPON", 12, Color(0.72, 0.76, 0.84)))
    for attachment_id in ["red_dot", "scope_2x", "compensator", "angled_grip"]:
        var equip_button := Button.new()
        equip_button.text = "EQUIP  ·  " + str(player.weapon_system.ATTACHMENTS[attachment_id]["label"])
        equip_button.custom_minimum_size.y = 34
        equip_button.pressed.connect(_equip_attachment.bind(attachment_id))
        loadout_box.add_child(equip_button)
    loadout_panel.add_child(loadout_box)
    hud.add_child(loadout_panel)

    backpack_button = Button.new()
    backpack_button.text = "BACKPACK  [B]"
    backpack_button.anchor_left = 1.0
    backpack_button.anchor_right = 1.0
    backpack_button.offset_left = -190.0
    backpack_button.offset_right = -16.0
    backpack_button.offset_top = 268.0
    backpack_button.offset_bottom = 310.0
    backpack_button.pressed.connect(_toggle_backpack)
    hud.add_child(backpack_button)

    match_button = Button.new()
    match_button.text = "START MATCH"
    match_button.anchor_left = 1.0
    match_button.anchor_right = 1.0
    match_button.offset_left = -190.0
    match_button.offset_right = -16.0
    match_button.offset_top = 318.0
    match_button.offset_bottom = 360.0
    match_button.pressed.connect(_start_offline_match)
    hud.add_child(match_button)

    backpack_panel = PanelContainer.new()
    backpack_panel.position = Vector2(16, 176)
    backpack_panel.custom_minimum_size = Vector2(320, 250)
    backpack_panel.visible = false
    var backpack_box := VBoxContainer.new()
    backpack_box.add_theme_constant_override("separation", 8)
    backpack_box.add_child(UIStyle.make_label("FIELD BACKPACK", 16, UIStyle.RED))
    backpack_label = UIStyle.make_label("", 12, Color(0.9, 0.92, 0.96))
    backpack_box.add_child(backpack_label)
    medkit_button = Button.new()
    medkit_button.text = "USE MED KIT"
    medkit_button.pressed.connect(func() -> void: _use_backpack_item("med_kit"))
    backpack_box.add_child(medkit_button)
    armor_button = Button.new()
    armor_button.text = "USE ARMOR PLATE"
    armor_button.pressed.connect(func() -> void: _use_backpack_item("armor_plate"))
    backpack_box.add_child(armor_button)
    backpack_panel.add_child(backpack_box)
    hud.add_child(backpack_panel)
    player.inventory.inventory_changed.connect(_refresh_backpack)
    _refresh_backpack()

    drop_button = Button.new()
    drop_button.text = "START DROP"
    drop_button.anchor_left = 1.0
    drop_button.anchor_right = 1.0
    drop_button.offset_left = -190.0
    drop_button.offset_right = -16.0
    drop_button.offset_top = 168.0
    drop_button.offset_bottom = 210.0
    drop_button.pressed.connect(_start_drop_test)
    hud.add_child(drop_button)

    parachute_button = Button.new()
    parachute_button.text = "DEPLOY CHUTE"
    parachute_button.anchor_left = 1.0
    parachute_button.anchor_right = 1.0
    parachute_button.offset_left = -190.0
    parachute_button.offset_right = -16.0
    parachute_button.offset_top = 218.0
    parachute_button.offset_bottom = 260.0
    parachute_button.visible = false
    parachute_button.pressed.connect(_deploy_parachute)
    hud.add_child(parachute_button)

    var weapon_system = player.weapon_system
    weapon_system.state_changed.connect(_on_weapon_state_changed)
    weapon_system.hit_confirmed.connect(_on_hit_confirmed)
    _on_weapon_state_changed(weapon_system.get_hud_text())

    if GameSettings.uses_touch_controls():
        touch = TouchControlsScript.new()
        hud.add_child(touch)
        touch.look_delta.connect(player.apply_look_pixels)
        touch.vehicle_exit_requested.connect(_toggle_vehicle)

    var menu_btn := Button.new()
    menu_btn.text = "MENU"
    UIStyle.style_button(menu_btn, 18)
    menu_btn.anchor_left = 1.0
    menu_btn.anchor_right = 1.0
    menu_btn.offset_left = -120
    menu_btn.offset_right = -16
    menu_btn.offset_top = 12
    menu_btn.offset_bottom = 58
    menu_btn.pressed.connect(func() -> void: _set_paused(true))
    hud.add_child(menu_btn)

    # Always-visible tactical minimap. Tap it to open the live full-screen map.
    battle_map = BattleMapScript.new()
    battle_map.name = "BattleMap"
    battle_map.player = player
    battle_map.safe_zone = safe_zone
    battle_map.z_index = 5
    battle_map.expanded_changed.connect(_on_map_expanded)
    hud.add_child(battle_map)
    game_over_layer = CanvasLayer.new()
    game_over_layer.layer = 20
    game_over_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    game_over_layer.visible = false
    add_child(game_over_layer)

    var game_over_dim := ColorRect.new()
    game_over_dim.color = Color(0.015, 0.02, 0.035, 0.88)
    game_over_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_layer.add_child(game_over_dim)

    var game_over_center := CenterContainer.new()
    game_over_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_layer.add_child(game_over_center)

    var game_over_box := VBoxContainer.new()
    game_over_box.add_theme_constant_override("separation", 12)
    game_over_box.custom_minimum_size.x = 340
    game_over_center.add_child(game_over_box)
    game_over_crown = UIStyle.make_label("♛", 52, Color(1.0, 0.76, 0.20))
    game_over_crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_crown.add_theme_color_override("font_color", Color(1.0, 0.76, 0.20))
    game_over_box.add_child(game_over_crown)
    game_over_title = UIStyle.make_label("ELIMINATED", 38, UIStyle.RED)
    game_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    game_over_box.add_child(game_over_title)
    game_over_tagline = UIStyle.make_label("THE BATTLE ENDS HERE", 18, Color(0.94, 0.91, 0.84))
    game_over_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_box.add_child(game_over_tagline)
    var victory_rule := ColorRect.new()
    victory_rule.custom_minimum_size = Vector2(180.0, 2.0)
    victory_rule.color = Color(0.82, 0.56, 0.16)
    victory_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    game_over_box.add_child(victory_rule)
    game_over_subtitle = UIStyle.make_label("OFFLINE TEST MATCH  ·  NO ONLINE RANK AFFECTED", 12, Color(0.82, 0.84, 0.9))
    game_over_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_box.add_child(game_over_subtitle)
    game_over_box.add_child(_pause_button("REMATCH", _retry_practice))
    game_over_box.add_child(_pause_button("MAIN MENU", _go_menu))



func _build_pause_menu() -> void:
    pause_layer = CanvasLayer.new()
    pause_layer.layer = 10
    pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    pause_layer.visible = false
    add_child(pause_layer)

    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.6)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_layer.add_child(dim)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_layer.add_child(center)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    box.custom_minimum_size.x = 320
    center.add_child(box)

    box.add_child(UIStyle.make_label("PAUSED", 34, UIStyle.RED))
    box.add_child(_pause_button("RESUME", func() -> void: _set_paused(false)))
    box.add_child(_pause_button("SETTINGS", func() -> void: pause_layer.add_child(SettingsMenu.new())))
    box.add_child(_pause_button("MAIN MENU", _go_menu))


func _pause_button(text: String, handler: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(320, 56)
    UIStyle.style_button(b, 20)
    b.pressed.connect(func() -> void:
        AudioManager.play_sfx("ui_click")
        handler.call()
    )
    return b


func _go_menu() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    get_tree().change_scene_to_file(MENU_SCENE)


func _set_paused(p: bool) -> void:
    get_tree().paused = p
    pause_layer.visible = p
    if p and touch != null:
        touch.release_all()
    _apply_mouse_mode()


func _apply_mouse_mode() -> void:
    if get_tree().paused or GameSettings.uses_touch_controls():
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    else:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause"):
        _set_paused(not get_tree().paused)
    if event.is_action_pressed("inventory"):
        if event is InputEventKey and (event as InputEventKey).echo:
            return
        _toggle_loadout()
    if event.is_action_pressed("backpack"):
        if event is InputEventKey and (event as InputEventKey).echo:
            return
        _toggle_backpack()
    if event.is_action_pressed("start_drop"):
        _start_drop_test()
    if event.is_action_pressed("deploy_parachute"):
        _deploy_parachute()
    if event.is_action_pressed("interact"):
        if event is InputEventKey and (event as InputEventKey).echo:
            return
        _toggle_vehicle()


func _process(_delta: float) -> void:
    _refresh_revive_button()
    if not player.drop_active and drop_button != null and drop_button.text == "RESET DROP":
        drop_button.text = "START DROP"
        parachute_button.visible = false
        parachute_button.disabled = false
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    if vehicle != null and vehicle.driver == player:
        speed = absf(vehicle.speed)
        if drive_button != null:
            drive_button.text = "EXIT VEHICLE  ·  %03d KM/H" % int(speed * 3.6)
    var hint := "Left stick move · drag look · FIRE · RELOAD · SWAP · DROP" if GameSettings.uses_touch_controls() else "WASD move · Shift sprint · Space jump · LMB fire · R reload · 1/2/3 weapons · F drop · G chute"
    info_label.text = "REBELS OF BIHAR - OFFLINE PRACTICE RANGE\nFPS %d | Speed %.1f m/s | Graphics: %s\n%s" % [
        Engine.get_frames_per_second(), speed, GameSettings.QUALITY_NAMES[GameSettings.graphics_quality], hint]


func _on_aim_toggled(enabled: bool) -> void:
    if player != null and player.weapon_system != null:
        player.weapon_system.touch_aim_enabled = enabled
        player.weapon_system.set_aiming(enabled)
    if aim_button != null:
        aim_button.text = "AIM  ·  ON" if enabled else "AIM  ·  OFF"


func _on_weapon_state_changed(text: String) -> void:
    if weapon_label != null:
        weapon_label.text = text
    if loadout_label != null and player != null:
        loadout_label.text = player.weapon_system.get_loadout_text()


func _equip_attachment(attachment_id: String) -> void:
    if player != null and player.weapon_system.equip_attachment_from_inventory(attachment_id):
        if hit_label != null:
            hit_label.text = "EQUIPPED  ·  " + str(player.weapon_system.ATTACHMENTS[attachment_id]["label"])
    elif hit_label != null:
        hit_label.text = "NO LOOT  ·  " + str(player.weapon_system.ATTACHMENTS[attachment_id]["label"])
    if loadout_label != null and player != null:
        loadout_label.text = player.weapon_system.get_loadout_text()


func _toggle_loadout() -> void:
    if loadout_panel != null:
        loadout_panel.visible = not loadout_panel.visible
        if loadout_panel.visible:
            backpack_panel.visible = false
            if player != null:
                loadout_label.text = player.weapon_system.get_loadout_text()


func _toggle_backpack() -> void:
    if backpack_panel != null:
        backpack_panel.visible = not backpack_panel.visible
        if backpack_panel.visible:
            loadout_panel.visible = false
            _refresh_backpack()


func _refresh_backpack(_unused = null) -> void:
    if backpack_label == null or player == null or player.inventory == null:
        return
    backpack_label.text = player.inventory.get_summary()
    medkit_button.disabled = player.inventory.get_item_count("med_kit") <= 0 or player.combat_stats.health >= 100.0
    armor_button.disabled = player.inventory.get_item_count("armor_plate") <= 0 or player.combat_stats.armor >= 100.0


func _use_backpack_item(item_id: String) -> void:
    if player != null and player.inventory.use_item(item_id):
        if hit_label != null:
            hit_label.text = "USED  ·  " + ("MED KIT" if item_id == "med_kit" else "ARMOR PLATE")
    elif hit_label != null:
        hit_label.text = "ITEM CANNOT BE USED RIGHT NOW"
    _refresh_backpack()


func _on_hit_confirmed(target_name: String) -> void:
    if hit_label != null:
        hit_label.text = "HIT CONFIRMED  ·  " + target_name


func _on_stats_changed(health: float, armor: float) -> void:
    if stats_label != null:
        stats_label.text = "HP %03d  ·  ARMOR %03d" % [int(round(health)), int(round(armor))]
    _refresh_backpack()


func _on_pickup_collected(label_text: String) -> void:
    AudioManager.play_sfx("pickup")
    if hit_label != null:
        hit_label.text = "PICKED UP  ·  " + label_text


func _on_zone_status_changed(text: String) -> void:
    if text.begins_with("OUTSIDE SAFE ZONE"):
        AudioManager.play_sfx("zone_warning")
    if zone_label != null:
        var snapshot: Dictionary = safe_zone.call("get_zone_snapshot") if is_instance_valid(safe_zone) else {}
        if not snapshot.is_empty():
            var phase_text := "FINAL" if bool(snapshot["final"]) else "PHASE %d" % int(snapshot["phase"])
            var timer_text := "FINAL CIRCLE" if bool(snapshot["final"]) else "%02dS TO NEXT" % int(ceil(float(snapshot["seconds_to_next"])))
            zone_label.text = "%s  ·  %dM  ·  %s%s" % [
                phase_text,
                int(round(float(snapshot["radius"]))),
                timer_text,
                "  ·  OUTSIDE!" if text.begins_with("OUTSIDE SAFE ZONE") else ""
            ]
        else:
            zone_label.text = text


func _on_map_expanded(expanded: bool) -> void:
    if expanded and touch != null:
        touch.release_all()
        touch.set_process_input(false)
    elif touch != null:
        touch.set_process_input(true)



func _on_player_eliminated() -> void:
    if vehicle != null and vehicle.driver == player:
        vehicle.exit()
    if touch != null:
        touch.release_all()
    if game_over_layer != null:
        game_over_layer.visible = true
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _retry_practice() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()


# ---------------------------------------------------------------- expanded Bihta district

func _add_bihta_road(node_name: String, points: PackedVector2Array, width: float, material: Material) -> void:
    if points.size() < 2:
        return
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(points.size()):
        var previous := points[maxi(0, i - 1)]
        var following := points[mini(points.size() - 1, i + 1)]
        var direction := (following - previous).normalized()
        var perpendicular := Vector2(-direction.y, direction.x) * width * 0.5
        var point := points[i]
        var left := point + perpendicular
        var right := point - perpendicular
        surface.set_uv(Vector2(0.0, float(i) / float(points.size() - 1)))
        surface.add_vertex(Vector3(left.x, _terrain_height_at(left.x, left.y) + 0.045, left.y))
        surface.set_uv(Vector2(1.0, float(i) / float(points.size() - 1)))
        surface.add_vertex(Vector3(right.x, _terrain_height_at(right.x, right.y) + 0.045, right.y))
    for i in range(points.size() - 1):
        var a := i * 2
        var b := a + 1
        var c := a + 2
        var d := a + 3
        surface.add_index(a)
        surface.add_index(c)
        surface.add_index(b)
        surface.add_index(b)
        surface.add_index(c)
        surface.add_index(d)
    surface.generate_normals()
    var road_mesh := surface.commit()
    if road_mesh == null:
        return
    var road := MeshInstance3D.new()
    road.name = node_name
    road.mesh = road_mesh
    road.material_override = material
    road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(road)


func _build_outskirts_house(center: Vector2, variant: int) -> void:
    var palettes := [
        Color(0.76, 0.62, 0.43),
        Color(0.69, 0.48, 0.34),
        Color(0.82, 0.76, 0.62),
        Color(0.58, 0.57, 0.49)
    ]
    var wall_color: Color = palettes[variant % palettes.size()]
    var width := 8.0 if variant % 3 == 0 else 6.5
    var depth := 7.0 if variant % 2 == 0 else 8.5
    _box(Vector3(center.x, 2.0, center.y), Vector3(width, 4.0, depth), wall_color, Vector3.ZERO, true, true)
    _box(Vector3(center.x, 4.25, center.y), Vector3(width + 0.7, 0.55, depth + 0.7), Color(0.42, 0.22, 0.16), Vector3(0, 0, 0), true)
    _box(Vector3(center.x, 1.25, center.y - depth * 0.5 - 0.035), Vector3(1.2, 2.5, 0.12), Color(0.22, 0.14, 0.10), Vector3.ZERO, false)
    for side in [-1.0, 1.0]:
        _box(Vector3(center.x + side * width * 0.27, 2.45, center.y - depth * 0.5 - 0.045), Vector3(1.0, 0.9, 0.08), Color(0.20, 0.31, 0.34), Vector3.ZERO, false)


func _build_bihta_outskirts() -> void:
    # The installed 6 km Bihta-Amhara DEM is the ground reference. These
    # authored districts expand gameplay coverage; they are not survey-accurate
    # cadastral building footprints.
    var asphalt := _mat(Color(0.105, 0.11, 0.12))
    var road_edge := _mat(Color(0.72, 0.68, 0.56))
    var road_lines := _mat(Color(0.88, 0.84, 0.68))
    var village_points := PackedVector2Array([
        Vector2(-2600, -1700), Vector2(-1900, -1700), Vector2(-1200, -1700),
        Vector2(-500, -1700), Vector2(250, -1700), Vector2(950, -1700),
        Vector2(1650, -1700), Vector2(2350, -1700), Vector2(2700, -1100),
        Vector2(2700, -350), Vector2(2700, 400), Vector2(2700, 1150),
        Vector2(2700, 1900), Vector2(2700, 2600)
    ])
    _add_bihta_road("BihtaOuterEastWestRoad", PackedVector2Array([Vector2(-2850, -900), Vector2(-1800, -880), Vector2(-700, -920), Vector2(450, -860), Vector2(1600, -900), Vector2(2850, -850)]), 12.0, asphalt)
    _add_bihta_road("BihtaOuterNorthSouthRoad", PackedVector2Array([Vector2(900, -2850), Vector2(880, -1800), Vector2(940, -700), Vector2(900, 450), Vector2(920, 1600), Vector2(900, 2850)]), 10.0, asphalt)
    _add_bihta_road("AmharaVillageConnector", PackedVector2Array([Vector2(-2600, -1700), Vector2(-1900, -1550), Vector2(-1200, -1450), Vector2(-500, -1300), Vector2(250, -1120)]), 7.0, road_edge)
    _add_bihta_road("EducationCorridorConnector", PackedVector2Array([Vector2(900, 450), Vector2(1250, 900), Vector2(1650, 1400), Vector2(2150, 1900), Vector2(2700, 2350)]), 9.0, road_edge)
    for x in range(-2600, 2701, 100):
        _terrain_strip_x("OuterRoadCentreMarking", float(x), -900.0, 3.5, 0.18, road_lines, 0.065, 2)
    for x in range(-2500, 2501, 500):
        _label("BIHTA OUTER CONNECTOR", Vector3(float(x), 5.0, -875.0))

    # Four compact village clusters with collision-enabled low-rise houses.
    var village_centres := [
        Vector2(-2200, -1450), Vector2(-1150, -1250),
        Vector2(350, -1050), Vector2(2050, 1250)
    ]
    for village_index in range(village_centres.size()):
        var origin: Vector2 = village_centres[village_index]
        for house_index in range(6):
            var row := house_index / 3
            var column := house_index % 3
            var offset := Vector2(float(column) * 22.0 - 22.0, float(row) * 24.0 - 12.0)
            _build_outskirts_house(origin + offset, village_index + house_index)
        _label("BIHTA VILLAGE SECTOR %02d" % [village_index + 1], Vector3(origin.x, 11.0, origin.y - 42.0))

    # Industrial/logistics yards: large readable sheds, fenced perimeters,
    # container stacks and internal service lanes.
    var industrial_centres := [Vector2(-1450, 1050), Vector2(1550, -1750)]
    for yard_index in range(industrial_centres.size()):
        var yard: Vector2 = industrial_centres[yard_index]
        _box(Vector3(yard.x, 0.18, yard.y), Vector3(190, 0.35, 135), Color(0.30, 0.31, 0.29), Vector3.ZERO, true, true)
        for shed_index in range(4):
            var sx := yard.x - 62.0 + float(shed_index % 2) * 124.0
            var sz := yard.y - 34.0 + float(shed_index / 2) * 68.0
            _box(Vector3(sx, 7.0, sz), Vector3(48, 14, 38), Color(0.43, 0.47, 0.48), Vector3.ZERO, true, true)
            _box(Vector3(sx, 14.25, sz), Vector3(50, 0.5, 40), Color(0.22, 0.25, 0.28), Vector3.ZERO, true)
        for container_index in range(8):
            var cx := yard.x - 72.0 + float(container_index % 4) * 42.0
            var cz := yard.y + 54.0 + float(container_index / 4) * 18.0
            _box(Vector3(cx, 2.5, cz), Vector3(34, 5, 12), Color(0.48, 0.22 + float(container_index % 3) * 0.06, 0.14), Vector3.ZERO, true)
        _label("BIHTA INDUSTRIAL / LOGISTICS", Vector3(yard.x, 25.0, yard.y - 92.0))

    # A clearly marked education/technology gameplay corridor inspired by
    # the approved Bihta campus district plan.
    var campus := Vector2(2050, 2200)
    _box(Vector3(campus.x, 0.25, campus.y), Vector3(300, 0.5, 220), Color(0.30, 0.39, 0.32), Vector3.ZERO, true, true)
    var campus_names := ["IIT PATNA DISTRICT", "NIT PATNA BIHTA CAMPUS", "NSIT DISTRICT"]
    for campus_index in range(campus_names.size()):
        var cx := campus.x - 92.0 + float(campus_index) * 92.0
        _box(Vector3(cx, 10.0, campus.y), Vector3(70, 20, 48), Color(0.68, 0.68, 0.62), Vector3.ZERO, true, true)
        _box(Vector3(cx, 20.25, campus.y), Vector3(74, 0.5, 52), Color(0.24, 0.29, 0.34), Vector3.ZERO, true)
        _label(campus_names[campus_index], Vector3(cx, 27.0, campus.y - 34.0))
    _label("BIHTA EDUCATION & TECH CORRIDOR", Vector3(campus.x, 34.0, campus.y + 135.0))

    # Sparse farm plots and tree belts keep the expanded map legible on mobile.
    var field_materials := [Color(0.39, 0.46, 0.20), Color(0.48, 0.45, 0.22), Color(0.34, 0.42, 0.18)]
    for field_index in range(18):
        var fx := -2500.0 + float((field_index % 6) * 820)
        var fz := 350.0 + float((field_index / 6) * 720)
        var field := _box(Vector3(fx, 0.015, fz), Vector3(250, 0.03, 180), field_materials[field_index % field_materials.size()], Vector3.ZERO, false)
        field.name = "BihtaAgriculturalField_%02d" % field_index
    for tree_index in range(90):
        var tx := rng.randf_range(-2750.0, 2750.0)
        var tz := rng.randf_range(-2700.0, 2700.0)
        if absf(tx) < 260.0 and absf(tz) < 260.0:
            continue
        var trunk_height := rng.randf_range(3.5, 6.0)
        _box(Vector3(tx, trunk_height * 0.5, tz), Vector3(0.55, trunk_height, 0.55), Color(0.25, 0.16, 0.10), Vector3.ZERO, false)
        _box(Vector3(tx, trunk_height + 2.0, tz), Vector3(3.8, 4.2, 3.8), Color(0.16, 0.30, 0.14), Vector3.ZERO, false)
