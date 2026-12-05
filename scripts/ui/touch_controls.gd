extends Control
## On-screen controls for phones: floating move stick (left side), look-drag (right side)
## and Jump / Crouch / Sprint buttons. It feeds the same InputMap actions as the keyboard,
## so the player script does not care which input device is used.

signal look_delta(delta_pixels: Vector2)

const STICK_RADIUS := 100.0
const KNOB_RADIUS := 42.0
const DEADZONE := 0.15
const RED := Color(1.0, 0.15, 0.2)

# rel = fraction of screen size, off = pixel offset from that point.
var buttons: Array[Dictionary] = [
    {"name": "JUMP", "action": "jump", "rel": Vector2(1, 1), "off": Vector2(-95, -150), "radius": 50.0, "sticky": false, "touch": -1, "on": false},
    {"name": "CROUCH", "action": "crouch", "rel": Vector2(1, 1), "off": Vector2(-290, -95), "radius": 38.0, "sticky": true, "touch": -1, "on": false},
    {"name": "SPRINT", "action": "sprint", "rel": Vector2(1, 1), "off": Vector2(-95, -270), "radius": 38.0, "sticky": true, "touch": -1, "on": false},
    {"name": "FIRE", "action": "fire", "rel": Vector2(1, 1), "off": Vector2(-235, -210), "radius": 50.0, "sticky": false, "touch": -1, "on": false},
    {"name": "SWAP", "action": "weapon_next", "rel": Vector2(1, 1), "off": Vector2(-290, -205), "radius": 34.0, "sticky": false, "touch": -1, "on": false},
    {"name": "RELOAD", "action": "reload", "rel": Vector2(1, 1), "off": Vector2(-290, -320), "radius": 34.0, "sticky": false, "touch": -1, "on": false},
xtends Control
## On-screen controls for phones: floating move stick (left side), look-drag (right side)
## and Jump / Crouch / Sprint buttons. It feeds the same InputMap actions as the keyboard,
## so the player script does not care which input device is used.

signal look_delta(delta_pixels: Vector2)

const STICK_RADIUS := 100.0
const KNOB_RADIUS := 42.0
const DEADZONE := 0.15
const RED := Color(1.0, 0.15, 0.2)

# rel = fraction of screen size, off = pixel offset from that point.
var buttons: Array[Dictionary] = [
    {"name": "JUMP", "action": "jump", "rel": Vector2(1, 1), "off": Vector2(-150, -170), "radius": 62.0, "sticky": false, "touch": -1, "on": false},
    {"name": "CROUCH", "action": "crouch", "rel": Vector2(1, 1), "off": Vector2(-290, -95), "radius": 46.0, "sticky": true, "touch": -1, "on": false},
    {"name": "SPRINT", "action": "sprint", "rel": Vector2(1, 1), "off": Vector2(-95, -320), "radius": 46.0, "sticky": true, "touch": -1, "on": false},
]

var stick_touch: int = -1
var look_touch: int = -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_PAUSABLE
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)


func _exit_tree() -> void:
    release_all()


func release_all() -> void:
    stick_touch = -1
    look_touch = -1
    _set_move(Vector2.ZERO)
    for b in buttons:
        b["touch"] = -1
        b["on"] = false
        _set_action(b["action"], 0.0)
    queue_redraw()


func _center(b: Dictionary) -> Vector2:
    return size * b["rel"] + b["off"]


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_down(event.index, event.position)
        else:
            _touch_up(event.index)
    elif event is InputEventScreenDrag:
        _touch_drag(event.index, event.position, event.relative)


func _touch_down(index: int, pos: Vector2) -> void:
    for b in buttons:
        if pos.distance_to(_center(b)) <= b["radius"] * 1.25:
            b["touch"] = index
            if b["sticky"]:
                b["on"] = not b["on"]
            else:
                b["on"] = true
            _set_action(b["action"], 1.0 if b["on"] else 0.0)
            queue_redraw()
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
        queue_redraw()
    if index == look_touch:
        look_touch = -1
    for b in buttons:
        if b["touch"] == index:
            b["touch"] = -1
            if not b["sticky"]:
                b["on"] = false
                _set_action(b["action"], 0.0)
            queue_redraw()


func _touch_drag(index: int, pos: Vector2, rel: Vector2) -> void:
    if index == stick_touch:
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


func _draw() -> void:
    var font := ThemeDB.fallback_font
    var origin := stick_origin if stick_touch != -1 else Vector2(170, size.y - 150)
    var knob := stick_pos if stick_touch != -1 else origin
    draw_circle(origin, STICK_RADIUS, Color(1, 1, 1, 0.07))
    draw_arc(origin, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
    draw_circle(knob, KNOB_RADIUS, Color(RED.r, RED.g, RED.b, 0.35))
    draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 32, RED, 2.0)
    for b in buttons:
        var c := _center(b)
        var r: float = b["radius"]
        var fill := Color(RED.r, RED.g, RED.b, 0.45) if b["on"] else Color(1, 1, 1, 0.1)
        draw_circle(c, r, fill)
        draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
        draw_string(font, c + Vector2(-r, 6), b["name"], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 14, Color.WHITE)
