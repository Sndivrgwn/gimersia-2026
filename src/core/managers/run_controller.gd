class_name RunController
extends Node

const ScreenFade := preload("res://src/ui/fx/screen_fade.gd")
const LoadingTransition := preload("res://src/ui/fx/loading_transition.gd")
const EnterTransition := preload("res://src/ui/fx/enter_transition.gd")

## Titik masuk untuk alur antar-scene (Menu Utama / Mulai Baru).
##
## Perubahan scene sesungguhnya lewat `_change_scene()` supaya tes bisa
## menimpanya tanpa `change_scene_to_file`. Clock dibekukan saat keluar ke menu
## dan di-restart saat memulai run baru.

signal main_menu_requested
signal restart_requested

const MENU_SCENE := "res://src/ui/menus/main_menu_animated.tscn"
const GAME_SCENE := "res://scenes/main/main.tscn"

@export var clock: Node


func _ready() -> void:
	add_to_group(&"run_controller")
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")


## Keluar ke Menu Utama: bekukan jam game lalu minta pindah scene.
func request_main_menu() -> void:
	_release_all_freeze()
	_freeze_clock()
	main_menu_requested.emit()
	_change_scene(MENU_SCENE)


## Mulai run baru: reset jam ke Hari 1 siang lalu minta pindah scene.
## Memakai fade + layar loading yang sama seperti MULAI di menu utama.
func request_restart() -> void:
	_release_all_freeze()
	_restart_clock()
	restart_requested.emit()
	_restart_with_loading()


## "Coba lagi": fade ke layar loading, muat pulau di thread, lalu ganti scene.
func _restart_with_loading() -> void:
	var tree := get_tree()
	if tree == null:
		return
	LoadingTransition.load_then(tree, GAME_SCENE, _on_restart_scene_ready)


## Dipanggil setelah scene siap (atau null bila pemuatan gagal).
## Sama seperti MULAI: iris wipe dipasang di root sebelum ganti scene, lalu
## membesar setelah frame pertama scene baru (pulau juga menambahkan zoom kamera).
func _on_restart_scene_ready(scene: PackedScene) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var overlay := EnterTransition.mount(tree)
	if scene != null:
		tree.change_scene_to_packed(scene)
	else:
		tree.change_scene_to_file(GAME_SCENE)
	if overlay != null:
		overlay.start_after_next_frame()



func _release_all_freeze() -> void:
	var freezer := FreezeController.find_controller(self)
	if freezer != null:
		for reason in freezer.get_reasons():
			freezer.release(reason)
	var tree := get_tree()
	if tree != null:
		tree.paused = false


## Bisa ditimpa tes agar tidak benar-benar mengganti scene.
## Memakai LoadingTransition (fade + progress bar + threaded load) agar keluar
## ke menu tidak terasa macet/crash saat memuat ulang scene menu.
func _change_scene(path: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	LoadingTransition.load_then(
		tree,
		path,
		func(scene: PackedScene) -> void:
			if scene != null:
				tree.change_scene_to_packed(scene)
			else:
				tree.change_scene_to_file(path),
		"Kembali ke menu...",
		"Menyiapkan menu..."
	)


func _freeze_clock() -> void:
	if clock != null and clock.has_method(&"set_time_scale"):
		clock.set_time_scale(0.0)


func _restart_clock() -> void:
	if clock != null and clock.has_method(&"restart"):
		clock.restart()
