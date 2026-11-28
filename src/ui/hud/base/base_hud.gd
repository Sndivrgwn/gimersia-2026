class_name BaseHUD
extends CanvasLayer

## Hint lokasi base (read-only). Tersembunyi setelah base ditentukan.

const HINT := "Pasang Camp"
const PREVIEW_OFFER := "Pasang Camp · Esc: Batal"

@export var anchor: CampAnchor
@export var placement: BasePlacementController

@onready var _panel: PanelContainer = get_node_or_null("Root/BasePanel") as PanelContainer
@onready var _label: Label = get_node_or_null("Root/BasePanel/Hint") as Label

var _text: String = ""


func _ready() -> void:
	layer = 10
	refresh()


func _process(_delta: float) -> void:
	refresh()


func get_text() -> String:
	return _text


func is_showing() -> bool:
	return _panel != null and _panel.visible


## Petunjuk base hanyalah teks HUD, bukan panel modal: jangan blokir menu Jeda.
func blocks_pause() -> bool:
	return false


func refresh() -> void:
	if anchor == null:
		anchor = CampAnchor.find_anchor(self)
	if placement == null:
		placement = _find_placement()
	var founded := anchor != null and anchor.is_founded()
	var preview := placement != null and placement.is_preview_active()
	if founded and not preview:
		_set_text("")
		return
	if preview:
		var reason := String(placement.get_result().get("reason", ""))
		_set_text("%s\n%s" % [reason, PREVIEW_OFFER] if not reason.is_empty() else PREVIEW_OFFER)
		return
	_set_text(HINT)


func _find_placement() -> BasePlacementController:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(BasePlacementController.GROUP) as BasePlacementController


func _set_text(text: String) -> void:
	_text = text
	if _panel == null or _label == null:
		return
	_panel.visible = not text.is_empty()
	_label.text = text
	if _panel.visible:
		var min_sz := _panel.get_combined_minimum_size()
		_panel.size = min_sz
		_panel.offset_right = -14.0
		_panel.offset_left = -14.0 - min_sz.x
		_panel.offset_top = 110.0
		_panel.offset_bottom = 110.0 + min_sz.y
