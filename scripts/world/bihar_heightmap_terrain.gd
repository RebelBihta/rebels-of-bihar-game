extends Node3D
## Builds a lightweight 3D terrain mesh from a georeferenced/resampled grayscale
## heightmap PNG and an optional satellite/land-cover albedo texture.
## Import data offline and place files under res://assets/maps/bihar/.
## Heightmap: black=lowest, white=highest. Keep matching geographic bounds for both images.

@export var region_id := "bihta"
@export_file("*.png") var heightmap_path := "res://assets/maps/bihar/bihta_dem.png"
@export_file("*.png", "*.jpg", "*.jpeg", "*.webp") var satellite_texture_path := "res://assets/maps/bihar/bihta_satellite.png"
@export_range(256.0, 12000.0, 64.0) var world_size_m := 4096.0
@export_range(10.0, 1200.0, 5.0) var vertical_scale_m := 260.0
@export_range(33, 513, 2) var grid_resolution := 257
@export_range(1, 8, 1) var chunks_per_axis := 4
@export var generate_collision := true
@export var fallback_ground_color := Color(0.34, 0.40, 0.25)

var _height_image: Image
var _terrain_ready := false
var _vegetation_instance_count := 0
var _vegetation_multimeshes: Array[MultiMeshInstance3D] = []


func _ready() -> void:
    _configure_region_assets()
    if not ResourceLoader.exists(heightmap_path):
        push_warning("Bihar terrain DEM not installed: " + heightmap_path)
        return
    build_terrain()



func _configure_region_assets() -> void:
    var registry_path := "res://assets/maps/bihar/regions.json"
    if not FileAccess.file_exists(registry_path):
        push_error("Bihar region registry is missing: " + registry_path)
        return
    var registry = JSON.parse_string(FileAccess.get_file_as_string(registry_path))
    if not registry is Dictionary:
        push_error("Bihar region registry is invalid JSON.")
        return
    var selected: Dictionary = {}
    for entry in registry.get("regions", []):
        if entry is Dictionary and str(entry.get("id", "")) == region_id:
            selected = entry
            break
    if selected.is_empty():
        push_warning("Unknown Bihar region '%s'; using Bihta." % region_id)
        region_id = "bihta"
        for entry in registry.get("regions", []):
            if entry is Dictionary and str(entry.get("id", "")) == region_id:
                selected = entry
                break
    if selected.is_empty():
        return
    var root := "res://assets/maps/bihar/"
    heightmap_path = root + str(selected.get("dem", "bihta_dem.png"))
    satellite_texture_path = root + str(selected.get("satellite", "bihta_satellite.png"))
    var metadata_path := root + str(selected.get("metadata", "bihta_dem_metadata.json"))
    if FileAccess.file_exists(metadata_path):
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
        if parsed is Dictionary:
            world_size_m = float(parsed.get("world_size_m", selected.get("world_size_m", world_size_m)))
            var dem_info = parsed.get("dem", {})
            if dem_info is Dictionary:
                vertical_scale_m = float(dem_info.get("vertical_scale_m", vertical_scale_m))
    else:
        push_error("Bihar region metadata is missing: " + metadata_path)


func get_region_metadata() -> Dictionary:
    var registry_path := "res://assets/maps/bihar/regions.json"
    if not FileAccess.file_exists(registry_path):
        return {}
    var registry = JSON.parse_string(FileAccess.get_file_as_string(registry_path))
    if not registry is Dictionary:
        return {}
    for entry in registry.get("regions", []):
        if entry is Dictionary and str(entry.get("id", "")) == region_id:
            return entry
    return {}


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
    if albedo != null:
        _build_satellite_vegetation(albedo)


