extends Node
## Kiểm thử đổi Vàng lấy Linh Thạch ở Thương Hội và boss rơi Linh Thạch.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/StoneTest.tscn

const TEST_SLOT := 8
var _fails := 0

func _check(cond: bool, msg: String) -> void:
	print("  [%s] %s" % ["OK" if cond else "FAIL", msg])
	if not cond:
		_fails += 1

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	for _i in range(5): await get_tree().process_frame
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Linh Thach", "archer")
	for _i in range(20): await get_tree().process_frame

	PlayerManager.gold = 1000
	var s0 := PlayerManager.spirit_stones
	_check(PlayerManager.buy_spirit_stones(10), "Doi 10 Linh Thach")
	_check(PlayerManager.spirit_stones == s0 + 10 and PlayerManager.gold == 1000 - 10 * PlayerManager.SPIRIT_STONE_PRICE, "Tru dung Vang, cong dung Linh Thach")
	_check(not PlayerManager.buy_spirit_stones(50), "Khong du Vang thi khong doi duoc")
	_check(PlayerManager.gold == 1000 - 10 * PlayerManager.SPIRIT_STONE_PRICE, "Vang khong bi tru khi doi that bai")

	ui.call("open_window", "shop")
	for _i in range(3): await get_tree().process_frame
	var found := false
	var content: Node = ui.get("_modal_content_vbox")
	for n in content.find_children("*", "Button", true, false):
		if str((n as Button).text).begins_with("Đổi x10"):
			found = true
	_check(found, "Thuong Hoi co nut Doi x10 Linh Thach")
	ui.call("close_window")

	var tbl: Dictionary = DropManager.get("tables").get("boss_fire_fox", {}) if DropManager.get("tables") != null else {}
	var cfg_ok := true
	if tbl.is_empty():
		var raw := FileAccess.get_file_as_string("res://data/drop_tables/drop_tables.json")
		tbl = (JSON.parse_string(raw) as Dictionary).get("tables", {}).get("boss_fire_fox", {})
	var ss: Array = tbl.get("spirit_stones", [0, 0])
	_check(int(ss[0]) >= 27, "Hoa Ho roi it nhat 27 Linh Thach (hien %s)" % str(ss))

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== STONE TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
