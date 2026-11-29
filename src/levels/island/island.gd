extends Node2D

const ScreenFade := preload("res://src/ui/fx/screen_fade.gd")

## Fade masuk singkat; sisa transisi dibawa zoom-out -> zoom-in kamera
## (`CameraFeel`), jadi pemain bisa main lebih cepat.
const INTRO_FADE_TIME := 0.28
const DEATH_SCREEN_DELAY := 0.85

## Root scene pulau minimum.
##
## Clock tidak diurus di sini: autoload DayNightManager sudah `auto_start`
## (sama seperti practice1). Scene ini hanya menaruh pemain menghadap utara
## sesuai spec; arah hadap bukan state gameplay yang perlu disimpan.
##
## Wiring endgame/death juga di sini supaya tiap node tetap punya satu tugas:
## DeathController memiliki state kematian, DeathScreen hanya UI, RunController
## yang memindahkan scene.

@export var player_path: NodePath = ^"Player"
@export var start_facing: Vector2 = Vector2.UP

@onready var _death: DeathController = get_node_or_null("DeathController") as DeathController
@onready var _death_screen: DeathScreen = get_node_or_null("DeathScreen") as DeathScreen
@onready var _game_over_screen: GameOverScreen = get_node_or_null("GameOverScreen") as GameOverScreen
@onready var _run: RunController = get_node_or_null("RunController") as RunController
@onready var _endgame: EndgameController = get_node_or_null("EndgameController") as EndgameController
@onready var _endgame_hud: EndgameHUD = get_node_or_null("EndgameHUD") as EndgameHUD
@onready var _beacon: SignalBeacon = get_node_or_null("Beacon") as SignalBeacon

var _death_ui_pending: bool = false
## Fase simpan-lanjut: setelah game over/victory save dihapus, jangan buat lagi
## saat pemain menutup jendela.
var _save_disabled: bool = false


func _wire_hud() -> void:
	var spawner := find_child("NightSpawner", true, false)
	var quota := find_child("FaunaQuota", true, false)
	var death := find_child("DeathController", true, false)
	var endgame := find_child("EndgameController", true, false)
	var banner := find_child("NightBanner", true, false) as NightBanner
	if banner != null:
		banner.endgame = endgame
	var survival := find_child("NightSurvivalHUD", true, false) as NightSurvivalHUD
	if survival != null:
		survival.spawner = spawner
		survival.quota = quota
		if spawner != null:
			survival.scaling = spawner.get("scaling") as NightScalingConfig
	var recap := find_child("RespawnRecapHUD", true, false) as RespawnRecapHUD
	if death != null and recap != null and death.has_signal(&"debuff_applied"):
		death.debuff_applied.connect(recap.show_recap)
	var prof_hud := find_child("ProficiencyHUD", true, false) as ProficiencyHUD
	if death != null and prof_hud != null and death.has_signal(&"debuff_applied"):
		death.debuff_applied.connect(prof_hud.flash_rows)


## Mission 10: toast, angka damage, dan busur arah serangan (semua read-only).
func _wire_feedback_hud(player: Node) -> void:
	for node_name in ["ToastHUD", "DamageNumbers", "HitDirection"]:
		var hud := get_node_or_null(node_name)
		if hud != null and hud.has_method(&"bind_player"):
			hud.call(&"bind_player", player)


func _wire_chest_panel(player: Node) -> void:
	var panel := get_node_or_null("ChestPanel") as ChestPanel
	if panel == null or player == null:
		return
	panel.inventory = player.get_node_or_null("InventoryComponent") as InventoryComponent
	panel.player = player as Node2D
	panel.bag_panel = find_child("BagPanel", true, false)


## Mission 10: E pada stasiun membuka StationPanel (struktur dibangun belakangan).
func _wire_station_panel() -> void:
	var panel := get_node_or_null("StationPanel") as StationPanel
	if panel == null:
		return
	var camp := get_node_or_null("CampController") as CampController
	if camp == null:
		return
	if not camp.structure_built.is_connected(_on_station_structure_built):
		camp.structure_built.connect(_on_station_structure_built)
	for structure in camp.get_structures():
		_connect_station(panel, structure)


func _on_station_structure_built(_id: StringName) -> void:
	var panel := get_node_or_null("StationPanel") as StationPanel
	var camp := get_node_or_null("CampController") as CampController
	if panel == null or camp == null:
		return
	for structure in camp.get_structures():
		_connect_station(panel, structure)


