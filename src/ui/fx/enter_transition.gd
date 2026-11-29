extends RefCounted

## Transisi masuk pulau (iris wipe) — satu sumber konfigurasi untuk MULAI di
## menu utama (`main_menu.gd`), prolog, dan "Coba Lagi" (`RunController`).
##
## IrisOverlay hidup di `get_tree().root` supaya bertahan melewati pergantian
## scene dan menghapus dirinya sendiri setelah selesai.

## Warna yang sama dengan `ScreenFade` pulau; dipakai juga untuk latar loading.
const BACKGROUND_COLOR := Color(0.122, 0.082, 0.063, 1.0)
const TRANSITION_DURATION := 0.85
const TRANSITION_SOFTNESS := 0.04
const TRANSITION_HOLD_BEFORE := 0.12
const TRANSITION_START_RADIUS := 0.0


## Konfigurasi iris yang dipakai semua jalur masuk pulau.
static func config() -> SplashConfig:
	var cfg := SplashConfig.new()
	cfg.background_color = BACKGROUND_COLOR
	cfg.transition_duration = TRANSITION_DURATION
	cfg.transition_softness = TRANSITION_SOFTNESS
	cfg.transition_hold_before = TRANSITION_HOLD_BEFORE
	cfg.transition_start_radius = TRANSITION_START_RADIUS
	cfg.transition_ease = SplashConfig.TransitionEase.EASE_OUT
	cfg.transition_block_input = true
	return cfg


## Pasang iris di root; panggil `start_after_next_frame()` setelah ganti scene.
## Null berarti transisi dilewati (mis. shader tidak ada) dan pemanggil boleh
## memakai fade biasa.
static func mount(tree: SceneTree) -> IrisOverlay:
	if tree == null or tree.root == null:
		return null
	var overlay := IrisOverlay.new()
	if not overlay.setup(config()):
		overlay.free()
		return null
	tree.root.add_child(overlay)
	return overlay
