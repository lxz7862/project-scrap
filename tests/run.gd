extends SceneTree

var failures := 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", description)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game_scene := load("res://scenes/main.tscn") as PackedScene
	check(game_scene != null, "the game has a runnable main scene")
	if game_scene == null:
		quit(1)
		return
	var game = game_scene.instantiate()
	game.profile_path = "user://scrap-integration-%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	root.add_child(game)
	await process_frame
	check(game.screen == "title", "launch reaches the title")
	for id in ["hangar", "sortie", "boss"]:
		var track: AudioStreamWAV = game.audio.tracks[id]
		check(track.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s music loops forward" % id)
		check(is_equal_approx(float(track.loop_end) / track.mix_rate, track.get_length()), "%s music loops after its complete score" % id)
	game.show_settings()
	game.toggle_language()
	check(game.word("settings") == "Settings", "language settings refresh the UI")
	game.show_settings_parent()
	check(game.screen == "title", "settings return to the parent menu")
	# Use a real keyboard event for the title button and a joypad Start event in combat.
	await process_frame
	var accept := InputEventKey.new()
	accept.keycode = KEY_ENTER
	accept.physical_keycode = KEY_ENTER
	accept.pressed = true
	Input.parse_input_event(accept)
	accept = accept.duplicate()
	accept.pressed = false
	Input.parse_input_event(accept)
	await process_frame
	check(game.screen == "hangar", "keyboard activates the focused title button")
	check(game.profile.unlocked == ["pulse"], "new save starts with pulse rifle")
	game.launch()
	await physics_frame
	var battle = game.battle
	check(battle.player.weapon.id == "pulse", "launch equips saved weapon")
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	Input.parse_input_event(start)
	Input.flush_buffered_events()
	await process_frame
	check(game.screen == "pause" and paused, "joypad Start pauses the battle")
	start = start.duplicate()
	start.pressed = false
	Input.parse_input_event(start)
	Input.flush_buffered_events()
	await process_frame
	game.resume()
	battle.spawn_drop("blade", battle.player.position)
	check(battle.try_pickup(true), "field fitting accepts a nearby drop")
	check(battle.player.weapon.id == "blade", "field fitting changes current weapon")
	check(not battle.recovered.has("blade"), "field fitting consumes the drop")
	battle.spawn_drop("cannon", battle.player.position)
	check(battle.try_pickup(false), "recovery accepts a nearby drop")
	check(battle.recovered.has("cannon"), "recovery stages the blueprint")
	game.end_mission(false, battle.recovered, 40.0, 2)
	check(not game.profile.unlocked.has("cannon"), "failed sortie discards staged blueprints")
	await process_frame
	game.show_hangar()
	game.launch()
	battle = game.battle
	var cargo: Array[String] = ["cannon"]
	game.end_mission(true, cargo, 90.0, 7)
	check(game.profile.unlocked.has("cannon"), "successful extraction unlocks a staged blueprint")
	game.profile.equip("cannon")
	var reloaded := ScrapProfile.new()
	reloaded.path = game.profile_path
	reloaded.load_profile()
	check(reloaded.unlocked.has("cannon") and reloaded.selected == "cannon", "unlocked loadout survives reloading from disk")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	if failures == 0:
		print("GAME PASS: startup, loadout, field fitting, failure and durable recovery")
	quit(failures)
