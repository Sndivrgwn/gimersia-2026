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
		PrologueSlide.FxPreset.ENDING_FLARE:
			_draw_bg_ending_flare(s)
		PrologueSlide.FxPreset.ENDING_SHIP:
			_draw_bg_ending_ship(s)
		PrologueSlide.FxPreset.ENDING_SAIL_AWAY:
			_draw_bg_ending_sail_away(s)
		PrologueSlide.FxPreset.ENDING_SUNRISE:
			_draw_bg_ending_sunrise(s)
		PrologueSlide.FxPreset.GAMEOVER_CAMPFIRE:
			_draw_bg_gameover_campfire(s)
		PrologueSlide.FxPreset.GAMEOVER_SHIP_PASS:
			_draw_bg_gameover_ship_pass(s)
		PrologueSlide.FxPreset.GAMEOVER_SILENT_ISLAND:
			_draw_bg_gameover_silent_island(s)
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


# --- Subject Polygon Fallback (Pesawat / Suar / Kapal) ----------------------

func _draw_subject_fallback(s: Vector2) -> void:
	if preset == PrologueSlide.FxPreset.ENDING_FLARE:
		_draw_subject_flare(s)
		return
	if preset == PrologueSlide.FxPreset.ENDING_SHIP:
		_draw_subject_ship(s)
		return
	if preset == PrologueSlide.FxPreset.GAMEOVER_SHIP_PASS:
		_draw_subject_ship_dark(s)
		return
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
		PrologueSlide.FxPreset.ENDING_FLARE:
			_draw_ending_flare_trail(s)
		PrologueSlide.FxPreset.ENDING_SHIP:
			_draw_ending_ship_waves(s)
		PrologueSlide.FxPreset.ENDING_SAIL_AWAY:
			_draw_ending_deck_and_birds(s)
		PrologueSlide.FxPreset.ENDING_SUNRISE:
			_draw_ending_sun_motes(s)
		PrologueSlide.FxPreset.GAMEOVER_CAMPFIRE:
			_draw_gameover_embers(s)
		PrologueSlide.FxPreset.GAMEOVER_SHIP_PASS:
			_draw_gameover_fog_and_beam(s)
		PrologueSlide.FxPreset.GAMEOVER_SILENT_ISLAND:
			_draw_gameover_drizzle_and_mist(s)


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


# --- Ending Background Polygon Fallbacks ------------------------------------

func _draw_bg_ending_flare(s: Vector2) -> void:
	# Langit fajar cerah di Pantai Selatan
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.18, 0.30, 0.48, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.32), Vector2(s.x, s.y * 0.32)), Color(0.86, 0.56, 0.38, 0.72))
	# Laut fajar
	var horizon := s.y * 0.62
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y * 0.16)), Color(0.14, 0.32, 0.46, 1.0))
	# Pasir Pantai Selatan
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, s.y * 0.76),
		Vector2(s.x * 0.35, s.y * 0.72),
		Vector2(s.x * 0.72, s.y * 0.74),
		Vector2(s.x, s.y * 0.78),
		Vector2(s.x, s.y),
		Vector2(0.0, s.y),
	]), Color(0.76, 0.68, 0.48, 1.0))

	# Tiang Suar di tengah-bawah pantai
	var bx := s.x * 0.50
	var by := s.y * 0.78
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - 16.0, by), Vector2(bx + 16.0, by),
		Vector2(bx + 6.0, by - 88.0), Vector2(bx - 6.0, by - 88.0),
	]), Color(0.24, 0.20, 0.18, 1.0))
	draw_circle(Vector2(bx, by - 92.0), 8.0, Color(1.0, 0.35, 0.25, 0.9))

	# Siluet penyintas berdiri di samping Tiang Suar
	var px := bx - 52.0
	draw_circle(Vector2(px, by - 46.0), 10.0, Color(0.16, 0.14, 0.14, 1.0))
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 10.0, by - 34.0), Vector2(px + 10.0, by - 34.0),
		Vector2(px + 14.0, by), Vector2(px - 14.0, by),
	]), Color(0.16, 0.14, 0.14, 1.0))


