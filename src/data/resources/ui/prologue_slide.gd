class_name PrologueSlide
extends Resource

## Satu panel/slide pada cutscene prolog.
## Tinggal isi `background_texture` / `subject_texture` / `foreground_texture`
## di Inspector kapan saja; bila kosong, cutscene memakai placeholder polygon.

enum FxPreset {
	NONE,
	STORM,
	COCKPIT_ALARM,
	DIVE_CRASH,
	MORNING_SMOKE,
	ENDING_FLARE,
	ENDING_SHIP,
	ENDING_SAIL_AWAY,
	ENDING_SUNRISE,
	GAMEOVER_CAMPFIRE,
	GAMEOVER_SHIP_PASS,
	GAMEOVER_SILENT_ISLAND,
}

@export var id: StringName = &""
@export_multiline var caption: String = ""
@export var duration: float = 5.0
@export var typewriter_cps: float = 34.0
@export var fade_in: float = 0.55
@export var fade_out: float = 0.45

@export_group("Gambar (Opsional — Kosong = Placeholder Polygon)")
@export var background_texture: Texture2D
@export var subject_texture: Texture2D
@export var foreground_texture: Texture2D

@export_group("Kamera & Gerakan Background")
@export var bg_zoom_from: float = 1.04
@export var bg_zoom_to: float = 1.12
@export var bg_pan_from: Vector2 = Vector2.ZERO
@export var bg_pan_to: Vector2 = Vector2(-28.0, 0.0)

@export_group("Gerakan Subjek (Mis. Pesawat)")
## Posisi ternormalisasi terhadap layar (0..1). (0.5, 0.5) = tengah layar.
@export var subject_start_pos: Vector2 = Vector2(0.32, 0.48)
@export var subject_end_pos: Vector2 = Vector2(0.66, 0.44)
@export var subject_start_scale: float = 1.0
@export var subject_end_scale: float = 1.08
@export var subject_start_rot_deg: float = -4.0
@export var subject_end_rot_deg: float = 2.0
@export var turbulence_amp: float = 0.0

@export_group("Efek & Transisi Akhir Panel")
@export var fx_preset: FxPreset = FxPreset.NONE
@export var shake_intensity: float = 0.0
@export var end_flash_alpha: float = 0.0
@export var end_flash_color: Color = Color(1.0, 0.96, 0.88, 1.0)
@export var end_blackout_seconds: float = 0.0
