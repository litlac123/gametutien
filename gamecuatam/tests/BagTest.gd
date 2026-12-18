extends Node
## Kiểm thử túi đồ đầy: tự bán đồ yếu thay vì bỏ đồ dưới đất.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/BagTest.tscn

const TEST_SLOT := 6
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
	main.get("_ui_instance").emit_signal("start_new_game_pressed", TEST_SLOT, "Thu Nghiem", "archer")
	for _i in range(20): await get_tree().process_frame
	await _test_full_bag()
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== BAG TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)

func _test_full_bag() -> void:
	print("-- Tui do day --")
	InventoryManager.equipment_bag.clear()
	for i in range(InventoryManager.max_bag_slots):
		InventoryManager.add_equipment(EquipmentManager.generate_equipment(3, 0, "ring"))
	_check(InventoryManager.equipment_bag.size() == InventoryManager.max_bag_slots, "Tui day 48/48")
	var gold0 := PlayerManager.gold
	var strong := EquipmentManager.generate_equipment(20, 2, "ring")
	_check(InventoryManager.add_equipment(strong), "Do manh hon van nhat duoc khi tui day")
	_check(InventoryManager.equipment_bag.has(strong), "Do manh nam trong tui")
	_check(PlayerManager.gold > gold0, "Mon yeu nhat da tu ban lay Vang")
	var weak := EquipmentManager.generate_equipment(1, 0, "ring")
	var gold1 := PlayerManager.gold
	_check(InventoryManager.add_equipment(weak) and not InventoryManager.equipment_bag.has(weak) and PlayerManager.gold > gold1, "Do yeu hon tu ban luon, khong nam lai dat")
	for it in InventoryManager.equipment_bag:
		it["locked"] = true
	var epic := EquipmentManager.generate_equipment(10, 4, "ring")
	_check(not InventoryManager.add_equipment(epic), "Tui day do da Khoa: do quy giu duoi dat, khong ban bay")
	_check(InventoryManager.equipment_bag.size() == InventoryManager.max_bag_slots, "Khong vuot qua 48 o")
	InventoryManager.equipment_bag.clear()
