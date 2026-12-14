extends Node3D
## Builds a lightweight 3D terrain mesh from a georeferenced/resampled grayscale
## heightmap PNG and an optional satellite/land-cover albedo texture.
## Import data offline and place files under res://assets/maps/bihar/.
## Heightmap: black=lowest, white=highest. Keep matching geographic bounds for both images.

@export_file("*.png") var heightmap_path := "res://assets/maps/bihar/bihta_dem.png"
@export_file("*.png", "*.jpg", "*.jpeg", "*.webp") var satellite_texture_path := "res://assets/maps/bihar/bihta_satellite.png"
@export_file("*.json") var metadata_path := "res://assets/maps/bihar/bihta_dem_metadata.json"
@export_range(256.0, 12000.0, 64.0) var world_size_m := 4096.0
@export_range(10.0, 1200.0, 5.0) var vertical_scale_m := 260.0
@export_range(33, 513, 2) var grid_resolution := 257
@export_range(1, 8, 1) var chunks_per_axis := 4
@export var generate_collision := true
@export var fallback_ground_color := Color(0.34, 0.40, 0.25)

var _height_image: Image
var _terrain_ready := false


func _ready() -> void:
    var settings := get_node_or_null("/root/GameSettings")
    if settings != null:
        var region := str(settings.get("selected_map_region")).to_lower()
        if region != "" and region != "bihta":
            var region_root := "res://assets/maps/bihar/" + region
            var selected_heightmap := region_root + "_dem.png"
            var selected_satellite := region_root + "_satellite.png"
            var selected_metadata := region_root + "_dem_metadata.json"
            if ResourceLoader.exists(selected_heightmap):
                heightmap_path = selected_heightmap
                satellite_texture_path = selected_satellite
                metadata_path = selected_metadata
            else:
                push_warning("Selected Bihar region is not installed yet: " + region + "; using Bihta fallback.")
    if FileAccess.file_exists(metadata_path):
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
        if parsed is Dictionary:
            world_size_m = float(parsed.get("world_size_m", world_size_m))
            var dem_info = parsed.get("dem", {})
            if dem_info is Dictionary:
                vertical_scale_m = float(dem_info.get("vertical_scale_m", vertical_scale_m))
    if not ResourceLoader.exists(heightmap_path):
        push_warning("Bihar terrain DEM not installed: " + heightmap_path)
        return
    build_terrain()


func build_terrain() -> void:
    # Load the imported Texture2D through ResourceLoader so the heightmap is
    # available from exported PCK/Android builds as well as the editor filesystem.
    var height_texture := load(heightmap_path) as Texture2D
    if height_texture == null:
        push_error("Could not load terrain heightmap resource: " + heightmap_path)
        return
    var height_image := height_texture.get_image()
    if height_image == null or height_image.is_empty():
        push_error("Could not read pixels from terrain heightmap resource: " + heightmap_path)
        return
    _height_image = height_image

    var albedo: Texture2D
    if ResourceLoader.exists(satellite_texture_path):
        albedo = load(satellite_texture_path) as Texture2D
    var material := _make_material(albedo)
    var half := world_size_m * 0.5
    var interval_count := grid_resolution - 1
    var chunk_count := mini(chunks_per_axis, interval_count)

    # High-detail chunks cover the playable near field; a half-resolution mesh
    # takes over beyond the visibility threshold. Collision stays full detail.
    for chunk_z in range(chunk_count):
        var z_start := int(floor(float(chunk_z * interval_count) / float(chunk_count)))
        var z_end := int(floor(float((chunk_z + 1) * interval_count) / float(chunk_count)))
        for chunk_x in range(chunk_count):
            var x_start := int(floor(float(chunk_x * interval_count) / float(chunk_count)))
            var x_end := int(floor(float((chunk_x + 1) * interval_count) / float(chunk_count)))
            _build_terrain_chunk(chunk_x, chunk_z, x_start, x_end, z_start, z_end, half, material)

    _terrain_ready = true


