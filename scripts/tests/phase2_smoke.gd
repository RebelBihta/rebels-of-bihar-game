extends SceneTree
## Lightweight automated checks for the offline Phase 2 systems.

func _initialize() -> void:
    call_deferred("_run_tests")


func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("PHASE2_SMOKE_FAIL: " + message)
        quit(1)


func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/gameplay/test_ground.tscn")
    _check(packed != null, "practice scene resource loads")
    var scene = packed.instantiate()
    root.add_child(scene)
    await process_frame

    # Build a tiny synthetic DEM to verify chunk boundaries and per-chunk collision.
    var test_dem := Image.create(33, 33, false, Image.FORMAT_RGBA8)
    for py in range(33):
        for px in range(33):
            var elevation_sample := float(py) / 32.0
            test_dem.set_pixel(px, py, Color(elevation_sample, elevation_sample, elevation_sample, 1.0))
    var test_dem_path := "user://phase2_chunk_test_dem.png"
    _check(test_dem.save_png(test_dem_path) == OK, "synthetic DEM fixture is written")
    var terrain_script = load("res://scripts/world/bihar_heightmap_terrain.gd")
    var chunked_terrain = terrain_script.new()
    chunked_terrain.heightmap_path = test_dem_path
    chunked_terrain.world_size_m = 128.0
    chunked_terrain.vertical_scale_m = 40.0
    chunked_terrain.grid_resolution = 33
    chunked_terrain.chunks_per_axis = 4
    chunked_terrain.generate_collision = true
    root.add_child(chunked_terrain)
    await process_frame
    chunked_terrain.build_terrain()
    await process_frame
    var terrain_visual_count := 0
    var terrain_collision_count := 0
    for terrain_child in chunked_terrain.get_children():
        if terrain_child is MeshInstance3D and String(terrain_child.name).begins_with("BiharTerrainChunk_"):
            terrain_visual_count += 1
            _check(terrain_child.mesh != null, "terrain visual chunk has a generated mesh")
        elif terrain_child is StaticBody3D and String(terrain_child.name).begins_with("BiharTerrainChunkCollision_"):
            terrain_collision_count += 1
            var chunk_collision = terrain_child.get_child(0) if terrain_child.get_child_count() > 0 else null
            _check(chunk_collision is CollisionShape3D and chunk_collision.shape != null, "terrain collision chunk has a generated shape")
    _check(terrain_visual_count == 16, "heightmap terrain is split into 4 by 4 visual chunks")
    _check(terrain_collision_count == 16, "each terrain chunk has an independent collision body")
    _check(is_equal_approx(float(chunked_terrain.get_height_at_local_position(0.0, -64.0)), 0.0), "chunked terrain height sampling returns lower edge elevation")
    _check(is_equal_approx(float(chunked_terrain.get_height_at_local_position(0.0, 64.0)), 40.0), "chunked terrain height sampling returns upper edge elevation")
    chunked_terrain.queue_free()
    await process_frame
    DirAccess.remove_absolute(ProjectSettings.globalize_path(test_dem_path))

    var player = scene.get("player")
    var vehicle = scene.get("vehicle")
    var safe_zone = scene.get("safe_zone")
    _check(player != null, "player is spawned")
    _check(vehicle != null, "practice vehicle is spawned")
    _check(safe_zone != null, "safe zone is spawned")
    _check(player.is_in_group("player"), "player group is registered")
    _check(player.get("camera") != null, "third-person camera is attached for stance and sprint FOV")

    var weapons = player.get("weapon_system")
    _check(weapons != null, "weapon controller is attached")
    _check(weapons.get("weapon_visual") != null, "detailed weapon visual is attached")
    _check(weapons.get("muzzle_flash") != null, "muzzle flash visual is attached")
    _check(weapons.get("magazine_visual") != null, "animated magazine visual is attached")
    _check(weapons.has_method("_update_weapon_motion"), "weapon recoil and sway animation is available")
    _check(weapons.has_method("get_reticle_gap"), "dynamic reticle spread calculation is available")
    _check(weapons.get_reticle_gap() > 0.0, "reticle spread returns a positive screen gap")
    _check(scene.find_child("CombatReticle", true, false) != null, "responsive combat reticle is attached to the HUD")
    _check(weapons.has_method("_spawn_hit_spark"), "weapon impact spark effect is available")
    _check(not bool(weapons.get("muzzle_flash").visible), "muzzle flash starts hidden")
    _check(player.get("torso_visual") != null, "soldier torso visual is attached")
    _check(player.get("helmet_visual") != null, "soldier helmet visual is attached")
    _check(player.get("imported_soldier") != null, "realistic human soldier GLB is instantiated when asset is present")
    _check(vehicle.get("wheels").size() == 8, "vehicle tyres and hubs are included in wheel animation")
    _check(vehicle.get("front_wheel_mounts").size() == 2, "front wheels have independent steering mounts")
    _check(vehicle.get("vehicle_visual") != null, "vehicle body visual supports responsive suspension motion")
    _check(scene.has_method("_terrain_height_at"), "practice scene exposes DEM surface-height placement helper")
    _check(scene.has_method("_terrain_strip_x"), "practice scene exposes subdivided terrain-following strip builder")
    var terrain_road = scene.find_child("NH83TerrainRoad", true, false)
    _check(terrain_road != null and terrain_road.mesh != null, "NH-83 road is generated as a terrain-following mesh")
    if terrain_road != null and terrain_road.mesh != null:
        var road_arrays: Array = terrain_road.mesh.surface_get_arrays(0)
        var road_vertices: PackedVector3Array = road_arrays[Mesh.ARRAY_VERTEX]
        _check(road_vertices.size() >= 258, "NH-83 road has enough subdivisions to follow changing terrain")
        for road_vertex in road_vertices:
            _check(is_equal_approx(road_vertex.y, float(scene.call("_terrain_height_at", road_vertex.x, road_vertex.z)) + 0.025), "NH-83 road vertex follows sampled DEM elevation")
    _check(is_equal_approx(vehicle.position.y, scene.call("_terrain_height_at", vehicle.position.x, vehicle.position.z)), "practice vehicle starts at the sampled terrain height")
    var practice_targets := get_nodes_in_group("damageable")
    for practice_target in practice_targets:
        _check(is_equal_approx(practice_target.position.y, scene.call("_terrain_height_at", practice_target.position.x, practice_target.position.z)), "practice target is aligned to sampled terrain height")
    var medkit_world_pickup = scene.find_child("MED_KIT", true, false)
    _check(medkit_world_pickup != null, "world med kit pickup exists")
    _check(is_equal_approx(medkit_world_pickup.position.y, scene.call("_terrain_height_at", medkit_world_pickup.position.x, medkit_world_pickup.position.z)), "loot pickup is aligned to sampled terrain height")
    var rail_ballast = scene.find_child("BihtaRailwayBallast", true, false)
    var rail_left = scene.find_child("BihtaRailLeft", true, false)
    var rail_right = scene.find_child("BihtaRailRight", true, false)
    var canal_water = scene.find_child("BihtaCanalWater", true, false)
    _check(rail_ballast != null and rail_ballast.mesh != null, "railway ballast uses a terrain-following mesh")
    _check(rail_left != null and rail_left.mesh != null and rail_right != null and rail_right.mesh != null, "both railway rails use terrain-following meshes")
    _check(canal_water != null and canal_water.mesh != null, "canal water surface uses a terrain-following mesh")
    var sample_tree = scene.find_child("Trunk", true, false)
    var village_foundation = scene.find_child("VillageHouseFoundation_-80_25", true, false)
    var market_foundation = scene.find_child("MarketShopFoundation_-78", true, false)
    var station_foundation = scene.find_child("BihtaStationPlatformFoundation", true, false)
    _check(village_foundation != null and village_foundation.mesh != null, "village building footprint has a DEM-sampled foundation")
    _check(market_foundation != null and market_foundation.mesh != null, "market building footprint has a DEM-sampled foundation")
    _check(station_foundation != null and station_foundation.mesh != null, "station platform has a DEM-sampled foundation")
    var bridge_deck = scene.find_child("BihtaCanalBridgeDeck", true, false)
    var bridge_collision = scene.find_child("BihtaCanalBridgeDeckCollision", true, false)
    _check(bridge_deck != null and bridge_deck.mesh != null, "canal bridge deck conforms to sampled terrain")
    _check(bridge_collision != null and bridge_collision is StaticBody3D, "bridge deck has a static collision body")
    if bridge_deck != null and bridge_deck.mesh != null:
        var deck_vertices: PackedVector3Array = bridge_deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(deck_vertices.size() >= 400, "bridge deck is subdivided across both axes")
        for deck_vertex in deck_vertices:
            _check(is_equal_approx(deck_vertex.y, float(scene.call("_terrain_height_at", deck_vertex.x, deck_vertex.z)) + 1.0), "bridge deck follows sampled DEM with clearance")
    for terrain_surface in [rail_ballast, rail_left, rail_right, canal_water]:
        if terrain_surface != null and terrain_surface.mesh != null:
            var surface_vertices: PackedVector3Array = terrain_surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
            _check(surface_vertices.size() >= 130, "terrain-following infrastructure has subdivided geometry")
            for surface_vertex in surface_vertices:
                _check(surface_vertex.y > float(scene.call("_terrain_height_at", surface_vertex.x, surface_vertex.z)), "infrastructure surface remains above sampled terrain")
    _check(load("res://shaders/bihta_ground.gdshader") != null, "procedural terrain shader loads")
    _check(load("res://shaders/nh83_asphalt.gdshader") != null, "procedural asphalt shader loads")
    _check(weapons.main_slots.size() == 2, "exactly two main slots exist")
    _check(weapons.current_weapon_id() == "carbine", "default carbine is equipped")
    weapons.select_slot(1)
    _check(weapons.current_weapon_id() == "shotgun", "second main slot switches")
    weapons.select_slot(2)
    _check(weapons.current_weapon_id() == "pistol", "pistol sidearm switches")
    _check(weapons.add_reserve_ammo("shotgun", 8), "shotgun ammo pickup adds reserve")
    _check(weapons.get_loadout_text().contains("PISTOL SIDEARM"), "loadout text includes pistol")

    var stats = player.get("combat_stats")
    var inventory = player.get("inventory")
    _check(stats != null, "health and armor stats are attached")
    _check(inventory != null, "player backpack is attached")
    _check(stats.add_armor(50.0), "armor can be collected")
    stats.apply_damage(20.0)
    _check(float(stats.get("health")) < 100.0, "damage reduces health after armor")
    _check(float(stats.get("armor")) < 50.0, "damage consumes armor")
    _check(stats.heal(10.0), "med kit heals player")

    var targets: Array = get_nodes_in_group("damageable")
    _check(targets.size() >= 3, "stationary practice targets are spawned")
    targets[0].apply_damage(25.0)
    _check(float(targets[0].get("health")) < 100.0, "practice target receives hits")

    vehicle.enter(player)
    _check(vehicle.get("driver") == player, "player enters vehicle")
    _check(not player.visible, "player model hides while driving")
    vehicle.exit()
    _check(vehicle.get("driver") == null, "player exits vehicle")
    _check(player.visible, "player model returns after vehicle exit")

    var pickup_script = load("res://scripts/inventory/loot_pickup.gd")
    var armor_pickup = pickup_script.new()
    armor_pickup.pickup_type = 1
    armor_pickup.amount = 20
    armor_pickup.label_text = "TEST ARMOR"
    root.add_child(armor_pickup)
    await process_frame
    var armor_before := float(stats.get("armor"))
    var armor_items_before := int(inventory.get_item_count("armor_plate"))
    armor_pickup.call("_on_body_entered", player)
    _check(int(inventory.get_item_count("armor_plate")) == armor_items_before + 1, "armor pickup is stored in backpack")
    _check(float(stats.get("armor")) == armor_before, "armor is not auto-applied on pickup")
    _check(inventory.use_item("armor_plate"), "stored armor plate can be used")
    _check(float(stats.get("armor")) > armor_before, "using armor plate increases armor")

    var med_pickup = pickup_script.new()
    med_pickup.pickup_type = 0
    med_pickup.amount = 35
    med_pickup.label_text = "TEST MED KIT"
    root.add_child(med_pickup)
    await process_frame
    stats.apply_damage(30.0)
    var med_items_before := int(inventory.get_item_count("med_kit"))
    med_pickup.call("_on_body_entered", player)
    _check(int(inventory.get_item_count("med_kit")) == med_items_before + 1, "med kit pickup is stored in backpack")
    var health_before_use := float(stats.get("health"))
    _check(inventory.use_item("med_kit"), "stored med kit can be used")
    _check(float(stats.get("health")) > health_before_use, "using med kit restores health")

    var ammo_pickup = pickup_script.new()
    ammo_pickup.pickup_type = 2
    ammo_pickup.ammo_weapon_id = "pistol"
    ammo_pickup.amount = 10
    ammo_pickup.label_text = "TEST PISTOL AMMO"
    root.add_child(ammo_pickup)
    await process_frame
    var pistol_reserve_before := int(weapons.reserve_ammo["pistol"])
    ammo_pickup.call("_on_body_entered", player)
    _check(int(weapons.reserve_ammo["pistol"]) > pistol_reserve_before, "pistol ammo pickup applies")

    player.start_drop()
    _check(bool(player.get("drop_active")), "drop test starts")
    _check(bool(player.deploy_parachute()), "parachute can be deployed")
    _check(bool(player.get("parachute_deployed")), "parachute state becomes active")

    var game_over_layer = scene.get("game_over_layer")
    stats.apply_damage(500.0)
    _check(game_over_layer.visible, "elimination screen appears at zero health")
    _check(paused, "elimination pauses the offline practice run")
    paused = false

    print("PHASE2_SMOKE_PASS")
    quit(0)
