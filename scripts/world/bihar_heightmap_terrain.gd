extends Node3D
## Builds a lightweight 3D terrain mesh from a georeferenced/resampled grayscale
## heightmap PNG and an optional satellite/land-cover albedo texture.
## Import data offline and place files under res://assets/maps/bihar/.
## Heightmap: black=lowest, white=highest. Keep matching geographic bounds for both images.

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


func _ready() -> void:
    if not ResourceLoader.exists(heightmap_path):
        push_warning("Bihar terrain DEM not installed: " + heightmap_path)
        return
    build_terrain()


func build_terrain() -> void:
    var height_image := Image.load_from_file(heightmap_path)
    if height_image == null or height_image.is_empty():
        push_error("Could not read terrain heightmap: " + heightmap_path)
        return
    _height_image = height_image

    var albedo: Texture2D
    if ResourceLoader.exists(satellite_texture_path):
        albedo = load(satellite_texture_path) as Texture2D
    var material := _make_material(albedo)
    var half := world_size_m * 0.5
    var interval_count := grid_resolution - 1
    var chunk_count := mini(chunks_per_axis, interval_count)

    # Adjacent chunks share identical global edge samples, preventing cracks.
    for chunk_z in range(chunk_count):
        var z_start := int(floor(float(chunk_z * interval_count) / float(chunk_count)))
        var z_end := int(floor(float((chunk_z + 1) * interval_count) / float(chunk_count)))
        for chunk_x in range(chunk_count):
            var x_start := int(floor(float(chunk_x * interval_count) / float(chunk_count)))
            var x_end := int(floor(float((chunk_x + 1) * interval_count) / float(chunk_count)))
            _build_terrain_chunk(chunk_x, chunk_z, x_start, x_end, z_start, z_end, half, material)


func _build_terrain_chunk(chunk_x: int, chunk_z: int, x_start: int, x_end: int, z_start: int, z_end: int, half: float, material: Material) -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var chunk_width := x_end - x_start
    var chunk_depth := z_end - z_start
    var vertex_columns := chunk_width + 1

    for grid_z in range(z_start, z_end + 1):
        var v := float(grid_z) / float(grid_resolution - 1)
        var image_y := int(round(v * float(_height_image.get_height() - 1)))
        for grid_x in range(x_start, x_end + 1):
            var u := float(grid_x) / float(grid_resolution - 1)
            var image_x := int(round(u * float(_height_image.get_width() - 1)))
            var elevation := _height_image.get_pixel(image_x, image_y).r * vertical_scale_m
            surface.set_uv(Vector2(u, v))
            surface.add_vertex(Vector3(u * world_size_m - half, elevation, v * world_size_m - half))

    for local_z in range(chunk_depth):
        for local_x in range(chunk_width):
            var a := local_z * vertex_columns + local_x
            var b := a + 1
            var c := a + vertex_columns
            var d := c + 1
            surface.add_index(a)
            surface.add_index(c)
            surface.add_index(b)
            surface.add_index(b)
            surface.add_index(c)
            surface.add_index(d)

    surface.generate_normals()
    var chunk_mesh := surface.commit()
    if chunk_mesh == null:
        push_error("Failed to build Bihar terrain chunk %d,%d" % [chunk_x, chunk_z])
        return
    chunk_mesh.surface_set_material(0, material)

    var visual := MeshInstance3D.new()
    visual.name = "BiharTerrainChunk_%d_%d" % [chunk_x, chunk_z]
    visual.mesh = chunk_mesh
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(visual)

    if generate_collision:
        var body := StaticBody3D.new()
        body.name = "BiharTerrainChunkCollision_%d_%d" % [chunk_x, chunk_z]
        var collision := CollisionShape3D.new()
        collision.shape = chunk_mesh.create_trimesh_shape()
        body.add_child(collision)
        add_child(body)

    # Independent nodes are the basis for later chunk streaming and LOD.
    visual.set_meta("terrain_chunk_x", chunk_x)
    visual.set_meta("terrain_chunk_z", chunk_z)
    visual.set_meta("terrain_grid_start", Vector2i(x_start, z_start))
    visual.set_meta("terrain_grid_end", Vector2i(x_end, z_end))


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


func _make_material(albedo: Texture2D) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.roughness = 1.0
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    if albedo != null:
        material.albedo_texture = albedo
    else:
        material.albedo_color = fallback_ground_color
    return material
