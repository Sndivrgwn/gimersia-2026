class_name NightBanner
extends Control

## Mission 7: banner malam 4 s.
##
## Popup fajar (malam -> pagi) sengaja tidak ditampilkan: transisi pagi sudah
## diwakili jam HUD, dan banner lama muncul di sudut tanpa tempat yang benar.

const SHOW_TIME := 4.0
const EMBER_SNUFF_DAY := 5

@export var clock: Node

var _timer: float = 0.0
var _text: String = ""
var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_label = Label.new()
	_label.name = "BannerLabel"
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_path := "res://assets/fonts/nunito/Nunito-Bold.ttf"
	if ResourceLoader.exists(font_path):
		_label.add_theme_font_override("font", load(font_path) as Font)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("#3E271A"))
	var tex_path := "res://assets/textures/ui/interaction/interaksi_panel.png"
	if ResourceLoader.exists(tex_path):
		var box := StyleBoxTexture.new()
		box.texture = load(tex_path) as Texture2D
		box.texture_margin_left = 16.0
		box.texture_margin_top = 14.0
		box.texture_margin_right = 16.0
		box.texture_margin_bottom = 16.0
		box.content_margin_left = 16.0
		box.content_margin_top = 8.0
		box.content_margin_right = 16.0
		box.content_margin_bottom = 10.0
		_label.add_theme_stylebox_override("normal", box)
	add_child(_label)
	_connect()


func _connect() -> void:
	if clock == null:
		clock = get_node_or_null("/root/DayNightManager")
	if clock == null:
		return
	if clock.has_signal(&"night_started") and not clock.night_started.is_connected(_on_night_started):
		clock.night_started.connect(_on_night_started)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		visible = false


func _on_night_started(day: int) -> void:
	show_night(day)


func show_night(day: int) -> void:
	var suffix := " - Ember Snuff aktif" if day >= EMBER_SNUFF_DAY else ""
	_show("Malam %d dimulai%s" % [day, suffix])


func _show(text: String) -> void:
	_text = text
	if _label != null:
		_label.text = text
	visible = true
	_timer = SHOW_TIME


func get_text() -> String:
	return _text


func is_showing() -> bool:
	return visible and _timer > 0.0
