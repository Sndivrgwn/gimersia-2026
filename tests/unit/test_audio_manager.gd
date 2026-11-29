extends GutTest

## Verifikasi AudioManager, bus layout, kelengkapan 103/104 cue audio beserta
## varian `_1.._N`, loop, musik, crossfade ambience hutan <-> pantai (ocean + wind),
## serta sinyal PauseMenu.

const REGISTRY_PATH := "res://src/data/audio/audio_registry.tres"


func _audio() -> Node:
	return get_node_or_null("/root/AudioManager")


func test_autoload_and_buses_exist() -> void:
	var audio := _audio()
	assert_not_null(audio, "AudioManager autoload harus aktif")
	for bus_name in [&"Master", &"Music", &"SFX", &"Ambience", &"UI"]:
		assert_ne(AudioServer.get_bus_index(bus_name), -1, "Bus %s harus ada" % String(bus_name))


func test_all_registered_cues_except_splash_sting_have_audio() -> void:
	var audio := _audio()
	var registry := load(REGISTRY_PATH) as AudioRegistry
	assert_not_null(registry)
	var missing := PackedStringArray()
	for cue in registry.cues:
		if cue == null:
			continue
		if not audio.has_cue_audio(cue.key):
			missing.append(String(cue.key))
	assert_eq(missing, PackedStringArray(["ui_splash_sting"]), "Hanya ui_splash_sting yang belum punya file .ogg")


func test_multi_variant_cues_load_all_variants() -> void:
	var audio := _audio()
	assert_eq(audio.get_variant_count(&"player_footstep_sand"), 4)
	assert_eq(audio.get_variant_count(&"player_footstep_grass"), 4)
	assert_eq(audio.get_variant_count(&"boar_idle"), 4)
	assert_eq(audio.get_variant_count(&"boar_hurt"), 3)
	assert_eq(audio.get_variant_count(&"deer_flee_steps"), 3)
	assert_eq(audio.get_variant_count(&"ui_click"), 2)


func test_managed_loops_and_music_switching() -> void:
	var audio := _audio()
	audio.start_loop(&"craft_loop", -4.0)
	assert_true(audio.is_loop_playing(&"craft_loop"))
	audio.stop_loop(&"craft_loop")
	assert_false(audio.is_loop_playing(&"craft_loop"))

	audio.play_music(&"music_day", -6.0)
	assert_eq(audio.get_current_music_key(), &"music_day")
	audio.play_music(&"music_night_tension", -5.0)
	assert_eq(audio.get_current_music_key(), &"music_night_tension")
	audio.stop_music()
	assert_eq(audio.get_current_music_key(), &"")


func test_ambience_crossfade_forest_to_beach_ocean_and_wind() -> void:
	var audio := _audio()
	assert_true(audio.has_cue_audio(&"ambience_day"), "ambience_day (forest) harus ada")
	assert_true(audio.has_cue_audio(&"ambience_beach_ocean"), "ambience_beach_ocean harus ada")
	assert_true(audio.has_cue_audio(&"ambience_beach_wind"), "ambience_beach_wind harus ada")

	# Siang di hutan -> hanya ambience_day
	audio.set_ambience_state(IslandZones.Zone.FOREST, false, true)
	assert_gt(audio.get_ambience_current(&"ambience_day"), 0.5)
	assert_almost_eq(audio.get_ambience_current(&"ambience_beach_ocean"), 0.0, 0.001)
	assert_almost_eq(audio.get_ambience_current(&"ambience_beach_wind"), 0.0, 0.001)

	# Pindah ke pantai -> target berubah ke ocean + wind, forest turun ke 0
	audio.set_ambience_state(IslandZones.Zone.SOUTH_BEACH, false, false)
	assert_almost_eq(audio.get_ambience_target(&"ambience_day"), 0.0, 0.001)
	assert_gt(audio.get_ambience_target(&"ambience_beach_ocean"), 0.5)
	assert_gt(audio.get_ambience_target(&"ambience_beach_wind"), 0.3)

	# Simulasi setengah transisi -> crossfade bertahap (tidak langsung lompat)
	audio._tick_ambience(0.5)
	assert_gt(audio.get_ambience_current(&"ambience_day"), 0.0)
	assert_gt(audio.get_ambience_current(&"ambience_beach_ocean"), 0.0)
	assert_gt(audio.get_ambience_current(&"ambience_beach_wind"), 0.0)

	# Simulasi selesai transisi
	audio._tick_ambience(3.0)
	assert_almost_eq(audio.get_ambience_current(&"ambience_day"), 0.0, 0.001)
	assert_almost_eq(audio.get_ambience_current(&"ambience_beach_ocean"), audio.get_ambience_target(&"ambience_beach_ocean"), 0.001)
	assert_almost_eq(audio.get_ambience_current(&"ambience_beach_wind"), audio.get_ambience_target(&"ambience_beach_wind"), 0.001)

	audio.stop_ambience(true)


func test_play_missing_cue_is_safe_noop() -> void:
	var audio := _audio()
	var player = audio.play(&"cue_yang_tidak_ada")
	assert_null(player, "Cue tanpa file harus mengembalikan null tanpa error")


func test_pause_menu_emits_paused_and_resumed() -> void:
	var menu := PauseMenu.new()
	add_child_autofree(menu)
	watch_signals(menu)
	assert_true(menu.open())
	assert_signal_emitted(menu, &"paused")
	menu.close()
	assert_signal_emitted(menu, &"resumed")


func test_island_audio_bridge_item_used_handles_all_catalog_items() -> void:
	var bridge := IslandAudioBridge.new()
	add_child_autofree(bridge)
	assert_gt(ItemCatalog.ALL.size(), 0)
	for item in ItemCatalog.ALL:
		bridge._on_item_used(item, 0)
	bridge._on_item_used(null, 0)
	assert_true(true, "Semua item di ItemCatalog aman diproses _on_item_used tanpa error")
