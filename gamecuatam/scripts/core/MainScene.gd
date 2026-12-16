extends Node
## Cảnh Gốc Điều Phối Toàn Trò Chơi (MainScene)
## Kết nối Màn Hình Chính (MainUI) với Thế Giới Isometric 2.5D (IsoWorld), quản lý Vào Game, Tiếp Tục (AFK) & Về Menu.

const IsoWorldScene := preload("res://scenes/maps/IsoWorld.tscn")
const MainUIScene := preload("res://scenes/ui/MainUI.tscn")

var _world_instance: Node2D = null
var _ui_instance: CanvasLayer = null

func _ready() -> void:
	randomize()
	_ui_instance = MainUIScene.instantiate() as CanvasLayer
	add_child(_ui_instance)

	_ui_instance.connect("start_new_game_pressed", _on_start_new_game)
	_ui_instance.connect("continue_slot_pressed", _on_continue_slot)
	_ui_instance.connect("back_to_title_pressed", _on_back_to_title)

func _on_start_new_game(slot: int, hero_name: String, cls_id: String) -> void:
	_destroy_world_if_any()
	GameManager.start_new_game(slot, hero_name, cls_id)
	_spawn_world_and_enter_hud()
	EventBus.combat_log_added.emit("[color=#7affc8]✦ Chào mừng [%s] bước vào Huyền Giới – Tu Tiên Ký![/color]" % hero_name)
	EventBus.combat_log_added.emit("[color=#ffd76a]💡 Mẹo: Click Chuột Trái để di chuyển, nói chuyện NPC hoặc khóa mục tiêu bắn cung![/color]")

func _on_continue_slot(slot: int) -> void:
	_destroy_world_if_any()
	var afk_info: Dictionary = GameManager.continue_game(slot)
	if not GameManager.is_in_game:
		EventBus.toast_requested.emit("Không thể đọc dữ liệu ô lưu này!", Color(1.0, 0.45, 0.45))
		return
	_spawn_world_and_enter_hud()
	var hname := str(PlayerManager.profile.get("name", "Thanh Ngọc"))
	EventBus.combat_log_added.emit("[color=#7affc8]✦ Chào mừng đạo hữu [%s] tái xuất giang hồ![/color]" % hname)
	if not afk_info.is_empty():
		var mins := int(afk_info.get("minutes", 0))
		var exp_g := int(afk_info.get("exp", 0))
		var gold_g := int(afk_info.get("gold", 0))
		var st_g := int(afk_info.get("stones", 0))
		var sub := "Tĩnh tọa %d phút: +%d EXP · +%d Vàng · +%d Linh Thạch" % [mins, exp_g, gold_g, st_g]
		EventBus.banner_requested.emit("THU HOẠCH TU LUYỆN AFK!", sub, Color(0.45, 1.0, 0.84))
		EventBus.combat_log_added.emit("[color=#ffd76a]☯ %s[/color]" % sub)

func _spawn_world_and_enter_hud() -> void:
	_world_instance = IsoWorldScene.instantiate() as Node2D
	add_child(_world_instance)
	if _ui_instance != null and _ui_instance.has_method("show_hud"):
		_ui_instance.call("show_hud")

func _on_back_to_title() -> void:
	GameManager.is_in_game = false
	GameManager.auto_combat = false
	_destroy_world_if_any()
	if _ui_instance != null and _ui_instance.has_method("show_main_menu"):
		_ui_instance.call("show_main_menu")

func _destroy_world_if_any() -> void:
	if _world_instance != null and is_instance_valid(_world_instance):
		remove_child(_world_instance)
		_world_instance.queue_free()
	_world_instance = null
	GameManager.world_node = null
	GameManager.player_node = null
