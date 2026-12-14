extends Node
## Lightweight synthesized game audio. Designed to avoid harsh white-noise hiss,
## clipping, loop clicks and unbounded temporary playback nodes.

const SAMPLE_RATE := 22050
const REQUIRED_BUSES := ["Master", "Music", "SFX", "UI", "Ambient"]
const MAX_2D_PLAYERS := 10
const MAX_3D_PLAYERS := 18
var _streams: Dictionary = {}
var _ambience_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _music_tween: Tween
var _active_2d: Array[AudioStreamPlayer] = []
var _active_3d: Array[AudioStreamPlayer3D] = []
var _last_played_ms: Dictionary = {}

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for bus_name in REQUIRED_BUSES:
        if AudioServer.get_bus_index(bus_name) < 0:
            push_warning("Audio bus missing: " + bus_name)

func audio_self_test() -> Dictionary:
    var report := {}
    for bus_name in REQUIRED_BUSES:
        report["bus_" + bus_name] = AudioServer.get_bus_index(bus_name) >= 0
    for kind in ["ui_click", "footstep", "gunfire", "reload", "impact", "pickup", "zone_warning", "ambience", "lobby_music", "match_music", "victory_sting", "defeat_sting"]:
        report["stream_" + kind] = _get_stream(kind) != null
    return report

func set_bus_volume(bus_name: String, value: float) -> void:
    var index := AudioServer.get_bus_index(bus_name)
    if index >= 0:
        var amount := clampf(value, 0.0, 1.0)
        AudioServer.set_bus_mute(index, amount <= 0.001)
        AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.001)))

func play_sfx(kind: String) -> void:
    # Player footsteps are positional in the world; do not stack a second,
    # non-positional copy on top of enemy/player 3D footsteps.
    if kind == "footstep":
        return
    var stream := _get_stream(kind)
    if stream == null:
        return
    _prune_players()
    if _active_2d.size() >= MAX_2D_PLAYERS:
        var oldest: AudioStreamPlayer = _active_2d.pop_front() as AudioStreamPlayer
        if is_instance_valid(oldest):
            oldest.stop()
            oldest.queue_free()
    var player := AudioStreamPlayer.new()
    player.name = "SFX_" + kind
    player.stream = stream
    player.bus = "UI" if kind == "ui_click" else "SFX"
    player.volume_db = -5.0 if kind == "gunfire" else (-3.0 if kind == "impact" else 0.0)
    add_child(player)
    _active_2d.append(player)
    player.finished.connect(func() -> void:
        _active_2d.erase(player)
        if is_instance_valid(player):
            player.queue_free()
    )
    player.play()

func play_sfx_3d(kind: String, world_position: Vector3, max_distance: float = 24.0) -> void:
    var stream := _get_stream(kind)
    if stream == null:
        return
    _prune_players()
    if _active_3d.size() >= MAX_3D_PLAYERS:
        var oldest: AudioStreamPlayer3D = _active_3d.pop_front() as AudioStreamPlayer3D
        if is_instance_valid(oldest):
            oldest.stop()
            oldest.queue_free()
    var player := AudioStreamPlayer3D.new()
    player.name = "WorldSFX_" + kind
    player.stream = stream
    player.bus = "SFX"
    player.position = world_position
    player.max_distance = maxf(4.0, max_distance)
    player.unit_size = 4.0
    player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
    player.volume_db = -4.0 if kind == "gunfire" else (-7.0 if kind == "footstep" else -2.0)
    add_child(player)
    _active_3d.append(player)
    player.finished.connect(func() -> void:
        _active_3d.erase(player)
        if is_instance_valid(player):
            player.queue_free()
    )
    player.play()

