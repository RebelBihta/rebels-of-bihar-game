extends Control
## Cinematic boot / launch sequence. Skippable on touch, keyboard or mouse.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const LOBBY_SCENE := "res://scenes/lobby/lobby.tscn"

var _launching := false
var _launch_title: Control
var _launch_subtitle: Control
var _launch_tagline: Control
var _launch_progress: ProgressBar
var _launch_hint: Control
var _launch_line: ColorRect
var _launch_sweep: ColorRect


func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_launch_screen()
    _play_launch_sequence()


func _build_launch_screen() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.012, 0.018, 0.03)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var glow := ColorRect.new()
    glow.color = Color(0.48, 0.035, 0.055, 0.18)
    glow.position = Vector2(-260, 0)
    glow.size = Vector2(560, 720)
    glow.rotation = -0.16
    glow.name = "LaunchGlow"
    add_child(glow)

    var sweep := ColorRect.new()
    sweep.color = Color(0.82, 0.08, 0.12, 0.10)
    sweep.position = Vector2(-420, 0)
    sweep.size = Vector2(180, 720)
    sweep.rotation = -0.16
    sweep.name = "LaunchSweep"
    _launch_sweep = sweep
    add_child(sweep)

    var top_line := ColorRect.new()
    top_line.color = UIStyle.RED
    top_line.position = Vector2(0, 0)
    top_line.size = Vector2(0, 3)
    top_line.name = "LaunchLine"
    _launch_line = top_line
    add_child(top_line)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var stack := VBoxContainer.new()
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    stack.add_theme_constant_override("separation", 12)
    center.add_child(stack)

    var emblem := UIStyle.make_label("R  /  B", 25, Color(0.92, 0.16, 0.22))
    emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    stack.add_child(emblem)

    var title := UIStyle.make_label("REBELS OF BIHAR", 48, Color(0.94, 0.96, 1.0))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.modulate.a = 0.0
    title.name = "LaunchTitle"
    _launch_title = title
    stack.add_child(title)

    var subtitle := UIStyle.make_label("BATTLE ROYAL", 21, Color(0.9, 0.16, 0.2))
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.modulate.a = 0.0
    subtitle.name = "LaunchSubtitle"
    _launch_subtitle = subtitle
    stack.add_child(subtitle)

    var tagline := UIStyle.make_label("THE ISLAND IS YOURS. WRITE YOUR LEGEND.", 12, Color(0.55, 0.62, 0.72))
    tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tagline.modulate.a = 0.0
    tagline.name = "LaunchTagline"
    _launch_tagline = tagline
    stack.add_child(tagline)

    var progress := ProgressBar.new()
    progress.custom_minimum_size = Vector2(260, 4)
    progress.show_percentage = false
    progress.modulate.a = 0.0
    progress.name = "LaunchProgress"
    _launch_progress = progress
    stack.add_child(progress)

    var hint := UIStyle.make_label("TAP / PRESS ANY KEY TO SKIP", 11, Color(0.42, 0.48, 0.58))
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.modulate.a = 0.0
    hint.name = "LaunchHint"
    _launch_hint = hint
    stack.add_child(hint)


func _play_launch_sequence() -> void:
    var sweep_tween := create_tween()
    sweep_tween.tween_property(_launch_sweep, "position:x", get_viewport_rect().size.x + 300.0, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    var tween := create_tween()
    tween.set_parallel(true)
    var viewport_width := get_viewport_rect().size.x
    tween.tween_property(_launch_line, "size:x", viewport_width, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(_launch_title, "modulate:a", 1.0, 0.75).set_delay(0.2)
    tween.tween_property(_launch_subtitle, "modulate:a", 1.0, 0.6).set_delay(0.65)
    tween.tween_property(_launch_tagline, "modulate:a", 1.0, 0.6).set_delay(0.95)
    tween.tween_property(_launch_progress, "modulate:a", 1.0, 0.25).set_delay(1.0)
    tween.tween_property(_launch_hint, "modulate:a", 1.0, 0.4).set_delay(1.1)
    tween.tween_property(_launch_title, "scale", Vector2(1.025, 1.025), 1.2).set_delay(0.7)
    tween.set_parallel(false)
    tween.tween_property(_launch_progress, "value", 100.0, 0.8)
    await tween.finished
    if not _launching:
        _open_lobby()

func _input(event: InputEvent) -> void:
    if _launching:
        return
    if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
        if event is InputEventKey and not event.pressed:
            return
        if event is InputEventMouseButton and not event.pressed:
            return
        if event is InputEventScreenTouch and not event.pressed:
            return
        _open_lobby()


func _open_lobby() -> void:
    if _launching:
        return
    _launching = true
    get_tree().change_scene_to_file(LOBBY_SCENE)
