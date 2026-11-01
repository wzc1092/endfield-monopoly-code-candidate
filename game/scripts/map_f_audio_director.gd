extends Node
## Runtime-only mixer. The autoload owns exactly two music players and six cues.
## Existing scene callers keep set_music/play_cue/set_enabled/set_volume_db.

const AUDIO_ROOT := "res://assets/audio/"
const MUSIC_FILES := {
    "wuling": "music_fangxing.ogg",
    "valley": "music_fangxing.ogg",
}
const CUE_FILES := {
    "ui_focus": "ui_focus.wav", "ui_confirm": "ui_confirm.wav",
    "ui_cancel": "ui_cancel.wav", "dice_roll": "dice_roll.wav",
    "dice_settle": "dice_settle.wav", "walk": "walk_step.wav",
    "buy": "buy_property.wav", "build": "build_property.wav",
    "rent": "collect_rent.wav", "deity": "deity_arrival.wav",
    "card": "card_cast.wav", "settlement": "settlement.wav",
}
const CUE_ALIASES := {
    "focus": "ui_focus", "confirm": "ui_confirm", "button_confirm": "ui_confirm",
    "cancel": "ui_cancel", "dice_rolling": "dice_roll", "dice_result": "dice_settle",
    "walk_step": "walk", "step": "walk", "buy_property": "buy",
    "purchase": "buy", "build_property": "build", "construction": "build",
    "collect_rent": "rent", "deity_arrival": "deity", "god_visit": "deity",
    "card_cast": "card", "card_play": "card", "game_over": "settlement",
}
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_UI := "UI"
const MUSIC_BASE_DB := -7.0
const MUSIC_DWELL_MS := 2000
const MUSIC_FADE_MS := 1200
const CONFIRM_DELAY_MS := 50
const ACTION_CONFIRM_WINDOW_MS := 150
const SUCCESS_CUES := ["buy", "build", "rent", "deity", "card", "settlement", "dice_settle"]
const CUE_COOLDOWN_MS := {
    "ui_focus": 140, "ui_confirm": 180, "ui_cancel": 180,
    "dice_roll": 550, "dice_settle": 350, "walk": 110,
    "buy": 700, "build": 700, "rent": 700, "deity": 1200,
    "card": 800, "settlement": 3000,
}
const CUE_GAIN_DB := {
    "ui_focus": -20.0, "ui_confirm": -12.0, "ui_cancel": -14.0,
    "dice_roll": -15.0, "dice_settle": -12.0, "walk": -15.0,
    "buy": -11.0, "build": -11.0, "rent": -14.0, "deity": -13.0,
    "card": -13.0, "settlement": -10.0,
}

var _music_players: Array[AudioStreamPlayer] = []
var _voices: Array[AudioStreamPlayer] = []
var _cue_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _music_paths: Dictionary = MUSIC_FILES.duplicate()
var _positions: Dictionary = {}
var _last_cue_ms: Dictionary = {}
var _last_group_ms: Dictionary = {}
var _cue_counts: Dictionary = {}
var _walk_variant := 0
var _music_start_count := 0
var _last_start_position := 0.0
var _enabled := true
var _volume_db := 0.0
var _music_volume_db := 0.0
var _sfx_volume_db := 0.0
var _requested_region := "wuling"
var _playing_region := ""
var _active_music := -1
var _fade_from := -1
var _fade_started_ms := -100000
var _last_switch_ms := -100000
var _last_action_ms := -100000
var _pending_confirm_ms := -1
var _gains := [0.0, 0.0]
var _ready_complete := false
var _missing_paths: Dictionary = {}

func _ready() -> void:
    # Exported test processes use the normal entry; Dummy never changes real audio settings.
    if AudioServer.get_driver_name() == "Dummy":
        AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
        print("TEST_AUDIO_DUMMY_MASTER_MUTED=" + str(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))))
    process_mode = Node.PROCESS_MODE_ALWAYS
    for bus_name in [BUS_MUSIC, BUS_SFX, BUS_UI]:
        if AudioServer.get_bus_index(bus_name) < 0:
            AudioServer.add_bus()
            var bus_index := AudioServer.bus_count - 1
            AudioServer.set_bus_name(bus_index, bus_name)
            AudioServer.set_bus_send(bus_index, "Master")
    for index in range(2):
        var music := AudioStreamPlayer.new()
        music.name = "BoardMusic%d" % index
        music.bus = BUS_MUSIC
        music.volume_db = -80.0
        add_child(music)
        _music_players.append(music)
    for index in range(6):
        var voice := AudioStreamPlayer.new()
        voice.name = "BoardCue%d" % index
        voice.bus = BUS_UI if index < 2 else BUS_SFX
        add_child(voice)
        _voices.append(voice)
    # No scene-tree/button hooks: navigation/focus is silent unless requested.
    _ready_complete = true
    _apply_bus_levels()
    if _enabled and not _requested_region.is_empty():
        _request_music()

