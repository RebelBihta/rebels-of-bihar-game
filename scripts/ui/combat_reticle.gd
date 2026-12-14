extends Control
## Lightweight mobile-friendly reticle: expands with movement/spread and flashes on confirmed hits.

var weapon_system
var hit_flash_time: float = 0.0
var shot_flash_time: float = 0.0
var idle_color := Color(1.0, 0.25, 0.32, 0.92)
var hit_color := Color(1.0, 0.9, 0.72, 1.0)


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    queue_redraw()


func setup(weapons) -> void:
    weapon_system = weapons
    if weapons != null and weapons.has_signal("hit_confirmed"):
        weapons.hit_confirmed.connect(_on_hit_confirmed)
    if weapons != null and weapons.has_signal("shot_fired"):
        weapons.shot_fired.connect(_on_shot_fired)


func _process(delta: float) -> void:
    hit_flash_time = maxf(0.0, hit_flash_time - delta)
    shot_flash_time = maxf(0.0, shot_flash_time - delta)
    queue_redraw()


func _on_shot_fired() -> void:
    shot_flash_time = 0.12
    queue_redraw()


func _on_hit_confirmed(_target_name: String) -> void:
    hit_flash_time = 0.18
    queue_redraw()


func _draw() -> void:
    var center := size * 0.5
    var gap := 9.0
    if weapon_system != null and is_instance_valid(weapon_system):
        gap = weapon_system.get_reticle_gap()
    var color := hit_color if hit_flash_time > 0.0 else idle_color
    var thickness := 2.2 if hit_flash_time > 0.0 else 1.7
    var length := 7.0 if hit_flash_time > 0.0 else 6.0
    if weapon_system != null and is_instance_valid(weapon_system) and weapon_system.has_method("has_scope_overlay") and weapon_system.has_scope_overlay():
        _draw_optic_overlay(center, color)
        return
    for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        draw_line(center + direction * gap, center + direction * (gap + length), color, thickness, true)
    draw_circle(center, 1.6, color)
    if shot_flash_time > 0.0:
        var pulse := 15.0 + (0.12 - shot_flash_time) * 70.0
        draw_arc(center, pulse, 0.0, TAU, 36, Color(1.0, 0.62, 0.22, shot_flash_time / 0.12), 2.0, true)
    if hit_flash_time > 0.0:
        var marker := 8.0
        draw_line(center + Vector2(-marker, -marker), center + Vector2(-3.0, -3.0), hit_color, 2.0, true)
        draw_line(center + Vector2(marker, -marker), center + Vector2(3.0, -3.0), hit_color, 2.0, true)
        draw_line(center + Vector2(-marker, marker), center + Vector2(-3.0, 3.0), hit_color, 2.0, true)
        draw_line(center + Vector2(marker, marker), center + Vector2(3.0, 3.0), hit_color, 2.0, true)


func _draw_optic_overlay(center: Vector2, color: Color) -> void:
    var optic := str(weapon_system.get_active_optic())
    if optic == "scope_2x":
        var radius := minf(size.x, size.y) * 0.34
        draw_arc(center, radius, 0.0, TAU, 96, Color(0.06, 0.07, 0.08, 0.92), 2.2, true)
        draw_line(center + Vector2(-radius, 0.0), center + Vector2(-8.0, 0.0), color, 1.4, true)
        draw_line(center + Vector2(8.0, 0.0), center + Vector2(radius, 0.0), color, 1.4, true)
        draw_line(center + Vector2(0.0, -radius), center + Vector2(0.0, -8.0), color, 1.4, true)
        draw_line(center + Vector2(0.0, 8.0), center + Vector2(0.0, radius), color, 1.4, true)
        draw_circle(center, 2.2, color)
    else:
        draw_circle(center, 7.0, Color(0.05, 0.06, 0.07, 0.85), false, 1.4, true)
        draw_circle(center, 1.8, Color(1.0, 0.22, 0.16, 1.0))