func play_music(kind: String = "lobby") -> void:
    var stream_kind := "match_music" if kind == "match" else "lobby_music"
    if is_instance_valid(_music_player) and _music_player.playing and _music_player.stream == _get_stream(stream_kind):
        return
    stop_music()
    _music_player = AudioStreamPlayer.new()
    _music_player.name = "CinematicMusic_" + kind
    _music_player.stream = _get_stream(stream_kind)
    _music_player.bus = "Music"
    _music_player.volume_db = -36.0
    add_child(_music_player)
    _music_player.play()
    _music_tween = create_tween()
    _music_tween.tween_property(_music_player, "volume_db", -13.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func stop_music() -> void:
    if is_instance_valid(_music_tween):
        _music_tween.kill()
        _music_tween = null
    if is_instance_valid(_music_player):
        _music_player.stop()
        _music_player.queue_free()
        _music_player = null

func start_ambience() -> void:
    if is_instance_valid(_ambience_player) and _ambience_player.playing:
        return
    _ambience_player = AudioStreamPlayer.new()
    _ambience_player.name = "BihtaOutdoorAmbience"
    _ambience_player.stream = _get_stream("ambience")
    _ambience_player.bus = "Ambient"
    _ambience_player.volume_db = -12.0
    add_child(_ambience_player)
    _ambience_player.play()

func stop_ambience() -> void:
    if is_instance_valid(_ambience_player):
        _ambience_player.stop()
        _ambience_player.queue_free()
        _ambience_player = null

func _prune_players() -> void:
    _active_2d = _active_2d.filter(func(p): return is_instance_valid(p) and p.playing)
    _active_3d = _active_3d.filter(func(p): return is_instance_valid(p) and p.playing)

func _get_stream(kind: String) -> AudioStreamWAV:
    if not _streams.has(kind):
        _streams[kind] = _make_stream(kind)
    return _streams[kind] as AudioStreamWAV

func _make_stream(kind: String) -> AudioStreamWAV:
    var duration := 0.16
    var frames := 0
    var pcm := PackedByteArray()
    var frequency := 440.0
    match kind:
        "ui_click":
            duration = 0.055
            frequency = 920.0
        "footstep":
            duration = 0.105
            frequency = 78.0
        "gunfire":
            duration = 0.16
            frequency = 74.0
        "reload":
            duration = 0.30
            frequency = 430.0
        "impact":
            duration = 0.11
            frequency = 125.0
        "pickup":
            duration = 0.20
            frequency = 660.0
        "zone_warning":
            duration = 0.72
            frequency = 390.0
        "ambience":
            duration = 4.0
            frequency = 55.0
        "lobby_music":
            duration = 12.0
            frequency = 55.0
        "match_music":
            duration = 10.0
            frequency = 49.0
        "victory_sting":
            duration = 3.8
            frequency = 65.41
        "defeat_sting":
            duration = 2.8
            frequency = 46.25
        _:
            push_warning("Unknown procedural audio type: " + kind)
            return null
    frames = int(SAMPLE_RATE * duration)
    pcm.resize(frames * 2)
    for i in range(frames):
        var t := float(i) / float(SAMPLE_RATE)
        var p := float(i) / float(maxi(frames - 1, 1))
        var env := 1.0 - p
        var sample := 0.0
        match kind:
            "ui_click":
                env = sin(p * PI) * (1.0 - p) 
                sample = sin(TAU * (frequency - 260.0 * p) * t) * 0.30
            "footstep":
                env = pow(maxf(0.0, 1.0 - p), 2.2) * sin(p * PI)
                sample = (sin(TAU * frequency * t) * 0.55 + sin(TAU * 145.0 * t) * 0.18) * env
            "gunfire":
                env = exp(-p * 13.0)
                var body := sin(TAU * (frequency + 26.0 * (1.0 - p)) * t)
                var crack := sin(TAU * (1550.0 - 900.0 * p) * t) * exp(-p * 34.0)
                var low_thump := sin(TAU * 48.0 * t) * exp(-p * 19.0)
                sample = body * 0.22 * env + crack * 0.12 + low_thump * 0.24
            "reload":
                env = sin(p * PI) * (0.65 + 0.35 * sin(p * PI * 6.0))
                sample = (sin(TAU * frequency * t) * 0.20 + sin(TAU * 820.0 * t) * 0.08) * env
            "impact":
                env = exp(-p * 19.0)
                sample = (sin(TAU * frequency * t) * 0.32 + sin(TAU * 680.0 * t) * 0.08) * env
            "pickup":
                env = sin(p * PI) * (1.0 - p * 0.35)
                var sweep := lerpf(540.0, 1080.0, p)
                sample = sin(TAU * sweep * t) * 0.22 * env
            "zone_warning":
                env = 0.65 + 0.35 * sin(p * TAU * 2.0)
                sample = (sin(TAU * frequency * t) * 0.18 + sin(TAU * (frequency * 1.5) * t) * 0.08) * env
            "ambience":
                # Integer-cycle harmonics guarantee a click-free loop seam.
                sample = sin(TAU * 3.0 * p) * 0.055 + sin(TAU * 7.0 * p) * 0.022 + sin(TAU * 11.0 * p) * 0.012
            "lobby_music":
                # Original 80 BPM sci-fi orchestral pad with a restrained minor-key progression.
                var chord_index := mini(int(p * 4.0), 3)
                var chord_roots := [55.0, 65.41, 73.42, 49.0]
                var root_hz: float = chord_roots[chord_index]
                var chord_phase := fposmod(p * 4.0, 1.0)
                var edge := minf(chord_phase, 1.0 - chord_phase)
                var chord_fade := clampf(edge / 0.12, 0.0, 1.0)
                var chord_env := chord_fade * chord_fade * (3.0 - 2.0 * chord_fade)
                var pad := sin(TAU * root_hz * t) * 0.11
                pad += sin(TAU * root_hz * 1.5 * t) * 0.055
                pad += sin(TAU * root_hz * 2.0 * t) * 0.026
                var upper := sin(TAU * root_hz * 3.0 * t + 0.35) * 0.018
                var bass := sin(TAU * root_hz * 0.5 * t) * 0.12
                var pulse_env := pow(maxf(0.0, sin(TAU * 1.333 * t)), 8.0)
                var pulse := sin(TAU * 440.0 * t) * pulse_env * 0.018
                sample = (pad + upper + bass) * chord_env + pulse
            "match_music":
                # Tense, low-register pulse for the live battlefield; seamless loop.
                var beat := pow(maxf(0.0, sin(TAU * 2.0 * p * 10.0)), 5.0)
                var drone := sin(TAU * 49.0 * t) * 0.12 + sin(TAU * 73.42 * t) * 0.055
                var alarm := sin(TAU * 196.0 * t) * beat * 0.035
                var sub := sin(TAU * 36.7 * t) * 0.10
                sample = drone + alarm + sub
            "victory_sting":
                # Original rising heroic triad, then a warm sustained resolve.
                env = pow(maxf(0.0, 1.0 - p), 0.48)
                var rise := sin(TAU * lerpf(392.0, 587.33, p) * t)
                var fifth := sin(TAU * 783.99 * t) * 0.32
                var resolve := sin(TAU * 523.25 * t) * 0.25
                sample = (rise * 0.24 + fifth * 0.12 + resolve * 0.10) * env
            "defeat_sting":
                env = pow(maxf(0.0, 1.0 - p), 0.7)
                sample = (sin(TAU * 46.25 * t) * 0.24 + sin(TAU * 69.3 * t) * 0.12) * env
        sample = clampf(sample, -0.82, 0.82)
        pcm.encode_s16(i * 2, int(round(sample * 32767.0)))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = SAMPLE_RATE
    wav.stereo = false
    wav.data = pcm
    if kind == "ambience" or kind == "lobby_music" or kind == "match_music":
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = frames
    return wav

func shutdown_audio() -> void:
    stop_music()
    stop_ambience()
    for player in _active_2d:
        if is_instance_valid(player):
            player.stop()
            player.queue_free()
    for player in _active_3d:
        if is_instance_valid(player):
            player.stop()
            player.queue_free()
    _active_2d.clear()
    _active_3d.clear()
    for child in get_children():
        if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
            child.stop()
            # Shutdown runs during _exit_tree; queued frees may not be flushed
            # before headless CI exits, leaving AudioStreamPlaybackWAV in ObjectDB.
            child.free()
    _streams.clear()

func _exit_tree() -> void:
    shutdown_audio()
