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

    var vertices := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()
    var half := world_size_m * 0.5
    var count := grid_resolution

    for z in range(count):
        var v := float(z) / float(count - 1)
        var image_y := int(round(v * float(height_image.get_height() - 1)))
        for x in range(count):
            var u := float(x) / float(count - 1)
            var image_x := int(round(u * float(height_image.get_width() - 1)))
            var sample := height_image.get_pixel(image_x, image_y).r
            var elevation := sample * vertical_scale_m
            vertices.append(Vector3(u * world_size_m - half, elevation, v * world_size_m - half))
            uvs.append(Vector2(u, v))

    for z in range(count - 1):
        for x in range(count - 1):
            var a := z * count + x
            var b := a + 1
            var c := a + count
            var d := c + 1
            indices.append_array(PackedInt32Array([a, c, b, b, c, d]))

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(vertices.size()):
        surface.set_uv(uvs[i])
        surface.add_vertex(vertices[i])
    for index in indices:
        surface.add_index(index)
    surface.generate_normals()
    var terrain_mesh := surface.commit()
    terrain_mesh.surface_set_material(0, _make_material(albedo))

    var terrain_visual := MeshInstance3D.new()
    terrain_visual.name = "BiharTerrainSurface"
    terrain_visual.mesh = terrain_mesh
    terrain_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(terrain_visual)

    _terrain_ready = true

    if generate_collision:
        var body := StaticBody3D.new()
        body.name = "BiharTerrainCollision"
        var collision := CollisionShape3D.new()
        collision.shape = terrain_mesh.create_trimesh_shape()
        body.add_child(collision)
        add_child(body)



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
