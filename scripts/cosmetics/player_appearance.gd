extends Node
## Lightweight offline cosmetic outfit system. Presets are saved locally and never affect ranked stats.

signal outfit_changed(outfit_name: String)

const SAVE_PATH := "user://rebel_outfit.cfg"
const OUTFITS: Array[Dictionary] = [
    {"id":"field_ops","name":"FIELD OPS","tint":Color(0.28,0.34,0.24,0.22),"accent":Color(0.18,0.28,0.16)},
    {"id":"desert_raider","name":"DESERT RAIDER","tint":Color(0.62,0.43,0.22,0.24),"accent":Color(0.48,0.32,0.16)},
    {"id":"urban_shadow","name":"URBAN SHADOW","tint":Color(0.16,0.19,0.23,0.25),"accent":Color(0.10,0.12,0.16)},
    {"id":"rebel_redline","name":"REBEL REDLINE","tint":Color(0.36,0.12,0.14,0.22),"accent":Color(0.62,0.06,0.09)},
    {"id":"jungle_ghost","name":"JUNGLE GHOST","tint":Color(0.16,0.28,0.18,0.25),"accent":Color(0.10,0.22,0.12)}
]

var character_root: Node3D
var outfit_index: int = 0
var outfit_overlay: StandardMaterial3D


func setup(root: Node3D) -> void:
    character_root = root
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        outfit_index = clampi(int(config.get_value("appearance", "outfit_index", 0)), 0, OUTFITS.size() - 1)
    _apply_outfit()


func cycle_outfit() -> String:
    outfit_index = (outfit_index + 1) % OUTFITS.size()
    _apply_outfit()
    var config := ConfigFile.new()
    config.set_value("appearance", "outfit_index", outfit_index)
    config.save(SAVE_PATH)
    var name := get_outfit_name()
    outfit_changed.emit(name)
    return name


func get_outfit_name() -> String:
    return str(OUTFITS[outfit_index]["name"])


func _apply_outfit() -> void:
    if character_root == null:
        return
    var preset: Dictionary = OUTFITS[outfit_index]
    outfit_overlay = StandardMaterial3D.new()
    outfit_overlay.albedo_color = preset["tint"]
    outfit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    outfit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    outfit_overlay.roughness = 0.82
    outfit_overlay.metallic = 0.08
    _apply_overlay_recursive(character_root)
    outfit_changed.emit(get_outfit_name())


func _apply_overlay_recursive(node: Node) -> void:
    if node is GeometryInstance3D:
        (node as GeometryInstance3D).material_overlay = outfit_overlay
    for child in node.get_children():
        _apply_overlay_recursive(child)
