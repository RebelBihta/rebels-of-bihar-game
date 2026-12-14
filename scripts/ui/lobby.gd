extends Control
## Pre-match lobby shell. Online matchmaking is intentionally not advertised until a backend exists.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const TEST_GROUND := "res://scenes/gameplay/test_ground.tscn"

var _selected_team := "SOLO"
var _selected_tab := "PLAY"
var _team_buttons: Dictionary = {}
var _body: BoxContainer
var _profile_panel: Control
var _map_panel: Control
var _mode_panel: Control
var _mode_hint: Label
var _layout_vertical := false
var _deploying := false


func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_lobby()
    get_viewport().size_changed.connect(_refresh_layout)
    _refresh_layout()
    _animate_lobby_entry()


func _build_lobby() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.018, 0.025, 0.04)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var left_glow := ColorRect.new()
    left_glow.color = Color(0.48, 0.025, 0.045, 0.12)
    left_glow.position = Vector2(-180, 70)
    left_glow.size = Vector2(420, 650)
    left_glow.rotation = -0.12
    left_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(left_glow)

    var accent := ColorRect.new()
    accent.color = Color(0.86, 0.10, 0.15, 0.8)
    accent.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    accent.offset_bottom = 3
    accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(accent)

    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    root.add_child(_build_header())

    _body = BoxContainer.new()
    _body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.add_theme_constant_override("separation", 14)
    var body_scroll := ScrollContainer.new()
    body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    root.add_child(body_scroll)
    body_scroll.add_child(_body)

    _profile_panel = _build_profile_panel()
    _map_panel = _build_map_panel()
    _mode_panel = _build_mode_panel()
    _body.add_child(_profile_panel)
    _body.add_child(_map_panel)
    _body.add_child(_mode_panel)

    root.add_child(_build_footer())


func _build_header() -> Control:
    var bar := PanelContainer.new()
    bar.custom_minimum_size.y = 72
    bar.add_theme_stylebox_override("panel", UIStyle.box(Color(0.045, 0.055, 0.075, 0.98), Color(0.24, 0.12, 0.15), 0))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 22)
    bar.add_child(row)

    var brand := UIStyle.make_label("REBELS OF BIHAR", 23, Color.WHITE)
    brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(brand)
    var season := UIStyle.make_label("BATTLE ROYAL  /  PRE-SEASON", 13, Color(0.85, 0.18, 0.23))
    season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    row.add_child(season)

    var status := UIStyle.make_label("●  OFFLINE PROTOTYPE", 12, Color(0.72, 0.78, 0.86))
    row.add_child(status)
    var settings := _button("⚙", 46, 42, 18)
    settings.pressed.connect(_on_settings)
    row.add_child(settings)
    return bar


func _build_profile_panel() -> Control:
    var panel := _panel(235)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    panel.add_child(box)

    box.add_child(_eyebrow("OPERATOR"))
    var portrait := PanelContainer.new()
    portrait.custom_minimum_size = Vector2(0, 190)
    portrait.add_theme_stylebox_override("panel", UIStyle.box(Color(0.10, 0.12, 0.16), Color(0.34, 0.13, 0.17), 8))
    var portrait_text := UIStyle.make_label("R", 86, Color(0.82, 0.16, 0.22))
    portrait_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    portrait_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    portrait.add_child(portrait_text)
    var portrait_caption := UIStyle.make_label("FIELD OPERATIVE  /  BIHTA UNIT", 9, Color(0.65, 0.72, 0.82))
    portrait_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    portrait_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
    portrait_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    portrait_caption.offset_top = -28
    portrait_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    portrait.add_child(portrait_caption)
    box.add_child(portrait)

    box.add_child(UIStyle.make_label("REBEL OPERATIVE", 18, Color.WHITE))
    box.add_child(UIStyle.make_label("LEVEL 01   •   ROOKIE", 12, Color(0.68, 0.73, 0.82)))
    var xp := ProgressBar.new()
    xp.custom_minimum_size.y = 7
    xp.max_value = 100
    xp.value = 18
    xp.show_percentage = false
    box.add_child(xp)
    box.add_child(UIStyle.make_label("18 / 100 XP  •  NEXT LEVEL", 10, Color(0.55, 0.64, 0.76)))
    box.add_child(_thin_line())
    box.add_child(_eyebrow("MISSION STATUS"))
    box.add_child(UIStyle.make_label("Training access available", 13, Color(0.72, 0.79, 0.88)))
    box.add_child(UIStyle.make_label("Ranked matchmaking: locked", 12, Color(0.88, 0.32, 0.35)))
    box.add_spacer(false)
    var settings := _button("SETTINGS", 0, 48, 15)
    settings.pressed.connect(_on_settings)
    box.add_child(settings)
    return panel