func _draw_bg_ending_ship(s: Vector2) -> void:
	# Langit pagi berkabut hangat
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.32, 0.50, 0.68, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.26), Vector2(s.x, s.y * 0.28)), Color(0.92, 0.78, 0.56, 0.55))
	draw_circle(Vector2(s.x * 0.78, s.y * 0.34), 48.0, Color(1.0, 0.93, 0.74, 0.88))

	# Lautan pagi tenang
	var horizon := s.y * 0.52
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.12, 0.34, 0.50, 1.0))
	# Jalur pantulan matahari di air
	for i in range(6):
		var wy := horizon + 26.0 + float(i) * 34.0
		var ww := 90.0 + float(i) * 32.0
		draw_rect(Rect2(Vector2(s.x * 0.78 - ww * 0.5, wy), Vector2(ww, 6.0)), Color(1.0, 0.90, 0.65, 0.35))


func _draw_bg_ending_sail_away(s: Vector2) -> void:
	# Langit biru cerah
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.36, 0.60, 0.80, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.30), Vector2(s.x, s.y * 0.24)), Color(0.94, 0.84, 0.66, 0.45))
	var horizon := s.y * 0.52
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.14, 0.38, 0.56, 1.0))

	# Siluet pulau yang makin menjauh di tengah cakrawala
	var cx := s.x * 0.50
	var beach := PackedVector2Array([
		Vector2(cx - 190.0, horizon + 6.0),
		Vector2(cx - 120.0, horizon - 28.0),
		Vector2(cx + 10.0, horizon - 54.0),
		Vector2(cx + 130.0, horizon - 24.0),
		Vector2(cx + 200.0, horizon + 6.0),
	])
	draw_colored_polygon(beach, Color(0.22, 0.36, 0.24, 0.95))
	draw_rect(Rect2(Vector2(cx - 195.0, horizon + 2.0), Vector2(400.0, 7.0)), Color(0.80, 0.74, 0.52, 0.9))


func _draw_bg_ending_sunrise(s: Vector2) -> void:
	# Matahari terbit penuh di atas lautan tenang
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.38, 0.56, 0.76, 1.0))
	draw_rect(Rect2(Vector2(0.0, s.y * 0.22), Vector2(s.x, s.y * 0.36)), Color(0.96, 0.74, 0.46, 0.72))
	var horizon := s.y * 0.56
	draw_circle(Vector2(s.x * 0.5, horizon - 18.0), 82.0, Color(1.0, 0.94, 0.74, 0.92))
	draw_circle(Vector2(s.x * 0.5, horizon - 18.0), 130.0, Color(1.0, 0.86, 0.58, 0.24))
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.16, 0.38, 0.54, 1.0))
	for i in range(8):
		var wy := horizon + 16.0 + float(i) * 28.0
		var ww := 180.0 - float(i) * 14.0 + sin(elapsed * 2.2 + float(i)) * 14.0
		draw_rect(Rect2(Vector2(s.x * 0.5 - ww * 0.5, wy), Vector2(ww, 7.0)), Color(1.0, 0.88, 0.62, 0.45))


# --- Ending Subject Polygon Fallbacks (Suar & Kapal Penyelamat) -------------

func _draw_subject_flare(s: Vector2) -> void:
	var c := s * 0.5
	var pulse := 0.85 + 0.15 * sin(elapsed * 26.0)
	draw_circle(c, 42.0 * pulse, Color(1.0, 0.22, 0.14, 0.25))
	draw_circle(c, 22.0 * pulse, Color(1.0, 0.38, 0.18, 0.65))
	draw_circle(c, 10.0 * pulse, Color(1.0, 0.92, 0.76, 0.98))


func _draw_subject_ship(s: Vector2) -> void:
	var c := s * 0.5
	var k := minf(s.x, s.y) / 180.0
	# Lambung kapal
	draw_colored_polygon(_scale_pts([
		Vector2(-105, 10), Vector2(105, 10), Vector2(82, 42), Vector2(-88, 42)
	], c, k), Color(0.18, 0.22, 0.28, 1.0))
	# Garis oranye penyelamat di lambung
	draw_colored_polygon(_scale_pts([
		Vector2(-96, 16), Vector2(96, 16), Vector2(90, 26), Vector2(-92, 26)
	], c, k), Color(0.92, 0.42, 0.16, 1.0))
	# Kabin putih
	draw_colored_polygon(_scale_pts([
		Vector2(-58, 10), Vector2(-46, -24), Vector2(44, -24), Vector2(58, 10)
	], c, k), Color(0.90, 0.92, 0.95, 1.0))
	# Kaca anjungan
	draw_rect(Rect2(c + Vector2(-32, -16) * k, Vector2(64, 12) * k), Color(0.16, 0.32, 0.44, 0.95))
	# Tiang radar + lampu sorot
	draw_line(c + Vector2(0, -24) * k, c + Vector2(0, -56) * k, Color(0.82, 0.85, 0.90, 1.0), 3.0)
	draw_circle(c + Vector2(0, -58) * k, 6.0 * k, Color(1.0, 0.92, 0.65, 0.95))


