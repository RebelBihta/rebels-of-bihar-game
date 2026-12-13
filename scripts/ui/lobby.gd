extends Control
## Pre-match lobby shell. Online matchmaking is intentionally not advertised until a backend exists.

const UIStyle := preload("res://scripts/ui/ui_style.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const TEST_GROUND := "res://scenes/gameplay/test_ground.tscn"

var _selected_team := "SOLO"
var _selected_tab := "PLAY"
var _team_buttons: Dictionary = {}


func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_lobby()


func _build_lobby() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.018, 0.025, 0.04)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)

    root.add_child(_build_header())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 14)
    body.add_theme_constant_override("margin_left", 22)
    body.add_theme_constant_override("margin_right", 22)
    body.add_theme_constant_override("margin_top", 18)
    body.add_theme_constant_override("margin_bottom", 18)
    root.add_child(body)

    body.add_child(_build_profile_panel())
    body.add_child(_build_map_panel())
    body.add_child(_build_mode_panel())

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
    box.add_child(portrait)

    box.add_child(UIStyle.make_label("REBEL OPERATIVE", 18, Color.WHITE))
    box.add_child(UIStyle.make_label("LEVEL 01   •   ROOKIE", 12, Color(0.68, 0.73, 0.82)))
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
    box.add_child(map_card)

    box.add_child(_eyebrow("OPERATION BRIEF"))
    box.add_child(UIStyle.make_label("Drop in. Gear up. Survive the island.", 14, Color(0.8, 0.85, 0.92)))
    box.add_child(UIStyle.make_label("Third-person • Ranked-only vision", 12, Color(0.58, 0.66, 0.76)))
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


func _on_deploy() -> void:
    get_tree().change_scene_to_file(TEST_GROUND)


func _on_settings() -> void:
    add_child(SettingsMenu.new())
