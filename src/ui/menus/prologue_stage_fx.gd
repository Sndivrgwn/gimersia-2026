class_name PrologueStageFx
extends Control

## Menggambar placeholder polygon untuk background/subjek saat Texture2D belum
## diisi di PrologueSlide, serta efek atmosfer ringan (hujan, petir, kedip
## alarm kokpit, asap & percikan pesawat, asap puing pagi) yang tetap menyala
## meskipun gambar final sudah dimasukkan.

enum LayerRole {
	BACKGROUND_FALLBACK,
	SUBJECT_FALLBACK,
	ATMOSPHERE_OVERLAY,
}

@export var role: LayerRole = LayerRole.BACKGROUND_FALLBACK

var preset: int = PrologueSlide.FxPreset.NONE
var elapsed: float = 0.0
var progress: float = 0.0
var subject_screen_pos: Vector2 = Vector2(640.0, 360.0)
var subject_rotation_rad: float = 0.0
var subject_scale_val: float = 1.0


func update_state(
	p_preset: int,
	p_elapsed: float,
	p_progress: float,
	p_subject_pos: Vector2 = Vector2.ZERO,
	p_subject_rot: float = 0.0,
	p_subject_scale: float = 1.0
) -> void:
	preset = p_preset
	elapsed = p_elapsed
	progress = p_progress
	subject_screen_pos = p_subject_pos
	subject_rotation_rad = p_subject_rot
	subject_scale_val = p_subject_scale
	queue_redraw()


func _draw() -> void:
	var rect_size := size
	if rect_size.x <= 1.0 or rect_size.y <= 1.0:
		return
	match role:
		LayerRole.BACKGROUND_FALLBACK:
			_draw_background_fallback(rect_size)
		LayerRole.SUBJECT_FALLBACK:
			_draw_subject_fallback(rect_size)
		LayerRole.ATMOSPHERE_OVERLAY:
			_draw_atmosphere_overlay(rect_size)


# --- Background Polygon Fallbacks -------------------------------------------

func _draw_background_fallback(s: Vector2) -> void:
	match preset:
		PrologueSlide.FxPreset.STORM:
			_draw_bg_storm(s)
		PrologueSlide.FxPreset.COCKPIT_ALARM:
			_draw_bg_cockpit(s)
		PrologueSlide.FxPreset.DIVE_CRASH:
			_draw_bg_dive(s)
		PrologueSlide.FxPreset.MORNING_SMOKE:
			_draw_bg_morning(s)
		_:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.09, 0.12, 1.0))


func _draw_bg_storm(s: Vector2) -> void:
	# Langit badai berlapis
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.09, 0.15, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.45), Vector2(s.x, s.y * 0.55)), Color(0.04, 0.06, 0.11, 1.0))

	# Kilatan petir sesekali di langit
	var bolt_flash := _lightning_pulse(elapsed)
	if bolt_flash > 0.05:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.75, 0.85, 1.0, bolt_flash * 0.25))
		var bx := s.x * 0.72
		var bolt := PackedVector2Array([
			Vector2(bx, 0.0),
			Vector2(bx - 24.0, s.y * 0.22),
			Vector2(bx + 10.0, s.y * 0.24),
			Vector2(bx - 36.0, s.y * 0.52),
		])
		draw_polyline(bolt, Color(0.92, 0.97, 1.0, bolt_flash * 0.9), 4.0, true)

	# Awan badai gelap bergerak ke kiri (parallax)
	var drift := fmod(elapsed * 55.0, s.x * 0.5)
	for i in range(6):
		var cx := fmod(float(i) * (s.x * 0.28) - drift + s.x * 1.4, s.x * 1.4) - s.x * 0.2
		var cy := s.y * (0.14 + float(i % 3) * 0.16)
		var rx := 150.0 + float(i % 2) * 70.0
		var ry := 42.0 + float(i % 3) * 14.0
		var cloud := PackedVector2Array([
			Vector2(cx - rx, cy + ry * 0.4),
			Vector2(cx - rx * 0.65, cy - ry * 0.6),
			Vector2(cx - rx * 0.1, cy - ry),
			Vector2(cx + rx * 0.5, cy - ry * 0.5),
			Vector2(cx + rx, cy + ry * 0.4),
		])
		var shade := 0.11 + float(i % 2) * 0.04
		draw_colored_polygon(cloud, Color(shade, shade + 0.03, shade + 0.08, 0.85))

	# Siluet lautan gelap di bawah
	var sea_y := s.y * 0.78
	draw_rect(Rect2(Vector2(0.0, sea_y), Vector2(s.x, s.y - sea_y)), Color(0.02, 0.04, 0.08, 1.0))


