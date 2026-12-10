extends Control
## Android landscape HUD: floating movement stick, right-side camera drag and action buttons.
## Edit mode supports drag placement and persistent per-device layout offsets/sizes.

signal look_delta(delta_pixels: Vector2)

const STICK_RADIUS := 92.0
const KNOB_RADIUS := 38.0
const DEADZONE := 0.15
const RED := Color(1.0, 0.15, 0.2)
const LAYOUT_PATH := "user://mobile_hud.cfg"

var buttons: Array[Dictionary] = [
    {"name":"JUMP","action":"jump","off":Vector2(-88,-142),"radius":48.0,"sticky":false,"touch":-1,"on":false},
    {"name":"CROUCH","action":"crouch","off":Vector2(-270,-92),"radius":37.0,"sticky":true,"touch":-1,"on":false},
    {"name":"SPRINT","action":"sprint","off":Vector2(-90,-265),"radius":37.0,"sticky":true,"touch":-1,"on":false},
    {"name":"FIRE","action":"fire","off":Vector2(-220,-205),"radius":50.0,"sticky":false,"touch":-1,"on":false},
    {"name":"AIM","action":"aim","off":Vector2(-330,-265),"radius":34.0,"sticky":true,"touch":-1,"on":false},
    {"name":"SWAP","action":"weapon_next","off":Vector2(-270,-205),"radius":32.0,"sticky":false,"touch":-1,"on":false},
    {"name":"RELOAD","action":"reload","off":Vector2(-270,-320),"radius":32.0,"sticky":false,"touch":-1,"on":false},
    {"name":"SLOT 1","action":"weapon_slot_1","off":Vector2(-385,-105),"radius":29.0,"sticky":false,"touch":-1,"on":false},
    {"name":"SLOT 2","action":"weapon_slot_2","off":Vector2(-385,-175),"radius":29.0,"sticky":false,"touch":-1,"on":false},
    {"name":"PISTOL","action":"weapon_pistol","off":Vector2(-385,-245),"radius":29.0,"sticky":false,"touch":-1,"on":false}
]

var stick_touch := -1
var look_touch := -1
var drag_button := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var stick_default := Vector2(150, -145)
var edit_mode := false
var edit_size_step := 0
var layout := ConfigFile.new()


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)
    _load_layout()


func _exit_tree() -> void:
    release_all()


func set_edit_mode(enabled: bool) -> void:
    edit_mode = enabled
    release_all()
    queue_redraw()


func adjust_button_size(increase: bool) -> void:
    var amount := 3.0 if increase else -3.0
    for b in buttons:
        b["radius"] = clampf(float(b["radius"]) + amount, 22.0, 64.0)
    _save_layout()
    queue_redraw()


func reset_layout() -> void:
    for i in buttons.size():
        buttons[i]["off"] = [
            Vector2(-88,-142),Vector2(-270,-92),Vector2(-90,-265),
            Vector2(-220,-205),Vector2(-330,-265),Vector2(-270,-205),
            Vector2(-270,-320),Vector2(-385,-105),Vector2(-385,-175),Vector2(-385,-245)
        ][i]
    stick_default = Vector2(150,-145)
    for b in buttons:
        b["radius"] = 48.0 if b["name"] == "JUMP" or b["name"] == "FIRE" else 34.0
    _save_layout()
    queue_redraw()


func release_all() -> void:
    stick_touch = -1
    look_touch = -1
    drag_button = -1
    _set_move(Vector2.ZERO)
    for b in buttons:
        b["touch"] = -1
        b["on"] = false
        _set_action(str(b["action"]), 0.0)
    queue_redraw()


func _center(b: Dictionary) -> Vector2:
    return Vector2(size.x, size.y) + b["off"]


func _stick_home() -> Vector2:
    return Vector2(stick_default.x, size.y + stick_default.y)


func _process(delta: float) -> void:
    if GameSettings.gyro_enabled and not edit_mode and not get_tree().paused:
        var gyro := Input.get_gyroscope()
        if gyro.length() > 0.015:
            look_delta.emit(Vector2(gyro.y, gyro.x) * delta * 900.0 * GameSettings.gyro_sensitivity)


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_down(event.index, event.position)
        else:
            _touch_up(event.index)
    elif event is InputEventScreenDrag:
        _touch_drag(event.index, event.position, event.relative)


