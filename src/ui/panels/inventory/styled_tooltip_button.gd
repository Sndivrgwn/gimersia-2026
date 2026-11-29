class_name StyledTooltipButton
extends Button

## Tombol dengan tooltip kustom bergaya walnut-stitched (menghindari tooltip abu-abu bawaan Godot).

const TOOLTIP_BG: Texture2D = preload("res://assets/textures/ui/02_panel/panel_walnut_stitched.png")
const FONT_TITLE: FontFile = preload("res://assets/fonts/nunito/Nunito-ExtraBold.ttf")
const FONT_BODY: FontFile = preload("res://assets/fonts/nunito/Nunito-Medium.ttf")

@export var tooltip_title: String = ""
@export_multiline var tooltip_body: String = ""


func _make_custom_tooltip(_for_text: String) -> Object:
	if tooltip_title.is_empty() and tooltip_body.is_empty() and tooltip_text.is_empty():
		return null

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.custom_minimum_size = Vector2(210.0, 0.0)

	var style := StyleBoxTexture.new()
	style.texture = TOOLTIP_BG
	style.texture_margin_left = 34.0
	style.texture_margin_top = 34.0
	style.texture_margin_right = 34.0
	style.texture_margin_bottom = 34.0
	style.content_margin_left = 18.0
	style.content_margin_top = 14.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override(&"panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override(&"separation", 4)
	panel.add_child(vbox)

	var title_text := tooltip_title if not tooltip_title.is_empty() else tooltip_text
	if not title_text.is_empty():
		var title := Label.new()
		title.text = title_text
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_override(&"font", FONT_TITLE)
		title.add_theme_font_size_override(&"font_size", 15)
		title.add_theme_color_override(&"font_color", Color(0.969, 0.945, 0.898, 1.0))
		vbox.add_child(title)

	if not tooltip_body.is_empty():
		var body := Label.new()
		body.text = tooltip_body
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(180.0, 0.0)
		body.add_theme_font_override(&"font", FONT_BODY)
		body.add_theme_font_size_override(&"font_size", 12)
		body.add_theme_color_override(&"font_color", Color(0.922, 0.85, 0.74, 0.92))
		vbox.add_child(body)

	return panel