func _process(_delta: float) -> void:
    if not _enabled or not _ready_complete:
        return
    var now := Time.get_ticks_msec()
    _advance_fade(now)
    if not _requested_region.is_empty():
        _request_music()
    if _pending_confirm_ms >= 0 and now >= _pending_confirm_ms:
        _pending_confirm_ms = -1
        if now - _last_action_ms >= ACTION_CONFIRM_WINDOW_MS:
            _play_cue_now("ui_confirm", now)

func play_cue(cue: String) -> void:
    if not _enabled or not _ready_complete:
        return
    var key := cue.strip_edges().to_lower()
    key = str(CUE_ALIASES.get(key, key))
    if not CUE_FILES.has(key):
        return
    var now := Time.get_ticks_msec()
    if key == "ui_confirm":
        # A specific success cue owns the action. Cover either call order.
        if now - _last_action_ms >= ACTION_CONFIRM_WINDOW_MS and _pending_confirm_ms < 0:
            _pending_confirm_ms = now + CONFIRM_DELAY_MS
        return
    if key in SUCCESS_CUES:
        _last_action_ms = now
        _pending_confirm_ms = -1
    elif key == "ui_cancel":
        _pending_confirm_ms = -1
    _play_cue_now(key, now)

func _play_cue_now(key: String, now: int) -> void:
    if now - int(_last_cue_ms.get(key, -100000)) < int(CUE_COOLDOWN_MS[key]):
        return
    var group := "economy" if key in ["buy", "build", "rent"] else key
    if group == "economy" and now - int(_last_group_ms.get(group, -100000)) < 650:
        return
    var stream := _get_cue_stream(key)
    if stream == null:
        return
    var bus_name := BUS_UI if key.begins_with("ui_") else BUS_SFX
    var voice: AudioStreamPlayer = null
    for candidate in _voices:
        if candidate.bus == bus_name and not candidate.playing:
            voice = candidate
            break
    # Ambient steps and rolling never cut across a meaningful outcome.
    if voice == null:
        if key in ["ui_focus", "walk", "dice_roll"]:
            return
        for candidate in _voices:
            if candidate.bus == bus_name:
                voice = candidate
                break
    if voice == null:
        return
    voice.stop()
    voice.stream = stream
    voice.volume_db = float(CUE_GAIN_DB[key])
    voice.play()
    _last_cue_ms[key] = now
    _last_group_ms[group] = now
    _cue_counts[key] = int(_cue_counts.get(key, 0)) + 1

func set_music(region: String) -> void:
    var key := region.strip_edges().to_lower()
    if key in ["武陵", "water_garden", "left"]:
        key = "wuling"
    elif key in ["谷地", "四号谷地", "industrial", "right"]:
        key = "valley"
    if not _music_paths.has(key):
        key = "wuling"
    _requested_region = key
    if _enabled and _ready_complete:
        _request_music()

func _request_music() -> void:
    var path := AUDIO_ROOT + str(_music_paths[_requested_region])
    # Identity is the stream path. Both cities intentionally share Fangxing.
    if _active_music >= 0 and str(_music_players[_active_music].get_meta("track_path", "")) == path and _music_players[_active_music].playing:
        _playing_region = _requested_region
        return
    var now := Time.get_ticks_msec()
    if _fade_from >= 0 or (_active_music >= 0 and now - _last_switch_ms < MUSIC_DWELL_MS):
        return
    if _missing_paths.has(path):
        return
    var stream := _get_music_stream(_requested_region)
    if stream == null:
        _missing_paths[path] = true
        return
    var target := 0 if _active_music < 0 else 1 - _active_music
    var incoming := _music_players[target]
    incoming.stop()
    incoming.stream = stream
    incoming.set_meta("track_path", path)
    var length := stream.get_length()
    var position := float(_positions.get(path, 0.0))
    if length > 0.0:
        position = fposmod(position, length)
    _last_start_position = position
    incoming.volume_db = -80.0
    incoming.play(position)
    _music_start_count += 1
    _fade_from = _active_music
    _active_music = target
    _playing_region = _requested_region
    _fade_started_ms = now
    _last_switch_ms = now
    _gains[target] = 0.0
    if _fade_from < 0:
        # Initial playback uses the same smooth fade, from silence.
        _fade_from = -2
    _advance_fade(now)

