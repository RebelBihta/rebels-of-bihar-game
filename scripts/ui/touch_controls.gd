extends Control
## On-screen controls for phones: floating move stick (left side), look-drag (right side)
## and Jump / Crouch / Sprint / Fire / Reload / Swap buttons. It feeds the same InputMap actions as the keyboard.
## Layout scales with the viewport and releases all held actions when the app loses focus.

signal look_delta(delta_pixels: Vector2)
signal vehicle_exit_requested

var vehicle_mode: bool = false

const BASE_WIDTH := 1280.0
const BASE_HEIGHT := 720.0
const STICK_RADIUS := 100.0
const KNOB_RADIUS := 42.0
const DEADZONE := 0.15
const RED := Color(1.0, 0.15, 0.2)

# rel = fraction of screen size, off = pixel offset from that point at 1280x720.
var buttons: Array[Dictionary] = [
    {"name": "JUMP", "action": "jump", "rel": Vector2(1, 1), "off": Vector2(-95, -150), "radius": 50.0, "sticky": false, "touch": -1, "on": false},
    {"name": "CROUCH", "action": "crouch", "rel": Vector2(1, 1), "off": Vector2(-290, -95), "radius": 38.0, "sticky": true, "touch": -1, "on": false},
    {"name": "SPRINT", "action": "sprint", "rel": Vector2(1, 1), "off": Vector2(-95, -270), "radius": 38.0, "sticky": true, "touch": -1, "on": false},
    {"name": "FIRE", "action": "fire", "rel": Vector2(1, 1), "off": Vector2(-235, -210), "radius": 50.0, "sticky": false, "touch": -1, "on": false},
    # Second BGMI-style fire control for the left thumb. Both fire controls can
    # be held independently and dragged to rotate the camera while firing.
    {"name": "FIRE", "action": "fire", "rel": Vector2(0, 0.56), "off": Vector2(135, -10), "radius": 44.0, "sticky": false, "touch": -1, "on": false},
    {"name": "ADS", "action": "aim_hold", "rel": Vector2(1, 1), "off": Vector2(-365, -320), "radius": 36.0, "sticky": false, "touch": -1, "on": false},
    {"name": "SWAP", "action": "weapon_next", "rel": Vector2(1, 1), "off": Vector2(-290, -205), "radius": 34.0, "sticky": false, "touch": -1, "on": false},
    {"name": "RELOAD", "action": "reload", "rel": Vector2(1, 1), "off": Vector2(-290, -320), "radius": 34.0, "sticky": false, "touch": -1, "on": false},
    {"name": "PRONE", "action": "prone", "rel": Vector2(1, 1), "off": Vector2(-405, -95), "radius": 34.0, "sticky": false, "touch": -1, "on": false},
    {"name": "GAS", "action": "vehicle_accelerate", "rel": Vector2(1, 1), "off": Vector2(-105, -150), "radius": 52.0, "sticky": false, "touch": -1, "on": false, "vehicle_only": true},
    {"name": "BRAKE", "action": "vehicle_brake", "rel": Vector2(1, 1), "off": Vector2(-105, -275), "radius": 43.0, "sticky": false, "touch": -1, "on": false, "vehicle_only": true},
    {"name": "HANDBRK", "action": "vehicle_handbrake", "rel": Vector2(1, 1), "off": Vector2(-235, -275), "radius": 38.0, "sticky": false, "touch": -1, "on": false, "vehicle_only": true},
    {"name": "EXIT", "action": "vehicle_exit", "rel": Vector2(1, 1), "off": Vector2(-235, -150), "radius": 40.0, "sticky": false, "touch": -1, "on": false, "vehicle_only": true}
]

