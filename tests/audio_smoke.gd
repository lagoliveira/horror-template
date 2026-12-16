extends SceneTree
## Smoke test for placeholder audio and the basic mix (S1-05).
##
## Run with:
##   godot --headless --path . --script res://tests/audio_smoke.gd
##
## Covers: registered UI, SFX, music, and ambience streams, active
## menu/gameplay loops and ambience, Music/SFX/UI/Ambience buses existing and not
## muted, routing of SoundManager's internal players, and the footstep stream in
## the Player's AudioComponent. Exits with code 0 on success and 1 on the first
## failure.
##
## Subjective audibility and the final mix balance require manual listening; this
## test guarantees the wiring and the technical limits of the mix.

const EXPECTED_UI_SOUNDS: Array[StringName] = [
	&"ui_confirm", &"ui_cancel", &"ui_pause", &"ui_resume",
]
const EXPECTED_MUSIC_TRACKS: Array[StringName] = [
	&"menu", &"gameplay", &"game_over", &"ending",
]
const EXPECTED_SFX_SOUNDS: Array[StringName] = [
	&"interaction_focus",
	&"item_pickup",
	&"gate_transition",
	&"death_stinger",
	&"ending_stinger",
]
const EXPECTED_AMBIENCE_TRACKS: Array[StringName] = [
	&"menu", &"sector_01", &"sector_02",
]
const LOOPING_TRACKS: Array[StringName] = [&"menu", &"gameplay"]
const EXPECTED_BUSES: Array[StringName] = [&"Music", &"SFX", &"UI", &"Ambience"]


var _sound_manager: Node
var _event_bus: Node
var _failed: bool = false


func _initialize() -> void:
	_sound_manager = root.get_node_or_null("SoundManager")
	_event_bus = root.get_node_or_null("EventBus")

	_check(_sound_manager != null, "SoundManager available")
	_check(_event_bus != null, "EventBus available")
	_run()


func _run() -> void:
	# One frame ensures autoload _ready has already loaded the placeholders.
	await process_frame

	var ui_sounds: Dictionary = _sound_manager.get("ui_sounds")
	var music_tracks: Dictionary = _sound_manager.get("music_tracks")
	var sfx_sounds: Dictionary = _sound_manager.get("sfx_sounds")
	var ambience_tracks: Dictionary = _sound_manager.get("ambience_tracks")

	_check_streams(ui_sounds, music_tracks, sfx_sounds, ambience_tracks)
	_check_item_evidence(sfx_sounds)
	_check_buses()
	await _check_routing(ui_sounds, music_tracks, sfx_sounds, ambience_tracks)
	_check_player_scene()
	_check_game_listener()
	_stop_audio()

	# The mixer discards playbacks on the next frame; without this, immediate
	# shutdown reports streams/playbacks still in use.
	await process_frame
	await process_frame

	if _failed:
		quit(1)
		return

	print("OK: audio S1-05 validated")
	quit(0)


