extends Node
## Plays sound effects and music by name. An autoload so music keeps playing
## across screens and any script can ask for a sound without owning players.
## To change which file a sound uses, edit the maps below.

## Used twice: the hero's hurt clang, and pitched down for a BREAK.
const CLANG: AudioStream = preload("res://assets/audio/sfx/kenney_rpg_audio/metal_pot_1.ogg")
const SFX: Dictionary = {
	&"swap": preload("res://assets/audio/sfx/kenney_interface_sounds/click_002.ogg"),
	&"pop": preload("res://assets/audio/sfx/kenney_interface_sounds/glass_002.ogg"),
	&"strike": preload("res://assets/audio/sfx/kenney_rpg_audio/knife_slice.ogg"),
	&"frost": preload("res://assets/audio/sfx/kenney_interface_sounds/glass_004.ogg"),
	&"thorn": preload("res://assets/audio/sfx/kenney_rpg_audio/chop.ogg"),
	&"heal": preload("res://assets/audio/sfx/kenney_interface_sounds/confirmation_002.ogg"),
	&"exp": preload("res://assets/audio/sfx/kenney_rpg_audio/handle_coins.ogg"),
	&"hurt": CLANG,
	&"garbage_warn": preload("res://assets/audio/sfx/kenney_interface_sounds/error_008.ogg"),
	&"garbage_land": preload("res://assets/audio/sfx/kenney_rpg_audio/drop_leather.ogg"),
	&"counter": preload("res://assets/audio/sfx/kenney_interface_sounds/maximize_006.ogg"),
	&"break": CLANG,
	&"menu_move": preload("res://assets/audio/sfx/kenney_interface_sounds/tick_002.ogg"),
	&"menu_select": preload("res://assets/audio/sfx/kenney_interface_sounds/select_002.ogg"),
	&"menu_back": preload("res://assets/audio/sfx/kenney_interface_sounds/back_001.ogg"),
	&"enemy_down": preload("res://assets/audio/music/kenney_music_jingles/jingle_8bit_03.ogg"),
	&"level_up": preload("res://assets/audio/music/kenney_music_jingles/jingle_8bit_05.ogg"),
	&"stage_start": preload("res://assets/audio/music/kenney_music_jingles/jingle_8bit_11.ogg"),
	&"stage_clear": preload("res://assets/audio/music/kenney_music_jingles/jingle_8bit_00.ogg"),
	&"stage_fail": preload("res://assets/audio/music/kenney_music_jingles/jingle_8bit_13.ogg"),
}
const MUSIC: Dictionary = {
	&"title": preload("res://assets/audio/music/juhani_junkala/title.ogg"),
	&"stage_1": preload("res://assets/audio/music/juhani_junkala/level_1.ogg"),
	&"stage_2": preload("res://assets/audio/music/juhani_junkala/level_2.ogg"),
	&"stage_3": preload("res://assets/audio/music/juhani_junkala/level_3.ogg"),
	&"victory": preload("res://assets/audio/music/juhani_junkala/ending.ogg"),
}
const VOICES: int = 8
## The same effect won't restart sooner than this, so a burst of orbs is one
## crisp sound instead of a wall of noise.
const REPEAT_GAP: float = 0.06

var current_music: StringName = &""

var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _music: AudioStreamPlayer
var _last_played: Dictionary = {}


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_voices.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)
	for key: StringName in MUSIC:
		var stream: AudioStreamOggVorbis = MUSIC[key]
		stream.loop = key != &"victory"


func _exit_tree() -> void:
	stop_all()


func play(sfx: StringName, pitch: float = 1.0) -> void:
	var stream: AudioStream = SFX.get(sfx)
	if stream == null:
		push_warning("Unknown sound: %s" % sfx)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sfx, -1.0)) < REPEAT_GAP:
		return
	_last_played[sfx] = now
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	p.stream = stream
	p.pitch_scale = pitch
	p.play()


## Starts a music track, unless it's already the one playing.
func play_music(track: StringName) -> void:
	if track == current_music and _music.playing:
		return
	var stream: AudioStream = MUSIC.get(track)
	if stream == null:
		push_warning("Unknown music: %s" % track)
		return
	current_music = track
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	current_music = &""
	_music.stop()


## Stops every sound and the music, releasing their playbacks.
func stop_all() -> void:
	for p in _voices:
		p.stop()
		p.stream = null
	stop_music()
	_music.stream = null