func _touch_down(index: int, pos: Vector2) -> void:
    if pos.y < 58.0 and pos.x < 240.0:
        if pos.x < 60.0:
            set_edit_mode(not edit_mode)
        elif edit_mode and pos.x < 120.0:
            adjust_button_size(false)
        elif edit_mode and pos.x < 180.0:
            adjust_button_size(true)
        elif edit_mode:
            reset_layout()
        return
    for i in buttons.size():
        var b: Dictionary = buttons[i]
        if pos.distance_to(_center(b)) <= float(b["radius"]) * 1.3:
            if edit_mode:
                drag_button = i
                b["touch"] = index
            else:
                b["touch"] = index
                b["on"] = not bool(b["on"]) if b["sticky"] else true
                _set_action(str(b["action"]), 1.0 if b["on"] else 0.0)
            queue_redraw()
            return
    if edit_mode:
        if pos.distance_to(_stick_home()) < STICK_RADIUS * 1.4:
            drag_button = -2
        return
    if pos.x < size.x * 0.45 and stick_touch == -1:
        stick_touch = index
        stick_origin = pos
        stick_pos = pos
        queue_redraw()
    elif look_touch == -1:
        look_touch = index


func _touch_up(index: int) -> void:
    if index == stick_touch:
        stick_touch = -1
        _set_move(Vector2.ZERO)
    if index == look_touch:
        look_touch = -1
    if drag_button >= 0 and buttons[drag_button]["touch"] == index:
        buttons[drag_button]["touch"] = -1
        drag_button = -1
        _save_layout()
    elif drag_button == -2:
        drag_button = -1
        _save_layout()
    for b in buttons:
        if b["touch"] == index:
            b["touch"] = -1
            if not b["sticky"]:
                b["on"] = false
                _set_action(str(b["action"]), 0.0)
    queue_redraw()


func _touch_drag(index: int, pos: Vector2, rel: Vector2) -> void:
    if edit_mode and drag_button >= 0 and buttons[drag_button]["touch"] == index:
        buttons[drag_button]["off"] = pos - Vector2(size.x, size.y)
        queue_redraw()
    elif edit_mode and drag_button == -2:
        stick_default = Vector2(pos.x, pos.y - size.y)
        queue_redraw()
    elif index == stick_touch:
        var offset := (pos - stick_origin).limit_length(STICK_RADIUS)
        stick_pos = stick_origin + offset
        _set_move(offset / STICK_RADIUS)
        queue_redraw()
    elif index == look_touch:
        look_delta.emit(rel)


func _set_move(v: Vector2) -> void:
    if v.length() < DEADZONE:
        v = Vector2.ZERO
    _set_action("move_right", maxf(v.x, 0.0))
    _set_action("move_left", maxf(-v.x, 0.0))
    _set_action("move_back", maxf(v.y, 0.0))
    _set_action("move_forward", maxf(-v.y, 0.0))


func _set_action(action: String, strength: float) -> void:
    if strength > 0.0:
        Input.action_press(action, strength)
    else:
        Input.action_release(action)


func _load_layout() -> void:
    if layout.load(LAYOUT_PATH) != OK:
        return
    stick_default = layout.get_value("stick", "offset", stick_default)
    for b in buttons:
        var key := str(b["name"])
        b["off"] = layout.get_value("buttons", key + "_offset", b["off"])
        b["radius"] = float(layout.get_value("buttons", key + "_radius", b["radius"]))


func _save_layout() -> void:
    layout.set_value("stick", "offset", stick_default)
    for b in buttons:
        var key := str(b["name"])
        layout.set_value("buttons", key + "_offset", b["off"])
        layout.set_value("buttons", key + "_radius", b["radius"])
    layout.save(LAYOUT_PATH)


func _draw() -> void:
    var font := ThemeDB.fallback_font
    var origin := stick_origin if stick_touch != -1 else _stick_home()
    var knob := stick_pos if stick_touch != -1 else origin
    draw_circle(origin, STICK_RADIUS, Color(1,1,1,0.07))
    draw_arc(origin, STICK_RADIUS, 0.0, TAU, 48, Color(1,1,1,0.35), 2.0)
    draw_circle(knob, KNOB_RADIUS, Color(RED.r,RED.g,RED.b,0.35))
    draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 32, RED, 2.0)
    for b in buttons:
        var c := _center(b)
        var r: float = b["radius"]
        var fill := Color(RED.r,RED.g,RED.b,0.45) if b["on"] else Color(1,1,1,0.12)
        draw_circle(c, r, fill)
        draw_arc(c, r, 0.0, TAU, 40, Color(1,1,1,0.6), 2.0 if not edit_mode else 3.0)
        draw_string(font, c + Vector2(-r, 6), str(b["name"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 13, Color.WHITE)
    draw_string(font, Vector2(18, 34), "HUD: TAP LEFT TOP TO EDIT" if not edit_mode else "EDIT ON: DRAG  ·  60-120 SIZE-  ·  120-180 SIZE+  ·  180-240 RESET", HORIZONTAL_ALIGNMENT_LEFT, 650, 17, Color(1.0,0.25,0.3) if edit_mode else Color(1,1,1,0.55))
