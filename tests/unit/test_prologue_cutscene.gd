extends GutTest

const PROLOGUE_SCENE := preload("res://src/ui/menus/prologue_cutscene.tscn")
const ENDING_SCENE := preload("res://src/ui/menus/ending_cutscene.tscn")
const GAMEOVER_SCREEN_SCENE := preload("res://src/ui/menus/game_over_screen.tscn")
const DEFAULT_CONFIG := preload("res://src/data/configs/ui/prologue_config.tres")
const ENDING_CONFIG := preload("res://src/data/configs/ui/ending_config.tres")
const GAMEOVER_CONFIG := preload("res://src/data/configs/ui/gameover_config.tres")


class FakeLoader extends RefCounted:
	var requested: Array[String] = []
	var state_value: int = ResourceLoader.THREAD_LOAD_LOADED
	var progress_value: float = 1.0
	var packed_result: PackedScene = null

	func exists(_path: String) -> bool:
		return true

	func request(path: String) -> int:
		requested.append(path)
		return OK

	func status(_path: String) -> Dictionary:
		return {"state": state_value, "progress": progress_value}

	func get_packed(_path: String) -> PackedScene:
		return packed_result


class TestPrologueCutscene extends PrologueCutscene:
	var changed_packed: Array[PackedScene] = []
	var changed_direct: Array[String] = []
	var overlay_present_at_change: bool = false

	func _change_scene(packed: PackedScene) -> void:
		var tree := get_tree()
		overlay_present_at_change = tree != null and tree.root.get_node_or_null("IrisOverlay") != null
		changed_packed.append(packed)

	func _change_scene_direct(path: String) -> int:
		var tree := get_tree()
		overlay_present_at_change = tree != null and tree.root.get_node_or_null("IrisOverlay") != null
		changed_direct.append(path)
		return OK


func after_each() -> void:
	var tree := get_tree()
	if tree != null and tree.root != null:
		for child in tree.root.get_children():
			if child is IrisOverlay and is_instance_valid(child):
				child.free()


func _make_slide(id_name: StringName, text: String, dur: float = 4.0, blackout: float = 0.0) -> PrologueSlide:
	var s := PrologueSlide.new()
	s.id = id_name
	s.caption = text
	s.duration = dur
	s.typewriter_cps = 20.0
	s.fade_in = 0.4
	s.fade_out = 0.4
	s.end_blackout_seconds = blackout
	s.end_flash_alpha = 0.9 if blackout > 0.0 else 0.0
	return s


func _make_config(slides: Array[PrologueSlide]) -> PrologueConfig:
	var cfg := PrologueConfig.new()
	cfg.enabled = true
	cfg.slides = slides
	cfg.fade_to_game_seconds = 0.0
	return cfg


func test_default_config_has_four_storyboard_slides() -> void:
	assert_not_null(DEFAULT_CONFIG, "prologue_config.tres harus dapat dimuat")
	assert_true(DEFAULT_CONFIG.enabled)
	assert_eq(DEFAULT_CONFIG.slides.size(), 4)
	assert_eq(DEFAULT_CONFIG.slides[0].id, &"storm")
	assert_eq(DEFAULT_CONFIG.slides[1].id, &"cockpit")
	assert_eq(DEFAULT_CONFIG.slides[2].id, &"dive")
	assert_eq(DEFAULT_CONFIG.slides[3].id, &"wreckage")
	for slide in DEFAULT_CONFIG.slides:
		assert_true(
			slide.background_texture != null or slide.foreground_texture != null,
			"Slide prolog %s harus punya gambar background atau foreground" % String(slide.id)
		)
	assert_not_null(DEFAULT_CONFIG.slides[0].subject_texture, "storm harus punya subject_texture (pesawat)")
	assert_not_null(DEFAULT_CONFIG.slides[1].foreground_texture, "cockpit harus punya foreground_texture")
	assert_not_null(DEFAULT_CONFIG.slides[2].subject_texture, "dive harus punya subject_texture (pesawat)")


func test_sequencer_plays_through_slides_and_blackout() -> void:
	var s1 := _make_slide(&"a", "Halo", 2.0, 0.5)
	var s2 := _make_slide(&"b", "Dunia", 1.5, 0.0)
	var seq := PrologueSequencer.new()
	var started: Array[int] = []
	var done_flags: Array[bool] = []
	seq.slide_started.connect(func(i: int) -> void: started.append(i))
	seq.finished.connect(func(skipped: bool) -> void: done_flags.append(skipped))

	seq.setup(_make_config([s1, s2]))
	assert_eq(seq.current_index(), 0)
	assert_eq(started, [0])

	# Lewati durasi slide 1 -> masuk fase blackout
	seq.tick(2.0)
	assert_true(seq.is_in_blackout(), "Harus masuk blackout setelah durasi slide 1 habis")
	assert_gt(seq.end_flash_strength(), 0.0, "Kilatan benturan harus aktif di awal blackout")

	# Selesaikan blackout -> pindah ke slide 2
	seq.tick(0.5)
	assert_false(seq.is_in_blackout())
	assert_eq(seq.current_index(), 1)
	assert_eq(started, [0, 1])

	# Selesaikan slide 2 -> selesai tanpa skip
	seq.tick(1.5)
	assert_true(seq.is_finished())
	assert_eq(done_flags, [false])