func _build_map_panel() -> Control:
    var panel := _panel(0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    panel.add_child(box)

    box.add_child(_eyebrow("BATTLEFIELD  /  MAP 01"))
    var map_card := PanelContainer.new()
    map_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
    map_card.custom_minimum_size = Vector2(0, 300)
    map_card.add_theme_stylebox_override("panel", UIStyle.box(Color(0.06, 0.10, 0.13), Color(0.32, 0.18, 0.2), 8))
    var map_stack := VBoxContainer.new()
    map_stack.alignment = BoxContainer.ALIGNMENT_CENTER
    map_stack.add_theme_constant_override("separation", 10)
    map_card.add_child(map_stack)

    var map_title := UIStyle.make_label("BIHAR", 44, Color(0.92, 0.94, 0.98))
    map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_stack.add_child(map_title)
    var map_sub := UIStyle.make_label("RIVER PLAINS  •  HIGHLANDS  •  RUINS", 12, Color(0.86, 0.2, 0.25))
    map_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_stack.add_child(map_sub)
    var map_desc := UIStyle.make_label("PATNA  /  BIHTA  /  NALANDA  /  RAJGIR", 13, Color(0.68, 0.76, 0.84))
    map_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_stack.add_child(map_desc)

    var region_line := HBoxContainer.new()
    region_line.alignment = BoxContainer.ALIGNMENT_CENTER
    region_line.add_theme_constant_override("separation", 8)
    for region in ["PATNA", "BIHTA", "NALANDA", "RAJGIR"]:
        var tag := Label.new()
        tag.text = region
        tag.add_theme_font_size_override("font_size", 10)
        tag.add_theme_color_override("font_color", Color(0.82, 0.87, 0.94))
        tag.add_theme_stylebox_override("normal", UIStyle.box(Color(0.12, 0.15, 0.19, 0.9), Color(0.34, 0.18, 0.2), 4))
        region_line.add_child(tag)
    map_stack.add_child(region_line)

    var intel := UIStyle.make_label("TACTICAL INTEL  •  TERRAIN RECON AVAILABLE", 10, Color(0.56, 0.68, 0.78))
    intel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_stack.add_child(intel)
    box.add_child(map_card)

    box.add_child(_eyebrow("OPERATION BRIEF"))
    box.add_child(UIStyle.make_label("Drop in. Gear up. Survive the island.", 14, Color(0.8, 0.85, 0.92)))
    box.add_child(UIStyle.make_label("Third-person • Ranked-only vision", 12, Color(0.58, 0.66, 0.76)))
    box.add_child(UIStyle.make_label("40-PLAYER ISLAND  /  BIHAR", 11, Color(0.82, 0.2, 0.25)))
    return panel


func _build_mode_panel() -> Control:
    var panel := _panel(255)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 11)
    panel.add_child(box)

    box.add_child(_eyebrow("DEPLOYMENT"))
    box.add_child(UIStyle.make_label("Select squad", 21, Color.WHITE))
    for mode in ["SOLO", "DUO", "SQUAD"]:
        var b := _button(mode, 0, 48, 16)
        b.toggle_mode = true
        b.button_pressed = mode == _selected_team
        b.pressed.connect(_select_team.bind(mode))
        _team_buttons[mode] = b
        box.add_child(b)

    box.add_child(_thin_line())
    _mode_hint = UIStyle.make_label("SOLO  •  YOU AGAINST THE ISLAND", 11, Color(0.68, 0.77, 0.88))
    _mode_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(_mode_hint)
    box.add_child(_eyebrow("QUEUE"))
    var queue := UIStyle.make_label("OFFLINE TRAINING", 14, Color(0.86, 0.2, 0.25))
    box.add_child(queue)
    var ranked := _button("RANKED  /  COMING SOON", 0, 48, 13)
    ranked.disabled = true
    box.add_child(ranked)

    box.add_spacer(false)
    var deploy := _button("DEPLOY  →", 0, 62, 21)
    deploy.pressed.connect(_on_deploy)
    box.add_child(deploy)
    var note := UIStyle.make_label("No online matchmaking yet", 11, Color(0.58, 0.64, 0.72))
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(note)
    return panel


