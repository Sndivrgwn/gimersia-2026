extends GutTest

const GAME_OVER_SCENE := preload("res://src/ui/menus/game_over_screen.tscn")


func test_starts_hidden_and_toggles() -> void:
	var screen := GAME_OVER_SCENE.instantiate() as GameOverScreen
	add_child_autofree(screen)
	assert_false(screen.is_showing(), "Layar harus tersembunyi saat siap")
	screen.show_screen()
	assert_true(screen.is_showing(), "show_screen harus menampilkan panel")
	screen.hide_screen()
	assert_false(screen.is_showing(), "hide_screen harus menyembunyikan panel")


func test_show_game_over_alias() -> void:
	var screen := GAME_OVER_SCENE.instantiate() as GameOverScreen
	add_child_autofree(screen)
	screen.show_game_over()
	assert_true(screen.is_showing(), "show_game_over harus menampilkan panel")


func test_buttons_emit_signals() -> void:
	var screen := GAME_OVER_SCENE.instantiate() as GameOverScreen
	add_child_autofree(screen)

	var restart_button := screen.get_node("%RestartButton") as Button
	var menu_button := screen.get_node("%MenuButton") as Button
	assert_not_null(restart_button, "Tombol Mulai Baru harus ada")
	assert_not_null(menu_button, "Tombol Menu Utama harus ada")
	assert_eq(restart_button.text, "MULAI BARU")
	assert_eq(menu_button.text, "MENU")

	watch_signals(screen)
	restart_button.pressed.emit()
	assert_signal_emitted(screen, "restart_requested")
	menu_button.pressed.emit()
	assert_signal_emitted(screen, "main_menu_requested")


func test_show_rescue_failed_uses_custom_wording() -> void:
	var screen := GAME_OVER_SCENE.instantiate() as GameOverScreen
	add_child_autofree(screen)
	screen.show_rescue_failed()
	assert_true(screen.is_showing(), "show_rescue_failed harus menampilkan panel")
	var title_label := screen.get_node("%Title") as Label
	assert_eq(title_label.text, GameOverScreen.RESCUE_FAILED_TITLE)
	assert_eq(screen.get_detail_text(), GameOverScreen.RESCUE_FAILED_DETAIL)
	var timeout_cfg := ResourceLoader.load(GameOverScreen.GAMEOVER_TIMEOUT_CONFIG_PATH) as PrologueConfig
	assert_not_null(timeout_cfg, "Config cutscene timeout harus bisa di-load")
	assert_eq(timeout_cfg.slides.size(), 3)
