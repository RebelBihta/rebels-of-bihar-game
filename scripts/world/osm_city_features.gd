extends Node3D
## Lightweight, measured OpenStreetMap vector layer for non-Bihta regional maps.
## Building footprints and road/waterway alignments come from OSM; unknown building
## heights are conservative gameplay estimates, not surveyed elevations.

@export var region_id := "patna"
var terrain: Node3D
var _center_lon_lat := Vector2.ZERO
var _feature_counts := {"roads": 0, "waterways": 0, "buildings": 0, "pois": 0}


func setup(selected_region: String, terrain_node: Node3D) -> void:
    region_id = selected_region
    terrain = terrain_node


func _ready() -> void:
    _load_region_vectors()


func _load_region_vectors() -> void:
    var path := "res://assets/maps/bihar/" + region_id + "/osm_features.json"
    if not FileAccess.file_exists(path):
        push_warning("OpenStreetMap vector data not installed for region: " + region_id)
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not parsed is Dictionary or str(parsed.get("status", "")) != "ready":
        push_warning("OpenStreetMap vector data is invalid for region: " + region_id)
        return
    var center: Array = parsed.get("center_lon_lat", [])
    if center.size() < 2:
        return
    _center_lon_lat = Vector2(float(center[0]), float(center[1]))
    add_to_group("regional_map_features")
    var roads: Array = parsed.get("roads", [])
    var waterways: Array = parsed.get("waterways", [])
    var buildings: Array = parsed.get("buildings", [])
    var pois: Array = parsed.get("pois", [])
    _feature_counts = parsed.get("counts", _feature_counts)
    _build_roads(roads)
    _build_waterways(waterways)
    _build_waterway_banks(waterways)
    _build_intersection_bridges(roads, waterways)
    _build_buildings(buildings)
    _build_landmark_models(pois)
    _build_pois(pois)
    set_meta("osm_attribution", str(parsed.get("attribution", "© OpenStreetMap contributors")))
    set_meta("osm_feature_counts", _feature_counts)


func _to_local(lon: float, lat: float) -> Vector3:
    var metres_per_degree_lon := 111320.0 * cos(deg_to_rad(_center_lon_lat.y))
    return Vector3(
        (lon - _center_lon_lat.x) * metres_per_degree_lon,
        0.0,
        -(lat - _center_lon_lat.y) * 111320.0
    )


func _ground_y(x: float, z: float) -> float:
    if is_instance_valid(terrain) and terrain.has_method("get_height_at_local_position"):
        return float(terrain.call("get_height_at_local_position", x, z))
    return 0.0


func _material(color: Color, roughness_value: float = 0.92) -> StandardMaterial3D:
    var result := StandardMaterial3D.new()
    result.albedo_color = color
    result.roughness = roughness_value
    return result


func _build_roads(roads: Array) -> void:
    var widths := {
        "motorway": 15.0, "trunk": 13.0, "primary": 11.0,
        "secondary": 8.0, "tertiary": 6.0, "residential": 4.5,
        "unclassified": 4.0, "service": 3.0
    }
    var classes := ["motorway", "trunk", "primary", "secondary", "tertiary", "residential", "unclassified", "service"]
    var colors := [
        Color(0.12, 0.13, 0.14), Color(0.14, 0.15, 0.16),
        Color(0.17, 0.17, 0.17), Color(0.20, 0.20, 0.19),
        Color(0.23, 0.22, 0.20), Color(0.25, 0.24, 0.22),
        Color(0.27, 0.26, 0.23), Color(0.29, 0.28, 0.25)
    ]
    for class_index in range(classes.size()):
        var road_class: String = classes[class_index]
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        var segment_count := 0
        for feature in roads:
            if str(feature.get("class", "residential")) != road_class:
                continue
            var coords: Array = feature.get("coords", [])
            for index in range(coords.size() - 1):
                var a_coord: Array = coords[index]
                var b_coord: Array = coords[index + 1]
                if a_coord.size() < 2 or b_coord.size() < 2:
                    continue
                var a := _to_local(float(a_coord[0]), float(a_coord[1]))
                var b := _to_local(float(b_coord[0]), float(b_coord[1]))
                var direction := b - a
                if direction.length_squared() < 0.25:
                    continue
                var side := Vector3(-direction.z, 0.0, direction.x).normalized() * float(widths[road_class]) * 0.5
                var a_left := a + side
                var a_right := a - side
                var b_left := b + side
                var b_right := b - side
                a_left.y = _ground_y(a_left.x, a_left.z) + 0.10
                a_right.y = _ground_y(a_right.x, a_right.z) + 0.10
                b_left.y = _ground_y(b_left.x, b_left.z) + 0.10
                b_right.y = _ground_y(b_right.x, b_right.z) + 0.10
                surface.add_vertex(a_left)
                surface.add_vertex(a_right)
                surface.add_vertex(b_left)
                surface.add_vertex(a_right)
                surface.add_vertex(b_right)
                surface.add_vertex(b_left)
                segment_count += 1
        if segment_count == 0:
            continue
        surface.generate_normals()
        var mesh := surface.commit()
        if mesh == null:
            continue
        var visual := MeshInstance3D.new()
        visual.name = "OSMRoads_" + road_class
        visual.mesh = mesh
        visual.material_override = _material(colors[class_index])
        visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(visual)