func _connect_station(panel: StationPanel, structure: Node) -> void:
	# Hanya stasiun (2 argumen: station, interactor); peti punya sinyal 1 argumen.
	if structure == null or not structure.has_method(&"request_station_panel"):
		return
	if not structure.has_signal(&"interaction_requested"):
		return
	var callback := Callable(panel, &"open")
	if not structure.interaction_requested.is_connected(callback):
		structure.interaction_requested.connect(callback)


func _wire_pause_menu() -> void:
	var menu := get_node_or_null("PauseMenu") as PauseMenu
	if menu == null:
		return
	var names := ["BaseHUD", "FireStarterHUD", "BagPanel", "ChestPanel", "StationPanel", "DeathScreen", "GameOverScreen", "EndgameHUD"]
	var blockers: Array[Node] = []
	for node_name in names:
		var node := find_child(node_name, true, false)
		if node != null:
			blockers.append(node)
	menu.blockers = blockers
	var settings := get_node_or_null("SettingsService") as SettingsService
	var settings_panel := get_node_or_null("PauseMenu/SettingsPanel") as SettingsPanel
	var hint_manager := get_node_or_null("HintManager") as HintManager
	if settings != null:
		if settings_panel != null:
			settings_panel.setup(settings)
		if hint_manager != null:
			hint_manager.settings = settings
		_wire_hud_visibility(settings)


func _wire_hud_visibility(settings: SettingsService) -> void:
	var controller := get_node_or_null("HudVisibilityController") as HudVisibilityController
	if controller == null:
		controller = HudVisibilityController.new()
		controller.name = "HudVisibilityController"
		add_child(controller)
	controller.setup(self, settings)


func _ready() -> void:
	var player := get_node_or_null(player_path)
	if player != null:
		player.set("facing_direction", start_facing)
	_attach_world_visuals()
	_wire_endgame(player as Node2D)
	_wire_pause_menu()
	_wire_station_panel()
	_wire_chest_panel(player)
	_wire_hud()
	_wire_feedback_hud(player)
	_wire_save_hooks()
	_wire_quit_save()
	_wire_audio(player as Node2D)
	if SaveService.consume_pending_load():
		SaveService.load_island(self)
	UiSkin.apply_all(self)
	_play_intro_transition()


