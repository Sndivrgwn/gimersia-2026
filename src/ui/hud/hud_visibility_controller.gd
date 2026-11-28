class_name HudVisibilityController
extends Node

## Menyembunyikan seluruh HUD gameplay saat pengaturan `hide_hud` aktif,
## tanpa menyentuh PauseMenu maupun sub-panelnya (SettingsPanel, HelpPanel, dll.).

const HUD_NODE_PATHS: Array[String] = [
	"TimeHUD",
	"NeedsHUD",
	"HotbarHUD",
	"WeaponHUD",
	"InteractionHUD",
	"NightBanner",
	"RaidWarningHUD",
	"NightSurvivalHUD",
	"RespawnRecapHUD",
	"ProficiencyHUD",
	"ProtectionHUD",
	"DailyGoalHUD",
	"DawnRecapHUD",
	"PlaceholderLabels",
	"BaseHUD",
	"FireStarterHUD",
	"StatusEffectHUD",
	"LowHpVignette",
	"CampArrow",
	"LootBagArrow",
	"ToastHUD",
	"DamageNumbers",
	"HitDirection",
	"HintManager/HintLayer",
]

var _root: Node
var _settings: SettingsService
var _hidden: bool = false
var _saved_visibility: Dictionary = {}


func setup(p_root: Node, p_settings: SettingsService) -> void:
	_root = p_root
	if _settings != null and _settings.changed.is_connected(_on_setting_changed):
		_settings.changed.disconnect(_on_setting_changed)
	_settings = p_settings
	if _settings != null and not _settings.changed.is_connected(_on_setting_changed):
		_settings.changed.connect(_on_setting_changed)
	apply()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	if _root == null:
		_root = get_parent()
	if _settings == null:
		_settings = SettingsService.find_service(self)
		if _settings != null and not _settings.changed.is_connected(_on_setting_changed):
			_settings.changed.connect(_on_setting_changed)
	apply()


func _process(_delta: float) -> void:
	if _hidden:
		_suppress_huds()


func apply() -> void:
	var should_hide := _settings != null and _settings.is_hud_hidden()
	if should_hide:
		_hidden = true
		_suppress_huds()
	elif _hidden:
		_hidden = false
		_restore_huds()


func is_hud_hidden() -> bool:
	return _hidden


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"hide_hud":
		apply()


func _suppress_huds() -> void:
	if _root == null or not is_instance_valid(_root):
		return
	for path in HUD_NODE_PATHS:
		var node := _root.get_node_or_null(path)
		if node == null or not (node is CanvasLayer or node is CanvasItem):
			continue
		var is_vis: bool = bool(node.get("visible"))
		if not _saved_visibility.has(node):
			_saved_visibility[node] = is_vis
		elif is_vis:
			_saved_visibility[node] = true
		if is_vis:
			node.set("visible", false)


func _restore_huds() -> void:
	for node in _saved_visibility:
		if node != null and is_instance_valid(node):
			node.set("visible", bool(_saved_visibility[node]))
	_saved_visibility.clear()