func _build_footer() -> Control:
    var footer := PanelContainer.new()
    footer.custom_minimum_size.y = 42
    footer.add_theme_stylebox_override("panel", UIStyle.box(Color(0.035, 0.043, 0.06), Color(0.18, 0.10, 0.13), 0))
    var row := HBoxContainer.new()
    footer.add_child(row)
    var left := UIStyle.make_label("REPUBLIC OF BIHAR  •  ONE ISLAND. ONE LAST STAND.", 11, Color(0.55, 0.62, 0.72))
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(left)
    var back := _button("BACK TO TITLE", 160, 30, 11)
    back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/boot/main_menu.tscn"))
    row.add_child(back)
    return footer


func _panel(width: float) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.custom_minimum_size.x = width
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", UIStyle.box(Color(0.055, 0.068, 0.09, 0.97), Color(0.22, 0.15, 0.18), 10))
    return panel


func _button(text: String, width: float, height: float, font_size: int) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(width, height)
    if width <= 0:
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UIStyle.style_button(b, font_size)
    return b


func _eyebrow(text: String) -> Label:
    return UIStyle.make_label(text, 11, Color(0.88, 0.2, 0.25))


func _thin_line() -> Control:
    var line := ColorRect.new()
    line.color = Color(0.28, 0.14, 0.17)
    line.custom_minimum_size.y = 1
    return line


func _select_team(mode: String) -> void:
    _selected_team = mode
    for team in _team_buttons:
        var button: Button = _team_buttons[team]
        button.button_pressed = team == _selected_team
    if is_instance_valid(_mode_hint):
        var descriptions := {
            "SOLO": "SOLO  •  YOU AGAINST THE ISLAND",
            "DUO": "DUO  •  FIGHT TOGETHER. SURVIVE TOGETHER.",
            "SQUAD": "SQUAD  •  BUILD YOUR FOUR-PLAYER TEAM"
        }
        _mode_hint.text = descriptions.get(mode, "SELECT DEPLOYMENT")


func _on_deploy() -> void:
    if _deploying:
        return
    _deploying = true
    for button in _team_buttons.values():
        button.disabled = true
    var overlay := ColorRect.new()
    overlay.color = Color(0.008, 0.012, 0.02, 0.0)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(overlay)
    var title := UIStyle.make_label("PREPARING DEPLOYMENT", 24, Color.WHITE)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    title.modulate.a = 0.0
    overlay.add_child(title)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(overlay, "color:a", 1.0, 0.48)
    tween.tween_property(title, "modulate:a", 1.0, 0.42).set_delay(0.12)
    tween.set_parallel(false)
    tween.tween_interval(0.35)
    await tween.finished
    get_tree().change_scene_to_file(TEST_GROUND)


func _on_settings() -> void:
    add_child(SettingsMenu.new())


func _refresh_layout() -> void:
    if not is_instance_valid(_body):
        return
    var narrow := get_viewport_rect().size.x < 900.0
    if narrow == _layout_vertical and _body.get_child_count() == 3:
        return
    _layout_vertical = narrow
    _body.vertical = narrow
    for panel in [_profile_panel, _map_panel, _mode_panel]:
        if not is_instance_valid(panel):
            continue
        _body.remove_child(panel)
        _body.add_child(panel)
        panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        panel.size_flags_vertical = Control.SIZE_EXPAND_FILL if not narrow else Control.SIZE_SHRINK_BEGIN
        panel.custom_minimum_size.x = 0 if narrow else (235 if panel == _profile_panel else (255 if panel == _mode_panel else 0))
    _body.add_theme_constant_override("separation", 12 if narrow else 14)


func _animate_lobby_entry() -> void:
    for panel in [_profile_panel, _map_panel, _mode_panel]:
        if not is_instance_valid(panel):
            continue
        panel.modulate.a = 0.0
        var tween := create_tween()
        tween.tween_property(panel, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tween.set_delay(0.08 * [_profile_panel, _map_panel, _mode_panel].find(panel))
