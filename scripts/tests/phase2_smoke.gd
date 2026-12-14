extends SceneTree
## Lightweight automated checks for the offline Phase 2 systems.

func _initialize() -> void:
    call_deferred("_run_tests")


func _check(condition: bool, message: String) -> void:
    if not condition:
        push_error("PHASE2_SMOKE_FAIL: " + message)
        quit(1)


func _scan_missing_meshes(node: Node, parent_path: String = "") -> int:
    var missing := 0
    for child in node.get_children():
        var child_path := parent_path + "/" + str(child.name)
        if child is MeshInstance3D:
            if child.mesh == null or child.mesh.get_surface_count() == 0:
                push_warning("INVALID_MESH_NODE: " + child_path)
                missing += 1
        elif child is MultiMeshInstance3D:
            var batch: MultiMesh = child.multimesh
            if batch == null or batch.mesh == null or batch.mesh.get_surface_count() == 0:
                push_warning("INVALID_MULTIMESH_RESOURCE: " + child_path)
                missing += 1
        missing += _scan_missing_meshes(child, child_path)
    return missing


func _run_tests() -> void:
    print("SMOKE_STAGE: scene_load_begin")
    var packed: PackedScene = load("res://scenes/gameplay/test_ground.tscn")
    _check(packed != null, "practice scene resource loads")
    var scene = packed.instantiate()
    root.add_child(scene)
    await process_frame
    var missing_mesh_count := _scan_missing_meshes(scene, "OfflineMatch")
    print("SMOKE_MESH_AUDIT: missing_mesh_count=", missing_mesh_count)
    _check(missing_mesh_count == 0, "offline scene contains no empty or missing mesh resources")

    # Resolve the autoload by node path: custom SceneTree scripts do not get
    # compile-time singleton identifiers in every headless invocation mode.
    var audio_manager: Node = root.get_node_or_null("AudioManager")
    _check(audio_manager != null, "AudioManager autoload is registered")
    # Audio buses, generated PCM clips and live ambience must all be present.
    var audio_report: Dictionary = audio_manager.call("audio_self_test")
    for audio_check in audio_report:
        _check(bool(audio_report[audio_check]), "audio self-test passes: " + str(audio_check))
    _check(AudioServer.get_bus_count() == 5, "Master, Music, SFX, UI and Ambient buses are loaded")
    var ambience_stream: AudioStreamWAV = audio_manager.call("_get_stream", "ambience")
    _check(ambience_stream != null and ambience_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "procedural outdoor ambience is a looping WAV stream")
    _check(audio_manager.get_node_or_null("BihtaOutdoorAmbience") != null, "practice map starts its ambient sound bed")

    var terrain_script = load("res://scripts/world/bihar_heightmap_terrain.gd")
    _check(terrain_script != null, "chunked Bihar terrain builder script loads")
    var terrain_config = terrain_script.new()
    _check(int(terrain_config.get("chunks_per_axis")) == 4, "terrain defaults to four chunks per axis")
    _check(terrain_config.has_method("_create_chunk_mesh"), "terrain builder exposes low-resolution chunk mesh generation")
    _check(terrain_config.has_method("_height_at_grid"), "terrain builder samples shared DEM heights for seam-safe normals")
    terrain_config.set("grid_resolution", 3)
    terrain_config.set("world_size_m", 2.0)
    terrain_config.set("vertical_scale_m", 1.0)
    var slope_image := Image.create(3, 3, false, Image.FORMAT_RF)
    for sample_y in range(3):
        for sample_x in range(3):
            slope_image.set_pixel(sample_x, sample_y, Color(float(sample_x) / 2.0, 0.0, 0.0, 1.0))
    terrain_config.set("_height_image", slope_image)
    var slope_mesh: ArrayMesh = terrain_config.call("_create_chunk_mesh", 0, 2, 0, 2, 1.0, 0.0, 0.0, 1)
    _check(slope_mesh != null, "synthetic DEM slope produces a terrain mesh")
    var slope_normals: PackedVector3Array = slope_mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
    _check(slope_normals.size() > 0 and slope_normals[0].x < -0.1 and slope_normals[0].y > 0.1, "terrain normals follow DEM elevation gradients instead of chunk-local triangle lighting")
    terrain_config.free()

    # MAP 01 is one continuous Bihar island, so every district shares
    # the same unified DEM/albedo raster and the same sixteen collision chunks.
    var unified_probe = terrain_script.new()
    root.add_child(unified_probe)
    await process_frame
    _check(str(unified_probe.get("heightmap_path")) == "res://assets/maps/bihar/bihar_world_dem.png", "unified Bihar island selects the shared DEM raster")
    _check(str(unified_probe.get("satellite_texture_path")) == "res://assets/maps/bihar/bihar_world_albedo.png", "unified Bihar island selects its shared terrain albedo")
    _check(unified_probe.get_child_count() >= 48, "unified Bihar island builds sixteen visual LOD and collision terrain chunks")
    var unified_height := float(unified_probe.call("get_height_at_local_position", 0.0, 0.0))
    _check(is_finite(unified_height) and unified_height >= 0.0 and unified_height <= float(unified_probe.get("vertical_scale_m")), "unified Bihar DEM exposes a valid center spawn elevation")
    var unified_collision_count := 0
    for terrain_child in unified_probe.get_children():
        if terrain_child is StaticBody3D and str(terrain_child.name).begins_with("BiharTerrainChunkCollision_"):
            var terrain_collision = terrain_child.get_node_or_null("CollisionShape3D")
            if terrain_collision is CollisionShape3D and terrain_collision.shape != null:
                unified_collision_count += 1
    _check(unified_collision_count == 16, "unified Bihar island has sixteen valid DEM collision chunks")
    root.remove_child(unified_probe)
    unified_probe.free()
    await physics_frame

    print("SMOKE_STAGE: terrain_checks_complete")
    var battle_map_script = load("res://scripts/ui/battle_map.gd")
    _check(battle_map_script != null, "battle map UI script loads")
    var map_probe = battle_map_script.new()
    _check(map_probe.has_method("_build_regional_3d_landmarks"), "regional 3D map exposes landmark construction")
    var landmark_root := Node3D.new()
    root.add_child(landmark_root)
    var landmark_terrain = terrain_script.new()
    map_probe.call("_build_regional_3d_landmarks", landmark_root, landmark_terrain)
    _check(landmark_root.get_child_count() == 34, "regional 3D overview builds seventeen landmark markers and seventeen labels")
    _check(landmark_root.find_child("RegionalLabel_RAJGIR_HILLS", true, false) != null, "Rajgir hills receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_GANGA_RIVERFRONT", true, false) != null, "Ganga riverfront receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_PATNA_SECRETARIAT", true, false) != null, "Patna Secretariat receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_MAHATMA_GANDHI_SETU", true, false) != null, "Ganga bridge receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_IIT_PATNA_AMHARA", true, false) != null, "IIT Patna Amhara receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_VAISHALI_ASHOKA_PILLAR", true, false) != null, "Vaishali Ashoka Pillar receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_NALANDA_RUINS", true, false) != null, "Nalanda ruins receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_RAJGIR_ROPEWAY", true, false) != null, "Rajgir ropeway receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_MAHABODHI_TEMPLE", true, false) != null, "Mahabodhi Temple receives a named 3D terrain label")
    _check(landmark_root.find_child("RegionalLabel_ROHTASGARH_FORT", true, false) != null, "Rohtasgarh Fort receives a named 3D terrain label")
    print("SMOKE_STAGE: regional_landmarks_complete")
    map_probe.call("_build_regional_full_layout", landmark_root, landmark_terrain)
    var ganga_corridor = landmark_root.find_child("RegionalGangaRiverCorridor", true, false)
    _check(ganga_corridor != null and ganga_corridor.mesh != null, "regional 3D map builds the Ganga river corridor")
    if ganga_corridor != null and ganga_corridor.mesh != null:
        var ganga_vertices: PackedVector3Array = ganga_corridor.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(ganga_vertices.size() >= 4 and absf(ganga_vertices[1].z - ganga_vertices[0].z) > 1000.0, "Ganga ribbon width runs across the river instead of along its flow")
    var west_bank = landmark_root.find_child("RegionalGangaBank_West", true, false)
    var east_bank = landmark_root.find_child("RegionalGangaBank_East", true, false)
    _check(west_bank != null and west_bank.mesh != null and east_bank != null and east_bank.mesh != null, "Ganga corridor builds terrain-conforming east and west bank accents")
    if west_bank != null and west_bank.mesh != null:
        var bank_vertices: PackedVector3Array = west_bank.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(bank_vertices.size() >= 16, "Ganga bank accents use sampled DEM-following geometry")
    _check(landmark_root.find_child("RegionalCity_PATNA", true, false) != null and landmark_root.find_child("RegionalCity_GAYA", true, false) != null, "regional 3D map builds Patna and Gaya city masses")
    _check(landmark_root.find_child("RegionalGayaRajgirRoute_0", true, false) != null, "regional map connects Gaya to Rajgir and Nalanda")
    _check(landmark_root.find_child("RegionalRohtasGayaRoute_0", true, false) != null, "regional map connects Rohtas to Gaya")
    _check(landmark_root.find_child("RegionalVaishaliPatnaRoute_0", true, false) != null, "regional map connects Vaishali to Patna")
    _check(landmark_root.find_child("MahatmaGandhiSetuDeck_0", true, false) != null, "regional map depicts the Mahatma Gandhi Setu corridor")
    _check(landmark_root.find_child("POI_IITPatnaAmhara", true, false) != null, "regional map builds IIT Patna Amhara campus silhouette")
    _check(landmark_root.find_child("POI_NalandaRuins", true, false) != null, "regional map builds Nalanda monastery silhouette")
    _check(landmark_root.find_child("POI_MahabodhiTemple", true, false) != null, "regional map builds Mahabodhi Temple silhouette")
    _check(landmark_root.find_child("POI_VaishaliAshokaPillar", true, false) != null, "regional map builds Vaishali Ashoka Pillar silhouette")
    _check(landmark_root.find_child("POI_RohtasgarhFort", true, false) != null, "regional map builds Rohtasgarh Fort silhouette")
    _check(landmark_root.find_child("PatnaInnerStreetEastWest_0", true, false) != null and landmark_root.find_child("PatnaInnerStreetNorthSouth_0", true, false) != null, "regional 3D map adds local Patna street corridors")
    _check(landmark_root.find_child("BihtaLocalStreetWestEast_0", true, false) != null and landmark_root.find_child("BihtaLocalStreetNorthSouth_0", true, false) != null, "regional 3D map adds local Bihta street corridors")
    var patna_junction = landmark_root.find_child("PatnaInnerStreetJunction", true, false)
    var bihta_junction = landmark_root.find_child("BihtaLocalStreetJunction", true, false)
    _check(patna_junction != null and patna_junction.mesh != null, "regional 3D map builds a terrain-conforming Patna street junction")
    _check(bihta_junction != null and bihta_junction.mesh != null, "regional 3D map builds a terrain-conforming Bihta street junction")
    var patna_block_count := 0
    var bihta_block_count := 0
    for child in landmark_root.get_children():
        if str(child.name).begins_with("PatnaStreetBlock_") and not str(child.name).ends_with("Collision"):
            patna_block_count += 1
        elif str(child.name).begins_with("BihtaStreetBlock_") and not str(child.name).ends_with("Collision"):
            bihta_block_count += 1
    _check(patna_block_count == 9, "Patna local street district has nine DEM-grounded building blockouts")
    _check(bihta_block_count == 9, "Bihta local street district has nine DEM-grounded building blockouts")
    var building_collision_count := 0
    for child in landmark_root.get_children():
        if str(child.name).contains("StreetBlock_") and str(child.name).ends_with("Collision") and child is StaticBody3D:
            building_collision_count += 1
    _check(building_collision_count == 18, "all Patna and Bihta building blockouts have static collision bodies")
    var sample_building_collision = landmark_root.get_node_or_null("PatnaStreetBlock_0Collision")
    _check(sample_building_collision is StaticBody3D and sample_building_collision.get_child(0) is CollisionShape3D and sample_building_collision.get_child(0).shape is BoxShape3D, "building collision uses a matching box shape for player blocking")
    var roof_access_count := 0
    var roof_tank_count := 0
    for building in landmark_root.get_children():
        if building is MeshInstance3D and (str(building.name).begins_with("PatnaStreetBlock_") or str(building.name).begins_with("BihtaStreetBlock_")):
            var access_room := building.get_node_or_null("RoofAccessRoom")
            var water_tank := building.get_node_or_null("RoofWaterTank")
            if access_room is MeshInstance3D and access_room.mesh != null:
                roof_access_count += 1
            if water_tank is MeshInstance3D and water_tank.mesh != null:
                roof_tank_count += 1
    _check(roof_access_count == 18, "all Patna and Bihta blockouts include rooftop access-room silhouettes")
    _check(roof_tank_count == 6, "district blockouts include six periodic rooftop water tanks")
    var facade_window_building_count := 0
    var facade_window_instance_count := 0
    for building in landmark_root.get_children():
        if building is MeshInstance3D and (str(building.name).begins_with("PatnaStreetBlock_") or str(building.name).begins_with("BihtaStreetBlock_")):
            var windows := building.get_node_or_null("FacadeWindows") as MultiMeshInstance3D
            if windows != null and windows.multimesh != null:
                facade_window_building_count += 1
                facade_window_instance_count += windows.multimesh.instance_count
    _check(facade_window_building_count == 18, "all Patna and Bihta buildings have batched facade glazing")
    _check(facade_window_instance_count == 180, "facade windows are instanced efficiently across both districts")
    var entry_detail_count := 0
    for building in landmark_root.get_children():
        if building is MeshInstance3D and (str(building.name).begins_with("PatnaStreetBlock_") or str(building.name).begins_with("BihtaStreetBlock_")):
            var entry_door := building.get_node_or_null("EntryDoorVisual") as MeshInstance3D
            var entry_canopy := building.get_node_or_null("EntryCanopy") as MeshInstance3D
            var left_trim := building.get_node_or_null("EntrySideTrim_L") as MeshInstance3D
            var right_trim := building.get_node_or_null("EntrySideTrim_R") as MeshInstance3D
            if entry_door != null and entry_door.mesh is BoxMesh and entry_canopy != null and left_trim != null and right_trim != null:
                entry_detail_count += 1
    _check(entry_detail_count == 18, "all Patna and Bihta blockouts include door, canopy and paired entry trims")
    _check(landmark_root.get_node_or_null("PatnaNeighbourhoodParkGround") != null, "Patna district includes a DEM-conforming green-space pad")
    _check(landmark_root.get_node_or_null("BihtaNeighbourhoodParkGround") != null, "Bihta district includes a DEM-conforming green-space pad")
    var park_tree_count := 0
    for child in landmark_root.get_children():
        if str(child.name).begins_with("PatnaNeighbourhoodParkTree_") or str(child.name).begins_with("BihtaNeighbourhoodParkTree_"):
            park_tree_count += 1
    _check(park_tree_count == 10, "Patna and Bihta green spaces each include five terrain-grounded low-poly trees")
    var sidewalk_count := 0
    for child in landmark_root.get_children():
        if str(child.name).contains("_Sidewalk_") and child is MeshInstance3D and child.mesh != null:
            sidewalk_count += 1
    _check(sidewalk_count == 24, "four Patna and Bihta local streets have paired DEM-conforming sidewalk ribbons")
    var sidewalk_collision_count := 0
    for child in landmark_root.get_children():
        if str(child.name).ends_with("_WalkableCollision") and child is StaticBody3D:
            var walkable_shape := child.get_node_or_null("WalkableSurface") as CollisionShape3D
            if walkable_shape != null and walkable_shape.shape is ConcavePolygonShape3D:
                sidewalk_collision_count += 1
    _check(sidewalk_collision_count == 24, "all 24 sidewalk ribbons have static walkable collision surfaces")
    var kerb_count := 0
    for child in landmark_root.get_children():
        if str(child.name).contains("_Kerb_") and child is MeshInstance3D and child.mesh != null:
            kerb_count += 1
    _check(kerb_count == 24, "four local streets have paired terrain-following kerb segments")
    var crossing_bar_count := 0
    for child in landmark_root.get_children():
        if (str(child.name).begins_with("PatnaPedestrianCrossing_Bar_") or str(child.name).begins_with("BihtaPedestrianCrossing_Bar_")) and child is MeshInstance3D and child.mesh != null:
            crossing_bar_count += 1
    _check(crossing_bar_count == 16, "Patna and Bihta crossings each have eight DEM-sampled marking bars")
    var streetlight_count := 0
    for child in landmark_root.get_children():
        if (str(child.name).begins_with("PatnaStreetlight_") or str(child.name).begins_with("BihtaStreetlight_")) and child is Node3D:
            var pole := child.get_node_or_null("Pole") as MeshInstance3D
            var lamp := child.get_node_or_null("LampHead") as MeshInstance3D
            if pole != null and pole.mesh is CylinderMesh and lamp != null and lamp.mesh is BoxMesh:
                streetlight_count += 1
    _check(streetlight_count == 8, "Patna and Bihta local corridors receive eight complete roadside streetlight fixtures")
    for shelter_name in ["PatnaBusShelter", "BihtaBusShelter"]:
        var shelter := landmark_root.get_node_or_null(shelter_name)
        _check(shelter != null and shelter.get_node_or_null("ShelterRoof") is MeshInstance3D and shelter.get_node_or_null("Bench") is MeshInstance3D, shelter_name + " includes roof and bench")
        var shelter_posts := 0
        if shelter != null:
            for shelter_child in shelter.get_children():
                if str(shelter_child.name).begins_with("SupportPost_") and shelter_child is MeshInstance3D:
                    shelter_posts += 1
        _check(shelter_posts == 4, shelter_name + " has four support posts")
    for sign_name in ["PatnaWayfindingSign", "BihtaWayfindingSign", "NorthWayfindingSign", "SouthWayfindingSign"]:
        var sign_root := landmark_root.get_node_or_null(sign_name)
        _check(sign_root != null and sign_root.get_node_or_null("SignPost") is MeshInstance3D and sign_root.get_node_or_null("SignBoard") is MeshInstance3D and sign_root.get_node_or_null("SignText") is Label3D, sign_name + " has post, board and readable text marker")
    if patna_junction != null and patna_junction.mesh != null:
        var patna_junction_vertices: PackedVector3Array = patna_junction.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(patna_junction_vertices.size() >= 13, "Patna street junction has a triangulated paved surface")
    if bihta_junction != null and bihta_junction.mesh != null:
        var bihta_junction_vertices: PackedVector3Array = bihta_junction.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(bihta_junction_vertices.size() >= 13, "Bihta street junction has a triangulated paved surface")
    var rajgir_hills = landmark_root.find_child("RegionalRajgirHillMass", true, false)
    _check(rajgir_hills != null, "regional 3D map builds Rajgir hill relief")
    if rajgir_hills != null:
        for ridge_name in ["RajgirNorthRidge", "RajgirCentralRidge", "RajgirSouthRidge"]:
            var ridge = rajgir_hills.find_child(ridge_name, true, false)
            _check(ridge != null and ridge.mesh != null, "Rajgir relief includes " + ridge_name)
            if ridge != null and ridge.mesh != null:
                var ridge_arrays: Array = ridge.mesh.surface_get_arrays(0)
                var ridge_vertices: PackedVector3Array = ridge_arrays[Mesh.ARRAY_VERTEX]
                var ridge_normals: PackedVector3Array = ridge_arrays[Mesh.ARRAY_NORMAL]
                _check(ridge_vertices.size() >= 30, ridge_name + " uses a continuous DEM-following ridge mesh")
                _check(ridge_normals.size() > 0 and ridge_normals[0].y > 0.0, ridge_name + " has upward-facing ridge surface normals")
    _check(landmark_root.find_child("RegionalNHRoute_0", true, false) != null, "regional 3D map builds connecting route segments")
    var regional_route = landmark_root.find_child("RegionalNHRoute_0", true, false)
    if regional_route != null and regional_route.mesh != null:
        var route_vertices: PackedVector3Array = regional_route.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(route_vertices.size() >= 18, "regional route uses a sampled terrain-conforming ribbon mesh")
    print("SMOKE_STAGE: regional_layout_checks_complete")
    print("SMOKE_STAGE: freeing_landmark_root")
    landmark_root.queue_free()
    await process_frame
    await process_frame
    print("SMOKE_STAGE: freeing_landmark_terrain")
    landmark_terrain.free()
    print("SMOKE_STAGE: regional_probe_cleanup_complete")

    print("SMOKE_STAGE: gameplay_nodes_resolved")
    print("SMOKE_STAGE: before_player_lookup")
    var player = scene.get("player")
    print("SMOKE_STAGE: after_player_lookup")
    var vehicle = scene.get("vehicle")
    print("SMOKE_STAGE: after_vehicle_lookup")
    var safe_zone = scene.get("safe_zone")
    print("SMOKE_STAGE: after_safe_zone_lookup")
    _check(player != null, "player is spawned")
    print("SMOKE_STAGE: player_validated")
    _check(vehicle != null, "practice vehicle is spawned")
    print("SMOKE_STAGE: vehicle_validated")
    _check(safe_zone != null, "safe zone is spawned")
    print("SMOKE_STAGE: safe_zone_validated")
    _check(is_equal_approx(float(safe_zone.get("START_RADIUS")), 90.0) and is_equal_approx(float(safe_zone.get("FINAL_RADIUS")), 20.0), "safe zone starts broad and closes to a 20 metre final circle")
    var zone_ring = safe_zone.get("ring_instance") as MeshInstance3D
    var zone_ring_mesh = safe_zone.get("ring_mesh") as TorusMesh
    _check(zone_ring != null and is_zero_approx(zone_ring.rotation.x) and is_zero_approx(zone_ring.rotation.y) and is_zero_approx(zone_ring.rotation.z), "Godot TorusMesh stays in its default horizontal XZ ground-plane orientation")
    _check(zone_ring_mesh != null and is_equal_approx(zone_ring_mesh.inner_radius, 89.65) and is_equal_approx(zone_ring_mesh.outer_radius, 90.0), "safe-zone boundary is a thin 0.35 metre band, not a filled disc")
    print("SMOKE_STAGE: safe_zone_radii_validated")
    _check(safe_zone.get("STAGE_RADII").size() == 4 and safe_zone.get("STAGE_CENTERS").size() == 4, "safe zone has four staged radius and center targets")
    print("SMOKE_STAGE: safe_zone_stage_arrays_validated")
    _check(safe_zone.get("STAGE_WAIT_SECONDS").size() == 3 and safe_zone.get("STAGE_SHRINK_SECONDS").size() == 3, "three closing phases each have a warning and shrink duration")
    _check(safe_zone.has_method("get_zone_snapshot"), "safe zone exposes a deterministic HUD and minimap snapshot")
    var initial_zone: Dictionary = safe_zone.call("get_zone_snapshot")
    print("SMOKE_STAGE: safe_zone_snapshot_read")
    _check(bool(initial_zone["waiting"]) and not bool(initial_zone["final"]) and is_equal_approx(float(initial_zone["radius"]), 90.0), "safe zone begins with a 90 metre warning phase")
    _check(not bool(safe_zone.get("match_active")), "safe zone remains paused before live match begins")

    # Exercise zone progression with both normal elapsed time and a long hitch.
    var zone_probe_script = load("res://scripts/battle_royale/safe_zone.gd")
    var zone_transition_probe = zone_probe_script.new()
    root.add_child(zone_transition_probe)
    await process_frame
    zone_transition_probe.call("_advance_zone", 37.5)
    var mid_zone: Dictionary = zone_transition_probe.call("get_zone_snapshot")
    _check(is_equal_approx(float(mid_zone["radius"]), 76.0), "safe zone radius interpolates during the first closing phase")
    _check((mid_zone["center"] as Vector3).distance_to(Vector3(4.0, 0.0, -3.0)) < 0.01, "safe-zone center interpolates with the shrinking boundary")
    zone_transition_probe.call("_advance_zone", 124.5)
    var final_zone: Dictionary = zone_transition_probe.call("get_zone_snapshot")
    _check(bool(final_zone["final"]) and int(final_zone["phase"]) == 4, "large elapsed time carries through every safe-zone phase")
    _check(is_equal_approx(float(final_zone["radius"]), 20.0), "long-frame recovery reaches the correct final-zone radius")
    zone_transition_probe.queue_free()
    await process_frame
    print("SMOKE_STAGE: before_safe_zone_visual_lookup")
    var zone_boundary_probe = safe_zone.get_node_or_null("SafeZoneBoundary")
    print("SMOKE_STAGE: after_safe_zone_boundary_lookup")
    var zone_label_probe = safe_zone.get_node_or_null("SafeZonePhaseLabel")
    print("SMOKE_STAGE: after_safe_zone_label_lookup")
    _check(zone_boundary_probe is MeshInstance3D and zone_label_probe is Label3D, "safe zone has a 3D boundary and phase marker")
    print("SMOKE_STAGE: safe_zone_visual_nodes_validated")
    print("SMOKE_STAGE: before_ring_material_check")
    var zone_ring_material = safe_zone.get("ring_material")
    _check(zone_ring_material is StandardMaterial3D and zone_ring_material.emission_enabled, "safe-zone boundary uses an emissive warning material")
    print("SMOKE_STAGE: ring_material_validated")
    _check(safe_zone.has_method("_update_zone_visuals"), "safe-zone boundary exposes phase-aware warning animation")
    print("SMOKE_STAGE: before_map_probe_zone_assignment")
    map_probe.set("safe_zone", safe_zone)
    print("SMOKE_STAGE: map_probe_zone_assigned")
    _check(map_probe.has_method("_draw_local_safe_zone_overlay"), "tactical map provides a shared live safe-zone overlay renderer")
    print("SMOKE_STAGE: map_probe_overlay_check_complete")
    map_probe.free()
    print("SMOKE_STAGE: map_probe_released_after_last_use")
    _check(is_equal_approx(float(safe_zone.get("DAMAGE_PER_SECOND")), 5.0), "outside-zone damage is capped at five health per second")
    _check(initial_zone.has("progress") and is_equal_approx(float(initial_zone["progress"]), 0.0), "safe-zone snapshot exposes zero progress at the start of a warning phase")
    _check(is_equal_approx(float(initial_zone["phase_duration"]), 15.0), "safe-zone snapshot exposes the current warning duration")
    _check(is_equal_approx(float(initial_zone["damage_per_second"]), 5.0), "safe-zone snapshot exposes the live outside-damage rate")
    _check(player.is_in_group("player"), "player group is registered")
    print("SMOKE_STAGE: player_group_validated")
    _check(is_equal_approx(float(player.floor_snap_length), 0.55), "player uses extended floor snap to stay grounded over DEM seams")
    _check(player.floor_constant_speed and player.max_slides == 8, "player slope movement and collision slide budget are stabilized")
    _check(player.collision_mask == 1, "player collision mask detects terrain and walkable static paths")
    _check(is_equal_approx(float(player.get("COYOTE_TIME")), 0.12), "player has a short coyote-time grace window for uneven terrain edges")
    _check(is_equal_approx(float(player.get("JUMP_BUFFER_TIME")), 0.14), "player buffers jump input for responsive mobile controls")
    _check(player.get("coyote_timer") != null and player.get("jump_buffer_timer") != null, "player tracks coyote and buffered jump timers")
    _check(player.get("camera") != null, "third-person camera is attached for stance and sprint FOV")
    _check(InputMap.has_action("prone"), "prone stance input action is registered")
    _check(player.has_method("_set_prone") and player.has_method("_set_stance"), "player exposes safe prone/crouch stance transitions")
    # The regional test scene can place the spawn beneath a landmark roof.
    # Move to a clear test volume so the standing clearance guard is not
    # accidentally testing level geometry instead of the stance transition.
    var stance_test_position: Vector3 = player.global_position
    player.global_position += Vector3.UP * 20.0
    await physics_frame
    player.call("_set_prone", true)
    await physics_frame
    _check(bool(player.get("prone")) and not bool(player.get("crouching")), "prone stance is mutually exclusive with crouch")
    _check(is_equal_approx(float(player.get("capsule").height), 0.72), "prone stance lowers the collision capsule")
    # Let the physics server synchronize the resized collision shape before
    # testing the reverse transition; gameplay inputs naturally span frames.
    await physics_frame
    player.call("_set_prone", false)
    await physics_frame
    _check(not bool(player.get("prone")), "player can return from prone stance")
    player.global_position = stance_test_position
    await physics_frame

    print("SMOKE_STAGE: player_and_zone_checks_complete")

    # Exercise the same virtual InputMap actions used by the Android touch HUD.
    var touch_script = load("res://scripts/ui/touch_controls.gd")
    _check(touch_script != null, "mobile touch controls script loads")
    var touch_test = touch_script.new()
    root.add_child(touch_test)
    await process_frame
    touch_test.size = Vector2(1280.0, 720.0)
    var jump_center: Vector2 = touch_test.call("_center", touch_test.get("buttons")[0])
    touch_test.call("_touch_down", 11, jump_center)
    _check(Input.is_action_pressed("jump"), "touch jump button presses the shared jump action")
    touch_test.call("_touch_up", 11)
    _check(not Input.is_action_pressed("jump"), "touch jump action releases when finger lifts")

    var fire_center: Vector2 = touch_test.call("_center", touch_test.get("buttons")[3])
    touch_test.call("_touch_down", 21, fire_center)
    touch_test.call("_touch_down", 22, fire_center)
    touch_test.call("_touch_up", 22)
    _check(Input.is_action_pressed("fire"), "second finger cannot steal an already-held fire button")
    touch_test.call("_touch_up", 21)
    _check(not Input.is_action_pressed("fire"), "fire action releases only after its owning finger lifts")

    var crouch_center: Vector2 = touch_test.call("_center", touch_test.get("buttons")[1])
    touch_test.call("_touch_down", 31, crouch_center)
    touch_test.call("_touch_up", 31)
    _check(Input.is_action_pressed("crouch"), "sticky crouch remains enabled after tap release")
    touch_test.call("release_all")
    _check(not Input.is_action_pressed("crouch"), "release_all clears sticky mobile actions")
    _check(touch_test.get("buttons").size() >= 9 and str(touch_test.get("buttons")[8]["action"]) == "prone", "mobile HUD exposes a dedicated prone control")

    touch_test.size = Vector2(640.0, 360.0)
    _check(float(touch_test.call("_ui_scale")) >= 0.72, "mobile control scale has a safe lower bound")
    var compact_jump_center: Vector2 = touch_test.call("_center", touch_test.get("buttons")[0])
    _check(compact_jump_center.x > 0.0 and compact_jump_center.x < 640.0 and compact_jump_center.y > 0.0 and compact_jump_center.y < 360.0, "scaled action buttons stay inside a compact landscape viewport")
    touch_test.size = Vector2(1280.0, 720.0)
    touch_test.call("_touch_down", 41, Vector2(100.0, 300.0))
    touch_test.call("_touch_drag", 41, Vector2(180.0, 300.0), Vector2(80.0, 0.0))
    _check(Input.is_action_pressed("move_right"), "left virtual joystick drives shared movement actions")
    touch_test.call("_touch_up", 41)
    _check(not Input.is_action_pressed("move_right"), "virtual joystick releases movement when finger lifts")
    # Vehicle HUD regression: driving actions must be active only in vehicle mode,
    # and every held control must release cleanly when switching back to foot controls.
    var vehicle_buttons: Array = touch_test.get("buttons")
    _check(vehicle_buttons.size() == 13, "mobile HUD exposes four dedicated vehicle controls alongside dual fire and ADS")
    touch_test.call("set_vehicle_mode", true)
    var crouch_center_in_vehicle: Vector2 = touch_test.call("_center", vehicle_buttons[1])
    touch_test.call("_touch_down", 51, crouch_center_in_vehicle)
    _check(not Input.is_action_pressed("crouch"), "character stance controls are inactive while driving")
    touch_test.call("_touch_up", 51)
    var gas_center: Vector2 = touch_test.call("_center", vehicle_buttons[9])
    touch_test.call("_touch_down", 52, gas_center)
    _check(Input.is_action_pressed("vehicle_accelerate"), "vehicle GAS button drives the throttle action")
    touch_test.call("_touch_up", 52)
    _check(not Input.is_action_pressed("vehicle_accelerate"), "vehicle throttle releases when the finger lifts")
    var brake_center: Vector2 = touch_test.call("_center", vehicle_buttons[10])
    touch_test.call("_touch_down", 53, brake_center)
    _check(Input.is_action_pressed("vehicle_brake"), "vehicle BRAKE button drives the brake and reverse action")
    touch_test.call("_touch_up", 53)
    var handbrake_center: Vector2 = touch_test.call("_center", vehicle_buttons[11])
    touch_test.call("_touch_down", 54, handbrake_center)
    _check(Input.is_action_pressed("vehicle_handbrake"), "vehicle HANDBRK button drives the handbrake action")
    touch_test.call("_touch_up", 54)
    var exit_requests := [0]
    touch_test.vehicle_exit_requested.connect(func() -> void: exit_requests[0] += 1)
    var exit_center: Vector2 = touch_test.call("_center", vehicle_buttons[12])
    touch_test.call("_touch_down", 55, exit_center)
    _check(exit_requests[0] == 1, "vehicle EXIT button emits exactly one exit request")
    touch_test.call("_touch_up", 55)
    touch_test.call("set_vehicle_mode", false)
    _check(not Input.is_action_pressed("vehicle_accelerate") and not Input.is_action_pressed("vehicle_brake") and not Input.is_action_pressed("vehicle_handbrake"), "leaving vehicle mode clears every driving action")
    var restored_jump_center: Vector2 = touch_test.call("_center", vehicle_buttons[0])
    touch_test.call("_touch_down", 56, restored_jump_center)
    _check(Input.is_action_pressed("jump"), "character HUD controls return after exiting vehicle mode")
    touch_test.call("_touch_up", 56)
    touch_test.call("release_all")
    touch_test.queue_free()
    await process_frame

    print("SMOKE_STAGE: touch_controls_checks_complete")
    var weapons = player.get("weapon_system")
    _check(weapons != null, "weapon controller is attached")
    _check(weapons.get("weapon_visual") != null, "detailed weapon visual is attached")
    _check(player.has_method("get_weapon_socket") and player.get_weapon_socket() != null, "third-person weapon grip socket is available")
    _check(weapons.weapon_visual.get_parent() == player.get_weapon_socket(), "weapon is attached to the character grip socket")
    var pistol_grip = weapons.weapon_visual.get_node_or_null("PistolGrip")
    _check(pistol_grip is MeshInstance3D, "weapon has a dedicated pistol-grip contact point")
    if pistol_grip is MeshInstance3D:
        var grip_world_position: Vector3 = pistol_grip.global_position
        var hand_socket_world_position: Vector3 = player.get_weapon_socket().to_global(Vector3.ZERO)
        _check(grip_world_position.distance_to(hand_socket_world_position) < 0.025, "weapon pistol-grip centre aligns with the right-hand socket origin")
    _check(weapons.weapon_visual.position.is_equal_approx(weapons.WEAPON_GRIP_SOCKET_OFFSET), "weapon grip alignment uses the explicit socket offset invariant")
    var original_weapon_slot: int = int(weapons.get("selected_slot"))
    weapons.select_slot(2)
    var pistol_grip_world: Vector3 = pistol_grip.global_position
    var pistol_socket_world: Vector3 = player.get_weapon_socket().to_global(Vector3.ZERO)
    _check(pistol_grip_world.distance_to(pistol_socket_world) < 0.025, "scaled pistol variant keeps its grip centred in the right hand")
    weapons.select_slot(original_weapon_slot)
    _check(pistol_grip.global_position.distance_to(player.get_weapon_socket().to_global(Vector3.ZERO)) < 0.025, "switching back restores the primary weapon hand contact")
    _check(player.has_method("get_weapon_socket_mode") and player.get_weapon_socket_mode() in ["SKELETON_RIGHT_HAND", "PROCEDURAL_RIGHT_HAND", "STATIC_HUMAN_GRIP", "MODEL_FALLBACK"], "weapon socket selects a safe rig-aware attachment mode")
    _check(player.has_method("get_weapon_hand_bone_name") and player.has_method("get_imported_animation_names"), "soldier exposes discovered hand-bone and imported animation metadata")
    _check(player.has_method("set_combat_pose") and player.has_method("notify_combat_shot"), "player exposes aim/reload/fire pose hooks")
    _check(weapons.get("bolt_visual") != null, "weapon reload bolt visual is attached")
    _check(weapons.get("muzzle_flash") != null, "muzzle flash visual is attached")
    _check(weapons.get("muzzle_light") != null, "muzzle flash has a short-range light source")
    _check(weapons.has_method("get_weapon_visual_variant"), "weapon-specific procedural model variants are available")
    for weapon_id in ["carbine", "shotgun", "smg", "dmr", "pistol"]:
        var weapon_variant = weapons.get_weapon_visual_variant(weapon_id)
        _check(weapon_variant != null and weapon_variant.get_child_count() >= 2, "weapon has distinct model detail geometry: " + weapon_id)
    _check(weapons.has_method("_eject_casing"), "weapon shell ejection effect is available")
    _check(weapons.get("ejected_casings") is Array, "shell casing pool is tracked and capped")
    _check(weapons.get("magazine_visual") != null, "animated magazine visual is attached")
    _check(weapons.has_method("_update_weapon_motion"), "weapon recoil and sway animation is available")
    _check(weapons.has_method("get_reticle_gap"), "dynamic reticle spread calculation is available")
    _check(weapons.has_method("set_aiming") and weapons.has_method("get_recoil_strength"), "weapon controller exposes ADS and recoil tuning")
    _check(scene.find_child("AimToggleButton", true, false) != null, "mobile HUD exposes a dedicated aim toggle")
    _check(weapons.get_reticle_gap() > 0.0, "reticle spread returns a positive screen gap")
    var base_recoil: float = weapons.get_recoil_strength()
    weapons.set_aiming(true)
    _check(weapons.aiming and weapons.get_recoil_strength() < base_recoil, "aiming reduces weapon recoil")
    weapons.set_aiming(false)
    _check(weapons.has_method("install_attachment") and weapons.has_method("remove_attachment"), "modular attachment API is available")
    _check(weapons.install_attachment("compensator"), "valid muzzle attachment installs")
    _check(weapons.get_recoil_strength() < base_recoil, "compensator reduces recoil")
    _check(weapons.install_attachment("angled_grip"), "underbarrel attachment installs independently")
    _check(not weapons.install_attachment("unknown_part"), "unknown attachment is rejected")
    _check(weapons.get_attachment_summary().contains("COMPENSATOR"), "installed attachment appears in summary")
    _check(weapons.remove_attachment("muzzle"), "attachment can be removed from its slot")
    _check(weapons.install_attachment("scope_2x"), "2x optic installs in the optic slot")
    _check(weapons.get_active_optic() == "scope_2x" and is_equal_approx(weapons.get_aim_fov(), 42.0), "2x optic selects tighter ADS field of view")
    weapons.set_aiming(true)
    _check(weapons.has_scope_overlay(), "optic activates scoped reticle while aiming")
    weapons.set_aiming(false)
    _check(scene.find_child("CombatReticle", true, false) != null, "responsive combat reticle is attached to the HUD")
    _check(weapons.has_method("_spawn_hit_spark"), "weapon impact spark effect is available")
    _check(not bool(weapons.get("muzzle_flash").visible), "muzzle flash starts hidden")
    _check(player.get("torso_visual") != null, "soldier torso visual is attached")
    _check(player.get("helmet_visual") != null, "soldier helmet visual is attached")
    _check(player.get("imported_soldier") != null or bool(player.get("placeholder_visual").visible), "player uses a valid animated GLB or visible articulated fallback instead of a static floating mesh")
    var player_anim_player = player.get("imported_animation_player")
    print("PLAYER_GLTF_ANIMATION_CLIPS=", player_anim_player.get_animation_list() if player_anim_player is AnimationPlayer else "NO_ANIMATION_PLAYER")
    _check((player.get("imported_soldier") != null and not bool(player.get("placeholder_visual").visible)) or (player.get("imported_soldier") == null and bool(player.get("placeholder_visual").visible)), "exactly one valid soldier visual is visible: animated GLB or procedural fallback")
    var player_arms: Array = player.get("arms")
    _check(player_arms.size() == 2 and player_arms[0].get_parent() == player.get("placeholder_visual") and player_arms[1].get_parent() == player.get("placeholder_visual"), "fallback arm meshes remain inside the fallback group and cannot float over the imported soldier")
    _check(player.get("elbows") is Array and player.get("elbows").size() == 2, "fallback soldier has articulated left and right elbows")
    _check(player.get("hand_nodes") is Array and player.get("hand_nodes").size() == 2, "fallback soldier has distinct wrist and hand pivots")
    if player.get("weapon_socket_mode") == "PROCEDURAL_RIGHT_HAND":
        _check(player.get("weapon_socket").get_parent() == player.get("hand_nodes")[1], "rifle socket is parented to the animated right hand")
    _check(vehicle.get("wheels").size() == 8, "vehicle tyres and hubs are included in wheel animation")
    _check(vehicle.get("front_wheel_mounts").size() == 2, "front wheels have independent steering mounts")
    _check(vehicle.get("vehicle_visual") != null, "vehicle body visual supports responsive suspension motion")
    print("SMOKE_STAGE: weapon_visual_checks_complete")
    var dem_texture := load("res://assets/maps/bihar/bihta_dem.png") as Texture2D
    var satellite_texture := load("res://assets/maps/bihar/bihta_satellite.png") as Texture2D
    var dem_image: Image = dem_texture.get_image() if dem_texture != null else null
    var satellite_image: Image = satellite_texture.get_image() if satellite_texture != null else null
    var dem_metadata = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/bihar/bihta_dem_metadata.json"))
    _check(dem_image != null and dem_image.get_width() == 257 and dem_image.get_height() == 257, "real Bihta Copernicus DEM raster is installed at 257x257")
    _check(satellite_image != null and satellite_image.get_width() == 2048 and satellite_image.get_height() == 2048, "real Bihta Sentinel-2 RGB texture is installed at 2048x2048")
    _check(dem_metadata is Dictionary and float(dem_metadata.get("world_size_m", 0.0)) == 6000.0, "Bihta DEM metadata defines the georeferenced 6 km terrain span")
    var terrain_instance = scene.get("terrain_instance")
    _check(terrain_instance != null and is_equal_approx(float(terrain_instance.get("world_size_m")), 6000.0), "game terrain loads the real DEM world extent")
    var near_terrain_chunk = scene.find_child("BiharTerrainChunk_1_1", true, false)
    var far_terrain_chunk = scene.find_child("BiharTerrainChunkLOD_1_1", true, false)
    _check(near_terrain_chunk != null and float(near_terrain_chunk.visibility_range_end) == 1800.0, "near terrain LOD covers central Bihta gameplay area")
    _check(far_terrain_chunk != null and float(far_terrain_chunk.visibility_range_end) == 5000.0, "far terrain LOD remains visible across the full 6 km map")
    var terrain_collision = scene.find_child("BiharTerrainChunkCollision_1_1", true, false)
    _check(terrain_collision is StaticBody3D and int(terrain_collision.get_meta("collision_sample_step", 0)) == 1, "terrain collision uses full-resolution DEM sampling to match the visible ground")
    _check(bool(terrain_instance.get("_terrain_ready")), "Copernicus DEM height sampler is initialized")
    var satellite_material = near_terrain_chunk.get_active_material(0) if near_terrain_chunk != null else null
    _check((satellite_material is ShaderMaterial and bool(satellite_material.get_shader_parameter("use_terrain_albedo")) and satellite_material.get_shader_parameter("terrain_albedo") != null) or (satellite_material is StandardMaterial3D and satellite_material.albedo_texture != null), "unified terrain albedo texture is bound through the active terrain material")
    var battle_map = scene.get("battle_map")
    _check(battle_map != null and battle_map.get("satellite_texture") != null, "full-screen tactical map loads the Bihta satellite texture")
    _check(battle_map.has_method("_draw_satellite_map"), "full-screen map provides satellite imagery mode")
    _check(int(battle_map.get("satellite_zoom")) == 1, "satellite map starts at a full 6 km view")
    _check(battle_map.has_method("_map_point"), "satellite map exposes world-to-screen coordinate projection")
    _check(battle_map.get("satellite_center") is Vector2, "satellite map tracks its player-centred view origin")
    _check(battle_map.has_method("_bihta_local_to_geo"), "live player position converts from Bihta DEM coordinates to WGS84")
    _check(battle_map.has_method("_regional_geo_to_screen"), "regional 3D map projects live WGS84 player coordinates to its viewport")
    _check(battle_map.has_method("_draw_live_player_telemetry"), "3D map HUD exposes live player elevation and heading")
    var bihta_origin_geo: Vector2 = battle_map.call("_bihta_local_to_geo", Vector3.ZERO)
    _check(is_equal_approx(bihta_origin_geo.x, 84.87) and is_equal_approx(bihta_origin_geo.y, 25.557), "Bihta local map origin aligns to the DEM's WGS84 centre")
    battle_map.set("map_rect", Rect2(Vector2.ZERO, Vector2(1000.0, 1000.0)))
    var regional_center: Vector2 = battle_map.call("_regional_geo_to_screen", 85.5, 26.0)
    _check(regional_center.distance_to(Vector2(500.0, 500.0)) < 0.01, "regional geographic projection places the DEM centre at map centre")
    battle_map.set("satellite_center", Vector2(25.0, -12.0))
    battle_map.set("world_extent", 140.0)
    var centred_player_pin: Vector2 = battle_map.call("_map_point", 25.0, -12.0)
    _check(centred_player_pin.distance_to(Vector2(500.0, 500.0)) < 0.01, "live minimap projection keeps the player marker centred while terrain camera follows")
    var regional_dem_texture := load("res://assets/maps/bihar/bihar_region_dem.png") as Texture2D
    var regional_dem_image: Image = regional_dem_texture.get_image() if regional_dem_texture != null else null
    var regional_dem_metadata = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/bihar/bihar_region_dem_metadata.json"))
    _check(regional_dem_image != null and regional_dem_image.get_width() == 1025 and regional_dem_image.get_height() == 1025, "Copernicus regional Bihar DEM raster is installed at 1025x1025")
    _check(regional_dem_metadata is Dictionary and int(regional_dem_metadata.get("source_tile_count", 0)) == 20 and float(regional_dem_metadata.get("coverage_fraction", 0.0)) >= 0.98, "regional Bihar DEM metadata confirms complete 20-tile source coverage")
    _check(battle_map.has_method("_build_regional_terrain_preview") and battle_map.has_method("_draw_regional_poi"), "full-screen map exposes regional 3D terrain and geographic POI overlays")
    _check(battle_map.get("regional_terrain_viewport") is SubViewport and battle_map.get("regional_terrain_camera") is Camera3D, "regional Bihar DEM has its own lightweight 3D viewport and camera")
    _check(battle_map.has_method("_build_regional_live_player_marker") and battle_map.has_method("_update_regional_player_marker"), "regional 3D map exposes a live terrain-anchored player beacon")
    var regional_player_marker = battle_map.get("regional_player_marker")
    var regional_player_terrain = battle_map.get("regional_player_terrain")
    _check(regional_player_marker is Node3D and regional_player_terrain is Node3D, "regional 3D terrain owns a live player marker and its DEM sampler")
    if regional_player_marker is Node3D and regional_player_terrain is Node3D:
        battle_map.call("_update_regional_player_marker")
        _check(regional_player_marker.get_node_or_null("PlayerBeaconPole") is MeshInstance3D and regional_player_marker.get_node_or_null("PlayerBeaconOrb") is MeshInstance3D, "regional player marker includes a visible 3D beacon")
        _check(regional_player_marker.get_node_or_null("PlayerBeaconDirection") is MeshInstance3D, "regional 3D player beacon includes a heading direction bar")
        var marker_position: Vector3 = regional_player_marker.position
        var marker_ground_y := float(regional_player_terrain.call("get_height_at_local_position", marker_position.x, marker_position.z / 0.888))
        _check(is_equal_approx(marker_position.y, marker_ground_y), "regional live player beacon is anchored to the DEM elevation")
        var saved_player_yaw: float = player.global_rotation.y
        player.rotation.y = saved_player_yaw + 0.45
        battle_map.call("_update_regional_player_marker")
        _check(is_equal_approx(regional_player_marker.rotation.y, player.global_rotation.y), "regional 3D beacon direction follows live player heading")
        player.rotation.y = saved_player_yaw
        battle_map.call("_update_regional_player_marker")

    _check(scene.has_method("_terrain_height_at"), "practice scene exposes DEM surface-height placement helper")
    _check(scene.has_method("_terrain_strip_x"), "practice scene exposes subdivided terrain-following strip builder")
    print("SMOKE_STAGE: scene_world_checks_begin")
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
        if practice_target.is_in_group("enemy_bot"):
            # Bots can patrol between frames; validate the immutable spawn point
            # against DEM at the spawn X/Z, not the bot's current patrol position.
            var bot_home: Vector3 = practice_target.get("home_position")
            var home_height: float = float(scene.call("_terrain_height_at", bot_home.x, bot_home.z))
            _check(is_equal_approx(bot_home.y, home_height + 0.05), "enemy bot home spawn uses DEM ground height plus capsule clearance")
        else:
            var sampled_height: float = float(scene.call("_terrain_height_at", practice_target.position.x, practice_target.position.z))
            _check(is_equal_approx(practice_target.position.y, sampled_height), "practice target is aligned to sampled terrain height")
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
    _check(scene.find_child("VillageHouseFoundation_-80_25LevelCap", true, false) != null, "village foundation has a levelled structural cap")
    _check(scene.find_child("VillageHouseFoundation_-80_25PerimeterSupport_1_0", true, false) != null, "village foundation has intermediate terrain-cut perimeter supports")
    var enterable_house := scene.find_child("EnterableVillageHouse", true, false)
    _check(enterable_house != null and enterable_house.is_in_group("enterable_building"), "village includes a tagged enterable building shell")
    var enterable_houses: Array[Node] = get_nodes_in_group("enterable_building")
    _check(enterable_houses.size() == 10, "four village houses, four market shops, industrial container and tech control room have enterable interiors")
    var enterable_shop_count := 0
    for shop_index in range(4):
        var shop := scene.find_child("EnterableMarketShop_%02d" % shop_index, true, false)
        _check(shop != null and shop.is_in_group("market_shop"), "market shop %02d is tagged as an enterable building" % shop_index)
        if shop != null:
            var left_wall := shop.get_node_or_null("FrontLeftWall") as StaticBody3D
            var right_wall := shop.get_node_or_null("FrontRightWall") as StaticBody3D
            var lintel := shop.get_node_or_null("FrontDoorLintel") as StaticBody3D
            var floor_piece := shop.get_node_or_null("InteriorFloor") as StaticBody3D
            var roof_piece := shop.get_node_or_null("Roof") as StaticBody3D
            _check(left_wall != null and right_wall != null and lintel != null, "market shop %02d has split front-wall collision with a doorway gap" % shop_index)
            _check(floor_piece != null and roof_piece != null, "market shop %02d has collidable floor and roof" % shop_index)
            _check(shop.get_node_or_null("InteriorCounter") is StaticBody3D and shop.get_node_or_null("InteriorShelf") is StaticBody3D, "market shop %02d has interior cover obstacles" % shop_index)
            _check(shop.get_node_or_null("ShopSignText") is Label3D and shop.get_node_or_null("MarketShopLoot_%02d" % shop_index) != null, "market shop %02d has sign and collectible interior loot" % shop_index)
            if left_wall != null and right_wall != null:
                var left_size: Vector3 = left_wall.get_meta("collision_size", Vector3.ZERO)
                var right_size: Vector3 = right_wall.get_meta("collision_size", Vector3.ZERO)
                var doorway_gap := right_wall.position.x - (left_wall.position.x + left_size.x * 0.5) - right_size.x * 0.5
                _check(left_size.x > 0.0 and right_size.x > 0.0, "market shop %02d front walls expose collision dimensions" % shop_index)
                _check(is_equal_approx(doorway_gap, 1.8), "market shop %02d keeps a clear 1.8 m doorway" % shop_index)
                enterable_shop_count += 1
    _check(enterable_shop_count == 4, "all four Bihta market shops have validated collision-free entrance gaps")
    var market_walkway_count := 0
    for walkway_index in range(4):
        var walkway := scene.find_child("MarketShopAlleyConnector_%02d" % walkway_index, true, false)
        var walkway_collision := scene.find_child("MarketShopAlleyConnector_%02dCollision" % walkway_index, true, false)
        _check(walkway is MeshInstance3D and walkway.is_in_group("market_walkway"), "market shop %02d has a DEM-conforming pedestrian connector" % walkway_index)
        _check(walkway_collision is StaticBody3D and walkway_collision.get_child_count() > 0, "market shop %02d connector has walkable collision" % walkway_index)
        if walkway is MeshInstance3D and walkway_collision is StaticBody3D:
            market_walkway_count += 1
    var shared_market_alley := scene.find_child("BihtaMarketSharedPedestrianAlley", true, false)
    var shared_market_alley_collision := scene.find_child("BihtaMarketSharedPedestrianAlleyCollision", true, false)
    _check(shared_market_alley is MeshInstance3D and shared_market_alley_collision is StaticBody3D, "all shop connectors meet a collidable shared market alley")
    _check(market_walkway_count == 4, "all four market shop entrances connect to the shared alley")
    var village_connector_count := 0
    for connector_name in ["VillageHouseAlleyConnector_West", "VillageHouseAlleyConnector_NorthWest", "VillageHouseAlleyConnector_Central", "VillageHouseAlleyConnector_East"]:
        var village_connector := scene.find_child(connector_name, true, false)
        var village_collision := scene.find_child(connector_name + "Collision", true, false)
        _check(village_connector is MeshInstance3D and village_connector.is_in_group("village_walkway"), "%s has a DEM-conforming walkway mesh" % connector_name)
        _check(village_collision is StaticBody3D and village_collision.get_child_count() > 0, "%s has walkable collision" % connector_name)
        if village_connector is MeshInstance3D and village_collision is StaticBody3D:
            village_connector_count += 1
    var lower_village_lane := scene.find_child("VillageSharedPedestrianLane_Lower", true, false)
    var upper_village_lane := scene.find_child("VillageSharedPedestrianLane_Upper", true, false)
    var lower_village_collision := scene.find_child("VillageSharedPedestrianLane_LowerCollision", true, false)
    var upper_village_collision := scene.find_child("VillageSharedPedestrianLane_UpperCollision", true, false)
    _check(lower_village_lane is MeshInstance3D and lower_village_collision is StaticBody3D, "lower village lane is visible and collidable")
    _check(upper_village_lane is MeshInstance3D and upper_village_collision is StaticBody3D, "upper village lane is visible and collidable")
    _check(village_connector_count == 4, "all four enterable houses connect into the village pedestrian network")
    _check(scene.find_child("VillageHouseAmmoLoot", true, false) != null, "first enterable village house contains a collectible ammo pickup")
    _check(scene.find_child("VillageHouseAmmoLoot_-66_45", true, false) != null and scene.find_child("VillageHouseAmmoLoot_-52_25", true, false) != null, "other enterable houses contain separate interior loot")
    _check(scene.find_child("VillageHouseAmmoLoot_-80_45", true, false) != null, "new north-west enterable house contains its own interior ammo pickup")
    var industrial_container := scene.find_child("EnterableIndustrialContainer", true, false)
    _check(industrial_container != null and industrial_container.is_in_group("industrial_interior"), "industrial yard contains a tagged enterable cargo container")
    _check(industrial_container != null and industrial_container.get_node_or_null("ContainerFloor") != null and industrial_container.get_node_or_null("ContainerRoof") != null, "industrial container has a collidable floor and roof")
    _check(industrial_container != null and industrial_container.get_node_or_null("ContainerDoorLeft") != null and industrial_container.get_node_or_null("ContainerDoorRight") != null, "industrial container doorway is framed by side panels with a clear central opening")
    _check(industrial_container != null and industrial_container.get_node_or_null("IndustrialContainerLoot") != null, "industrial container contains its own collectible carbine ammo pickup")
    var tech_room := scene.find_child("EnterableTechControlRoom", true, false)
    _check(tech_room != null and tech_room.is_in_group("tech_base_interior"), "raised tech base has a tagged enterable control room")
    _check(tech_room != null and tech_room.get_node_or_null("TechRoomFloor") != null and tech_room.get_node_or_null("TechRoomRoof") != null, "tech control room has collidable floor and roof")
    _check(tech_room != null and tech_room.get_node_or_null("TechRoomFrontLeft") != null and tech_room.get_node_or_null("TechRoomFrontRight") != null, "tech room has a framed central entrance opening")
    _check(tech_room != null and tech_room.get_node_or_null("TechControlRoomLoot") != null and tech_room.get_node_or_null("TechRoomStatusPanel") is Label3D, "tech room includes collectible ammo and a control-node status panel")
    var tech_route_group: Array[Node] = get_nodes_in_group("tech_base_route")
    _check(tech_route_group.size() == 4, "tech base has four ordered cover positions for two approach lanes")
    var tech_route_by_order: Dictionary = {}
    for route_piece in tech_route_group:
        tech_route_by_order[int(route_piece.get_meta("route_order", -1))] = route_piece
    var tech_route_order_valid := true
    for route_index in 4:
        var route_piece: Node = tech_route_by_order.get(route_index)
        if route_piece == null or not route_piece.name.begins_with("TechBase"):
            tech_route_order_valid = false
    _check(tech_route_order_valid, "tech base approach cover positions have stable route ordering")
    var industrial_link: Array[Node] = get_nodes_in_group("industrial_tech_link")
    var industrial_link_by_order: Dictionary = {}
    for link_piece in industrial_link:
        industrial_link_by_order[int(link_piece.get_meta("route_order", -1))] = link_piece
    var industrial_link_valid := industrial_link.size() == 4
    for link_index in 4:
        var link_piece: Node = industrial_link_by_order.get(link_index)
        if link_piece == null or not link_piece.name.begins_with("TechIndustrialLinkCover_"):
            industrial_link_valid = false
    _check(industrial_link_valid, "tech-to-industrial combat lane has four ordered cover positions")
    _check(scene.find_child("TechIndustrialLinkAmmoLoot", true, false) != null, "tech-to-industrial combat lane includes a collectible carbine ammo cache")
    var yard_entry: Array[Node] = get_nodes_in_group("industrial_yard_entry")
    var yard_entry_valid := yard_entry.size() == 2
    var yard_entry_by_order: Dictionary = {}
    for yard_piece in yard_entry:
        yard_entry_by_order[int(yard_piece.get_meta("route_order", -1))] = yard_piece
    for yard_index in 2:
        var yard_piece: Node = yard_entry_by_order.get(yard_index)
        if yard_piece == null or not yard_piece.name.begins_with("IndustrialYardEntryCover_"):
            yard_entry_valid = false
    _check(yard_entry_valid, "industrial yard entry has two ordered staggered cover positions")
    _check(scene.find_child("IndustrialYardEntryMedkit", true, false) != null, "industrial yard entry includes a collectible med kit")
    var loading_bay: Array[Node] = get_nodes_in_group("industrial_loading_bay")
    var loading_bay_valid := loading_bay.size() == 3
    var loading_bay_by_order: Dictionary = {}
    for bay_piece in loading_bay:
        loading_bay_by_order[int(bay_piece.get_meta("route_order", -1))] = bay_piece
    for bay_index in 3:
        var bay_piece: Node = loading_bay_by_order.get(bay_index)
        if bay_piece == null or not bay_piece.name.begins_with("IndustrialLoadingBayCover_"):
            loading_bay_valid = false
    _check(loading_bay_valid, "industrial loading bay has three ordered flank-cover positions")
    _check(scene.find_child("IndustrialLoadingBayAmmo", true, false) != null, "industrial loading bay includes collectible carbine ammo")
    _check(scene.find_child("VillageHouseRoofAmmoLoot", true, false) != null, "first village house has rooftop loot reachable by exterior stairs")
    _check(scene.find_child("VillageHouseFoundation_-80_25LevelCap", true, false) != null, "enterable house remains seated on the DEM foundation cap")
    _check(scene.find_child("VillageHouseFoundation_-80_25PerimeterSupport_1_0", true, false) != null, "enterable house foundation retains terrain-cut supports")
    var combat_cover: Array[Node] = get_nodes_in_group("combat_cover")
    _check(combat_cover.size() == 28, "market, village, industrial, tech-base and connected-route cover props are generated")
    var market_alley_cover: Array[Node] = get_nodes_in_group("market_alley_combat_route")
    _check(market_alley_cover.size() == 2, "two collidable cover positions flank the shared Bihta market alley")
    for alley_cover_index in market_alley_cover.size():
        var alley_cover_node := market_alley_cover[alley_cover_index]
        _check(alley_cover_node is StaticBody3D and alley_cover_node.get_child_count() > 1, "market alley cover %02d has collision and visible geometry" % alley_cover_index)
        _check(int(alley_cover_node.get_meta("route_order", -1)) == alley_cover_index, "market alley cover %02d keeps deterministic route order" % alley_cover_index)
    var village_route_cover: Array[Node] = get_nodes_in_group("village_combat_route")
    _check(village_route_cover.size() == 4, "four staggered cover positions connect village building approaches")
    for route_index in village_route_cover.size():
        _check(int(village_route_cover[route_index].get_meta("route_order", -1)) == route_index, "village combat route cover keeps a stable traversal order")
    for cover_piece in combat_cover:
        _check(cover_piece is StaticBody3D and cover_piece.get_child_count() >= 2, "combat cover has visible geometry and static collision")
    var enemy_bots: Array[Node] = get_nodes_in_group("enemy_bot")
    _check(enemy_bots.size() == 8, "eight offline enemy patrol bots spawn across the Bihta practice area")
    for enemy_bot in enemy_bots:
        _check(enemy_bot.has_method("_has_line_of_sight") and enemy_bot.has_method("_fire_at_target"), "enemy bot includes line-of-sight and hitscan combat logic")
        _check(enemy_bot.is_in_group("damageable") and enemy_bot.has_method("apply_damage"), "enemy bot can be hit by the player weapon system")
        _check(enemy_bot.has_method("_find_cover_position") and enemy_bot.has_method("_begin_reload") and enemy_bot.has_method("configure_difficulty"), "enemy bot exposes cover, reload and difficulty behaviours")
        _check(enemy_bot.has_method("_steer_around_obstacles") and enemy_bot.has_method("_play_enemy_animation"), "enemy bot includes obstacle steering and animation selection")
        _check(enemy_bot.get("imported_soldier") != null or (enemy_bot.get("fallback_leg_pivots") is Array and enemy_bot.get("fallback_leg_pivots").size() == 2), "enemy bot uses an animated GLB or articulated grounded fallback")
        var bot_anim_player = enemy_bot.get("imported_animation_player")
        print("ENEMY_GLTF_ANIMATION_CLIPS=", bot_anim_player.get_animation_list() if bot_anim_player is AnimationPlayer else "NO_ANIMATION_PLAYER")
        _check(str(enemy_bot.get("squad_role")) == "SUPPORT" or str(enemy_bot.get("squad_role")) == "FLANKER", "enemy bot receives a squad combat role")
        enemy_bot.configure_difficulty("EASY")
        _check(float(enemy_bot.get("detection_range")) == 22.0 and float(enemy_bot.get("shot_damage")) == 4.0 and float(enemy_bot.get("shot_inaccuracy")) > 0.07, "easy bot difficulty reduces detection, damage and accuracy")
        enemy_bot.configure_difficulty("HARD")
        _check(float(enemy_bot.get("detection_range")) == 38.0 and float(enemy_bot.get("shot_damage")) == 10.0 and float(enemy_bot.get("shot_inaccuracy")) < 0.02, "hard bot difficulty increases detection/damage and improves accuracy")
        enemy_bot.configure_difficulty("NORMAL")
        enemy_bot.set("magazine_ammo", 5)
        enemy_bot.set("reserve_ammo", 40)
        enemy_bot.call("_begin_reload")
        _check(bool(enemy_bot.get("is_reloading")), "enemy bot enters reload state")
        enemy_bot.call("_finish_reload")
        _check(int(enemy_bot.get("magazine_ammo")) == 24 and int(enemy_bot.get("reserve_ammo")) == 21, "enemy bot reload transfers reserve ammo into magazine")
    if not enemy_bots.is_empty():
        var bot_health_before := float(enemy_bots[0].get("health"))
        enemy_bots[0].apply_damage(10.0)
        _check(is_equal_approx(float(enemy_bots[0].get("health")), bot_health_before - 10.0), "enemy bot health decreases when damaged")
        _check(float(enemy_bots[0].get("damage_reaction_timer")) > 0.0, "enemy bot triggers a brief visual hit reaction")
    _check(market_foundation != null and market_foundation.mesh != null, "market building footprint has a DEM-sampled foundation")
    _check(station_foundation != null and station_foundation.mesh != null, "station platform has a DEM-sampled foundation")
    print("SMOKE_STAGE: infrastructure_checks_begin")
    var bridge_deck = scene.find_child("BihtaCanalBridgeDeck", true, false)
    var bridge_collision = scene.find_child("BihtaCanalBridgeDeckCollision", true, false)
    _check(bridge_deck != null and bridge_deck.mesh != null, "canal bridge deck conforms to sampled terrain")
    _check(bridge_collision != null and bridge_collision is StaticBody3D, "bridge deck has a static collision body")
    _check(scene.find_child("BihtaCanalBridgePier_19_-86", true, false) != null, "canal bridge has a terrain support pier")
    print("SMOKE_INFRA_PROBE: bridge_begin")
    if bridge_deck != null and bridge_deck.mesh != null:
        var deck_vertices: PackedVector3Array = bridge_deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        _check(deck_vertices.size() >= 400, "bridge deck is subdivided across both axes")
        for deck_vertex in deck_vertices:
            _check(is_equal_approx(deck_vertex.y, float(scene.call("_terrain_height_at", deck_vertex.x, deck_vertex.z)) + 1.0), "bridge deck follows sampled DEM with clearance")
    print("SMOKE_INFRA_PROBE: bridge_complete")
    for terrain_surface in [rail_ballast, rail_left, rail_right, canal_water]:
        print("SMOKE_INFRA_PROBE: surface=" + (str(terrain_surface.name) if terrain_surface != null else "null") + "_begin")
        if terrain_surface != null and terrain_surface.mesh != null:
            var surface_vertices: PackedVector3Array = terrain_surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
            _check(surface_vertices.size() >= 130, "terrain-following infrastructure has subdivided geometry")
            for surface_vertex in surface_vertices:
                _check(surface_vertex.y > float(scene.call("_terrain_height_at", surface_vertex.x, surface_vertex.z)), "infrastructure surface remains above sampled terrain")
        print("SMOKE_INFRA_PROBE: surface_complete")
    _check(scene.find_child("GrassBatch_0", true, false) is MultiMeshInstance3D, "grass clusters are GPU-batched with MultiMesh")
    _check(load("res://shaders/bihta_ground.gdshader") != null, "procedural terrain shader loads")
    var terrain_material_probe = terrain_script.new()
    var fallback_terrain_material = terrain_material_probe.call("_make_material", null)
    _check(fallback_terrain_material is ShaderMaterial, "DEM-only terrain uses the procedural biome shader")
    _check((fallback_terrain_material as ShaderMaterial).shader != null, "procedural terrain material binds its shader")
    terrain_material_probe.free()
    _check(load("res://shaders/nh83_asphalt.gdshader") != null, "procedural asphalt shader loads")
    _check(weapons.main_slots.size() == 2, "exactly two main slots exist")
    _check(weapons.current_weapon_id() == "carbine", "default carbine is equipped")
    weapons.select_slot(1)
    _check(weapons.current_weapon_id() == "shotgun", "second main slot switches")
    weapons.select_slot(2)
    _check(weapons.current_weapon_id() == "pistol", "pistol sidearm switches")
    _check(weapons.weapon_switch_time > 0.0, "weapon switch triggers transition feedback")
    _check(weapons.add_reserve_ammo("shotgun", 8), "shotgun ammo pickup adds reserve")
    _check(weapons.get_loadout_text().contains("PISTOL SIDEARM"), "loadout text includes pistol")
    _check(weapons.has_method("pickup_ground_weapon"), "ground weapon pickup and slot-swap API is available")
    var original_slot_zero: String = weapons.main_slots[0]
    var swap_result: Dictionary = weapons.pickup_ground_weapon("smg", 0, 1, 28, 64)
    _check(bool(swap_result.get("accepted", false)), "valid ground weapon replaces the selected main slot")
    _check(weapons.main_slots[0] == "smg" and int(weapons.ammo_in_mag["smg"]) == 28, "picked-up weapon and magazine ammo enter the selected slot")
    _check(str(swap_result.get("weapon_id", "")) == original_slot_zero and int(swap_result.get("slot_index", -1)) == 0, "replaced weapon is returned with its original slot for a ground drop")
    _check(not weapons.pickup_ground_weapon("smg", 1, 0).get("accepted", false), "duplicate weapon pickup is rejected without duplication")
    _check(not weapons.pickup_ground_weapon("pistol", 0, 0).get("accepted", false), "sidearm cannot replace a main weapon slot")
    _check(not weapons.pickup_ground_weapon("dmr", 2, 0).get("accepted", false), "invalid third main slot is rejected")
    weapons.select_slot(0)
    _check(weapons.get_weapon_rarity_label("smg") == "RARE" and weapons.get_current_damage() > 17.0, "rare weapon tier applies a restrained damage bonus")
    var restore_result: Dictionary = weapons.pickup_ground_weapon(original_slot_zero, 0, 0, int(swap_result["magazine"]), int(swap_result["reserve"]))
    _check(bool(restore_result.get("accepted", false)) and weapons.main_slots[0] == original_slot_zero, "weapon swap can restore the displaced weapon without losing slot ownership")
    _check(weapons.pickup_attachment("compensator"), "attachment loot enters player attachment bag")
    _check(weapons.get_attachment_inventory_text().contains("COMPENSATOR"), "attachment bag displays collected part")
    _check(weapons.equip_attachment_from_inventory("compensator"), "collected attachment equips to current weapon")
    _check(int(weapons.attachment_inventory.get("compensator", 0)) == 0, "equipping consumes one attachment from bag")
    _check(not weapons.equip_attachment_from_inventory("scope_2x"), "attachment cannot be equipped without loot")
    var pickup_script = load("res://scripts/inventory/loot_pickup.gd")
    var rarity_pickup = pickup_script.new()
    rarity_pickup.pickup_type = 3
    rarity_pickup.rarity = 3
    _check(rarity_pickup.get_rarity_label() == "LEGENDARY", "loot rarity labels resolve legendary tier")
    rarity_pickup.free() # This probe is never added to the scene tree; release it explicitly.
    var weapon_loot = pickup_script.new()
    weapon_loot.pickup_type = 4
    weapon_loot.weapon_id = "dmr"
    weapon_loot.weapon_slot_index = 1
    weapon_loot.rarity = 2
    weapon_loot.label_text = "TEST MARKSMAN"
    scene.add_child(weapon_loot)
    await process_frame
    var displaced_weapon_id: String = weapons.main_slots[1]
    weapon_loot.call("_on_body_entered", player)
    await process_frame
    _check(weapons.main_slots[1] == "dmr" and not is_instance_valid(weapon_loot), "physical weapon pickup swaps into its assigned slot and consumes the pickup")
    var dropped_weapon = scene.find_child("Dropped_" + displaced_weapon_id.to_upper(), true, false)
    _check(dropped_weapon != null, "replaced weapon is spawned back into the world as a pickup")
    _check(dropped_weapon.weapon_slot_index == 1, "dropped weapon retains its original main slot")
    _check(load("res://scripts/battle_royale/match_rules.gd").roll_supply_cache(801103).size() == 4, "supply crate keeps four deterministic loot rolls")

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

    var attachment_pickup = pickup_script.new()
    attachment_pickup.pickup_type = 3
    attachment_pickup.attachment_id = "red_dot"
    attachment_pickup.amount = 1
    attachment_pickup.label_text = "TEST RED DOT"
    scene.add_child(attachment_pickup)
    await process_frame
    var attachment_count_before := int(weapons.attachment_inventory.get("red_dot", 0))
    attachment_pickup.call("_on_body_entered", player)
    _check(int(weapons.attachment_inventory.get("red_dot", 0)) == attachment_count_before + 1, "attachment loot pickup enters attachment bag")

    var armor_pickup = pickup_script.new()
    armor_pickup.pickup_type = 1
    armor_pickup.amount = 20
    armor_pickup.label_text = "TEST ARMOR"
    scene.add_child(armor_pickup)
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
    scene.add_child(med_pickup)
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
    scene.add_child(ammo_pickup)
    await process_frame
    var pistol_reserve_before := int(weapons.reserve_ammo["pistol"])
    ammo_pickup.call("_on_body_entered", player)
    _check(int(weapons.reserve_ammo["pistol"]) > pistol_reserve_before, "pistol ammo pickup applies")

    player.start_drop()
    _check(bool(player.get("drop_active")), "drop test starts")
    _check(float(player.global_position.y) > float(player.spawn_point.y) + 100.0, "airdrop spawns well above the sampled terrain instead of using a fixed altitude")
    _check(bool(player.deploy_parachute()), "parachute can be deployed")
    _check(bool(player.get("parachute_deployed")), "parachute state becomes active")

    # Queue sizing, local-only scoring and seeded loot-table regression checks.
    var match_rules = load("res://scripts/battle_royale/match_rules.gd")
    _check(match_rules != null, "offline match rules script loads")
    _check(match_rules.team_size("SOLO") == 1, "Solo queue configures one player per team")
    _check(match_rules.team_size("DUO") == 2, "Duo queue configures two players per team")
    _check(match_rules.team_size("SQUAD") == 4, "Squad queue configures four players per team")
    _check(match_rules.normalize_queue("invalid") == "SOLO", "unknown queue names safely fall back to Solo")
    _check(match_rules.calculate_local_score(1, 2, 1, 120.0) == 129, "local score combines placement, eliminations, assists and capped survival")
    var cache_roll_a: Array[Dictionary] = match_rules.roll_supply_cache(12345)
    var cache_roll_b: Array[Dictionary] = match_rules.roll_supply_cache(12345)
    _check(cache_roll_a.size() == 4 and cache_roll_a == cache_roll_b, "supply cache loot is four-item and deterministic for QA")
    _check(scene.get("queue_mode_option") != null and scene.get("queue_mode_option").item_count == 3, "HUD exposes Solo, Duo and Squad local queue sizes")
    var spawned_cache_pickups := 0
    for child in scene.get_children():
        if str(child.name).begins_with("Cache"):
            spawned_cache_pickups += 1
    _check(spawned_cache_pickups == 12, "three supply caches distribute twelve collectible items")

    # Exercise the offline match lifecycle without waiting through real-time flight.
    var match_flow = scene.get("match_flow")
    _check(match_flow != null, "offline match flow controller is attached")
    _check(match_flow.phase == "WAITING", "match starts in a waiting state")
    _check(scene.get("match_button") != null, "HUD exposes a start match control")
    _check(match_flow.start_match(player, enemy_bots, "SQUAD"), "match accepts the local player, offline bots and Squad queue config")
    _check(match_flow.queue_mode == "SQUAD" and match_flow.configured_team_size == 4, "match flow records the four-player Squad team-size rule")
    _check(match_flow.get_squadmate_count() == 3, "Squad queue spawns three offline AI teammates alongside the player")
    _check(match_flow.has_method("get_active_squadmate_count") and match_flow.get_active_squadmate_count() == 3, "team survival tracks all three active offline squadmates")
    _check(player.has_method("_process_downed_crawl"), "player has a dedicated downed crawling movement state")
    _check(stats.has_method("revive_from_teammate"), "combat stats exposes teammate rescue recovery")
    _check(match_flow.has_method("_update_teammate_rescue") and match_flow.has_method("_hostile_near_position"), "match flow exposes safe AI teammate rescue logic")
    _check(scene.get("revive_button") != null, "HUD exposes a teammate revive control")
    _check(scene.get("squad_command_option") != null, "HUD exposes squad tactical commands")
    _check(scene.get("share_medkit_button") != null, "HUD exposes teammate medkit sharing")
    _check(scene.get("self_revive_button") != null, "HUD exposes player self revive control")
    _check(match_flow.issue_squad_command("HOLD"), "active squad accepts hold-position command")
    _check(match_flow.get_squad_command() == "HOLD" and str(match_flow.squadmates[0].command_mode) == "HOLD", "hold command propagates to every local teammate")
    _check(match_flow.issue_squad_command("AGGRESSIVE") and str(match_flow.squadmates[1].command_mode) == "AGGRESSIVE", "aggressive command propagates to squad AI")
    _check(match_flow.issue_squad_command("FOLLOW"), "squad can return to follow formation")
    var squadmates: Array = match_flow.squadmates
    _check(squadmates[0].has_method("_should_rescue_player") and squadmates[0].has_method("_nearest_cover"), "squad AI exposes player rescue approach and cover selection")
    _check(squadmates.size() == 3, "match flow owns the full four-member local squad")
    _check(match_flow.phase == "COUNTDOWN", "match enters the pre-drop countdown")
    _check(match_flow.begin_airdrop(), "countdown can transition into the aircraft drop")
    _check(match_flow.phase == "AIRDROP" and bool(player.get("aircraft_mode")) and not bool(player.get("drop_active")), "aircraft flight keeps player aboard before jump")
    _check(float(match_flow.get("plane_duration")) >= 8.0, "aircraft route gives the player enough time to choose a drop point")
    _check(match_flow.get_node("OfflineTransportPlane").visible, "transport plane appears during the drop")
    var plane_visual = match_flow.get_node("OfflineTransportPlane")
    _check(plane_visual.get_node("NoseCone").position.x > plane_visual.get_node("TailFin").position.x, "transport aircraft nose faces its eastbound flight direction")
    var plane_x_before := float(plane_visual.position.x)
    match_flow.call("_update_plane", 0.5)
    _check(float(plane_visual.position.x) > plane_x_before, "transport aircraft advances along its nose-forward axis")
    _check(player.global_position.is_equal_approx(plane_visual.global_position + Vector3(-2.0, -1.0, 0.0)), "passenger stays aligned behind aircraft during flight")
    _check(match_flow.get_node("PreMatchSpawnIsland") != null and not match_flow.get_node("PreMatchSpawnIsland").visible, "spawn island is used for pre-match staging then clears for aircraft flight")
    var expected_rear_exit: Vector3 = plane_visual.global_position + Vector3(-2.0, -1.0, 0.0)
    match_flow.call("_jump_from_aircraft")
    _check(bool(player.get("drop_active")) and not bool(player.get("aircraft_mode")), "player can choose a jump point from the moving aircraft")
    _check(is_equal_approx(player.global_position.x, expected_rear_exit.x) and is_equal_approx(player.global_position.z, expected_rear_exit.z), "aircraft jump begins behind the fuselage instead of beside the plane")
    var drop_ground_distance := float(player.call("_distance_to_ground_below"))
    _check(drop_ground_distance > 42.0, "aircraft jump begins high enough above the selected terrain")
    player.global_position.y -= maxf(0.0, drop_ground_distance - 40.0)
    player.call("_process_drop", 0.016)
    _check(bool(player.get("parachute_deployed")), "parachute automatically opens inside the 42 m landing safety window")
    # Simulate a fast freefall at canopy deployment. The canopy must brake
    # before touchdown instead of retaining near-terminal vertical speed.
    player.velocity.y = -30.0
    player.call("_process_drop", 0.5)
    _check(float(player.velocity.y) > -20.0, "deployed parachute rapidly arrests terminal freefall")
    var parachute_ground_y: float = float(player.spawn_point.y)
    var ground_query := PhysicsRayQueryParameters3D.create(player.global_position, player.global_position + Vector3.DOWN * 1200.0, 1)
    ground_query.exclude = [player.get_rid()]
    var ground_hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ground_query)
    if not ground_hit.is_empty():
        parachute_ground_y = float(ground_hit.position.y)
    player.global_position.y = parachute_ground_y + 6.0
    player.velocity.y = -5.0
    player.call("_process_drop", 0.016)
    _check(float(player.velocity.y) > -5.0, "parachute flare softens vertical descent near touchdown")
    for dormant_bot in enemy_bots:
        _check(not bool(dormant_bot.get("combat_enabled")), "enemy AI stays dormant before the player lands")
    _check(player.has_method("deploy_parachute"), "manual parachute override remains available after automatic deployment")
    player.call("_set_prone", true)
    player.call("_complete_drop_landing")
    _check(not bool(player.get("prone")) and not bool(player.get("crouching")), "parachute touchdown always restores standing stance")
    _check(is_equal_approx(float(player.get("capsule").height), 1.8), "parachute touchdown restores full-height player collider")
    _check(is_zero_approx(float(player.get("model").rotation.z)), "parachute touchdown clears prone body tilt")
    _check(not bool(player.get("drop_active")) and not bool(player.get("parachute_deployed")), "touchdown clears parachute flight state")
    _check(match_flow.phase == "ACTIVE", "landing activates the combat phase")
    _check(bool(safe_zone.get("match_active")), "safe zone countdown and damage begin only after player landing")
    for active_bot in enemy_bots:
        _check(bool(active_bot.get("combat_enabled")), "enemy AI activates only when the match goes live")
    _check(bool(squadmates[0].combat_enabled), "squad AI enables combat support after player landing")
    match_flow._on_player_eliminated()
    _check(match_flow.phase == "ACTIVE" and bool(match_flow.get("player_out_of_match")) and match_flow.get_active_squadmate_count() == 3, "player elimination does not end a match while squadmates remain alive")
    match_flow.set("player_out_of_match", false)
    squadmates[0].apply_damage(150.0)
    _check(str(squadmates[0].state) == "DOWNED", "squadmate enters downed state at zero health")
    player.global_position = squadmates[0].global_position + Vector3(0.0, 0.0, 1.0)
    _check(match_flow.begin_revive_nearest(), "nearby downed teammate can begin a revive channel")
    match_flow._update_revive(4.1)
    _check(str(squadmates[0].state) == "FOLLOW" and is_equal_approx(float(squadmates[0].health), 45.0), "four-second revive restores teammate to 45 health")
    _check(float(squadmates[0].get("revive_pulse_timer")) > 0.0, "revived squadmate triggers a short visual recovery pulse")
    _check(match_flow.assists == 1 and match_flow.get_downed_squadmate_count() == 0, "successful teammate revive records one local assist")
    player.global_position = squadmates[0].global_position
    _check(inventory.add_item("med_kit", 35.0), "player can store a team support med kit")
    _check(match_flow.share_medkit_nearest(), "player can transfer a med kit to a nearby squadmate")
    _check(int(squadmates[0].get("support_medkit_count")) == 1 and inventory.get_item_count("med_kit") == 0, "med kit leaves player backpack and enters teammate supply")
    squadmates[0].set("health", 30.0)
    _check(squadmates[0].use_support_medkit() and is_equal_approx(float(squadmates[0].get("health")), 65.0), "teammate can use shared med kit to heal itself")
    _check(inventory.add_item("med_kit", 35.0), "player has a med kit available for self revive")
    stats.apply_damage(500.0)
    _check(bool(stats.get("is_downed")) and is_equal_approx(float(stats.get("health")), 0.0), "lethal player damage enters timed downed state")
    _check(player.has_method("_process_downed_crawl"), "downed player crawl controller remains available during knockdown")
    stats.apply_damage(500.0)
    _check(stats.call("revive_from_teammate", 45.0) and not bool(stats.get("is_downed")) and is_equal_approx(float(stats.get("health")), 45.0), "teammate rescue restores downed player to 45 HP")
    stats.apply_damage(500.0)
    _check(bool(stats.get("is_downed")), "player can be downed again for self-revive regression")
    _check(match_flow.begin_player_self_revive(), "downed player can start self revive with a med kit")
    match_flow._update_self_revive(3.6)
    _check(not bool(stats.get("is_downed")) and is_equal_approx(float(stats.get("health")), 35.0), "self revive consumes med kit and restores its potency as health")
    _check(inventory.get_item_count("med_kit") == 0 and match_flow.assists == 2, "self revive consumes one med kit and records local support credit")
    for match_bot in enemy_bots:
        match_bot.apply_damage(500.0)
    _check(match_flow.phase == "WON", "eliminating every offline hostile declares the player champion")
    _check(scene.get("game_over_title").text == "BIHAR KE BAADSHAAH", "winner screen displays the official Bihar victory identity")
    _check(scene.get("game_over_tagline").text == "REBELS NEVER FALLS" and scene.get("game_over_tagline").visible, "winner screen displays the official Rebels Never Falls tagline")
    _check(scene.get("game_over_crown").visible, "winner screen reveals the royal Bihar crown emblem")
    _check(scene.has_method("_retry_practice"), "winner and defeat result screens expose the rematch scene-reload action")
    _check(match_flow.final_placement == 1 and match_flow.eliminations == 8, "local match result records first place and eight offline bot eliminations")
    _check(match_flow.local_score == 190, "winner receives local-only placement and elimination score")
    _check(match_flow.get_result_summary().contains("SQUAD") and match_flow.get_result_summary().contains("LOCAL SCORE 190"), "result summary reports queue size and local test score")

    var game_over_layer = scene.get("game_over_layer")
    stats.apply_damage(500.0)
    _check(game_over_layer.visible, "elimination screen appears at zero health")
    _check(paused, "elimination pauses the offline practice run")
    paused = false

    # Tear down the complete match scene before exiting the SceneTree test.
    # This releases Area3D RIDs (loot pickups) and scene-owned resources cleanly.
    print("SMOKE_STAGE: scene_teardown_begin")
    audio_manager.call("shutdown_audio")
    await process_frame
    print("SMOKE_STAGE: audio_shutdown_complete")
    # Disable every live Area3D before removing the match from the tree. This
    # flushes its physics-server registration before object destruction.
    var live_areas := scene.find_children("*", "Area3D", true, false)
    print("SMOKE_STAGE: area_cleanup_count=", live_areas.size())
    for area in live_areas:
        print("SMOKE_STAGE: area_cleanup_node=", area.get_path(), " monitoring=", area.get("monitoring"), " monitorable=", area.get("monitorable"))
        area.set("monitoring", false)
        area.set("monitorable", false)
        area.set("collision_layer", 0)
        area.set("collision_mask", 0)
    await physics_frame
    root.remove_child(scene)
    # The test owns this isolated scene; free it synchronously so every
    # dynamically-created pickup Area3D is destroyed before the tree exits.
    scene.free()
    await physics_frame
    await process_frame
    await physics_frame
    await process_frame
    print("SMOKE_STAGE: scene_teardown_complete")

    print("PHASE2_SMOKE_PASS")
    quit(0)