func _draw_bg_cockpit(s: Vector2) -> void:
	# Langit badai di luar kaca kokpit
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.07, 0.10, 0.16, 1.0))
	var flash := _lightning_pulse(elapsed + 1.3)
	if flash > 0.05:
		draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, s.y * 0.6)), Color(0.75, 0.86, 1.0, flash * 0.3))

	# Pilar & bingkai kaca kokpit
	var frame_col := Color(0.08, 0.08, 0.10, 1.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(s.x * 0.18, 0.0),
		Vector2(s.x * 0.09, s.y * 0.62), Vector2(0.0, s.y * 0.62)
	]), frame_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s.x * 0.82, 0.0), Vector2(s.x, 0.0),
		Vector2(s.x, s.y * 0.62), Vector2(s.x * 0.91, s.y * 0.62)
	]), frame_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(s.x * 0.48, 0.0), Vector2(s.x * 0.52, 0.0),
		Vector2(s.x * 0.51, s.y * 0.60), Vector2(s.x * 0.49, s.y * 0.60)
	]), frame_col)

	# Panel instrumen bawah
	var dash_y := s.y * 0.54
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, dash_y + 30.0),
		Vector2(s.x * 0.15, dash_y),
		Vector2(s.x * 0.85, dash_y),
		Vector2(s.x, dash_y + 30.0),
		Vector2(s.x, s.y),
		Vector2(0.0, s.y),
	]), Color(0.11, 0.11, 0.13, 1.0))

	# Indikator & lampu alarm merah berkedip
	var blink := 0.5 + 0.5 * sin(elapsed * 12.0)
	for i in range(5):
		var lx := s.x * (0.24 + float(i) * 0.13)
		var ly := dash_y + 48.0
		draw_circle(Vector2(lx, ly), 22.0, Color(0.05, 0.06, 0.08, 1.0))
		var led_col := Color(0.95, 0.18, 0.15, 0.35 + blink * 0.65) if i % 2 == 0 else Color(0.95, 0.68, 0.18, 0.5)
		draw_circle(Vector2(lx, ly), 7.0, led_col)

	# Layar radio + gelombang statis di tengah
	var radio_rect := Rect2(Vector2(s.x * 0.38, dash_y + 84.0), Vector2(s.x * 0.24, 62.0))
	draw_rect(radio_rect, Color(0.04, 0.10, 0.08, 1.0))
	draw_rect(radio_rect, Color(0.24, 0.65, 0.48, 0.8), false, 2.0)
	var wave := PackedVector2Array()
	var steps := 24
	for k in range(steps + 1):
		var t := float(k) / float(steps)
		var wx := radio_rect.position.x + 8.0 + t * (radio_rect.size.x - 16.0)
		var amp := sin(t * 28.0 + elapsed * 18.0) * cos(t * 9.0 - elapsed * 7.0)
		var wy := radio_rect.position.y + radio_rect.size.y * 0.5 + amp * 18.0
		wave.append(Vector2(wx, wy))
	draw_polyline(wave, Color(0.35, 0.95, 0.68, 0.9), 2.5, true)


func _draw_bg_dive(s: Vector2) -> void:
	# Lautan dari udara
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.15, 0.24, 1.0))

	# Siluet pulau (pantai + hutan + sungai) di kanan bawah
	var center := Vector2(s.x * 0.66, s.y * 0.68)
	var beach := PackedVector2Array([
		center + Vector2(-240.0, -40.0),
		center + Vector2(-120.0, -165.0),
		center + Vector2(130.0, -145.0),
		center + Vector2(250.0, -20.0),
		center + Vector2(200.0, 140.0),
		center + Vector2(-30.0, 185.0),
		center + Vector2(-210.0, 110.0),
	])
	draw_colored_polygon(beach, Color(0.72, 0.66, 0.45, 0.92))

	var forest := PackedVector2Array([
		center + Vector2(-195.0, -30.0),
		center + Vector2(-95.0, -135.0),
		center + Vector2(105.0, -118.0),
		center + Vector2(205.0, -15.0),
		center + Vector2(160.0, 105.0),
		center + Vector2(-25.0, 145.0),
		center + Vector2(-170.0, 85.0),
	])
	draw_colored_polygon(forest, Color(0.16, 0.30, 0.18, 1.0))

	var river := PackedVector2Array([
		center + Vector2(-55.0, -130.0),
		center + Vector2(-70.0, -20.0),
		center + Vector2(-45.0, 80.0),
		center + Vector2(-60.0, 160.0),
	])
	draw_polyline(river, Color(0.18, 0.44, 0.62, 0.95), 14.0, true)


