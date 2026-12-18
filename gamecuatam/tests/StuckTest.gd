extends Node
## Kiểm thử gỡ kẹt: đặt nhân vật ngay sau một gốc cây, quái ở phía bên kia, bật Auto.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/StuckTest.tscn

const TEST_SLOT := 3

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Go Ket", "archer")
	await _frames(20)
	var world: Node = GameManager.world_node
	var p: Node2D = GameManager.player_node
	var obs_root: Node = world.get("_obstacles_root")
	var fails := 0
	var tried := 0
	for sb in obs_root.get_children():
		if tried >= 6:
			break
		var cs: CollisionShape2D = sb.get_child(0)
		if not (cs.shape is CircleShape2D) or absf((cs.shape as CircleShape2D).radius - 18.0) > 0.5:
			continue
		var tree_pos: Vector2 = (sb as Node2D).global_position
		var start := tree_pos + Vector2(0, -34)
		var goal := tree_pos + Vector2(0, 140)
		if not bool(world.call("is_world_pos_walkable", goal)):
			continue
		tried += 1
		p.global_position = start
		p.set("target_enemy", null)
		p.call("_compute_path_to", goal)
		await _frames(180)
		var d := p.global_position.distance_to(goal)
		var ok := d < 40.0
		print("  [%s] cay tai %s: con cach dich %.0f px" % ["OK" if ok else "FAIL", str(tree_pos), d])
		if not ok:
			fails += 1
	# Mép bản đồ: nhân vật bị chặn ở rìa, đích nằm trong đất liền
	var ws := float(world.get("world_size"))
	for edge in [[Vector2(ws - 65.0, 1300.0), Vector2(ws - 420.0, 1000.0)], [Vector2(65.0, 2200.0), Vector2(420.0, 2500.0)], [Vector2(1300.0, ws - 65.0), Vector2(1000.0, ws - 420.0)]]:
		var e_goal: Vector2 = edge[1]
		if not bool(world.call("is_world_pos_walkable", e_goal)):
			continue
		tried += 1
		p.global_position = edge[0]
		p.call("_compute_path_to", e_goal)
		var path: PackedVector2Array = p.get("_nav_path")
		var outside := false
		for wp in path:
			if wp.x < 65.0 or wp.x > ws - 65.0 or wp.y < 85.0 or wp.y > ws - 65.0:
				outside = true
		await _frames(240)
		var ed := p.global_position.distance_to(e_goal)
		var e_ok := ed < 40.0 and not outside
		print("  [%s] mep ban do tu %s: con cach dich %.0f px, duong ra ngoai vien=%s" % ["OK" if e_ok else "FAIL", str(edge[0]), ed, str(outside)])
		if not e_ok:
			fails += 1
	# Đúng chỗ bot bị kẹt khi chơi thử: mép phải Rừng Trúc
	GameManager.travel_to_map("rung_truc")
	await _frames(15)
	world = GameManager.world_node
	p = GameManager.player_node
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(2)
	tried += 1
	var rt_goal := Vector2(2208.0, 1289.0)
	p.global_position = Vector2(3135.0, 1744.0)
	p.call("_compute_path_to", rt_goal)
	await _frames(600)
	var rd := p.global_position.distance_to(rt_goal)
	print("  [%s] mep phai Rung Truc (3135,1744): con cach dich %.0f px" % ["OK" if rd < 40.0 else "FAIL", rd])
	if rd >= 40.0:
		fails += 1
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== STUCK TEST: %d/%d dat ===" % [tried - fails, tried])
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if fails == 0 and tried > 0 else 1)
