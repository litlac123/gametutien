extends Node
## Kiểm thử Auto tự mặc đồ tốt hơn và không mở Bảo Rương khi túi đầy.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/AutoEquipTest.tscn

const TEST_SLOT := 9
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
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Mac Do", "archer")
	for _i in range(20): await get_tree().process_frame

	PlayerManager.level = 10
	InventoryManager.equipment_bag.clear()
	var helm := EquipmentManager.generate_equipment(10, 2)
	helm["slot"] = "helmet"
	var too_high := EquipmentManager.generate_equipment(30, 3)
	too_high["req_lv"] = 30
	InventoryManager.equipment_bag.append(helm)
	InventoryManager.equipment_bag.append(too_high)
	var had_helmet: bool = not (EquipmentManager.equipped.get("helmet", {}) as Dictionary).is_empty()
	var n := EquipmentManager.auto_equip_best()
	_check(n >= 1, "Auto mac it nhat 1 mon (da mac %d)" % n)
	_check(not (EquipmentManager.equipped.get("helmet", {}) as Dictionary).is_empty(), "O Mu da co do (truoc do co: %s)" % str(had_helmet))
	_check(InventoryManager.equipment_bag.has(too_high), "Khong mac mon chua du cap")
	_check(EquipmentManager.auto_equip_best() == 0, "Goi lai khong thay do lung tung")

	# Bảo Rương khi túi đầy: không trừ tiền, không mất đồ
	while InventoryManager.equipment_bag.size() < InventoryManager.max_bag_slots:
		InventoryManager.equipment_bag.append(EquipmentManager.generate_equipment(1, 0))
	PlayerManager.gold = 100000
	ui.call("open_window", "shop")
	for _i in range(3): await get_tree().process_frame
	var chest_btn: Button = null
	for b in ui.get("_modal_content_vbox").find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with("🎁 Mở Bảo Rương"):
			chest_btn = b
	_check(chest_btn != null, "Tim thay nut Mo Bao Ruong")
	if chest_btn:
		chest_btn.emit_signal("pressed")
		_check(PlayerManager.gold == 100000, "Tui day: khong bi tru tien (con %d)" % PlayerManager.gold)
	ui.call("close_window")

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== AUTO EQUIP TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
