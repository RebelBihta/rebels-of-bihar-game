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
var _header_season: Control
var _header_wallet: Control
var _header_status: Control
var _map_region_option: OptionButton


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
    bar.custom_minimum_size.y = 82
    bar.add_theme_stylebox_override("panel", UIStyle.box(Color(0.045, 0.055, 0.075, 0.98), Color(0.24, 0.12, 0.15), 0))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    bar.add_child(row)

    var brand_stack := VBoxContainer.new()
    brand_stack.add_theme_constant_override("separation", 1)
    brand_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var brand := UIStyle.make_label("REBELS OF BIHAR", 23, Color.WHITE)
    brand_stack.add_child(brand)
    var brand_sub := UIStyle.make_label("BATTLE ROYAL  /  PRE-SEASON", 9, Color(0.88, 0.20, 0.25))
    brand_stack.add_child(brand_sub)
    row.add_child(brand_stack)

    var season := UIStyle.make_label("SEASON 00   •   BIHAR FRONTIER", 11, Color(0.72, 0.80, 0.90))
    season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _header_season = season
    row.add_child(season)

    var wallet := PanelContainer.new()
    wallet.add_theme_stylebox_override("panel", UIStyle.box(Color(0.075, 0.09, 0.12), Color(0.28, 0.18, 0.20), 6))
    var wallet_label := UIStyle.make_label("₹ 0   /   RBL 0", 11, Color(0.92, 0.78, 0.56))
    wallet.add_child(wallet_label)
    _header_wallet = wallet
    row.add_child(wallet)

    var status := UIStyle.make_label("●  OFFLINE TRAINING", 10, Color(0.45, 0.86, 0.68))
    _header_status = status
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
    box.add_theme_constant_override("separation", 8)
    panel.add_child(box)

    var top_row := HBoxContainer.new()
    top_row.add_child(_eyebrow("LOBBY  /  OPERATOR SHOWCASE"))
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_row.add_child(spacer)
    top_row.add_child(UIStyle.make_label("●  READY", 11, Color(0.35, 0.86, 0.62)))
    box.add_child(top_row)

    var stage := PanelContainer.new()
    stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
    stage.custom_minimum_size = Vector2(0, 390)
    stage.add_theme_stylebox_override("panel", UIStyle.box(Color(0.025, 0.038, 0.052, 0.98), Color(0.34, 0.12, 0.16), 8))
    var stage_stack := VBoxContainer.new()
    stage_stack.add_theme_constant_override("separation", 2)
    stage.add_child(stage_stack)

    var stage_caption := HBoxContainer.new()
    var operator_name := UIStyle.make_label("FIELD OPERATIVE  /  BIHTA UNIT", 11, Color(0.84, 0.18, 0.23))
    operator_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    stage_caption.add_child(operator_name)
    stage_caption.add_child(UIStyle.make_label("TPP  •  LEVEL 01", 10, Color(0.62, 0.72, 0.82)))
    stage_stack.add_child(stage_caption)

    var viewport_container := SubViewportContainer.new()
    viewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
    viewport_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    viewport_container.stretch = true
    var viewport := SubViewport.new()
    viewport.size = Vector2i(900, 620)
    viewport.own_world_3d = true
    viewport.transparent_bg = true
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport_container.add_child(viewport)
    stage_stack.add_child(viewport_container)

    var world := Node3D.new()
    viewport.add_child(world)
    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 1.45, 4.4)
    camera.rotation.x = -0.102
    camera.fov = 42.0
    camera.current = true
    world.add_child(camera)

    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-28.0, -32.0, 0.0)
    key_light.light_energy = 1.35
    key_light.shadow_enabled = true
    world.add_child(key_light)
    var fill_light := OmniLight3D.new()
    fill_light.position = Vector3(-2.0, 2.0, 1.0)
    fill_light.light_color = Color(0.18, 0.42, 0.72)
    fill_light.light_energy = 1.1
    fill_light.omni_range = 6.0
    world.add_child(fill_light)
    var rim_light := OmniLight3D.new()
    rim_light.position = Vector3(2.0, 2.5, -1.0)
    rim_light.light_color = Color(0.9, 0.12, 0.16)
    rim_light.light_energy = 1.8
    rim_light.omni_range = 5.0
    world.add_child(rim_light)

    var floor := MeshInstance3D.new()
    var floor_mesh := PlaneMesh.new()
    floor_mesh.size = Vector2(8.0, 8.0)
    floor.mesh = floor_mesh
    floor.position.y = -0.04
    var floor_material := StandardMaterial3D.new()
    floor_material.albedo_color = Color(0.025, 0.04, 0.055)
    floor_material.metallic = 0.42
    floor_material.roughness = 0.62
    floor_material.emission_enabled = true
    floor_material.emission = Color(0.12, 0.025, 0.035)
    floor_material.emission_energy_multiplier = 0.35
    floor.material_override = floor_material
    world.add_child(floor)

    # Cinematic holographic deployment platform beneath the operator.
    var podium_mesh := CylinderMesh.new()
    podium_mesh.top_radius = 1.08
    podium_mesh.bottom_radius = 1.08
    podium_mesh.height = 0.075
    podium_mesh.radial_segments = 64
    var podium := MeshInstance3D.new()
    podium.name = "OperatorDisplayPodium"
    podium.mesh = podium_mesh
    podium.position.y = 0.005
    var podium_material := StandardMaterial3D.new()
    podium_material.albedo_color = Color(0.035, 0.052, 0.072)
    podium_material.metallic = 0.78
    podium_material.roughness = 0.28
    podium_material.emission_enabled = true
    podium_material.emission = Color(0.035, 0.12, 0.19)
    podium_material.emission_energy_multiplier = 0.55
    podium.material_override = podium_material
    world.add_child(podium)

    var ring_specs := [
        {"name": "RedHoloRing", "radius": 1.42, "thickness": 0.025, "color": Color(0.95, 0.075, 0.12), "speed": 0.22},
        {"name": "BlueHoloRing", "radius": 1.62, "thickness": 0.012, "color": Color(0.08, 0.48, 0.92), "speed": -0.13}
    ]
    for spec in ring_specs:
        var ring_mesh := TorusMesh.new()
        ring_mesh.inner_radius = float(spec["radius"])
        ring_mesh.outer_radius = float(spec["radius"]) + float(spec["thickness"])
        ring_mesh.ring_segments = 8
        ring_mesh.rings = 96
        var ring := MeshInstance3D.new()
        ring.name = str(spec["name"])
        ring.mesh = ring_mesh
        ring.position.y = 0.052 if str(spec["name"]) == "RedHoloRing" else 0.058
        var ring_material := StandardMaterial3D.new()
        ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        ring_material.albedo_color = spec["color"]
        ring_material.emission_enabled = true
        ring_material.emission = spec["color"]
        ring_material.emission_energy_multiplier = 1.6
        ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        ring_material.albedo_color.a = 0.82
        ring.material_override = ring_material
        world.add_child(ring)
        var ring_tween := create_tween()
        ring_tween.set_loops()
        ring_tween.tween_property(ring, "rotation:y", TAU, 6.283 / absf(float(spec["speed"]))).as_relative()
        ring_tween.set_trans(Tween.TRANS_LINEAR)

    var operator_scene := load("res://soldier_human.glb") as PackedScene
    if operator_scene != null:
        var operator_model := operator_scene.instantiate()
        operator_model.position = Vector3(0.0, 0.0, 0.0)
        operator_model.scale = Vector3.ONE
        world.add_child(operator_model)
        var turn := create_tween()
        turn.set_loops()
        turn.tween_property(operator_model, "rotation:y", 0.12, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        turn.tween_property(operator_model, "rotation:y", -0.12, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    else:
        var missing := UIStyle.make_label("OPERATOR MODEL UNAVAILABLE", 14, Color(0.9, 0.25, 0.28))
        missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        stage_stack.add_child(missing)

    var stage_bottom := HBoxContainer.new()
    stage_bottom.add_child(UIStyle.make_label("LOADOUT  •  ASSAULT CLASS", 10, Color(0.68, 0.76, 0.86)))
    var bottom_spacer := Control.new()
    bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    stage_bottom.add_child(bottom_spacer)
    stage_bottom.add_child(UIStyle.make_label("WEAPON SLOT  01 / 02", 10, Color(0.86, 0.2, 0.25)))
    stage_stack.add_child(stage_bottom)
    box.add_child(stage)

    # Clearly labelled visual-only training loadout: these slots do not imply
    # inventory/equip functionality until the weapon inventory is connected.
    var loadout_strip := HBoxContainer.new()
    loadout_strip.add_theme_constant_override("separation", 8)
    loadout_strip.add_child(_loadout_slot("01  /  PRIMARY", "ASSAULT RIFLE", "TRAINING PRESET", Color(0.88, 0.20, 0.25)))
    loadout_strip.add_child(_loadout_slot("02  /  PRIMARY", "MARKSMAN RIFLE", "TRAINING PRESET", Color(0.20, 0.52, 0.88)))
    loadout_strip.add_child(_loadout_slot("03  /  SIDEARM", "SERVICE PISTOL", "TRAINING PRESET", Color(0.62, 0.70, 0.80)))
    box.add_child(loadout_strip)

    var map_strip := PanelContainer.new()
    map_strip.add_theme_stylebox_override("panel", UIStyle.box(Color(0.055, 0.075, 0.09), Color(0.22, 0.13, 0.16), 6))
    var map_row := HBoxContainer.new()
    map_row.add_theme_constant_override("separation", 10)
    map_strip.add_child(map_row)
    var map_info := VBoxContainer.new()
    map_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    map_info.add_child(_eyebrow("MAP 01  /  BIHAR"))
    map_info.add_child(UIStyle.make_label("PATNA  •  BIHTA  •  NALANDA  •  RAJGIR", 11, Color(0.76, 0.83, 0.91)))
    map_row.add_child(map_info)
    _map_region_option = OptionButton.new()
    _map_region_option.custom_minimum_size = Vector2(190, 42)
    _map_region_option.add_theme_font_size_override("font_size", 11)
    _map_region_option.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
    var map_regions := ["BIHTA", "PATNA", "VAISHALI", "NALANDA", "RAJGIR", "BODH_GAYA", "SASARAM", "ROHTAS"]
    var selected_index := 0
    for region in map_regions:
        var region_key := str(region).to_lower()
        var available: bool = region == "BIHTA" or ResourceLoader.exists("res://assets/maps/bihar/" + region_key + "_dem.png")
        if available:
            _map_region_option.add_item(region.replace("_", " "))
            _map_region_option.set_item_metadata(_map_region_option.item_count - 1, region)
            if str(GameSettings.selected_map_region) == region:
                selected_index = _map_region_option.item_count - 1
    _map_region_option.select(selected_index)
    _map_region_option.item_selected.connect(_on_map_region_selected)
    map_row.add_child(_map_region_option)
    map_row.add_child(UIStyle.make_label("OFFLINE TRAINING", 10, Color(0.86, 0.2, 0.25)))
    box.add_child(map_strip)
    return panel


func _loadout_slot(slot_name: String, weapon_name: String, detail: String, accent: Color) -> Control:
    var card := PanelContainer.new()
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.add_theme_stylebox_override("panel", UIStyle.box(Color(0.045, 0.058, 0.078, 0.98), Color(accent.r, accent.g, accent.b, 0.42), 6))
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 4)
    card.add_child(content)
    content.add_child(UIStyle.make_label(slot_name, 9, accent))
    content.add_child(UIStyle.make_label(weapon_name, 12, Color.WHITE))
    content.add_child(UIStyle.make_label(detail, 8, Color(0.55, 0.65, 0.76)))
    return card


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
    var deploy := _button("▶   DEPLOY  /  ENTER BATTLE", 0, 66, 17)
    deploy.add_theme_color_override("font_color", Color(1.0, 0.96, 0.94))
    deploy.add_theme_color_override("font_hover_color", Color.WHITE)
    deploy.pressed.connect(_on_deploy)
    box.add_child(deploy)
    var deploy_caption := UIStyle.make_label("12-SECOND STAGING  •  AIRCRAFT INSERTION", 9, Color(0.66, 0.73, 0.83))
    deploy_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(deploy_caption)
    var note := UIStyle.make_label("LOCAL BUILD  •  ONLINE MATCHMAKING NOT CONNECTED", 11, Color(0.58, 0.64, 0.72))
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


func _on_map_region_selected(index: int) -> void:
    if _map_region_option == null or index < 0 or index >= _map_region_option.item_count:
        return
    GameSettings.selected_map_region = str(_map_region_option.get_item_metadata(index))


func _on_deploy() -> void:
    if _deploying:
        return
    _deploying = true
    if _map_region_option != null and _map_region_option.selected >= 0:
        GameSettings.selected_map_region = str(_map_region_option.get_item_metadata(_map_region_option.selected))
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
    var viewport_width := get_viewport_rect().size.x
    var narrow := viewport_width < 900.0
    if is_instance_valid(_header_season):
        _header_season.visible = viewport_width >= 680.0
    if is_instance_valid(_header_wallet):
        _header_wallet.visible = viewport_width >= 500.0
    if is_instance_valid(_header_status):
        _header_status.visible = viewport_width >= 760.0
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
        tween.tween_property(panel, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.08 * [_profile_panel, _map_panel, _mode_panel].find(panel))
