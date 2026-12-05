extends Control
## Phase 1 main menu. Ranked mode is shown as locked: it is not built yet.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const TEST_GROUND := "res://scenes/gameplay/test_ground.tscn"


func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_ui()


func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = UIStyle.DARK
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var bar := ColorRect.new()
    bar.color = UIStyle.RED
    bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
    bar.offset_right = 8
    add_child(bar)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    box.custom_minimum_size.x = 380
    center.add_child(box)

    var title := UIStyle.make_label("REBELS OF BIHAR", 52, Color.WHITE)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(title)

    var sub := UIStyle.make_label("BATTLE ROYAL", 26, UIStyle.RED)
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(sub)

    box.add_child(Control.new())

    box.add_child(_button("TRAINING GROUND  (offline prototype)", _on_play))
    var ranked := _button("RANKED  (locked: coming in a later phase)", Callable())
    ranked.disabled = true
    box.add_child(ranked)
    box.add_child(_button("SETTINGS", _on_settings))
    if not OS.has_feature("web"):
        box.add_child(_button("QUIT", _on_quit))

    var foot := UIStyle.make_label("Phase 1 prototype  |  offline only  |  no online features yet", 14, Color(0.55, 0.55, 0.6))
    foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(foot)


func _button(text: String, handler: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(380, 62)
    UIStyle.style_button(b, 20)
    if handler.is_valid():
        b.pressed.connect(handler)
    return b


func _on_play() -> void:
    get_tree().change_scene_to_file(TEST_GROUND)


func _on_settings() -> void:
    add_child(SettingsMenu.new())


func _on_quit() -> void:
    get_tree().quit()