func _build_waterways(waterways: Array) -> void:
    var widths := {"river": 24.0, "canal": 10.0, "stream": 3.5, "drain": 1.8}
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segment_count := 0
    for feature in waterways:
        var water_class := str(feature.get("class", "stream"))
        var width := float(widths.get(water_class, 3.0))
        var coords: Array = feature.get("coords", [])
        for index in range(coords.size() - 1):
            var a_coord: Array = coords[index]
            var b_coord: Array = coords[index + 1]
            if a_coord.size() < 2 or b_coord.size() < 2:
                continue
            var a := _to_local(float(a_coord[0]), float(a_coord[1]))
            var b := _to_local(float(b_coord[0]), float(b_coord[1]))
            var direction := b - a
            if direction.length_squared() < 0.25:
                continue
            var side := Vector3(-direction.z, 0.0, direction.x).normalized() * width * 0.5
            var a_left := a + side
            var a_right := a - side
            var b_left := b + side
            var b_right := b - side
            a_left.y = _ground_y(a_left.x, a_left.z) + 0.16
            a_right.y = _ground_y(a_right.x, a_right.z) + 0.16
            b_left.y = _ground_y(b_left.x, b_left.z) + 0.16
            b_right.y = _ground_y(b_right.x, b_right.z) + 0.16
            surface.add_vertex(a_left)
            surface.add_vertex(a_right)
            surface.add_vertex(b_left)
            surface.add_vertex(a_right)
            surface.add_vertex(b_right)
            surface.add_vertex(b_left)
            segment_count += 1
    if segment_count == 0:
        return
    surface.generate_normals()
    var mesh := surface.commit()
    if mesh == null:
        return
    var visual := MeshInstance3D.new()
    visual.name = "OSMWaterways"
    visual.mesh = mesh
    var water_material := _material(Color(0.08, 0.30, 0.43, 0.92), 0.24)
    water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    water_material.metallic = 0.12
    visual.material_override = water_material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(visual)


