extends CanvasLayer

## HUD read-only untuk InteractorComponent: prompt, progress bar, alasan blokir.
##
## HUD tidak menyimpan progres atau target; semuanya dibaca dari sinyal
## InteractorComponent (pola yang sama dengan NeedsHUD).

const PLAYER_GROUP := &"player"
const INTERACTOR_NAME := "InteractorComponent"
const WORLD_RIGHT_OFFSET := 28.0
const VIEWPORT_MARGIN := 8.0
const PANEL_STACK_GAP := 6.0

## Opsional; bila kosong dicari lewat grup "player" -> InteractorComponent.
@export var interactor: InteractorComponent
## Opsional; bila kosong dicari lewat grup "player" -> RepairComponent.
## Panel repair hanya muncul saat ada struktur rusak dalam jangkauan.
@export var repair_component: RepairComponent

@onready var _panel: Control = $Root/Panel
@onready var _prompt: Label = $Root/Panel/Margin/VBox/PromptRow/Prompt
@onready var _bar: ProgressBar = $Root/Panel/Margin/VBox/Bar
@onready var _blocked: Label = $Root/Panel/Margin/VBox/Blocked
@onready var _repair_panel: Control = get_node_or_null("Root/RepairPanel") as Control
@onready var _repair_label: Label = get_node_or_null("Root/RepairPanel/VBox/Prompt") as Label
@onready var _repair_bar: ProgressBar = get_node_or_null("Root/RepairPanel/VBox/Bar") as ProgressBar
@onready var _repair_blocked: Label = get_node_or_null("Root/RepairPanel/VBox/Blocked") as Label

var _current_target: Interactable
var _current_repair_target: CampStructure


func _ready() -> void:
	if interactor == null:
		interactor = _find_interactor()
	if interactor == null:
		push_warning("InteractionHUD: InteractorComponent tidak ditemukan.")
		_panel.visible = false
	else:
		interactor.target_changed.connect(_on_target_changed)
		interactor.progress_changed.connect(_on_progress_changed)
		interactor.interaction_blocked.connect(_on_blocked)
		interactor.interaction_completed.connect(_on_finished)
		interactor.interaction_cancelled.connect(_on_finished)

		_bar.max_value = 1.0
		_bar.value = 0.0
		_bar.visible = false
		_on_target_changed(interactor.get_target())
		_on_progress_changed(interactor.get_progress_ratio())

	_setup_repair()


func _process(_delta: float) -> void:
	_refresh_panel_positions()


func _on_target_changed(target: Interactable) -> void:
	_current_target = target
	_panel.visible = target != null
	_blocked.text = ""
	_blocked.visible = false
	_prompt.text = "" if target == null else _format_prompt(target.get_prompt(interactor))
	if target != null:
		_panel.reset_size()
	_refresh_panel_positions()


func _refresh_panel_positions() -> void:
	if _panel != null and _panel.visible and is_instance_valid(_current_target):
		_position_panel_near(_panel, _current_target)
	if _repair_panel != null and _repair_panel.visible and is_instance_valid(_current_repair_target):
		_position_panel_near(_repair_panel, _current_repair_target)
		if _panel != null and _panel.visible:
			var panel_rect := Rect2(_panel.position, _panel.size)
			var repair_rect := Rect2(_repair_panel.position, _repair_panel.size)
			if panel_rect.intersects(repair_rect):
				var below_y := _panel.position.y + _panel.size.y + PANEL_STACK_GAP
				var above_y := _panel.position.y - _repair_panel.size.y - PANEL_STACK_GAP
				var vp := get_viewport()
				var vp_height := vp.get_visible_rect().size.y if vp != null else 1080.0
				if below_y + _repair_panel.size.y + VIEWPORT_MARGIN <= vp_height or above_y < VIEWPORT_MARGIN:
					_repair_panel.position.y = minf(below_y, maxf(VIEWPORT_MARGIN, vp_height - _repair_panel.size.y - VIEWPORT_MARGIN))
				else:
					_repair_panel.position.y = above_y


