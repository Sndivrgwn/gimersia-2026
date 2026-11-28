class_name RaidWarningHUD
extends Control

## Mission 9: banner baca-saja saat raid mendekat. Gaya sama dengan NightBanner
## (label di tengah atas, hilang sendiri). Tidak menulis state gameplay apa pun.

const WARNING_TEXT := "Babi hutan mendekati base!"
const FEEDBACK_KIND := &"raid_warning"

@export var director: Node

var _timer: float = 0.0
var _text: String = ""
var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_label = Label.new()
	_label.name = "RaidWarningLabel"
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_path := "res://assets/fonts/nunito/Nunito-Bold.ttf"
	if ResourceLoader.exists(font_path):
		_label.add_theme_font_override("font", load(font_path) as Font)
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color("#E58A73"))
	_label.add_theme_color_override("font_outline_color", Color("#3E271A"))
	_label.add_theme_constant_override("outline_size", 2)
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
	_connect_director()


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer = maxf(_timer - delta, 0.0)
	if _timer <= 0.0:
		visible = false


# --- Read API ---------------------------------------------------------------

func get_text() -> String:
	return _text


func is_showing() -> bool:
	return visible and _timer > 0.0


func get_remaining() -> float:
	return _timer


# --- Hook -------------------------------------------------------------------

func show_warning(seconds: float) -> void:
	_text = WARNING_TEXT
	_timer = maxf(seconds, 0.1)
	if _label != null:
		_label.text = _text
	visible = true
	_emit_feedback()


func _connect_director() -> void:
	if director == null:
		var tree := get_tree()
		if tree != null:
			director = tree.get_first_node_in_group(RaidDirector.GROUP)
	if director == null:
		return
	if director.has_signal(&"raid_warning") and not director.raid_warning.is_connected(_on_raid_warning):
		director.raid_warning.connect(_on_raid_warning)


func _on_raid_warning(_day: int, _count: int, seconds: float) -> void:
	show_warning(seconds)


## Hook event feedback opsional (CombatFeedback.feedback_event bila ada).
func _emit_feedback() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var feedback := tree.get_first_node_in_group(&"combat_feedback")
	if feedback == null or not feedback.has_signal(&"feedback_event"):
		return
	feedback.feedback_event.emit(FEEDBACK_KIND, CampAnchor.center_of(self))
