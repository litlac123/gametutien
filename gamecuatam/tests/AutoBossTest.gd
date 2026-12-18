extends Node
## Auto không chạy đi đánh Boss vượt Cấp người chơi + 3 ở bản đồ thường, nhưng vẫn đánh trả khi Boss đuổi tới gần.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/AutoBossTest.tscn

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
	for _i in range(5): await get_tree().physics_frame
	main.get("_ui_instance").emit_signal("start_new_game_pressed", TEST_SLOT, "Auto Boss", "archer")
	for _i in range(20): await get_tree().physics_frame
	var p: Node2D = GameManager.player_node
	var world: Node = GameManager.world_node
	for e in get_tree().get_nodes_in_group("enemies"):
		if not bool(e.get("is_boss")):
			e.queue_free()
	for _i in range(2): await get_tree().physics_frame
	var boss: Node2D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if bool(e.get("is_boss")) and not e.is_queued_for_deletion():
			boss = e
	_check(boss != null, "Co Boss Hoa Ho (Cap %d)" % (int(boss.get("enemy_level")) if boss else 0))
	PlayerManager.level = 3
	p.global_position = Vector2(1700, 1000)
	boss.set_physics_process(false)
	boss.global_position = p.global_position + Vector2(0, -500)
	boss.set("state", 0)
	world.call("spawn_minion_near", "rabbit", p.global_position + Vector2(700, 300))
	for _i in range(2): await get_tree().physics_frame
	var t: Node2D = p.call("_find_auto_target", 1600.0)
	_check(t != null and t != boss, "Cap 3: Auto chon quai thuong, bo qua Boss Cap %d o xa" % int(boss.get("enemy_level")))
	boss.set("state", 3)
	boss.global_position = p.global_position + Vector2(0, -300)
	t = p.call("_find_auto_target", 1600.0)
	_check(t == boss, "Boss duoi toi gan (300px) thi Auto danh tra")
	boss.set("state", 0)
	boss.global_position = p.global_position + Vector2(0, -500)
	PlayerManager.level = 9
	for e in get_tree().get_nodes_in_group("enemies"):
		if not bool(e.get("is_boss")):
			e.queue_free()
	for _i in range(2): await get_tree().physics_frame
	t = p.call("_find_auto_target", 1600.0)
	_check(t == boss, "Cap 9 (Boss khong qua Cap + 3): Auto van danh Boss")
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== AUTO BOSS TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
