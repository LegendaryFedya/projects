extends Node

## Global audio: looping music, pooled one-shot SFX and persisted volumes.

const MUSIC := {
    "menu": "res://assets/audio/music/menu.wav",
    "game": "res://assets/audio/music/game.wav",
}
const SFX := {
    "click": "res://assets/audio/sfx/click.wav",
    "jump": "res://assets/audio/sfx/jump.wav",
    "rocket": "res://assets/audio/sfx/rocket.wav",
    "coin": "res://assets/audio/sfx/coin.wav",
    "powerup": "res://assets/audio/sfx/powerup.wav",
    "stomp": "res://assets/audio/sfx/stomp.wav",
    "death": "res://assets/audio/sfx/death.wav",
    "gameover": "res://assets/audio/sfx/gameover.wav",
}
const SAVE_PATH := "user://porojump_audio.cfg"
const SFX_VOICES := 6

var music_volume: float = 0.45
var sfx_volume: float = 0.8

var _music: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _voice_index: int = 0
var _current_track: String = ""

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _music = AudioStreamPlayer.new()
    _music.name = "Music"
    add_child(_music)
    for i in SFX_VOICES:
        var player := AudioStreamPlayer.new()
        player.name = "Sfx%d" % i
        add_child(player)
        _voices.append(player)
    _load()
    _apply_volumes()

func stop_music() -> void:
    _current_track = ""
    _music.stop()
    _music.stream = null

func _exit_tree() -> void:
    stop_music()
    for voice in _voices:
        voice.stop()
        voice.stream = null

func play_music(track: String) -> void:
    if track == _current_track or not MUSIC.has(track):
        return
    var stream := load(MUSIC[track]) as AudioStreamWAV
    if stream == null:
        return
    _current_track = track
    _make_loop(stream)
    _music.stream = stream
    _music.play()

func play_sfx(name: String) -> void:
    if not SFX.has(name):
        return
    var stream := load(SFX[name]) as AudioStream
    if stream == null:
        return
    var player := _voices[_voice_index]
    _voice_index = (_voice_index + 1) % _voices.size()
    player.stream = stream
    player.play()

func set_music_volume(value: float) -> void:
    music_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save()

func set_sfx_volume(value: float) -> void:
    sfx_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save()

func _apply_volumes() -> void:
    _music.volume_db = _to_db(music_volume)
    for voice in _voices:
        voice.volume_db = _to_db(sfx_volume)

func _to_db(value: float) -> float:
    return -80.0 if value <= 0.001 else linear_to_db(value)

func _make_loop(stream: AudioStreamWAV) -> void:
    if stream.loop_mode == AudioStreamWAV.LOOP_FORWARD:
        return
    stream.loop_begin = 0
    stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD

func _load() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        music_volume = clampf(float(config.get_value("audio", "music", music_volume)), 0.0, 1.0)
        sfx_volume = clampf(float(config.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)

func _save() -> void:
    var config := ConfigFile.new()
    config.load(SAVE_PATH)
    config.set_value("audio", "music", music_volume)
    config.set_value("audio", "sfx", sfx_volume)
    config.save(SAVE_PATH)