func _build_terrain_chunk(chunk_x: int, chunk_z: int, x_start: int, x_end: int, z_start: int, z_end: int, half: float, material: Material) -> void:
    var center_x := (float(x_start + x_end) / float(grid_resolution - 1)) * world_size_m - half
    var center_z := (float(z_start + z_end) / float(grid_resolution - 1)) * world_size_m - half
    var high_mesh := _create_chunk_mesh(x_start, x_end, z_start, z_end, half, center_x, center_z, 1)
    if high_mesh == null:
        push_error("Failed to build Bihar terrain chunk %d,%d" % [chunk_x, chunk_z])
        return
    high_mesh.surface_set_material(0, material)

    var visual := MeshInstance3D.new()
    visual.name = "BiharTerrainChunk_%d_%d" % [chunk_x, chunk_z]
    visual.mesh = high_mesh
    visual.position = Vector3(center_x, 0.0, center_z)
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    visual.visibility_range_end = 1800.0
    add_child(visual)

    var low_mesh := _create_chunk_mesh(x_start, x_end, z_start, z_end, half, center_x, center_z, 2)
    if low_mesh != null:
        low_mesh.surface_set_material(0, material)
        var low_visual := MeshInstance3D.new()
        low_visual.name = "BiharTerrainChunkLOD_%d_%d" % [chunk_x, chunk_z]
        low_visual.mesh = low_mesh
        low_visual.position = Vector3(center_x, 0.0, center_z)
        low_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        low_visual.visibility_range_begin = 1800.0
        low_visual.visibility_range_end = 5000.0
        add_child(low_visual)

    if generate_collision:
        # Gameplay collision must match the visible high-detail DEM exactly.
        # The half-resolution LOD mesh can leave broad gaps on steep or irregular
        # terrain, so it is visual-only; use the full-resolution mesh for physics.
        var body := StaticBody3D.new()
        body.name = "BiharTerrainChunkCollision_%d_%d" % [chunk_x, chunk_z]
        body.position = Vector3(center_x, 0.0, center_z)
        body.collision_layer = 1
        body.collision_mask = 2
        body.set_meta("collision_sample_step", 1)
        var collision := CollisionShape3D.new()
        collision.name = "CollisionShape3D"
        var terrain_shape := high_mesh.create_trimesh_shape()
        # Some imported/driver combinations return null from create_trimesh_shape()
        # even when the ArrayMesh contains indexed triangles. Build the concave
        # static-body shape directly from the mesh faces as a deterministic fallback.
        if terrain_shape == null:
            var terrain_faces := high_mesh.get_faces()
            if terrain_faces.size() >= 3 and terrain_faces.size() % 3 == 0:
                var concave_shape := ConcavePolygonShape3D.new()
                concave_shape.set_faces(terrain_faces)
                if concave_shape.get_faces().size() >= 3:
                    terrain_shape = concave_shape
        # DEM triangle winding and imported raster orientation can differ. Static
        # concave terrain must answer raycasts from either side while spawn settles.
        if terrain_shape is ConcavePolygonShape3D:
            terrain_shape.backface_collision = true
        collision.shape = terrain_shape
        if terrain_shape == null:
            push_error("Failed to create Bihar terrain collision shape for chunk %d,%d" % [chunk_x, chunk_z])
        body.add_child(collision)
        add_child(body)

    visual.set_meta("terrain_chunk_x", chunk_x)
    visual.set_meta("terrain_chunk_z", chunk_z)
    visual.set_meta("terrain_grid_start", Vector2i(x_start, z_start))
    visual.set_meta("terrain_grid_end", Vector2i(x_end, z_end))