## Checks that all expected IDs have a non-null stream with duration, and that
## the menu/gameplay tracks and ambience are looping.
func _check_streams(
	ui_sounds: Dictionary,
	music_tracks: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	for sound_id in EXPECTED_UI_SOUNDS:
		var stream: AudioStream = ui_sounds.get(sound_id)
		_check(stream != null, "UI registered: %s" % sound_id)
		_check(
			stream != null and stream.get_length() > 0.0,
			"UI has duration: %s" % sound_id
		)

	for sound_id in EXPECTED_SFX_SOUNDS:
		var stream: AudioStream = sfx_sounds.get(sound_id)
		_check(stream != null, "SFX registered: %s" % sound_id)
		_check(
			stream != null and stream.get_length() > 0.0,
			"SFX has duration: %s" % sound_id
		)

	for context in EXPECTED_MUSIC_TRACKS:
		var stream: AudioStream = music_tracks.get(context)
		_check(stream != null, "track registered: %s" % context)
		_check(
			stream != null and stream.get_length() > 0.0,
			"track has duration: %s" % context
		)

	for context in LOOPING_TRACKS:
		_check_looping(music_tracks.get(context), "track", context)

	for ambience_id in EXPECTED_AMBIENCE_TRACKS:
		var stream: AudioStream = ambience_tracks.get(ambience_id)
		_check(stream != null, "ambience registered: %s" % ambience_id)
		_check_looping(stream, "ambience", ambience_id)


## Checks that pickup no longer uses the generic chime and uses the diegetic
## paper/tape sound (item as evidence).
func _check_item_evidence(sfx_sounds: Dictionary) -> void:
	var stream: AudioStream = sfx_sounds.get(&"item_pickup")
	_check(stream != null, "pickup has a registered stream")

	_check(
		stream != null and stream.resource_path.ends_with("sfx_item_evidence_01.wav"),
		"pickup uses the evidence sound (paper/tape)"
	)


## Checks that the stream is a WAV with loop enabled.
func _check_looping(stream: AudioStream, label: String, id: StringName) -> void:
	_check(stream is AudioStreamWAV, "%s is WAV: %s" % [label, id])

	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		_check(
			wav.loop_mode != AudioStreamWAV.LOOP_DISABLED,
			"%s looping: %s" % [label, id]
		)


## Checks that game buses exist, are not muted, have audible volume within the
## basic mix, and send to Master.
func _check_buses() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	_check(master == 0, "Master bus exists")
	_check(not AudioServer.is_bus_mute(master), "Master bus is not muted")

	for bus_name in EXPECTED_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		_check(index >= 0, "bus exists: %s" % bus_name)

		if index < 0:
			continue

		_check(not AudioServer.is_bus_mute(index), "bus is not muted: %s" % bus_name)
		_check(
			AudioServer.get_bus_send(index) == &"Master",
			"bus sends to Master: %s" % bus_name
		)

		var volume_db := AudioServer.get_bus_volume_db(index)
		_check(
			volume_db > -24.0 and volume_db <= 0.0,
			"audible volume: %s (%.1f dB)" % [bus_name, volume_db]
		)


## Checks internal player routing and context switching via EventBus.
func _check_routing(
	ui_sounds: Dictionary,
	music_tracks: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	var music_player := _sound_manager.get_node_or_null("MusicPlayer") as AudioStreamPlayer
	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer

	_check(
		_sound_manager.process_mode == Node.PROCESS_MODE_ALWAYS,
		"SoundManager processes during pause"
	)
	_check(music_player != null, "MusicPlayer created")
	_check(ui_player != null, "UIPlayer created")

	if music_player == null or ui_player == null:
		return

	_check(music_player.bus == &"Music", "MusicPlayer on Music bus")
	_check(ui_player.bus == &"UI", "UIPlayer on UI bus")

	_event_bus.emit_signal("ui_sound_requested", &"ui_confirm")
	_check(
		ui_player.stream == ui_sounds.get(&"ui_confirm"),
		"UI routes ui_confirm to UIPlayer"
	)

	_event_bus.emit_signal("music_context_changed", &"menu")
	_check(
		music_player.stream == music_tracks.get(&"menu"),
		"menu context routes the menu track"
	)

	_event_bus.emit_signal("music_context_changed", &"gameplay")
	_check(
		music_player.stream == music_tracks.get(&"gameplay"),
		"gameplay context switches the track"
	)

	_event_bus.emit_signal("music_context_changed", &"contexto_inexistente")
	_check(music_player.stream == null, "unknown context clears the track")

	await _check_music_duck(music_player)
	_check_sfx_pool(sfx_sounds)
	_check_ambience(ambience_tracks)
	_check_edge_cases(ui_sounds, sfx_sounds, ambience_tracks)


## Checks temporary music ducking used by the signature moment.
func _check_music_duck(music_player: AudioStreamPlayer) -> void:
	_sound_manager.call("set_music_context", &"gameplay")
	music_player.volume_db = 0.0
	_sound_manager.call("duck_music", -10.0, 0.8)
	await create_timer(0.25).timeout
	_check(
		music_player.volume_db <= -8.0,
		"music duck lowers volume"
	)
	await create_timer(0.8).timeout
	_check(
		is_equal_approx(music_player.volume_db, 0.0),
		"music duck restores volume"
	)


## Checks that the SFX pool exists on the SFX bus and receives global one-shots.
func _check_sfx_pool(sfx_sounds: Dictionary) -> void:
	var sfx_player := _sound_manager.get_node_or_null("SfxPlayer1") as AudioStreamPlayer

	_check(sfx_player != null, "SfxPlayer1 created")

	if sfx_player == null:
		return

	_check(sfx_player.bus == &"SFX", "SfxPlayer1 on SFX bus")
	_sound_manager.call("play_sfx", &"item_pickup")
	_check(
		sfx_player.stream == sfx_sounds.get(&"item_pickup"),
		"SFX routes item_pickup to the pool"
	)


## Checks the ambience player pair and loop switching with crossfade.
func _check_ambience(ambience_tracks: Dictionary) -> void:
	var player_a := _sound_manager.get_node_or_null("AmbiencePlayerA") as AudioStreamPlayer
	var player_b := _sound_manager.get_node_or_null("AmbiencePlayerB") as AudioStreamPlayer

	_check(player_a != null, "AmbiencePlayerA created")
	_check(player_b != null, "AmbiencePlayerB created")

	if player_a == null or player_b == null:
		return

	_check(player_a.bus == &"Ambience", "AmbiencePlayerA on Ambience bus")
	_check(player_b.bus == &"Ambience", "AmbiencePlayerB on Ambience bus")

	_sound_manager.call("set_ambience", &"sector_01")
	_check(
		player_a.stream == ambience_tracks.get(&"sector_01"),
		"sector 01 ambience occupies the first player"
	)

	_sound_manager.call("set_ambience", &"sector_02")
	_check(
		player_b.stream == ambience_tracks.get(&"sector_02"),
		"sector 02 ambience occupies the second player"
	)


## Edge cases: unknown IDs are ignored without altering current state, and
## repeating the active ambience does not restart the loop.
func _check_edge_cases(
	ui_sounds: Dictionary,
	sfx_sounds: Dictionary,
	ambience_tracks: Dictionary,
) -> void:
	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer
	var sfx_player := _sound_manager.get_node_or_null("SfxPlayer1") as AudioStreamPlayer
	var ambience_b := _sound_manager.get_node_or_null("AmbiencePlayerB") as AudioStreamPlayer

	if ui_player != null:
		_event_bus.emit_signal("ui_sound_requested", &"ui_inexistente")
		_check(
			ui_player.stream == ui_sounds.get(&"ui_confirm"),
			"unknown UI does not switch the stream"
		)

	if sfx_player != null:
		_sound_manager.call("play_sfx", &"sfx_inexistente")
		_check(
			sfx_player.stream == sfx_sounds.get(&"item_pickup"),
			"unknown SFX does not switch the stream"
		)

	# Repeating the active ID must not restart or reload the loop.
	_sound_manager.call("set_ambience", &"sector_02")
	if ambience_b != null:
		_check(
			ambience_b.stream == ambience_tracks.get(&"sector_02"),
			"repeating active ambience preserves the stream"
		)
		_check(
			is_equal_approx(ambience_b.volume_db, 0.0),
			"repeating active ambience preserves the volume"
		)

	# Unknown ID turns off the ambience layer without error.
	_sound_manager.call("set_ambience", &"setor_inexistente")
	_check(_sound_manager.get("_ambience_active") == -1, "unknown ambience turns off the layer")


## Checks the footstep stream exported by AudioComponent and the 3D player's bus
## in the Player scene, without depending on initializing the whole character.
func _check_player_scene() -> void:
	var packed := load("res://scenes/player/player.tscn") as PackedScene
	_check(packed != null, "player.tscn loads")

	if packed == null:
		return

	var player := packed.instantiate()
	var audio_component := player.get_node_or_null("Components/AudioComponent")
	var footstep_player := player.get_node_or_null("Components/FootstepPlayer") as AudioStreamPlayer3D

	_check(audio_component != null, "AudioComponent exists")
	_check(footstep_player != null, "FootstepPlayer exists")

	if audio_component != null:
		var footstep_stream: AudioStream = audio_component.get("footstep_stream")
		_check(footstep_stream != null, "AudioComponent has footstep stream")

		audio_component.call("on_initialized")
		_check(
			footstep_player != null and footstep_player.stream == footstep_stream,
			"AudioComponent injects the stream into FootstepPlayer"
		)

	if footstep_player != null:
		_check(footstep_player.bus == &"SFX", "FootstepPlayer on SFX bus")

	player.free()


## Checks that the game's 3D listener is the Player camera, and not a fixed
## AudioListener3D in the map. A fixed listener would make all positional sound
## be heard from the origin, neither following the player nor rotating with the
## camera.
func _check_game_listener() -> void:
	var packed := load("res://scenes/main/game.tscn") as PackedScene
	_check(packed != null, "game.tscn loads")

	if packed == null:
		return

	var game := packed.instantiate()
	_check(
		_find_audio_listener(game) == null,
		"game.tscn does not override the 3D listener with a fixed AudioListener3D"
	)

	var camera := game.get_node_or_null("Player/CameraRig/Camera3D") as Camera3D
	_check(camera != null, "game.tscn has the Player camera")
	_check(camera != null and camera.current, "Player camera is the 3D listener")
	game.free()


## Looks for an AudioListener3D anywhere in the instantiated tree.
func _find_audio_listener(node: Node) -> AudioListener3D:
	if node is AudioListener3D:
		return node as AudioListener3D

	for child in node.get_children():
		var found := _find_audio_listener(child)

		if found != null:
			return found

	return null


## Stops playback before exiting so no playbacks/streams are left alive when
## the SceneTree shuts down.
func _stop_audio() -> void:
	_sound_manager.call("stop_music")
	_sound_manager.call("set_ambience", &"")

	var ui_player := _sound_manager.get_node_or_null("UIPlayer") as AudioStreamPlayer

	if ui_player != null:
		ui_player.stop()
		ui_player.stream = null


## Records the result; failures use push_error to appear in the runner log.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
		return

	_failed = true
	push_error("FAIL: " + message)
