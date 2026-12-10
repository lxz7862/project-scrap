class_name ScrapSound
extends Node

const EFFECTS := ["step", "land", "metal", "boost", "pulse", "blade", "cannon", "explode",
	"swap", "hurt", "ui", "tell", "salvage", "success", "failure", "parry", "rail", "missile",
	"cryo", "arc", "warp", "jumppad", "laser", "core_break", "smuggle"]
const SECTOR_TRACKS := {
	"SEC-01": "sortie", "SEC-02": "sec02_viaduct", "SEC-03": "sec03_cryo",
	"SEC-04": "sec04_convoy", "SEC-05": "sec05_orbital",
}
const WEAPON_EFFECTS := {
	"plasma_lance": "rail", "rail_repeater": "rail", "back_rail": "rail", "drake_siege": "rail",
	"cryo_lance": "cryo", "micro_missile": "missile", "orbital_funnel": "missile",
}

var tracks: Dictionary = {}
var clips: Dictionary = {}
var music: AudioStreamPlayer
var channels: Array[AudioStreamPlayer] = []
var song := ""
var cursor := 0
var silent := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	silent = DisplayServer.get_name() == "headless"
	var music_bus := ensure_bus("Music")
	var effects_bus := ensure_bus("SFX")
	for key in ["hangar", "boss", "boss_apex"] + SECTOR_TRACKS.values():
		var track := load("res://assets/audio/%s.wav" % key) as AudioStreamWAV
		if track != null:
			tracks[key] = track
	for key in EFFECTS:
		clips[key] = load("res://assets/audio/%s.wav" % key) as AudioStreamWAV
	music = AudioStreamPlayer.new()
	music.bus = AudioServer.get_bus_name(music_bus)
	music.volume_db = -1.5
	add_child(music)
	for i in range(12):
		var channel := AudioStreamPlayer.new()
		channel.bus = AudioServer.get_bus_name(effects_bus)
		channel.volume_db = -3.0
		add_child(channel)
		channels.append(channel)

static func sector_track(mission: ScrapMission) -> String:
	return SECTOR_TRACKS.get(mission.code, "sortie")

static func boss_track(mission: ScrapMission) -> String:
	return "boss_apex" if mission.code in ["SEC-04", "SEC-05"] else "boss"

static func weapon_effect(base_id: String, fallback: String) -> String:
	return WEAPON_EFFECTS.get(base_id, fallback)

func ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	return index

func apply(level_music: float, level_sfx: float, level_master := 1.0) -> void:
	volume("Master", level_master)
	volume("Music", level_music)
	volume("SFX", level_sfx)

func volume(key: String, value: float) -> void:
	var index := AudioServer.get_bus_index(key)
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))

func play_music(key: String) -> void:
	if song == key or not tracks.has(key):
		return
	song = key
	music.stream = tracks[key]
	if not silent:
		music.play()

func play_effect(key: String, pitch := 1.0) -> void:
	if silent or not clips.has(key) or channels.is_empty():
		return
	var channel := channels[cursor]
	cursor = (cursor + 1) % channels.size()
	channel.stream = clips[key]
	channel.pitch_scale = pitch
	channel.play()


func stop_audio() -> void:
	music.stop()
	for channel in channels:
		channel.stop()