## Adds narrow terrain-conforming sediment shoulders beside mapped waterways.
## These are visual bank treatments only; the water mesh remains independently rendered.
func _build_waterway_banks(waterways: Array) -> void:
    var widths := {"river": 24.0, "canal": 10.0, "stream": 3.5, "drain": 1.8}
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segment_count := 0
    for feature in waterways:
        var water_class := str(feature.get("class", "stream"))
        var half_width := float(widths.get(water_class, 3.0)) * 0.5
        var bank_width := clampf(half_width * 0.35, 1.0, 5.0)
        var coords: Array = feature.get("coords", [])
        for index in range(coords.size() - 1):
            var a_coord: Array = coords[index]
            var b_coord: Array = coords[index + 1]
            if a_coord.size() < 2 or b_coord.size() < 2:
                continue
            var a := _to_local(float(a_coord[0]), float(a_coord[1]))
            var b := _to_local(float(b_coord[0]), float(b_coord[1]))
            var direction := b - a
            if direction.length_squared() < 0.25:
                continue
            var side := Vector3(-direction.z, 0.0, direction.x).normalized()
            for bank_side in [-1.0, 1.0]:
                var inner_a := a + side * half_width * bank_side
                var inner_b := b + side * half_width * bank_side
                var outer_a := a + side * (half_width + bank_width) * bank_side
                var outer_b := b + side * (half_width + bank_width) * bank_side
                inner_a.y = _ground_y(inner_a.x, inner_a.z) + 0.19
                inner_b.y = _ground_y(inner_b.x, inner_b.z) + 0.19
                outer_a.y = _ground_y(outer_a.x, outer_a.z) + 0.12
                outer_b.y = _ground_y(outer_b.x, outer_b.z) + 0.12
                surface.add_vertex(inner_a)
                surface.add_vertex(outer_a)
                surface.add_vertex(inner_b)
                surface.add_vertex(outer_a)
                surface.add_vertex(outer_b)
                surface.add_vertex(inner_b)
                segment_count += 1
    if segment_count == 0:
        return
    surface.generate_normals()
    var mesh := surface.commit()
    if mesh == null:
        return
    var visual := MeshInstance3D.new()
    visual.name = "OSMWaterwayBanks"
    visual.mesh = mesh
    visual.material_override = _material(Color(0.34, 0.29, 0.20), 1.0)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    visual.set_meta("terrain_conforming_bank_segments", segment_count)
    add_child(visual)


## Adds lightweight raised bridge decks where mapped road and waterway
## centerlines intersect. OSM extracts do not always include bridge tags, so
## these are conservative visual/gameplay crossings, not surveyed structures.
func _build_intersection_bridges(roads: Array, waterways: Array) -> void:
    if roads.is_empty() or waterways.is_empty():
        return
    var road_widths := {
        "motorway": 15.0, "trunk": 13.0, "primary": 11.0,
        "secondary": 8.0, "tertiary": 6.0, "residential": 4.5,
        "unclassified": 4.0, "service": 3.0
    }
    var bridge_index := 0
    var bridge_centers: Array[Vector2] = []
    for road in roads:
        var road_coords: Array = road.get("coords", [])
        if road_coords.size() < 2:
            continue
        var road_class := str(road.get("class", "residential"))
        var deck_width := float(road_widths.get(road_class, 4.0))
        for road_segment in range(road_coords.size() - 1):
            var ra: Array = road_coords[road_segment]
            var rb: Array = road_coords[road_segment + 1]
            if ra.size() < 2 or rb.size() < 2:
                continue
            var a := _to_local(float(ra[0]), float(ra[1]))
            var b := _to_local(float(rb[0]), float(rb[1]))
            var road_line := Vector2(a.x, a.z)
            var road_end := Vector2(b.x, b.z)
            if road_line.distance_squared_to(road_end) < 1.0:
                continue
            for waterway in waterways:
                var water_coords: Array = waterway.get("coords", [])
                if water_coords.size() < 2:
                    continue
                for water_segment in range(water_coords.size() - 1):
                    var wa: Array = water_coords[water_segment]
                    var wb: Array = water_coords[water_segment + 1]
                    if wa.size() < 2 or wb.size() < 2:
                        continue
                    var water_a := _to_local(float(wa[0]), float(wa[1]))
                    var water_b := _to_local(float(wb[0]), float(wb[1]))
                    var intersection := Geometry2D.segment_intersects_segment(
                        road_line, road_end,
                        Vector2(water_a.x, water_a.z), Vector2(water_b.x, water_b.z)
                    )
                    if intersection == null:
                        continue
                    var duplicate_crossing := false
                    for existing_center in bridge_centers:
                        if existing_center.distance_squared_to(intersection) < 100.0:
                            duplicate_crossing = true
                            break
                    if duplicate_crossing:
                        continue
                    bridge_centers.append(intersection)
                    var road_direction := (b - a).normalized()
                    var bridge_length := maxf(12.0, float({"river": 28.0, "canal": 16.0, "stream": 10.0, "drain": 8.0}.get(str(waterway.get("class", "stream")), 10.0)))
                    var bridge_center := Vector3(intersection.x, 0.0, intersection.y)
                    bridge_center.y = _ground_y(bridge_center.x, bridge_center.z) + 2.2
                    var deck := MeshInstance3D.new()
                    deck.name = "OSMIntersectionBridge_%d" % bridge_index
                    var deck_mesh := BoxMesh.new()
                    # The bridge span runs across the road, perpendicular to traffic.
                    deck_mesh.size = Vector3(bridge_length, 0.65, deck_width + 2.0)
                    deck.mesh = deck_mesh
                    deck.position = bridge_center
                    deck.rotation.y = atan2(road_direction.x, road_direction.z)
                    deck.material_override = _material(Color(0.34, 0.35, 0.34), 0.82)
                    deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
                    deck.set_meta("osm_bridge_crossing", true)
                    add_child(deck)
                    var body := StaticBody3D.new()
                    body.name = "OSMBridgeCollision_%d" % bridge_index
                    body.position = deck.position
                    body.rotation = deck.rotation
                    var collision := CollisionShape3D.new()
                    var box := BoxShape3D.new()
                    box.size = deck_mesh.size
                    collision.shape = box
                    body.add_child(collision)
                    add_child(body)
                    bridge_index += 1
                    if bridge_index >= 48:
                        set_meta("osm_bridge_count", bridge_index)
                        return
    set_meta("osm_bridge_count", bridge_index)


