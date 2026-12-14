extends Control
## Overlay settings panel: graphics quality, master volume, sensitivity, touch controls.
## Created from code: add_child(SettingsMenu.new())

const UIStyle := preload("res://scripts/ui/ui_style.gd")


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.75)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(dim)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", UIStyle.panel_style())
    center.add_child(panel)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    box.custom_minimum_size.x = 480
    panel.add_child(box)

    box.add_child(UIStyle.make_label("SETTINGS", 30, UIStyle.RED))

    var quality := OptionButton.new()
    for n in GameSettings.QUALITY_NAMES:
        quality.add_item(n)
    quality.selected = GameSettings.graphics_quality
    quality.item_selected.connect(_on_quality)
    box.add_child(_row("Graphics quality", quality))

    var volume := _slider(0.0, 1.0, 0.05, GameSettings.master_volume)
    volume.value_changed.connect(func(v: float) -> void: GameSettings.set_master_volume(v))
    box.add_child(_row("Master volume", volume))

    var music := _slider(0.0, 1.0, 0.05, GameSettings.music_volume)
    music.value_changed.connect(func(v: float) -> void: GameSettings.set_music_volume(v))
    box.add_child(_row("Lobby music", music))

    var sfx := _slider(0.0, 1.0, 0.05, GameSettings.sfx_volume)
    sfx.value_changed.connect(func(v: float) -> void: GameSettings.set_sfx_volume(v))
    box.add_child(_row("Sound effects", sfx))

    var ambient := _slider(0.0, 1.0, 0.05, GameSettings.ambient_volume)
    ambient.value_changed.connect(func(v: float) -> void: GameSettings.set_ambient_volume(v))
    box.add_child(_row("Environment", ambient))

    var audio_test := Button.new()
    audio_test.text = "TEST AUDIO"
    UIStyle.style_button(audio_test, 16)
    audio_test.pressed.connect(_test_audio)
    box.add_child(audio_test)

    var mouse := _slider(0.05, 0.5, 0.01, GameSettings.mouse_sensitivity)
    mouse.value_changed.connect(func(v: float) -> void: GameSettings.mouse_sensitivity = v)
    box.add_child(_row("Mouse sensitivity", mouse))

    var touch := _slider(0.05, 0.6, 0.01, GameSettings.touch_sensitivity)
    touch.value_changed.connect(func(v: float) -> void: GameSettings.touch_sensitivity = v)
    box.add_child(_row("Touch sensitivity", touch))

    var force := CheckButton.new()
    force.button_pressed = GameSettings.force_touch_controls
    force.toggled.connect(func(on: bool) -> void: GameSettings.force_touch_controls = on)
    box.add_child(_row("Force touch controls", force))

    box.add_child(UIStyle.make_label("Quality change applies fully on next map load.", 13, Color(0.6, 0.6, 0.65)))

    var back := Button.new()
    back.text = "SAVE & BACK"
    back.custom_minimum_size = Vector2(0, 54)
    UIStyle.style_button(back, 20)
    back.pressed.connect(_on_back)
    box.add_child(back)


func _row(text: String, control: Control) -> HBoxContainer:
    var row := HBoxContainer.new()
    var l := UIStyle.make_label(text, 18)
    l.custom_minimum_size.x = 190
    row.add_child(l)
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(control)
    return row


func _slider(min_v: float, max_v: float, step_v: float, value_v: float) -> HSlider:
    var s := HSlider.new()
    s.min_value = min_v
    s.max_value = max_v
    s.step = step_v
    s.value = value_v
    s.custom_minimum_size = Vector2(220, 30)
    return s


func _test_audio() -> void:
    var report: Dictionary = AudioManager.audio_self_test()
    var passed := true
    for key in report:
        if not bool(report[key]):
            passed = false
            break
    if passed:
        AudioManager.play_sfx("ui_click")
        print("AUDIO_SELF_TEST_PASS: ", report)
    else:
        push_warning("AUDIO_SELF_TEST_FAIL: " + str(report))


func _on_quality(index: int) -> void:
    GameSettings.set_quality(index)


func _on_back() -> void:
    GameSettings.save_settings()
    queue_free()
