class_name PrologueConfig
extends Resource

## Konfigurasi cutscene prolog yang diputar saat pemain menekan "Mulai" di menu utama.
## Semua teks, durasi, gerakan, dan gambar slide bisa diubah langsung di Inspector.

@export var enabled: bool = true
@export var dev_skip: bool = false
@export var slides: Array[PrologueSlide] = []
@export var next_scene_path: String = "res://scenes/main/main.tscn"
@export var background_color: Color = Color(0.05, 0.04, 0.04, 1.0)
@export var letterbox_height_ratio: float = 0.085
@export var skip_enabled: bool = true
@export var skip_label: String = "Lewati >>"
@export var advance_hint: String = "Klik / Spasi: Lanjut  •  Esc: Lewati"
@export var fade_to_game_seconds: float = 0.55