func _create_chunk_mesh(x_start: int, x_end: int, z_start: int, z_end: int, half: float, center_x: float, center_z: float, sample_step: int) -> ArrayMesh:
    var x_indices: Array[int] = []
    var z_indices: Array[int] = []
    for grid_x in range(x_start, x_end + 1, sample_step):
        x_indices.append(grid_x)
    if x_indices.is_empty() or x_indices[x_indices.size() - 1] != x_end:
        x_indices.append(x_end)
    for grid_z in range(z_start, z_end + 1, sample_step):
        z_indices.append(grid_z)
    if z_indices.is_empty() or z_indices[z_indices.size() - 1] != z_end:
        z_indices.append(z_end)

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var columns := x_indices.size()
    for grid_z in z_indices:
        var v := float(grid_z) / float(grid_resolution - 1)
        var image_y := int(round(v * float(_height_image.get_height() - 1)))
        for grid_x in x_indices:
            var u := float(grid_x) / float(grid_resolution - 1)
            var image_x := int(round(u * float(_height_image.get_width() - 1)))
            var elevation := _height_image.get_pixel(image_x, image_y).r * vertical_scale_m
            # Derive normals from the shared height raster, not only this chunk's
            # triangles. Adjacent chunks therefore calculate identical edge
            # normals and avoid visible lighting seams at chunk boundaries.
            var left_x := maxi(grid_x - 1, 0)
            var right_x := mini(grid_x + 1, grid_resolution - 1)
            var up_z := maxi(grid_z - 1, 0)
            var down_z := mini(grid_z + 1, grid_resolution - 1)
            var left_height := _height_at_grid(left_x, grid_z)
            var right_height := _height_at_grid(right_x, grid_z)
            var up_height := _height_at_grid(grid_x, up_z)
            var down_height := _height_at_grid(grid_x, down_z)
            var grid_spacing := world_size_m / float(grid_resolution - 1)
            var dx_world := grid_spacing * float(right_x - left_x)
            var dz_world := grid_spacing * float(down_z - up_z)
            var terrain_normal := Vector3(
                -(right_height - left_height) / maxf(dx_world, 0.001),
                1.0,
                -(down_height - up_height) / maxf(dz_world, 0.001)
            ).normalized()
            surface.set_normal(terrain_normal)
            surface.set_uv(Vector2(u, v))
            surface.add_vertex(Vector3(u * world_size_m - half - center_x, elevation, v * world_size_m - half - center_z))

    for row in range(z_indices.size() - 1):
        for column in range(columns - 1):
            var a := row * columns + column
            var b := a + 1
            var d := a + columns
            var e := d + 1
            surface.add_index(a)
            surface.add_index(d)
            surface.add_index(b)
            surface.add_index(b)
            surface.add_index(d)
            surface.add_index(e)

    return surface.commit()


func _height_at_grid(grid_x: int, grid_z: int) -> float:
    if _height_image == null or _height_image.is_empty():
        return 0.0
    var u := float(clampi(grid_x, 0, grid_resolution - 1)) / float(grid_resolution - 1)
    var v := float(clampi(grid_z, 0, grid_resolution - 1)) / float(grid_resolution - 1)
    var image_x := int(round(u * float(_height_image.get_width() - 1)))
    var image_y := int(round(v * float(_height_image.get_height() - 1)))
    return _height_image.get_pixel(image_x, image_y).r * vertical_scale_m


## Returns the sampled terrain surface height for a point in this node's local X/Z space.
## Call after the node has entered the scene tree and built its heightmap mesh.
func get_height_at_local_position(local_x: float, local_z: float) -> float:
    if not _terrain_ready or _height_image == null:
        return 0.0
    var half := world_size_m * 0.5
    var u := clampf((local_x + half) / world_size_m, 0.0, 1.0)
    var v := clampf((local_z + half) / world_size_m, 0.0, 1.0)
    var px := u * float(_height_image.get_width() - 1)
    var py := v * float(_height_image.get_height() - 1)
    var x0 := int(floor(px))
    var y0 := int(floor(py))
    var x1 := mini(x0 + 1, _height_image.get_width() - 1)
    var y1 := mini(y0 + 1, _height_image.get_height() - 1)
    var fx := px - float(x0)
    var fy := py - float(y0)
    var top := lerpf(_height_image.get_pixel(x0, y0).r, _height_image.get_pixel(x1, y0).r, fx)
    var bottom := lerpf(_height_image.get_pixel(x0, y1).r, _height_image.get_pixel(x1, y1).r, fx)
    return lerpf(top, bottom, fy) * vertical_scale_m


func _make_material(albedo: Texture2D) -> Material:
    # Satellite imagery remains authoritative where it exists. DEM-only views
    # use a procedural biome shader so lowlands, grassland and steep rocky
    # slopes read as distinct terrain instead of one flat fallback tint.
    if albedo == null:
        var terrain_shader := load("res://shaders/bihta_ground.gdshader") as Shader
        if terrain_shader != null:
            var shader_material := ShaderMaterial.new()
            shader_material.shader = terrain_shader
            shader_material.set_shader_parameter("fallback_tint", fallback_ground_color)
            return shader_material
    var material := StandardMaterial3D.new()
    material.roughness = 1.0
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    if albedo != null:
        material.albedo_texture = albedo
    else:
        material.albedo_color = fallback_ground_color
    return material