func _play_intro_transition() -> void:
	var tree := get_tree()
	var has_iris := tree != null and tree.root != null and tree.root.get_node_or_null("IrisOverlay") != null
	if not has_iris:
		ScreenFade.fade_in(self, Color(0.122, 0.082, 0.063, 1.0), INTRO_FADE_TIME)
	var viewport := get_viewport()
	var cam := viewport.get_camera_2d() if viewport != null else null
	if cam != null:
		var target_zoom := cam.zoom
		cam.zoom = target_zoom * 0.86
		var tween := create_tween()
		tween.tween_property(cam, "zoom", target_zoom, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _wire_audio(player: Node2D) -> void:
	if get_node_or_null("IslandAudioBridge") != null:
		return
	var bridge := IslandAudioBridge.new()
	bridge.name = "IslandAudioBridge"
	bridge.setup(self, player)
	add_child(bridge)


func _wire_save_hooks() -> void:
	var clock := get_node_or_null("/root/DayNightManager")
	if clock != null and clock.has_signal(&"day_started") and not clock.day_started.is_connected(_on_save_day_started):
		clock.day_started.connect(_on_save_day_started)
	var pause_menu := get_node_or_null("PauseMenu") as PauseMenu
	if pause_menu != null and not pause_menu.main_menu_requested.is_connected(_on_pause_main_menu):
		pause_menu.main_menu_requested.connect(_on_pause_main_menu)
	if _endgame != null and _endgame.has_signal(&"victory") and not _endgame.victory.is_connected(_on_run_victory):
		_endgame.victory.connect(_on_run_victory)


func _on_save_day_started(day: int) -> void:
	if day >= 2:
		SaveService.save_island(self)


func _on_pause_main_menu() -> void:
	SaveService.save_island(self)
	_on_main_menu_requested()


## Simpan tepat sebelum jendela ditutup. Tanpa ini, Continue memuat save terakhir
## dari awal hari (posisi & waktu lama) karena hanya day_started yang menyimpan.
func _wire_quit_save() -> void:
	var tree := get_tree()
	if tree == null:
		return
	tree.auto_accept_quit = false
	var root := tree.root
	if root != null and not root.close_requested.is_connected(_on_close_requested):
		root.close_requested.connect(_on_close_requested)


func _on_close_requested() -> void:
	save_before_quit()
	get_tree().quit()


## Simpan state saat ini (posisi pemain + fase/waktu) sebelum keluar. Dipisah
## dari handler OS supaya bisa diuji tanpa mematikan proses.
func save_before_quit(path: String = SaveService.SAVE_PATH, clock: Node = null) -> bool:
	if _save_disabled:
		return false
	return SaveService.save_island(self, path, clock)


func _exit_tree() -> void:
	# Scene berganti ke menu/restart: jangan biarkan hook quit menggantung.
	var tree := get_tree()
	if tree == null:
		return
	tree.auto_accept_quit = true
	var root := tree.root
	if root != null and root.close_requested.is_connected(_on_close_requested):
		root.close_requested.disconnect(_on_close_requested)


func _on_run_victory() -> void:
	SaveService.clear_save()
	_save_disabled = true


## Satu baris attach per slot world; tanpa art tidak ada yang berubah.
func _attach_world_visuals() -> void:
	var ground := get_node_or_null("Ground")
	if ground != null:
		VisualSlot.attach(ground, &"ground_forest", [ground.get_node_or_null("Forest")])
		VisualSlot.attach(ground, &"ground_south_beach", [ground.get_node_or_null("SouthBeach")])
		VisualSlot.attach(ground, &"ground_east_beach", [ground.get_node_or_null("EastBeach")])
		VisualSlot.attach(ground, &"ground_west_cliffs", [ground.get_node_or_null("WestCliffs")])
		VisualSlot.attach(ground, &"ground_river", [ground.get_node_or_null("River")])
		VisualSlot.attach(ground, &"ground_camp", [ground.get_node_or_null("Camp")])
	var wreckage := get_node_or_null("Wreckage")
	if wreckage != null and wreckage.get_node_or_null("Visual") != null:
		VisualSlot.attach(wreckage, &"plane_wreckage", [wreckage.get_node_or_null("Visual")])


func _wire_endgame(player: Node2D) -> void:
	if _run != null:
		_run.clock = get_node_or_null("/root/DayNightManager")

	if _endgame != null:
		_endgame.player = player
		_endgame.beacon = _beacon

	if _death != null:
		_death.player = player
		_death.died.connect(_on_player_died)

	if _death_screen != null:
		_death_screen.respawn_requested.connect(_on_respawn_requested)
		_death_screen.main_menu_requested.connect(_on_main_menu_requested)

	if _game_over_screen != null:
		_game_over_screen.restart_requested.connect(_on_restart_requested)
		_game_over_screen.main_menu_requested.connect(_on_main_menu_requested)

	if _endgame_hud != null:
		_endgame_hud.restart_requested.connect(_on_restart_requested)
		_endgame_hud.main_menu_requested.connect(_on_main_menu_requested)

	if _death != null and _death.game_over.is_connected(_on_game_over) == false:
		_death.game_over.connect(_on_game_over)


func _on_player_died(respawns_remaining: int) -> void:
	if respawns_remaining < 0:
		SaveService.clear_save()
		_save_disabled = true
	var tree := get_tree()
	if DisplayServer.get_name() == "headless" or tree == null:
		_death_ui_pending = false
		if respawns_remaining < 0:
			_show_game_over_ui()
		elif _death_screen != null:
			_death_screen.show_death(respawns_remaining)
		return
	_death_ui_pending = true
	var timer := tree.create_timer(DEATH_SCREEN_DELAY, true, false, true)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or not _death_ui_pending or _death == null or not _death.is_dead:
			return
		_death_ui_pending = false
		if respawns_remaining < 0:
			_show_game_over_ui()
		elif _death_screen != null:
			_death_screen.show_death(respawns_remaining)
	)


func _on_game_over() -> void:
	SaveService.clear_save()
	_save_disabled = true
	if _death_ui_pending:
		return
	_show_game_over_ui()


func _show_game_over_ui() -> void:
	if _death_screen != null:
		_death_screen.hide_screen()
	if _game_over_screen != null:
		_game_over_screen.show_screen()
	elif _death_screen != null:
		_death_screen.show_game_over()


func _on_respawn_requested() -> void:
	_death_ui_pending = false
	if _death == null:
		return
	if _death.respawn() and _death_screen != null:
		_death_screen.hide_screen()


func _on_restart_requested() -> void:
	if _run != null:
		_run.request_restart()


func _on_main_menu_requested() -> void:
	if _run != null:
		_run.request_main_menu()