func _position_panel_near(panel: Control, target: Node) -> void:
	if panel == null or not (target is CanvasItem):
		return
	var canvas_item := target as CanvasItem
	if not canvas_item.is_inside_tree():
		return
	var screen_pos := canvas_item.get_global_transform_with_canvas().origin
	var pos := Vector2(screen_pos.x + WORLD_RIGHT_OFFSET, screen_pos.y - panel.size.y * 0.5)
	var vp := get_viewport()
	if vp != null:
		var vp_size := vp.get_visible_rect().size
		pos.x = clampf(pos.x, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp_size.x - panel.size.x - VIEWPORT_MARGIN))
		pos.y = clampf(pos.y, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp_size.y - panel.size.y - VIEWPORT_MARGIN))
	panel.position = pos


func _format_prompt(raw: String) -> String:
	var text := raw.strip_edges()
	for prefix in ["Tahan E: ", "Tekan E: ", "Tahan E - ", "Tekan E - ", "E: ", "E - "]:
		if text.begins_with(prefix):
			return text.substr(prefix.length()).strip_edges()
	return text


func _on_progress_changed(ratio: float) -> void:
	_bar.value = clampf(ratio, 0.0, 1.0)
	_bar.visible = _bar.value > 0.0


func _on_blocked(_target: Interactable, reason: String) -> void:
	_blocked.text = reason
	_blocked.visible = not reason.is_empty()


func _on_finished(_target: Interactable) -> void:
	_bar.value = 0.0
	_bar.visible = false
	_blocked.text = ""
	_blocked.visible = false


# --- Repair (additive) ------------------------------------------------------

func _setup_repair() -> void:
	if repair_component == null:
		repair_component = _find_repair_component()
	if repair_component == null:
		return

	repair_component.target_changed.connect(_on_repair_target_changed)
	repair_component.progress_changed.connect(_on_repair_progress)
	repair_component.repair_completed.connect(_on_repair_finished)
	repair_component.repair_blocked.connect(_on_repair_blocked)
	_on_repair_target_changed(repair_component.get_target())


func _on_repair_target_changed(structure: CampStructure) -> void:
	_current_repair_target = structure
	if _repair_panel == null:
		return
	_repair_panel.visible = structure != null
	if _repair_label != null:
		_repair_label.text = "" if structure == null else repair_component.get_target_prompt()
	if _repair_blocked != null:
		_repair_blocked.text = ""
		_repair_blocked.visible = false
	if _repair_bar != null:
		_repair_bar.value = 0.0
		_repair_bar.visible = false
	if structure != null:
		_repair_panel.reset_size()
	_refresh_panel_positions()


func _on_repair_progress(ratio: float) -> void:
	if _repair_bar == null:
		return
	_repair_bar.value = clampf(ratio, 0.0, 1.0)
	_repair_bar.visible = _repair_bar.value > 0.0


func _on_repair_blocked(_structure: CampStructure, reason: String) -> void:
	if _repair_blocked == null:
		return
	_repair_blocked.text = reason
	_repair_blocked.visible = not reason.is_empty()


func _on_repair_finished(_structure: CampStructure) -> void:
	if _repair_bar == null:
		return
	_repair_bar.value = 0.0
	_repair_bar.visible = false
	if _repair_blocked != null:
		_repair_blocked.text = ""
		_repair_blocked.visible = false


func _find_repair_component() -> RepairComponent:
	var tree := get_tree()
	if tree == null:
		return null
	var player := tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null:
		return null
	return player.get_node_or_null("RepairComponent") as RepairComponent


func _find_interactor() -> InteractorComponent:
	var tree := get_tree()
	if tree == null:
		return null
	var player := tree.get_first_node_in_group(PLAYER_GROUP)
	if player == null:
		return null
	return player.get_node_or_null(INTERACTOR_NAME) as InteractorComponent