func test_sequencer_advance_input_reveals_caption_first_then_next_slide() -> void:
	var s1 := _make_slide(&"a", "Kalimat cukup panjang", 5.0)
	var s2 := _make_slide(&"b", "Slide dua", 5.0)
	var seq := PrologueSequencer.new()
	seq.setup(_make_config([s1, s2]))

	assert_eq(seq.visible_caption_chars(), 0)
	# Input pertama langsung membuka seluruh teks, belum pindah slide
	seq.advance_input()
	assert_eq(seq.current_index(), 0)
	assert_eq(seq.visible_caption_chars(), s1.caption.length())

	# Input kedua pindah ke slide berikutnya
	seq.advance_input()
	assert_eq(seq.current_index(), 1)


func test_sequencer_skip_respects_skip_enabled() -> void:
	var cfg := _make_config([_make_slide(&"a", "A", 5.0)])
	cfg.skip_enabled = false
	var seq := PrologueSequencer.new()
	seq.setup(cfg)
	seq.skip_all()
	assert_false(seq.is_finished(), "Skip tidak boleh jalan saat skip_enabled = false")

	cfg.skip_enabled = true
	seq.skip_all()
	assert_true(seq.is_finished())
	assert_true(seq.was_skipped())


func test_cutscene_switches_from_polygon_fallback_to_custom_textures() -> void:
	var s1 := _make_slide(&"storm", "Badai", 5.0)
	s1.fx_preset = PrologueSlide.FxPreset.STORM

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8, 1.0))
	var tex := ImageTexture.create_from_image(img)

	var s2 := _make_slide(&"custom", "Gambar sendiri", 5.0)
	s2.background_texture = tex
	s2.subject_texture = tex

	var scene := PROLOGUE_SCENE.instantiate() as PrologueCutscene
	scene.config = _make_config([s1, s2])
	scene.loader = FakeLoader.new()
	add_child_autofree(scene)

	# Slide 1: tanpa texture -> polygon fallback tampil, TextureRect sembunyi
	var bg_fallback := scene.get_node("Stage/BackgroundHolder/BgFallback") as Control
	var bg_tex := scene.get_node("Stage/BackgroundHolder/BgTexture") as TextureRect
	var subj_fallback := scene.get_node("Stage/SubjectHolder/SubjectFallback") as Control
	var subj_tex := scene.get_node("Stage/SubjectHolder/SubjectTexture") as TextureRect
	assert_true(bg_fallback.visible)
	assert_false(bg_tex.visible)
	assert_true(subj_fallback.visible)
	assert_false(subj_tex.visible)

	# Lompat ke Slide 2 (2x advance: buka teks lalu next slide)
	scene.get_sequencer().advance_input()
	scene.get_sequencer().advance_input()
	assert_false(bg_fallback.visible)
	assert_true(bg_tex.visible)
	assert_eq(bg_tex.texture, tex)
	assert_false(subj_fallback.visible)
	assert_true(subj_tex.visible)
	assert_eq(subj_tex.texture, tex)


func test_ending_config_has_four_storyboard_slides() -> void:
	assert_not_null(ENDING_CONFIG, "ending_config.tres harus dapat dimuat")
	assert_true(ENDING_CONFIG.enabled)
	assert_eq(ENDING_CONFIG.slides.size(), 4)
	assert_eq(ENDING_CONFIG.slides[0].id, &"ending_flare")
	assert_eq(ENDING_CONFIG.slides[1].id, &"ending_ship")
	assert_eq(ENDING_CONFIG.slides[2].id, &"ending_sail_away")
	assert_eq(ENDING_CONFIG.slides[3].id, &"ending_sunrise")
	for slide in ENDING_CONFIG.slides:
		assert_not_null(slide.background_texture, "Slide ending %s harus punya background_texture" % String(slide.id))
	assert_not_null(ENDING_CONFIG.slides[0].subject_texture, "ending_flare harus punya subject_texture")
	assert_not_null(ENDING_CONFIG.slides[1].subject_texture, "ending_ship harus punya subject_texture")
	assert_not_null(ENDING_CONFIG.slides[2].foreground_texture, "ending_sail_away harus punya foreground_texture")