## Scatters low-poly tree instances only over green satellite pixels. Two MultiMesh
## batches keep the 6 km landscape affordable on Android; distant trees are visual
## dressing only and deliberately have no physics bodies.
func _build_satellite_vegetation(satellite: Texture2D) -> void:
    var image := satellite.get_image()
    if image == null or image.is_empty():
        return
    var quality := 1
    var settings := get_node_or_null("/root/GameSettings")
    if settings != null:
        quality = clampi(int(settings.get("graphics_quality")), 0, 2)
    var target_count: int = [1100, 1900, 2700][quality]
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.10
    trunk_mesh.bottom_radius = 0.17
    trunk_mesh.height = 2.2
    trunk_mesh.radial_segments = 6
    trunk_mesh.rings = 1
    trunk_mesh.material = _vegetation_material(Color(0.25, 0.16, 0.09))
    var crown_mesh := SphereMesh.new()
    crown_mesh.radius = 1.0
    crown_mesh.height = 2.1
    crown_mesh.radial_segments = 7
    crown_mesh.rings = 4
    crown_mesh.material = _vegetation_material(Color(0.16, 0.30, 0.12))
    var trunk_batch := _make_multimesh_batch("SatelliteTreeTrunks", trunk_mesh, target_count)
    var crown_batch := _make_multimesh_batch("SatelliteTreeCanopies", crown_mesh, target_count)
    var rng := RandomNumberGenerator.new()
    rng.seed = 801106
    var accepted := 0
    var attempts := 0
    while accepted < target_count and attempts < target_count * 24:
        attempts += 1
        var u := rng.randf()
        var v := rng.randf()
        var pixel := image.get_pixel(int(u * float(image.get_width() - 1)), int(v * float(image.get_height() - 1)))
        var green_score := pixel.g - (pixel.r + pixel.b) * 0.5
        if green_score < 0.025 or pixel.g < 0.16:
            continue
        var x := (u - 0.5) * world_size_m
        var z := (v - 0.5) * world_size_m
        if Vector2(x, z).length() < 145.0:
            continue
        var scale_factor := rng.randf_range(0.72, 1.35)
        var yaw := rng.randf_range(-PI, PI)
        var base := Vector3(x, get_height_at_local_position(x, z), z)
        var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_factor)
        trunk_batch.multimesh.set_instance_transform(accepted, Transform3D(basis, base + Vector3(0.0, 1.1 * scale_factor, 0.0)))
        crown_batch.multimesh.set_instance_transform(accepted, Transform3D(basis, base + Vector3(0.0, 3.0 * scale_factor, 0.0)))
        crown_batch.multimesh.set_instance_color(accepted, Color(0.84 + rng.randf() * 0.16, 0.88 + rng.randf() * 0.12, 0.78 + rng.randf() * 0.18, 1.0))
        accepted += 1
    trunk_batch.multimesh.visible_instance_count = accepted
    crown_batch.multimesh.visible_instance_count = accepted
    _vegetation_instance_count = accepted
    trunk_batch.visibility_range_end = 2400.0
    crown_batch.visibility_range_end = 2400.0
    _vegetation_multimeshes.append(trunk_batch)
    _vegetation_multimeshes.append(crown_batch)
    add_child(trunk_batch)
    add_child(crown_batch)


func _make_multimesh_batch(batch_name: String, mesh: Mesh, capacity: int) -> MultiMeshInstance3D:
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.use_colors = true
    multi.mesh = mesh
    multi.instance_count = capacity
    multi.visible_instance_count = 0
    var instance := MultiMeshInstance3D.new()
    instance.name = batch_name
    instance.multimesh = multi
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return instance


func _vegetation_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 1.0
    material.vertex_color_use_as_albedo = true
    return material


func get_satellite_vegetation_count() -> int:
    return _vegetation_instance_count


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
        # Use the half-resolution LOD mesh for distant terrain collision too.
        # This reduces triangle count substantially while retaining the full-detail
        # visual surface; gameplay structures keep their own precise collisions.
        var collision_mesh: ArrayMesh = low_mesh if low_mesh != null else high_mesh
        var body := StaticBody3D.new()
        body.name = "BiharTerrainChunkCollision_%d_%d" % [chunk_x, chunk_z]
        body.position = Vector3(center_x, 0.0, center_z)
        body.set_meta("collision_sample_step", 2 if low_mesh != null else 1)
        var collision := CollisionShape3D.new()
        collision.shape = collision_mesh.create_trimesh_shape()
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
            # Sample neighbouring DEM pixels for continuous vertex normals.
            # This avoids visible lighting seams where independently built chunks meet.
            var left_x := maxi(0, image_x - 1)
            var right_x := mini(_height_image.get_width() - 1, image_x + 1)
            var up_y := maxi(0, image_y - 1)
            var down_y := mini(_height_image.get_height() - 1, image_y + 1)
            var left_h := _height_image.get_pixel(left_x, image_y).r * vertical_scale_m
            var right_h := _height_image.get_pixel(right_x, image_y).r * vertical_scale_m
            var up_h := _height_image.get_pixel(image_x, up_y).r * vertical_scale_m
            var down_h := _height_image.get_pixel(image_x, down_y).r * vertical_scale_m
            var dx_m := maxf(0.01, float(right_x - left_x) * world_size_m / float(_height_image.get_width() - 1))
            var dz_m := maxf(0.01, float(down_y - up_y) * world_size_m / float(_height_image.get_height() - 1))
            var terrain_normal := Vector3(-(right_h - left_h) / dx_m, 1.0, -(down_h - up_h) / dz_m).normalized()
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
    if albedo != null:
        var terrain_shader := load("res://shaders/bihar_satellite_terrain.gdshader") as Shader
        if terrain_shader != null:
            var shader_material := ShaderMaterial.new()
            shader_material.shader = terrain_shader
            shader_material.set_shader_parameter("satellite_albedo", albedo)
            return shader_material
        var textured := StandardMaterial3D.new()
        textured.roughness = 0.96
        textured.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        textured.albedo_texture = albedo
        return textured
    var fallback := StandardMaterial3D.new()
    fallback.roughness = 1.0
    fallback.albedo_color = fallback_ground_color
    return fallback
