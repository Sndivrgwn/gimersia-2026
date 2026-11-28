class_name PrologueSequencer
extends RefCounted

## State machine murni untuk urutan slide cutscene prolog.
## Mengatur indeks slide, waktu berjalan, progres teks typewriter, fase blackout,
## aksi lanjut (tap/Space), dan aksi skip penuh. Tidak bergantung pada SceneTree.

signal slide_started(index: int)
signal finished(skipped: bool)

enum Phase {
	IDLE,
	PLAYING,
	BLACKOUT,
	DONE,
}

var _config: PrologueConfig
var _phase: int = Phase.IDLE
var _slide_index: int = -1
var _slide_elapsed: float = 0.0
var _blackout_elapsed: float = 0.0
var _caption_revealed: bool = false
var _skipped: bool = false


func setup(cfg: PrologueConfig) -> void:
	_config = cfg if cfg != null else PrologueConfig.new()
	_slide_index = -1
	_slide_elapsed = 0.0
	_blackout_elapsed = 0.0
	_caption_revealed = false
	_skipped = false

	if not _config.enabled or _config.slides.is_empty():
		_finish(false)
		return

	_phase = Phase.PLAYING
	_enter_slide(0)


func tick(delta: float) -> void:
	if _phase == Phase.DONE or _phase == Phase.IDLE or delta <= 0.0:
		return

	var slide := current_slide()
	if slide == null:
		_finish(false)
		return

	if _phase == Phase.PLAYING:
		_slide_elapsed += delta
		if not _caption_revealed and visible_caption_chars() >= slide.caption.length():
			_caption_revealed = true
		var dur := maxf(slide.duration, 0.1)
		if _slide_elapsed >= dur:
			if slide.end_blackout_seconds > 0.0:
				_phase = Phase.BLACKOUT
				_blackout_elapsed = 0.0
			else:
				_advance_to_next_slide()
	elif _phase == Phase.BLACKOUT:
		_blackout_elapsed += delta
		if _blackout_elapsed >= maxf(slide.end_blackout_seconds, 0.0):
			_advance_to_next_slide()


## Dipanggil saat pemain klik / tekan Spasi / Enter.
## Jika teks masih mengetik, tampilkan penuh dulu; jika sudah penuh, loncat ke slide berikutnya.
func advance_input() -> void:
	if _phase == Phase.DONE or _phase == Phase.IDLE:
		return
	var slide := current_slide()
	if slide == null:
		_finish(false)
		return
	if _phase == Phase.PLAYING and not _caption_revealed and not slide.caption.is_empty():
		_caption_revealed = true
		return
	_advance_to_next_slide()


func skip_all() -> void:
	if _phase == Phase.DONE:
		return
	if _config != null and not _config.skip_enabled:
		return
	_finish(true)


func force_finish(as_skipped: bool = true) -> void:
	if _phase == Phase.DONE:
		return
	_finish(as_skipped)


func is_finished() -> bool:
	return _phase == Phase.DONE


func is_in_blackout() -> bool:
	return _phase == Phase.BLACKOUT


func was_skipped() -> bool:
	return _skipped


func current_index() -> int:
	return _slide_index


func current_slide() -> PrologueSlide:
	if _config == null or _slide_index < 0 or _slide_index >= _config.slides.size():
		return null
	return _config.slides[_slide_index]


func slide_count() -> int:
	return _config.slides.size() if _config != null else 0


## Progres 0..1 sepanjang durasi slide saat ini.
func slide_progress() -> float:
	var slide := current_slide()
	if slide == null:
		return 1.0
	if _phase == Phase.BLACKOUT:
		return 1.0
	return clampf(_slide_elapsed / maxf(slide.duration, 0.1), 0.0, 1.0)


func slide_elapsed() -> float:
	return _slide_elapsed


## Alpha visual slide (0..1) memperhitungkan fade-in dan fade-out.
func slide_alpha() -> float:
	var slide := current_slide()
	if slide == null or _phase == Phase.BLACKOUT or _phase == Phase.DONE:
		return 0.0
	var dur := maxf(slide.duration, 0.1)
	var fade_in_sec := clampf(slide.fade_in, 0.0, dur * 0.5)
	var fade_out_sec := clampf(slide.fade_out, 0.0, dur * 0.5)
	if fade_in_sec > 0.0 and _slide_elapsed < fade_in_sec:
		return clampf(_slide_elapsed / fade_in_sec, 0.0, 1.0)
	if fade_out_sec > 0.0 and _slide_elapsed > dur - fade_out_sec:
		return clampf((dur - _slide_elapsed) / fade_out_sec, 0.0, 1.0)
	return 1.0


## Jumlah karakter caption yang sudah tampil (typewriter).
func visible_caption_chars() -> int:
	var slide := current_slide()
	if slide == null or slide.caption.is_empty():
		return 0
	if _caption_revealed or slide.typewriter_cps <= 0.0:
		return slide.caption.length()
	var start_delay := minf(slide.fade_in * 0.4, 0.25)
	var typing_time := maxf(_slide_elapsed - start_delay, 0.0)
	return mini(int(floor(typing_time * slide.typewriter_cps)), slide.caption.length())


## Intensitas kilatan akhir slide (mis. benturan jatuh di akhir Panel 3).
func end_flash_strength() -> float:
	var slide := current_slide()
	if slide == null or slide.end_flash_alpha <= 0.0:
		return 0.0
	if _phase == Phase.BLACKOUT:
		var flash_decay := 0.28
		if _blackout_elapsed < flash_decay:
			return slide.end_flash_alpha * (1.0 - _blackout_elapsed / flash_decay)
		return 0.0
	var dur := maxf(slide.duration, 0.1)
	var ramp_window := 0.18
	if _slide_elapsed >= dur - ramp_window:
		var t := clampf((_slide_elapsed - (dur - ramp_window)) / ramp_window, 0.0, 1.0)
		return slide.end_flash_alpha * t
	return 0.0


func _enter_slide(index: int) -> void:
	_slide_index = index
	_slide_elapsed = 0.0
	_blackout_elapsed = 0.0
	var slide := current_slide()
	_caption_revealed = slide == null or slide.caption.is_empty() or slide.typewriter_cps <= 0.0
	_phase = Phase.PLAYING
	slide_started.emit(index)


func _advance_to_next_slide() -> void:
	var next_index := _slide_index + 1
	if _config == null or next_index >= _config.slides.size():
		_finish(false)
		return
	_enter_slide(next_index)


func _finish(as_skipped: bool) -> void:
	_phase = Phase.DONE
	_skipped = as_skipped
	finished.emit(as_skipped)
