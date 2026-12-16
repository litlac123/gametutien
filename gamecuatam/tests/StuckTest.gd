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
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== STUCK TEST: %d/%d dat ===" % [tried - fails, tried])
	get_tree().quit(0 if fails == 0 and tried > 0 else 1)