# --- Ending Atmosphere Overlays ---------------------------------------------

func _draw_ending_flare_trail(s: Vector2) -> void:
	# Cahaya merah hangat di langit mengikuti ketinggian suar
	draw_circle(subject_screen_pos, 180.0, Color(1.0, 0.25, 0.16, 0.14))
	for i in range(11):
		var t := fmod(elapsed * 2.2 + float(i) * 0.09, 1.0)
		var p := subject_screen_pos + Vector2(sin(t * 7.0 + float(i)) * 10.0, t * 220.0)
		var r := 8.0 + t * 22.0
		var alpha := (1.0 - t) * 0.42
		draw_circle(p, r, Color(0.92, 0.35, 0.28, alpha))
		if i % 2 == 0 and t < 0.4:
			draw_circle(p, r * 0.3, Color(1.0, 0.86, 0.45, (0.4 - t) * 2.0))


func _draw_ending_ship_waves(s: Vector2) -> void:
	# Garis ombak pelan di depan kapal
	for i in range(5):
		var y := s.y * (0.62 + float(i) * 0.07)
		var offset_x := sin(elapsed * 1.4 + float(i) * 1.3) * 35.0
		draw_line(
			Vector2(s.x * 0.18 + offset_x, y),
			Vector2(s.x * 0.82 + offset_x, y),
			Color(0.85, 0.94, 1.0, 0.20),
			2.0
		)


func _draw_ending_deck_and_birds(s: Vector2) -> void:
	# Burung camar melintas pelan di langit
	for i in range(3):
		var bx := fmod(s.x * (0.2 + float(i) * 0.22) + elapsed * (32.0 + float(i) * 8.0), s.x + 80.0) - 40.0
		var by := s.y * (0.20 + float(i) * 0.06) + sin(elapsed * 3.5 + float(i)) * 6.0
		var flap := sin(elapsed * 7.0 + float(i) * 1.7) * 5.0
		draw_polyline(PackedVector2Array([
			Vector2(bx - 12.0, by - flap),
			Vector2(bx, by),
			Vector2(bx + 12.0, by - flap),
		]), Color(0.96, 0.96, 0.94, 0.85), 2.0, true)

	# Siluet pagar dek kapal di bawah layar (memberi kesan menonton dari kapal)
	var rail_y := s.y * 0.80
	draw_line(Vector2(0.0, rail_y), Vector2(s.x, rail_y), Color(0.10, 0.11, 0.14, 0.92), 6.0)
	draw_line(Vector2(0.0, rail_y + 26.0), Vector2(s.x, rail_y + 26.0), Color(0.10, 0.11, 0.14, 0.85), 3.0)
	for i in range(9):
		var px := float(i) * (s.x / 8.0)
		draw_line(Vector2(px, rail_y), Vector2(px, s.y), Color(0.10, 0.11, 0.14, 0.92), 5.0)


func _draw_ending_sun_motes(s: Vector2) -> void:
	for i in range(14):
		var sx := fmod(float(i) * 113.7 + elapsed * 14.0, s.x)
		var sy := fmod(float(i) * 71.3 - elapsed * 18.0 + s.y * 4.0, s.y)
		var pulse := 0.4 + 0.6 * sin(elapsed * 2.5 + float(i))
		draw_circle(Vector2(sx, sy), 3.0 + float(i % 3), Color(1.0, 0.94, 0.72, 0.25 * pulse))


# --- Game Over Background & Subject Fallbacks -------------------------------