func _draw_bg_morning(s: Vector2) -> void:
	# Langit fajar hangat
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.32, 0.48, 0.66, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.28), Vector2(s.x, s.y * 0.32)), Color(0.82, 0.62, 0.42, 0.72))
	draw_circle(Vector2(s.x * 0.22, s.y * 0.42), 54.0, Color(1.0, 0.89, 0.64, 0.85))

	# Siluet pepohonan hutan di belakang
	var horizon := s.y * 0.54
	var tree_line := PackedVector2Array([Vector2(0.0, horizon + 20.0)])
	for i in range(17):
		var tx := float(i) * (s.x / 16.0)
		var peak := 38.0 + float((i * 19) % 36)
		tree_line.append(Vector2(tx, horizon - peak))
	tree_line.append(Vector2(s.x, horizon + 20.0))
	draw_colored_polygon(tree_line, Color(0.14, 0.24, 0.16, 1.0))

	# Dataran camp / tanah terbuka
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.29, 0.38, 0.22, 1.0))
	draw_colored_polygon(PackedVector2Array([
		Vector2(s.x * 0.22, s.y),
		Vector2(s.x * 0.38, horizon + 36.0),
		Vector2(s.x * 0.66, horizon + 36.0),
		Vector2(s.x * 0.80, s.y),
	]), Color(0.41, 0.34, 0.24, 0.85))

	# Puing badan & ekor pesawat di tengah-atas dataran
	var wx := s.x * 0.56
	var wy := horizon + 72.0
	var wreck := PackedVector2Array([
		Vector2(wx - 130.0, wy + 24.0),
		Vector2(wx - 95.0, wy - 24.0),
		Vector2(wx + 88.0, wy - 44.0),
		Vector2(wx + 125.0, wy - 96.0),
		Vector2(wx + 148.0, wy - 92.0),
		Vector2(wx + 128.0, wy + 6.0),
		Vector2(wx - 110.0, wy + 36.0),
	])
	draw_colored_polygon(wreck, Color(0.68, 0.70, 0.73, 1.0))
	draw_polyline(wreck, Color(0.24, 0.26, 0.30, 1.0), 3.0, true)

	# Koper Darurat merah-coklat tergeletak di kiri depan puing
	var kx := s.x * 0.39
	var ky := horizon + 128.0
	draw_rect(Rect2(Vector2(kx, ky), Vector2(46.0, 32.0)), Color(0.66, 0.22, 0.18, 1.0))
	draw_rect(Rect2(Vector2(kx, ky), Vector2(46.0, 32.0)), Color(0.25, 0.08, 0.07, 1.0), false, 2.5)
	draw_rect(Rect2(Vector2(kx + 18.0, ky + 7.0), Vector2(10.0, 18.0)), Color(0.95, 0.92, 0.86, 0.9))
	draw_rect(Rect2(Vector2(kx + 14.0, ky + 11.0), Vector2(18.0, 10.0)), Color(0.95, 0.92, 0.86, 0.9))


# --- Subject Polygon Fallback (Pesawat) -------------------------------------

func _draw_subject_fallback(s: Vector2) -> void:
	if preset != PrologueSlide.FxPreset.STORM and preset != PrologueSlide.FxPreset.DIVE_CRASH:
		return
	var c := s * 0.5
	var k := minf(s.x, s.y) / 220.0

	# Sayap belakang (jauh)
	draw_colored_polygon(_scale_pts([
		Vector2(-10, -8), Vector2(26, -54), Vector2(46, -50), Vector2(20, -6)
	], c, k), Color(0.55, 0.59, 0.65, 1.0))

	# Badan pesawat
	var body := _scale_pts([
		Vector2(-95, -6), Vector2(-62, -16), Vector2(58, -14),
		Vector2(98, -2), Vector2(92, 12), Vector2(40, 16),
		Vector2(-66, 12), Vector2(-95, 4)
	], c, k)
	draw_colored_polygon(body, Color(0.84, 0.87, 0.91, 1.0))
	draw_polyline(body, Color(0.22, 0.26, 0.32, 1.0), 2.0, true)

	# Sirip ekor
	draw_colored_polygon(_scale_pts([
		Vector2(-88, -6), Vector2(-108, -46), Vector2(-84, -46), Vector2(-58, -12)
	], c, k), Color(0.76, 0.25, 0.20, 1.0))

	# Kaca kokpit
	draw_colored_polygon(_scale_pts([
		Vector2(42, -13), Vector2(68, -10), Vector2(76, -2), Vector2(44, -2)
	], c, k), Color(0.22, 0.45, 0.62, 0.95))

	# Sayap depan
	draw_colored_polygon(_scale_pts([
		Vector2(-16, 4), Vector2(18, 56), Vector2(42, 52), Vector2(22, 6)
	], c, k), Color(0.72, 0.76, 0.82, 1.0))

	# Baling-baling berputar di hidung
	var prop_h := 24.0 + sin(elapsed * 45.0) * 6.0
	draw_line(c + Vector2(99.0, -prop_h) * k, c + Vector2(99.0, prop_h) * k, Color(0.92, 0.95, 1.0, 0.75), 3.0)

	# Api mesin kecil saat menukik
	if preset == PrologueSlide.FxPreset.DIVE_CRASH:
		var flicker := 0.7 + 0.3 * sin(elapsed * 32.0)
		draw_circle(c + Vector2(-46.0, 6.0) * k, 14.0 * k * flicker, Color(1.0, 0.48, 0.12, 0.85))
		draw_circle(c + Vector2(-54.0, 4.0) * k, 8.0 * k * flicker, Color(1.0, 0.88, 0.38, 0.95))


