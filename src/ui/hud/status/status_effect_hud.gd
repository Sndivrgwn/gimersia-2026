class_name StatusEffectHUD
extends CanvasLayer

## Daftar efek status aktif (read-only) di kiri bawah layar.
## Tanpa efek, HUD tidak menampilkan apa pun.

const PLAYER_GROUP := &"player"
const COMPONENT_NAME := "StatusEffectsComponent"
const REFRESH_INTERVAL := 0.25

var _component: StatusEffectsComponent
var _label: Label
var _timer: float = 0.0


func _ready() -> void:
	layer = 15
	_build()
	_bind()


func _process(delta: float) -> void:
	_timer += delta
	if _timer < REFRESH_INTERVAL:
		return
	_timer = 0.0
	refresh()


func refresh() -> void:
	if _label == null:
		return
	if _component == null:
		_bind()
	if _component == null:
		_label.text = ""
		_label.visible = false
		return
	var lines := PackedStringArray()
	for effect in _component.get_effects():
		lines.append(_component.format_effect(effect))
	_label.text = "\n".join(lines)
	_label.visible = not _label.text.is_empty()


func get_text() -> String:
	return _label.text if _label != null else ""


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_label = Label.new()
	_label.name = "Effects"
	_label.visible = false
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_path := "res://assets/fonts/nunito/Nunito-Bold.ttf"
	if ResourceLoader.exists(font_path):
		_label.add_theme_font_override("font", load(font_path) as Font)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color("#3E271A"))
	var tex_path := "res://assets/textures/ui/interaction/interaksi_panel.png"
	if ResourceLoader.exists(tex_path):
		var box := StyleBoxTexture.new()
		box.texture = load(tex_path) as Texture2D
		box.texture_margin_left = 16.0
		box.texture_margin_top = 14.0
		box.texture_margin_right = 16.0
		box.texture_margin_bottom = 16.0
		box.content_margin_left = 14.0
		box.content_margin_top = 6.0
		box.content_margin_right = 14.0
		box.content_margin_bottom = 8.0
		_label.add_theme_stylebox_override("normal", box)
	root.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.offset_left = 14.0
	_label.offset_bottom = -20.0


func _bind() -> void:
	if _component != null:
		return
	var tree := get_tree()
	if tree == null:
		return
	var player := tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null:
		return
	_component = player.get_node_or_null(COMPONENT_NAME) as StatusEffectsComponent