func _advance_fade(now: int) -> void:
    if _fade_from == -1 or _active_music < 0:
        return
    var fraction := clampf(float(now - _fade_started_ms) / float(MUSIC_FADE_MS), 0.0, 1.0)
    _gains[_active_music] = sin(fraction * PI * 0.5)
    if _fade_from >= 0:
        _gains[_fade_from] = cos(fraction * PI * 0.5)
    _apply_music_gains()
    if fraction >= 1.0:
        if _fade_from >= 0:
            _remember_and_stop(_fade_from)
        _fade_from = -1

func _remember_and_stop(index: int) -> void:
    var player := _music_players[index]
    var path := str(player.get_meta("track_path", ""))
    if player.playing and not path.is_empty():
        _positions[path] = player.get_playback_position()
    player.stop()
    _gains[index] = 0.0
    player.volume_db = -80.0

func set_enabled(enabled: bool) -> void:
    if enabled == _enabled:
        return
    _enabled = enabled
    if not _ready_complete:
        return
    _pending_confirm_ms = -1
    if not enabled:
        _stop_players()
        for voice in _voices:
            voice.stop()
    elif not _requested_region.is_empty():
        _request_music()

func set_volume_db(db: float) -> void:
    _volume_db = clampf(db, -60.0, 6.0)
    _apply_bus_levels()

func set_music_volume_db(db: float) -> void:
    _music_volume_db = clampf(db, -60.0, 6.0)
    _apply_bus_levels()

func set_sfx_volume_db(db: float) -> void:
    _sfx_volume_db = clampf(db, -60.0, 6.0)
    _apply_bus_levels()

func get_audio_settings() -> Dictionary:
    return {"audio_enabled": _enabled, "audio_volume_db": _volume_db,
        "music_volume_db": _music_volume_db, "sfx_volume_db": _sfx_volume_db}

func _apply_bus_levels() -> void:
    if not _ready_complete:
        return
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MUSIC), _volume_db + _music_volume_db)
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_SFX), _volume_db + _sfx_volume_db)
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_UI), _volume_db + _sfx_volume_db)

func _apply_music_gains() -> void:
    for index in range(_music_players.size()):
        var gain: float = float(_gains[index])
        _music_players[index].volume_db = MUSIC_BASE_DB + linear_to_db(gain) if gain > 0.0001 else -80.0

func stop_music() -> void:
    _requested_region = ""
    if _ready_complete:
        _stop_players()

func _stop_players() -> void:
    for index in range(_music_players.size()):
        _remember_and_stop(index)
    _active_music = -1
    _fade_from = -1
    _playing_region = ""

func _exit_tree() -> void:
    _pending_confirm_ms = -1
    _stop_players()
    for voice in _voices:
        voice.stop()
    _ready_complete = false

func get_debug_state() -> Dictionary:
    var playing := 0
    for player in _music_players:
        if player.playing:
            playing += 1
    return {"music_players": _music_players.size(), "playing_music": playing,
        "music_starts": _music_start_count, "active_path": "" if _active_music < 0 else str(_music_players[_active_music].get_meta("track_path", "")),
        "requested_region": _requested_region, "gains": _gains.duplicate(),
        "positions": _positions.duplicate(), "last_start_position": _last_start_position,
        "cue_counts": _cue_counts.duplicate(), "pending_confirm": _pending_confirm_ms >= 0}

func _get_cue_stream(key: String) -> AudioStream:
    if _cue_cache.has(key):
        return _cue_cache[key] as AudioStream
    var path := AUDIO_ROOT + str(CUE_FILES[key])
    if key == "walk":
        path = AUDIO_ROOT + "walk_step_%d.wav" % _walk_variant
        _walk_variant = (_walk_variant + 1) % 3
        if _cue_cache.has(path): return _cue_cache[path] as AudioStream
    if _missing_paths.has(path):
        return null
    if not ResourceLoader.exists(path):
        _missing_paths[path] = true
        push_warning("Board audio missing: " + path)
        return null
    var stream := load(path) as AudioStream
    if stream != null:
        _cue_cache[path if key == "walk" else key] = stream
    return stream

func _get_music_stream(region: String) -> AudioStream:
    var path := AUDIO_ROOT + str(_music_paths[region])
    if _music_cache.has(path):
        return _music_cache[path] as AudioStream
    if not ResourceLoader.exists(path):
        push_warning("Board music missing: " + path)
        return null
    var source := load(path) as AudioStream
    if source == null:
        return null
    var stream := source.duplicate() as AudioStream
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(round(wav.get_length() * wav.mix_rate))
    elif stream is AudioStreamOggVorbis:
        (stream as AudioStreamOggVorbis).loop = true
    elif stream is AudioStreamMP3:
        (stream as AudioStreamMP3).loop = true
    _music_cache[path] = stream
    return stream