func _draw_bg_gameover_campfire(s: Vector2) -> void:
	# Malam gelap dan dingin di camp
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.04, 0.07, 1.0))
	var horizon := s.y * 0.48
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.06, 0.07, 0.08, 1.0))

	# Siluet hutan malam mengelilingi camp
	var trees := PackedVector2Array([Vector2(0.0, horizon + 12.0)])
	for i in range(17):
		var tx := float(i) * (s.x / 16.0)
		var peak := 46.0 + float((i * 23) % 42)
		trees.append(Vector2(tx, horizon - peak))
	trees.append(Vector2(s.x, horizon + 12.0))
	draw_colored_polygon(trees, Color(0.02, 0.03, 0.05, 1.0))

	# Tumpukan kayu & batu api unggun di tengah-bawah
	var cx := s.x * 0.50
	var cy := s.y * 0.66
	var ember_life := clampf(1.0 - progress * 1.15, 0.0, 1.0)
	if ember_life > 0.01:
		var flicker := 0.75 + 0.25 * sin(elapsed * 14.0)
		draw_circle(Vector2(cx, cy), 140.0 * ember_life * flicker, Color(0.75, 0.24, 0.08, 0.22 * ember_life))
		draw_circle(Vector2(cx, cy), 64.0 * ember_life * flicker, Color(0.95, 0.36, 0.10, 0.35 * ember_life))

	# Batu melingkar + kayu hangus
	for i in range(7):
		var angle := float(i) * (TAU / 7.0)
		var rx := cx + cos(angle) * 44.0
		var ry := cy + sin(angle) * 20.0 + 8.0
		draw_circle(Vector2(rx, ry), 11.0, Color(0.14, 0.14, 0.16, 1.0))
	draw_line(Vector2(cx - 34.0, cy + 8.0), Vector2(cx + 30.0, cy - 4.0), Color(0.12, 0.10, 0.09, 1.0), 8.0)
	draw_line(Vector2(cx - 28.0, cy - 6.0), Vector2(cx + 32.0, cy + 10.0), Color(0.10, 0.08, 0.08, 1.0), 8.0)
	if ember_life > 0.05:
		draw_circle(Vector2(cx, cy + 2.0), 14.0 * ember_life, Color(1.0, 0.32, 0.08, 0.85 * ember_life))


func _draw_bg_gameover_ship_pass(s: Vector2) -> void:
	# Langit malam berkabut & laut gelap
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.06, 0.10, 1.0))
	var horizon := s.y * 0.52
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.03, 0.07, 0.12, 1.0))
	# Siluet pantai gelap di bawah (Tiang Suar padam)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, s.y * 0.80),
		Vector2(s.x * 0.40, s.y * 0.77),
		Vector2(s.x * 0.75, s.y * 0.79),
		Vector2(s.x, s.y * 0.82),
		Vector2(s.x, s.y),
		Vector2(0.0, s.y),
	]), Color(0.05, 0.06, 0.07, 1.0))
	# Tiang Suar gelap (tak ada suar menyala)
	var bx := s.x * 0.24
	var by := s.y * 0.82
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - 12.0, by), Vector2(bx + 12.0, by),
		Vector2(bx + 4.0, by - 76.0), Vector2(bx - 4.0, by - 76.0),
	]), Color(0.02, 0.03, 0.04, 1.0))


func _draw_bg_gameover_silent_island(s: Vector2) -> void:
	# Langit mendung kelabu dingin
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.07, 0.09, 0.12, 1.0))
	var horizon := s.y * 0.54
	var tree_line := PackedVector2Array([Vector2(0.0, horizon + 18.0)])
	for i in range(17):
		var tx := float(i) * (s.x / 16.0)
		var peak := 38.0 + float((i * 19) % 36)
		tree_line.append(Vector2(tx, horizon - peak))
	tree_line.append(Vector2(s.x, horizon + 18.0))
	draw_colored_polygon(tree_line, Color(0.04, 0.06, 0.07, 1.0))

	# Tanah gelap & puing pesawat sunyi
	draw_rect(Rect2(Vector2(0.0, horizon), Vector2(s.x, s.y - horizon)), Color(0.08, 0.10, 0.09, 1.0))
	var wx := s.x * 0.54
	var wy := horizon + 74.0
	var wreck := PackedVector2Array([
		Vector2(wx - 130.0, wy + 24.0),
		Vector2(wx - 95.0, wy - 24.0),
		Vector2(wx + 88.0, wy - 44.0),
		Vector2(wx + 125.0, wy - 96.0),
		Vector2(wx + 148.0, wy - 92.0),
		Vector2(wx + 128.0, wy + 6.0),
		Vector2(wx - 110.0, wy + 36.0),
	])
	draw_colored_polygon(wreck, Color(0.24, 0.26, 0.29, 0.95))
	draw_polyline(wreck, Color(0.10, 0.11, 0.13, 1.0), 3.0, true)