func _build_buildings(buildings: Array) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var building_count := 0
    for building in buildings:
        var coords: Array = building.get("coords", [])
        if coords.size() < 4:
            continue
        var polygon := PackedVector2Array()
        var local_points: Array[Vector3] = []
        for coord in coords:
            if coord is Array and coord.size() >= 2:
                var point := _to_local(float(coord[0]), float(coord[1]))
                if local_points.is_empty() or local_points[local_points.size() - 1].distance_squared_to(point) > 0.04:
                    local_points.append(point)
                    polygon.append(Vector2(point.x, point.z))
        if local_points.size() >= 2 and local_points[0].distance_squared_to(local_points[local_points.size() - 1]) < 0.04:
            local_points.pop_back()
            polygon.remove_at(polygon.size() - 1)
        if polygon.size() < 3:
            continue
        var triangles := Geometry2D.triangulate_polygon(polygon)
        if triangles.is_empty():
            continue
        var height := clampf(float(building.get("height_m", 6.0)), 3.0, 60.0)
        var base_heights: Array[float] = []
        var base_average := 0.0
        for point in local_points:
            var ground := _ground_y(point.x, point.z)
            base_heights.append(ground)
            base_average += ground
        base_average /= float(local_points.size())
        var roof_y := base_average + height
        for triangle_index in range(0, triangles.size(), 3):
            var p0: Vector3 = local_points[triangles[triangle_index]]
            var p1: Vector3 = local_points[triangles[triangle_index + 1]]
            var p2: Vector3 = local_points[triangles[triangle_index + 2]]
            surface.add_vertex(Vector3(p0.x, roof_y, p0.z))
            surface.add_vertex(Vector3(p1.x, roof_y, p1.z))
            surface.add_vertex(Vector3(p2.x, roof_y, p2.z))
        for edge_index in range(local_points.size()):
            var next_index := (edge_index + 1) % local_points.size()
            var bottom_a: Vector3 = local_points[edge_index]
            var bottom_b: Vector3 = local_points[next_index]
            bottom_a.y = base_heights[edge_index]
            bottom_b.y = base_heights[next_index]
            var top_a := Vector3(bottom_a.x, roof_y, bottom_a.z)
            var top_b := Vector3(bottom_b.x, roof_y, bottom_b.z)
            surface.add_vertex(bottom_a)
            surface.add_vertex(bottom_b)
            surface.add_vertex(top_a)
            surface.add_vertex(bottom_b)
            surface.add_vertex(top_b)
            surface.add_vertex(top_a)
        building_count += 1
    if building_count == 0:
        return
    surface.generate_normals()
    var mesh := surface.commit()
    if mesh == null:
        return
    var visual := MeshInstance3D.new()
    visual.name = "OSMExtrudedBuildings"
    visual.mesh = mesh
    visual.material_override = _material(Color(0.43, 0.42, 0.39))
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    visual.set_meta("building_footprints", building_count)
    add_child(visual)
    if GameSettings.graphics_quality >= 1:
        var collision_body := StaticBody3D.new()
        collision_body.name = "OSMBuildingCollision"
        var collision := CollisionShape3D.new()
        collision.shape = mesh.create_trimesh_shape()
        collision_body.add_child(collision)
        add_child(collision_body)