# --- Atmosphere Overlay FX (tetap aktif meski gambar final terpasang) -------

func _draw_atmosphere_overlay(s: Vector2) -> void:
	match preset:
		PrologueSlide.FxPreset.STORM:
			_draw_rain(s, 54, Color(0.78, 0.88, 1.0, 0.32))
			var flash := _lightning_pulse(elapsed)
			if flash > 0.05:
				draw_rect(Rect2(Vector2.ZERO, s), Color(0.9, 0.95, 1.0, flash * 0.22))
		PrologueSlide.FxPreset.COCKPIT_ALARM:
			_draw_rain(s, 28, Color(0.75, 0.85, 0.98, 0.18))
			var pulse := 0.5 + 0.5 * sin(elapsed * 10.5)
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.85, 0.08, 0.06, pulse * 0.18))
		PrologueSlide.FxPreset.DIVE_CRASH:
			_draw_plane_smoke_trail(s)
		PrologueSlide.FxPreset.MORNING_SMOKE:
			_draw_morning_smoke(s)


func _draw_rain(s: Vector2, count: int, col: Color) -> void:
	for i in range(count):
		var seed_x := fmod(float(i) * 97.31, 1.0)
		var seed_y := fmod(float(i) * 53.17, 1.0)
		var x := fmod(seed_x * s.x - elapsed * 520.0 + s.x * 4.0, s.x)
		var y := fmod(seed_y * s.y + elapsed * 760.0, s.y)
		draw_line(Vector2(x, y), Vector2(x - 14.0, y + 26.0), col, 1.6)


func _draw_plane_smoke_trail(s: Vector2) -> void:
	var back_dir := Vector2(-cos(subject_rotation_rad), -sin(subject_rotation_rad))
	for i in range(10):
		var t := fmod(elapsed * 2.4 + float(i) * 0.1, 1.0)
		var p := subject_screen_pos + back_dir * (35.0 + t * 220.0 * subject_scale_val)
		p.y -= t * 26.0
		var r := (10.0 + t * 28.0) * subject_scale_val
		var alpha := (1.0 - t) * 0.45
		draw_circle(p, r, Color(0.14, 0.14, 0.16, alpha))
		if i % 3 == 0 and t < 0.35:
			draw_circle(p, r * 0.35, Color(1.0, 0.58, 0.15, (0.35 - t) * 2.0))


func _draw_morning_smoke(s: Vector2) -> void:
	var origin := Vector2(s.x * 0.62, s.y * 0.56)
	for i in range(9):
		var t := fmod(elapsed * 0.35 + float(i) * 0.11, 1.0)
		var p := origin + Vector2(sin(t * 5.0 + float(i)) * 18.0 + t * 42.0, -t * 170.0)
		var r := 12.0 + t * 34.0
		var alpha := sin(t * PI) * 0.32
		draw_circle(p, r, Color(0.86, 0.87, 0.90, alpha))


func _lightning_pulse(t: float) -> float:
	var cycle := fmod(t, 2.3)
	if cycle > 0.72 and cycle < 0.88:
		return 1.0 - absf(cycle - 0.80) / 0.08
	if cycle > 1.65 and cycle < 1.74:
		return 0.75 * (1.0 - absf(cycle - 1.695) / 0.045)
	return 0.0


func _scale_pts(points: Array, center: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for pt in points:
		out.append(center + (pt as Vector2) * k)
	return out