func _draw_subject_ship_dark(s: Vector2) -> void:
	var c := s * 0.5
	var k := minf(s.x, s.y) / 180.0
	# Siluet kapal penyelamat jauh di malam berkabut
	draw_colored_polygon(_scale_pts([
		Vector2(-105, 10), Vector2(105, 10), Vector2(82, 42), Vector2(-88, 42)
	], c, k), Color(0.08, 0.10, 0.14, 0.92))
	draw_colored_polygon(_scale_pts([
		Vector2(-58, 10), Vector2(-46, -24), Vector2(44, -24), Vector2(58, 10)
	], c, k), Color(0.16, 0.19, 0.24, 0.92))
	# Lampu kabin redup
	draw_rect(Rect2(c + Vector2(-28, -14) * k, Vector2(56, 8) * k), Color(0.95, 0.82, 0.52, 0.55))
	draw_line(c + Vector2(0, -24) * k, c + Vector2(0, -52) * k, Color(0.22, 0.25, 0.30, 0.9), 2.5)
	draw_circle(c + Vector2(0, -54) * k, 5.0 * k, Color(1.0, 0.90, 0.60, 0.7))


# --- Game Over Atmosphere Overlays ------------------------------------------

func _draw_gameover_embers(s: Vector2) -> void:
	var ember_life := clampf(1.0 - progress * 1.1, 0.0, 1.0)
	var origin := Vector2(s.x * 0.50, s.y * 0.65)
	for i in range(10):
		var t := fmod(elapsed * 0.45 + float(i) * 0.10, 1.0)
		var p := origin + Vector2(sin(t * 6.0 + float(i)) * 28.0, -t * 180.0)
		var alpha := sin(t * PI) * 0.75 * ember_life
		if alpha > 0.01:
			draw_circle(p, 2.5 + float(i % 2), Color(1.0, 0.46, 0.14, alpha))
		else:
			# Abu tipis tetap naik samar setelah bara padam
			var ash_a := sin(t * PI) * 0.18
			draw_circle(p, 4.0 + t * 8.0, Color(0.55, 0.56, 0.60, ash_a))


func _draw_gameover_fog_and_beam(s: Vector2) -> void:
	# Sorot lampu samar dari kapal menyapu laut gelap lalu memudar
	var sweep := sin(elapsed * 1.1) * 90.0
	var beam_alpha := clampf(1.0 - progress * 0.85, 0.0, 1.0) * 0.12
	if beam_alpha > 0.005:
		draw_colored_polygon(PackedVector2Array([
			subject_screen_pos + Vector2(0.0, -14.0),
			subject_screen_pos + Vector2(sweep - 70.0, 150.0),
			subject_screen_pos + Vector2(sweep + 70.0, 150.0),
		]), Color(0.95, 0.92, 0.75, beam_alpha))
	# Kabut laut bergerak pelan di cakrawala
	for i in range(5):
		var fx := fmod(float(i) * (s.x * 0.30) - elapsed * 24.0 + s.x * 1.5, s.x * 1.5) - s.x * 0.25
		var fy := s.y * (0.48 + float(i % 2) * 0.08)
		draw_rect(Rect2(Vector2(fx, fy), Vector2(320.0, 44.0)), Color(0.55, 0.62, 0.72, 0.08))


func _draw_gameover_drizzle_and_mist(s: Vector2) -> void:
	_draw_rain(s, 36, Color(0.68, 0.76, 0.86, 0.22))
	for i in range(4):
		var fx := fmod(float(i) * (s.x * 0.34) + elapsed * 18.0, s.x * 1.4) - s.x * 0.2
		var fy := s.y * (0.58 + float(i % 2) * 0.10)
		draw_rect(Rect2(Vector2(fx, fy), Vector2(360.0, 56.0)), Color(0.60, 0.66, 0.74, 0.09))