func _build_pois(pois: Array) -> void:
    var placed := 0
    # Dense city extracts can contain hundreds of POIs. Keep the most useful
    # first entries and bound billboard count for stable mobile rendering.
    var max_labels := 96
    if GameSettings.graphics_quality <= 0:
        max_labels = 48
    for feature in pois:
        if placed >= max_labels:
            break
        var lon := float(feature.get("lon", _center_lon_lat.x))
        var lat := float(feature.get("lat", _center_lon_lat.y))
        var local := _to_local(lon, lat)
        var label := Label3D.new()
        label.name = "OSMPOI_" + str(placed)
        label.text = str(feature.get("name", "LANDMARK"))
        label.position = Vector3(local.x, _ground_y(local.x, local.z) + 4.0, local.z)
        label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        label.font_size = 42
        label.pixel_size = 0.025
        label.outline_size = 8
        label.modulate = Color(0.96, 0.88, 0.62)
        label.visibility_range_begin = 0.0
        label.visibility_range_end = 1400.0
        label.add_to_group("regional_map_poi")
        label.set_meta("osm_kind", str(feature.get("kind", "place")))
        add_child(label)
        placed += 1


## Builds a small set of readable, low-poly landmark silhouettes from named OSM POIs.
## These are gameplay-scale visual representations, not photogrammetric replicas.
func _build_landmark_models(pois: Array) -> void:
    var built := 0
    for feature in pois:
        if built >= 24:
            break
        var landmark_name := str(feature.get("name", "")).strip_edges()
        if landmark_name.is_empty():
            continue
        var normalized := landmark_name.to_lower()
        var kind := str(feature.get("kind", "")).to_lower()
        var archetype := ""
        if normalized.contains("mahabodhi") or normalized.contains("temple"):
            archetype = "temple"
        elif normalized.contains("great buddha") or normalized.contains("buddha statue") or normalized.contains("buddha") or normalized.contains("statue"):
            archetype = "buddha"
        elif normalized.contains("cave") or normalized.contains("guha"):
            archetype = "cave"
        elif normalized.contains("nalanda") or normalized.contains("stupa") or normalized.contains("ruin") or kind == "archaeological_site":
            archetype = "ruin"
        elif normalized.contains("gandhi") or normalized.contains("memorial") or normalized.contains("tower") or kind in ["museum", "monument"]:
            archetype = "monument"
        elif normalized.contains("rajgir") or normalized.contains("ropeway") or normalized.contains("hill") or kind == "viewpoint":
            archetype = "viewpoint"
        elif kind in ["historic", "attraction", "tourism"]:
            archetype = "monument"
        if archetype.is_empty():
            continue
        var lon := float(feature.get("lon", _center_lon_lat.x))
        var lat := float(feature.get("lat", _center_lon_lat.y))
        var local := _to_local(lon, lat)
        var root := Node3D.new()
        root.name = "RegionalLandmark_" + str(built)
        root.position = Vector3(local.x, _ground_y(local.x, local.z), local.z)
        root.set_meta("landmark_name", landmark_name)
        root.set_meta("landmark_archetype", archetype)
        var sandstone := _material(Color(0.62, 0.53, 0.39), 0.9)
        var weathered_stone := _material(Color(0.34, 0.31, 0.26), 0.96)
        var dark_opening := _material(Color(0.075, 0.065, 0.052), 1.0)
        if archetype == "temple":
            _add_landmark_part(root, BoxMesh.new(), sandstone, Vector3(0.0, 2.0, 0.0), Vector3(13.0, 4.0, 11.0))
            _add_landmark_part(root, BoxMesh.new(), sandstone, Vector3(0.0, 5.4, 0.0), Vector3(9.0, 3.0, 8.0))
            _add_landmark_part(root, CylinderMesh.new(), weathered_stone, Vector3(0.0, 9.0, 0.0), Vector3(2.8, 6.0, 2.8))
            _add_landmark_part(root, PrismMesh.new(), sandstone, Vector3(0.0, 12.4, 0.0), Vector3(4.5, 2.0, 4.5))
        elif archetype == "buddha":
            _add_landmark_part(root, CylinderMesh.new(), weathered_stone, Vector3(0.0, 0.7, 0.0), Vector3(8.0, 1.4, 8.0))
            _add_landmark_part(root, CapsuleMesh.new(), sandstone, Vector3(0.0, 5.0, 0.0), Vector3(3.8, 4.2, 2.8))
            _add_landmark_part(root, SphereMesh.new(), sandstone, Vector3(0.0, 8.2, 0.0), Vector3(1.8, 1.8, 1.8))
            _add_landmark_part(root, SphereMesh.new(), weathered_stone, Vector3(0.0, 9.8, 0.0), Vector3(0.55, 0.75, 0.55))
        elif archetype == "cave":
            _add_landmark_part(root, SphereMesh.new(), weathered_stone, Vector3(-4.0, 3.0, 0.0), Vector3(5.0, 5.0, 5.0))
            _add_landmark_part(root, SphereMesh.new(), sandstone, Vector3(4.0, 3.0, 0.0), Vector3(5.0, 5.0, 5.0))
            _add_landmark_part(root, BoxMesh.new(), dark_opening, Vector3(0.0, 1.8, -0.3), Vector3(4.2, 3.6, 0.45))
            _add_landmark_part(root, BoxMesh.new(), weathered_stone, Vector3(0.0, 5.2, 0.0), Vector3(5.0, 1.1, 4.0))
        elif archetype == "ruin":
            _add_landmark_part(root, BoxMesh.new(), weathered_stone, Vector3(-3.0, 1.5, 0.0), Vector3(1.2, 3.0, 12.0))
            _add_landmark_part(root, BoxMesh.new(), sandstone, Vector3(3.0, 1.2, -2.0), Vector3(1.0, 2.4, 8.0))
            _add_landmark_part(root, BoxMesh.new(), weathered_stone, Vector3(0.0, 1.0, 5.0), Vector3(7.0, 2.0, 1.0))
            _add_landmark_part(root, BoxMesh.new(), sandstone, Vector3(0.0, 0.7, -5.0), Vector3(7.0, 1.4, 1.0))
            _add_landmark_part(root, CylinderMesh.new(), weathered_stone, Vector3(0.0, 3.0, 0.0), Vector3(1.0, 6.0, 1.0))
        elif archetype == "viewpoint":
            _add_landmark_part(root, CylinderMesh.new(), weathered_stone, Vector3(0.0, 5.0, 0.0), Vector3(1.0, 10.0, 1.0))
            _add_landmark_part(root, BoxMesh.new(), sandstone, Vector3(0.0, 10.2, 0.0), Vector3(5.0, 0.6, 5.0))
            _add_landmark_part(root, CylinderMesh.new(), sandstone, Vector3(-4.0, 5.0, 0.0), Vector3(0.35, 10.0, 0.35))
            _add_landmark_part(root, CylinderMesh.new(), sandstone, Vector3(4.0, 5.0, 0.0), Vector3(0.35, 10.0, 0.35))
        else:
            _add_landmark_part(root, BoxMesh.new(), weathered_stone, Vector3(0.0, 1.0, 0.0), Vector3(8.0, 2.0, 8.0))
            _add_landmark_part(root, CylinderMesh.new(), sandstone, Vector3(0.0, 7.0, 0.0), Vector3(2.2, 12.0, 2.2))
            _add_landmark_part(root, SphereMesh.new(), sandstone, Vector3(0.0, 14.0, 0.0), Vector3(3.0, 3.0, 3.0))
        add_child(root)
        built += 1
    set_meta("regional_landmark_model_count", built)


func _add_landmark_part(parent: Node3D, source_mesh: Mesh, material: Material, local_position: Vector3, part_scale: Vector3) -> void:
    var part := MeshInstance3D.new()
    part.mesh = source_mesh
    part.material_override = material
    part.position = local_position
    part.scale = part_scale
    part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    part.visibility_range_end = 2200.0
    parent.add_child(part)


func get_feature_counts() -> Dictionary:
    return _feature_counts