func test_endgame_hud_plays_ending_cutscene_then_reveals_victory_panel() -> void:
	var hud := EndgameHUD.new()
	hud.force_ending_cutscene_in_headless = true
	add_child_autofree(hud)

	hud.call(&"_on_victory")
	assert_true(hud.is_ending_cutscene_playing(), "Cutscene ending harus tampil saat victory")
	assert_false(hud.is_victory_visible(), "Panel Victory menunggu cutscene ending selesai")

	var cutscene := hud.get_ending_cutscene()
	assert_not_null(cutscene)
	assert_true(cutscene.overlay_mode)
	cutscene.get_sequencer().skip_all()

	assert_false(hud.is_ending_cutscene_playing(), "Cutscene ending ditutup setelah selesai/skip")
	assert_true(hud.is_victory_visible(), "Panel Victory tampil setelah cutscene ending selesai")


func test_gameover_config_has_three_storyboard_slides() -> void:
	assert_not_null(GAMEOVER_CONFIG, "gameover_config.tres harus dapat dimuat")
	assert_true(GAMEOVER_CONFIG.enabled)
	assert_eq(GAMEOVER_CONFIG.slides.size(), 3)
	assert_eq(GAMEOVER_CONFIG.slides[0].id, &"gameover_campfire")
	assert_eq(GAMEOVER_CONFIG.slides[1].id, &"gameover_ship_pass")
	assert_eq(GAMEOVER_CONFIG.slides[2].id, &"gameover_silent_island")
	for slide in GAMEOVER_CONFIG.slides:
		assert_not_null(slide.background_texture, "Slide gameover %s harus punya background_texture" % String(slide.id))
	assert_not_null(GAMEOVER_CONFIG.slides[1].subject_texture, "gameover_ship_pass harus punya subject_texture")


func test_game_over_screen_plays_cutscene_then_reveals_panel() -> void:
	var screen := GAMEOVER_SCREEN_SCENE.instantiate() as GameOverScreen
	screen.force_gameover_cutscene_in_headless = true
	add_child_autofree(screen)

	screen.show_screen()
	assert_true(screen.is_gameover_cutscene_playing(), "Cutscene Game Over harus tampil saat kematian ke-4")
	assert_false(screen.is_showing(), "Panel Game Over menunggu cutscene selesai")

	var cutscene := screen.get_gameover_cutscene()
	assert_not_null(cutscene)
	assert_true(cutscene.overlay_mode)
	cutscene.get_sequencer().skip_all()

	assert_false(screen.is_gameover_cutscene_playing(), "Cutscene Game Over ditutup setelah selesai/skip")
	assert_true(screen.is_showing(), "Panel Game Over tampil setelah cutscene selesai")


func test_prologue_shows_loading_bar_while_preloading_and_mounts_iris_overlay() -> void:
	var cfg := _make_config([_make_slide(&"storm", "Badai", 1.0)])
	cfg.fade_to_game_seconds = 0.2
	var dummy_packed := PackedScene.new()
	var stub := FakeLoader.new()
	stub.state_value = ResourceLoader.THREAD_LOAD_IN_PROGRESS
	stub.progress_value = 0.5
	stub.packed_result = dummy_packed

	var node := PROLOGUE_SCENE.instantiate()
	node.set_script(TestPrologueCutscene)
	var scene := node as TestPrologueCutscene
	scene.config = cfg
	scene.loader = stub
	add_child_autofree(scene)

	assert_eq(stub.requested, [cfg.next_scene_path], "preload main scene dimulai di _ready")

	# Selesaikan slide 1 -> masuk fase keluar + tampilkan loading bar.
	scene._process(1.1)
	var loading_box := scene.get_node("LoadingBox") as Control
	var loading_bar := scene.get_node("LoadingBox/LoadingBar") as ProgressBar
	assert_true(loading_box.visible, "LoadingBox tampil saat menunggu preload selesai")

	# Selama masih IN_PROGRESS, belum boleh pindah scene.
	scene._process(0.3)
	assert_eq(scene.changed_packed.size(), 0, "belum pindah scene selama THREAD_LOAD_IN_PROGRESS")
	assert_gt(loading_bar.value, 10.0, "loading bar bergerak mengikuti progres preload")

	# Preload selesai -> loading bar penuh lalu pasang IrisOverlay dan pindah scene.
	stub.state_value = ResourceLoader.THREAD_LOAD_LOADED
	stub.progress_value = 1.0
	scene._process(0.5)

	assert_eq(scene.changed_packed.size(), 1, "pindah scene tepat sekali setelah preload selesai")
	assert_eq(scene.changed_packed[0], dummy_packed)
	assert_true(scene.overlay_present_at_change, "IrisOverlay terpasang di root sebelum _change_scene")
	var overlay := get_tree().root.get_node_or_null("IrisOverlay") as IrisOverlay
	assert_not_null(overlay, "IrisOverlay aktif di root")
	await get_tree().process_frame
	assert_true(overlay.is_started(), "IrisOverlay mulai membuka setelah frame pertama scene baru")
