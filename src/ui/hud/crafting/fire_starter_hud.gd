class_name FireStarterHUD
extends CanvasLayer

## Read-only HUD minigame gesek batu: bar dengan zona, marker, dan status.

const WIDTH := 324.0
const HEIGHT := 39.0
const BAR_TEXTURE_PATH := "res://assets/textures/ui/fiksui/fire starter.png"
const STATUS_PANEL_PATH := "res://assets/textures/ui/interaction/interaksi_panel.png"
const FONT_BOLD_PATH := "res://assets/fonts/nunito/Nunito-Bold.ttf"
const TEXT_IDLE := ""
const TEXT_MISS := "Meleset"
const TEXT_GOOD := "Percikan!"
const TEXT_PERFECT := "Percikan!"
const TEXT_SUCCESS := "Api menyala!"
const TEXT_FAIL := "Gagal, batu aus"

@export var controller: FireStarterController

var _status: Label
var _bar_texture: TextureRect
var _bar: ColorRect
var _good: ColorRect
var _perfect: ColorRect
var _marker: ColorRect
var _text: String = ""


func _ready() -> void:
	layer = 23
	_build()
	refresh()


func _process(_delta: float) -> void:
	refresh()


func get_status_text() -> String:
	return _text


func is_showing() -> bool:
	return _status != null and _status.visible


func refresh() -> void:
	if controller == null:
		controller = _find_controller()
	if controller == null:
		_set_text(TEXT_IDLE, false)
		return
	var active := controller.is_active()
	var result_visible := controller.state == FireStarterController.State.RESULT
	var showing := active or result_visible
	_set_text(_resolve_text(), showing)
	if showing:
		var pad := 12.0
		var usable := WIDTH - pad * 2.0
		_marker.position = Vector2(pad + usable * controller.get_marker() - 2.0, 2.0)
	_set_marker_visible(showing)


func _resolve_text() -> String:
	if controller == null:
		return TEXT_IDLE
	if controller.state == FireStarterController.State.RESULT:
		return TEXT_SUCCESS if controller.get_last_success() else TEXT_FAIL
	if not controller.is_active():
		return TEXT_IDLE
	match controller.get_last_quality():
		FireStarterController.Quality.PERFECT:
			return TEXT_PERFECT
		FireStarterController.Quality.GOOD:
			return TEXT_GOOD
		_:
			return TEXT_MISS if controller.get_strikes() > 0 else ""


func _find_controller() -> FireStarterController:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(FireStarterController.GROUP) as FireStarterController


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	root.offset_left = -WIDTH * 0.5
	root.offset_right = WIDTH * 0.5
	root.offset_top = -200.0
	root.offset_bottom = -200.0 + HEIGHT + 40.0
	add_child(root)

	var has_tex := ResourceLoader.exists(BAR_TEXTURE_PATH)
	if has_tex:
		_bar_texture = TextureRect.new()
		_bar_texture.name = "BarTexture"
		_bar_texture.texture = load(BAR_TEXTURE_PATH) as Texture2D
		_bar_texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_bar_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bar_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_bar_texture.size = Vector2(WIDTH, HEIGHT)
		_bar_texture.position = Vector2.ZERO
		_bar_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_bar_texture)

	_bar = ColorRect.new()
	_bar.name = "Bar"
	_bar.color = Color(0.15, 0.15, 0.15, 0.0 if has_tex else 0.7)
	_bar.size = Vector2(WIDTH, HEIGHT)
	_bar.position = Vector2.ZERO
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar)

	var config := controller.config if controller != null else FireStarterConfig.new()
	_good = ColorRect.new()
	_good.name = "GoodZone"
	_good.color = Color(0.9, 0.8, 0.3, 0.0 if has_tex else 0.55)
	_good.size = Vector2(WIDTH * config.good_zone, HEIGHT)
	_good.position = Vector2(WIDTH * (0.5 - config.good_zone * 0.5), 0.0)
	_good.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_good)

	_perfect = ColorRect.new()
	_perfect.name = "PerfectZone"
	_perfect.color = Color(0.3, 0.95, 0.4, 0.0 if has_tex else 0.8)
	_perfect.size = Vector2(WIDTH * config.perfect_zone, HEIGHT)
	_perfect.position = Vector2(WIDTH * (0.5 - config.perfect_zone * 0.5), 0.0)
	_perfect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_perfect)

	_marker = ColorRect.new()
	_marker.name = "Marker"
	_marker.color = Color(0.243137, 0.152941, 0.101961, 1.0) if has_tex else Color(1.0, 1.0, 1.0, 1.0)
	_marker.size = Vector2(4.0, HEIGHT - 4.0)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_marker)

	_status = Label.new()
	_status.name = "Status"
	_status.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FONT_BOLD_PATH):
		_status.add_theme_font_override("font", load(FONT_BOLD_PATH) as Font)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color("#3E271A"))
	if ResourceLoader.exists(STATUS_PANEL_PATH):
		var box := StyleBoxTexture.new()
		box.texture = load(STATUS_PANEL_PATH) as Texture2D
		box.texture_margin_left = 16.0
		box.texture_margin_top = 14.0
		box.texture_margin_right = 16.0
		box.texture_margin_bottom = 16.0
		box.content_margin_left = 14.0
		box.content_margin_top = 6.0
		box.content_margin_right = 14.0
		box.content_margin_bottom = 8.0
		_status.add_theme_stylebox_override("normal", box)
	_status.position = Vector2(0.0, HEIGHT + 6.0)
	_status.custom_minimum_size = Vector2(WIDTH, 0.0)
	root.add_child(_status)


func _set_text(value: String, visible_value: bool) -> void:
	_text = value
	if _status != null:
		_status.text = value
		_status.visible = visible_value and not value.is_empty()


func _set_marker_visible(value: bool) -> void:
	if _bar_texture != null:
		_bar_texture.visible = value
	if _marker != null:
		_marker.visible = value
	if _bar != null:
		_bar.visible = value
	if _good != null:
		_good.visible = value
	if _perfect != null:
		_perfect.visible = value
