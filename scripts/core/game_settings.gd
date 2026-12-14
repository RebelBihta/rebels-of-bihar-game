extends Node
## Global settings and input-map registration (autoload name: GameSettings).
## Saved to user://settings.cfg

const SAVE_PATH := "user://settings.cfg"
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]

var graphics_quality: int = 1
var master_volume: float = 0.8
var sfx_volume: float = 0.85
var music_volume: float = 0.65
var ambient_volume: float = 0.28
var mouse_sensitivity: float = 0.15  # degrees per pixel
var touch_sensitivity: float = 0.20  # degrees per pixel
var force_touch_controls: bool = false


func _ready() -> void:
    _register_inputs()
    load_settings()
    apply_all()


func uses_touch_controls() -> bool:
    return force_touch_controls or OS.has_feature("mobile") \
        or OS.has_feature("web_android") or OS.has_feature("web_ios")


func apply_all() -> void:
    apply_graphics()
    set_master_volume(master_volume)
    set_sfx_volume(sfx_volume)
    set_music_volume(music_volume)
    set_ambient_volume(ambient_volume)


func set_quality(level: int) -> void:
    graphics_quality = clampi(level, 0, 2)
    apply_graphics()


func apply_graphics() -> void:
    var vp := get_viewport()
    var shadow_sizes := [1024, 2048, 4096]
    match graphics_quality:
        0:
            vp.msaa_3d = Viewport.MSAA_DISABLED
        1:
            vp.msaa_3d = Viewport.MSAA_2X
        _:
            vp.msaa_3d = Viewport.MSAA_4X
    # 3D resolution scaling is not available in the Compatibility renderer.
    if str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility")) != "gl_compatibility":
        var scales := [0.75, 0.9, 1.0]
        vp.scaling_3d_scale = scales[graphics_quality]
    RenderingServer.directional_shadow_atlas_set_size(shadow_sizes[graphics_quality], true)


func set_master_volume(value: float) -> void:
    master_volume = clampf(value, 0.0, 1.0)
    _set_audio_bus_volume("Master", master_volume)


func set_sfx_volume(value: float) -> void:
    sfx_volume = clampf(value, 0.0, 1.0)
    _set_audio_bus_volume("SFX", sfx_volume)
    _set_audio_bus_volume("UI", sfx_volume)


func set_music_volume(value: float) -> void:
    music_volume = clampf(value, 0.0, 1.0)
    _set_audio_bus_volume("Music", music_volume)


func set_ambient_volume(value: float) -> void:
    ambient_volume = clampf(value, 0.0, 1.0)
    _set_audio_bus_volume("Ambient", ambient_volume)


func _set_audio_bus_volume(bus_name: String, value: float) -> void:
    var index := AudioServer.get_bus_index(bus_name)
    if index >= 0:
        AudioServer.set_bus_mute(index, value <= 0.001)
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


func save_settings() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("graphics", "quality", graphics_quality)
    cfg.set_value("audio", "master", master_volume)
    cfg.set_value("audio", "sfx", sfx_volume)
    cfg.set_value("audio", "music", music_volume)
    cfg.set_value("audio", "ambient", ambient_volume)
    cfg.set_value("controls", "mouse_sens", mouse_sensitivity)
    cfg.set_value("controls", "touch_sens", touch_sensitivity)
    cfg.set_value("controls", "force_touch", force_touch_controls)
    cfg.save(SAVE_PATH)


func load_settings() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return
    graphics_quality = clampi(int(cfg.get_value("graphics", "quality", graphics_quality)), 0, 2)
    master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
    sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
    music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
    ambient_volume = clampf(float(cfg.get_value("audio", "ambient", ambient_volume)), 0.0, 1.0)
    mouse_sensitivity = float(cfg.get_value("controls", "mouse_sens", mouse_sensitivity))
    touch_sensitivity = float(cfg.get_value("controls", "touch_sens", touch_sensitivity))
    force_touch_controls = bool(cfg.get_value("controls", "force_touch", force_touch_controls))


func _register_inputs() -> void:
    _key("move_forward", KEY_W)
    _key("move_forward", KEY_UP)
    _key("move_back", KEY_S)
    _key("move_back", KEY_DOWN)
    _key("move_left", KEY_A)
    _key("move_left", KEY_LEFT)
    _key("move_right", KEY_D)
    _key("move_right", KEY_RIGHT)
    _key("jump", KEY_SPACE)
    _key("sprint", KEY_SHIFT)
    _key("crouch", KEY_C)
    _key("crouch", KEY_CTRL)
    _key("pause", KEY_ESCAPE)
    _key("reload", KEY_R)
    _key("weapon_slot_1", KEY_1)
    _key("weapon_slot_2", KEY_2)
    _key("weapon_pistol", KEY_3)
    _key("weapon_next", KEY_Q)
    _key("interact", KEY_E)
    _key("inventory", KEY_TAB)
    _key("backpack", KEY_B)
    _key("start_drop", KEY_F)
    _key("deploy_parachute", KEY_G)
    _mouse_button("fire", MOUSE_BUTTON_LEFT)


func _key(action: String, keycode: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var ev := InputEventKey.new()
    ev.physical_keycode = keycode
    InputMap.action_add_event(action, ev)


func _mouse_button(action: String, button: int) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var ev := InputEventMouseButton.new()
    ev.button_index = button
    InputMap.action_add_event(action, ev)
