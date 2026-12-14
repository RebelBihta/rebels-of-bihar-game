extends Node
## Runtime-generated original placeholder audio. No downloaded or copyrighted assets.

const SAMPLE_RATE := 22050
const REQUIRED_BUSES := ["Master", "Music", "SFX", "UI", "Ambient"]
var _streams: Dictionary = {}
var _ambience_player: AudioStreamPlayer

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for bus_name in REQUIRED_BUSES:
        if AudioServer.get_bus_index(bus_name) < 0:
            push_warning("Audio bus missing: " + bus_name)

func audio_self_test() -> Dictionary:
    var report := {}
    for bus_name in REQUIRED_BUSES:
        report[bus_name] = AudioServer.get_bus_index(bus_name) >= 0
    for kind in ["ui_click", "footstep", "gunfire", "reload", "impact", "pickup", "zone_warning", "ambience"]:
        report["stream_" + kind] = _get_stream(kind) != null
    return report

func set_bus_volume(bus_name: String, value: float) -> void:
    var index := AudioServer.get_bus_index(bus_name)
    if index >= 0:
        var amount := clampf(value, 0.0, 1.0)
        AudioServer.set_bus_mute(index, amount <= 0.001)
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.001)))

func play_sfx(kind: String) -> void:
    var stream := _get_stream(kind)
    if stream == null:
        return
    var player := AudioStreamPlayer.new()
    player.name = "SFX_" + kind
    player.stream = stream
    player.bus = "UI" if kind == "ui_click" else "SFX"
    add_child(player)
    player.finished.connect(func() -> void:
        if is_instance_valid(player):
            player.queue_free()
    )
    player.play()

func play_sfx_3d(kind: String, world_position: Vector3, max_distance: float = 24.0) -> void:
    var stream := _get_stream(kind)
    if stream == null:
        return
    var player := AudioStreamPlayer3D.new()
    player.name = "WorldSFX_" + kind
    player.stream = stream
    player.bus = "SFX"
    player.position = world_position
    player.max_distance = maxf(4.0, max_distance)
    player.unit_size = 3.0
    player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    add_child(player)
    player.finished.connect(func() -> void:
        if is_instance_valid(player):
            player.queue_free()
    )
    player.play()


func start_ambience() -> void:
    if is_instance_valid(_ambience_player) and _ambience_player.playing:
        return
    _ambience_player = AudioStreamPlayer.new()
    _ambience_player.name = "BihtaOutdoorAmbience"
    _ambience_player.stream = _get_stream("ambience")
    _ambience_player.bus = "Ambient"
    add_child(_ambience_player)
    _ambience_player.play()

func stop_ambience() -> void:
    if is_instance_valid(_ambience_player):
        _ambience_player.stop()
        _ambience_player.queue_free()
        _ambience_player = null

func _get_stream(kind: String) -> AudioStreamWAV:
    if not _streams.has(kind):
        _streams[kind] = _make_stream(kind)
    return _streams[kind] as AudioStreamWAV

func _make_stream(kind: String) -> AudioStreamWAV:
    var duration := 0.18
    var frequency := 440.0
    var noise_mix := 0.0
    var looped := false
    match kind:
        "ui_click":
            duration = 0.075
            frequency = 760.0
        "footstep":
            duration = 0.11
            frequency = 92.0
            noise_mix = 0.42
        "gunfire":
            duration = 0.19
            frequency = 68.0
            noise_mix = 0.82
        "reload":
            duration = 0.34
            frequency = 520.0
            noise_mix = 0.28
        "impact":
            duration = 0.12
            frequency = 155.0
            noise_mix = 0.65
        "pickup":
            duration = 0.22
            frequency = 660.0
        "zone_warning":
            duration = 0.62
            frequency = 330.0
        "ambience":
            duration = 2.0
            frequency = 58.0
            noise_mix = 0.12
            looped = true
        _:
            push_warning("Unknown procedural audio type: " + kind)
            return null
    var frames := int(SAMPLE_RATE * duration)
    var pcm := PackedByteArray()
    pcm.resize(frames * 2)
    var phase := 0.0
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(kind)
    for i in range(frames):
        var progress := float(i) / float(maxi(frames - 1, 1))
        var envelope := 1.0 - progress
        if kind == "ui_click" or kind == "pickup":
            envelope = minf(1.0, progress * 18.0) * (1.0 - progress)
        elif kind == "zone_warning":
            envelope = 0.75 + 0.25 * sin(progress * PI * 4.0)
        elif looped:
            envelope = 0.55 + 0.12 * sin(progress * TAU * 3.0)
        phase += TAU * frequency * (1.0 - progress * (0.18 if kind == "gunfire" else 0.0)) / float(SAMPLE_RATE)
        var tone := sin(phase)
        var noise := rng.randf_range(-1.0, 1.0)
        var sample := (tone * (1.0 - noise_mix) + noise * noise_mix) * envelope
        if kind == "footstep":
            sample *= sin(progress * PI)
        elif kind == "reload":
            sample *= 0.65 + 0.35 * sin(progress * PI * 7.0)
        pcm.encode_s16(i * 2, int(round(clampf(sample * 0.34, -1.0, 1.0) * 32767.0)))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = SAMPLE_RATE
    wav.stereo = false
    wav.data = pcm
    if looped:
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = frames
    return wav

func shutdown_audio() -> void:
    # Stop both 2D and 3D playback nodes before releasing generated WAV data.
    # World footsteps and gunfire use AudioStreamPlayer3D, which must be
    # explicitly detached and freed as well as ordinary AudioStreamPlayers.
    for child in get_children():
        if child is AudioStreamPlayer:
            var audio_2d := child as AudioStreamPlayer
            audio_2d.stop()
            audio_2d.stream = null
            remove_child(audio_2d)
            audio_2d.free()
        elif child is AudioStreamPlayer3D:
            var audio_3d := child as AudioStreamPlayer3D
            audio_3d.stop()
            audio_3d.stream = null
            remove_child(audio_3d)
            audio_3d.free()
    _ambience_player = null
    _streams.clear()


func _exit_tree() -> void:
    # Godot exits can bypass the test-only teardown path. Release active
    # playback and generated WAV streams whenever the autoload leaves the tree.
    shutdown_audio()