var stick_touch: int = -1
var look_touch: int = -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)
    for action in ["vehicle_accelerate", "vehicle_brake", "vehicle_handbrake", "aim_hold"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        release_all()


func _exit_tree() -> void:
    release_all()


func set_vehicle_mode(enabled: bool) -> void:
    vehicle_mode = enabled
    release_all()
    queue_redraw()


func release_all() -> void:
    stick_touch = -1
    look_touch = -1
    _set_move(Vector2.ZERO)
    for b in buttons:
        b["touch"] = -1
        b["on"] = false
        _set_action(b["action"], 0.0)
    queue_redraw()


func _ui_scale() -> float:
    if size.x <= 0.0 or size.y <= 0.0:
        return 1.0
    return clampf(minf(size.x / BASE_WIDTH, size.y / BASE_HEIGHT), 0.72, 1.35)


func _center(b: Dictionary) -> Vector2:
    return size * b["rel"] + b["off"] * _ui_scale()


func _button_radius(b: Dictionary) -> float:
    return float(b["radius"]) * _ui_scale()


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
        if bool(b.get("vehicle_only", false)) != vehicle_mode:
            continue
        if pos.distance_to(_center(b)) <= _button_radius(b) * 1.25:
            # Ignore a second finger on an already-held button; never steal the
            # first finger's ownership or leave a virtual action stuck.
            if int(b["touch"]) != -1:
                return
            b["touch"] = index
            if b["sticky"]:
                b["on"] = not b["on"]
            else:
                b["on"] = true
            _refresh_virtual_action(str(b["action"]))
            get_viewport().set_input_as_handled()
            queue_redraw()
            return

    # Keep the left stick away from top HUD labels and the lower edge.
    if pos.x < size.x * 0.45 and pos.y > size.y * 0.18 and pos.y < size.y * 0.88 and stick_touch == -1:
        stick_touch = index
        stick_origin = pos
        stick_pos = pos
        get_viewport().set_input_as_handled()
        queue_redraw()
    # The right look zone deliberately avoids the top HUD/map and bottom action
    # cluster so dragging over buttons does not unexpectedly rotate the camera.
    elif pos.x >= size.x * 0.45 and pos.y > size.y * 0.20 and pos.y < size.y * 0.76 and look_touch == -1:
        look_touch = index
        get_viewport().set_input_as_handled()


func _touch_up(index: int) -> void:
    if index == stick_touch:
        stick_touch = -1
        _set_move(Vector2.ZERO)
        queue_redraw()
    if index == look_touch:
        look_touch = -1
    for b in buttons:
        if int(b["touch"]) == index:
            b["touch"] = -1
            if not b["sticky"]:
                b["on"] = false
            _refresh_virtual_action(str(b["action"]))
            queue_redraw()


func _touch_drag(index: int, pos: Vector2, rel: Vector2) -> void:
    if index == stick_touch:
        var offset := (pos - stick_origin).limit_length(STICK_RADIUS * _ui_scale())
        stick_pos = stick_origin + offset
        _set_move(offset / (STICK_RADIUS * _ui_scale()))
        get_viewport().set_input_as_handled()
        queue_redraw()
    elif index == look_touch:
        look_delta.emit(rel)
        get_viewport().set_input_as_handled()
    else:
        # BGMI-style fire-drag: keep firing while swiping to control camera.
        for b in buttons:
            if int(b["touch"]) == index and str(b["action"]) == "fire":
                look_delta.emit(rel)
                get_viewport().set_input_as_handled()
                break


func _set_move(v: Vector2) -> void:
    if v.length() < DEADZONE:
        v = Vector2.ZERO
    _set_action("move_right", maxf(v.x, 0.0))
    _set_action("move_left", maxf(-v.x, 0.0))
    _set_action("move_back", maxf(v.y, 0.0))
    _set_action("move_forward", maxf(-v.y, 0.0))


func _refresh_virtual_action(action: String) -> void:
    # Multiple fingers/buttons can share FIRE. Keep the action held until
    # every control bound to that action has been released.
    var held := false
    for b in buttons:
        if str(b["action"]) == action and bool(b["on"]):
            held = true
            break
    _set_action(action, 1.0 if held else 0.0)


func _set_action(action: String, strength: float) -> void:
    if action == "vehicle_exit":
        if strength > 0.0:
            vehicle_exit_requested.emit()
        return
    if strength > 0.0:
        Input.action_press(action, strength)
    else:
        Input.action_release(action)


func _draw() -> void:
    var scale_ui := _ui_scale()
    var font := ThemeDB.fallback_font
    var origin := stick_origin if stick_touch != -1 else Vector2(170.0 * scale_ui, size.y - 150.0 * scale_ui)
    var knob := stick_pos if stick_touch != -1 else origin
    var stick_radius := STICK_RADIUS * scale_ui
    draw_circle(origin, stick_radius, Color(1, 1, 1, 0.07))
    draw_arc(origin, stick_radius, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0 * scale_ui)
    draw_circle(knob, KNOB_RADIUS * scale_ui, Color(RED.r, RED.g, RED.b, 0.35))
    draw_arc(knob, KNOB_RADIUS * scale_ui, 0.0, TAU, 32, RED, 2.0 * scale_ui)
    for b in buttons:
        if bool(b.get("vehicle_only", false)) != vehicle_mode:
            continue
        var c := _center(b)
        var r := _button_radius(b)
        var fill := Color(RED.r, RED.g, RED.b, 0.45) if b["on"] else Color(1, 1, 1, 0.1)
        draw_circle(c, r, fill)
        draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.5), 2.0 * scale_ui)
        draw_string(font, c + Vector2(-r, 6.0 * scale_ui), b["name"], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, maxi(10, int(round(14.0 * scale_ui))), Color.WHITE)
