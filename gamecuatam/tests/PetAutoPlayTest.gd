extends Node
## Bot chơi thử trên Đảo Linh Thú: bật Auto (tự đánh, tự chạy tới bắt linh thú, tự cho con mạnh nhất xuất chiến).
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --fixed-fps 60 --path gamecuatam res://tests/PetAutoPlayTest.tscn

const TEST_SLOT := 6
const MINUTES := 8
var START_LEVEL := 12
var inner_high := 0   # lần đếm thấy thú Cấp 22+ trong vòng 900px quanh tâm đảo
var inner_samples := 0

var deaths := 0
var was_dead := false
var appeared := 0
var stuck := 0
var last_te_hp := -1.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--lv="):
			START_LEVEL = int(str(a).substr(5))
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	for _i in range(5): await get_tree().physics_frame
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Bot Dao", "archer")
	for _i in range(20): await get_tree().physics_frame
	PlayerManager.level = START_LEVEL
	PlayerManager.stat_points = (START_LEVEL - 1) * 5
	PlayerManager.skill_points = START_LEVEL
	PlayerManager.recalculate_stats()
	PlayerManager.heal_full()
	InventoryManager.add_stack_item("hp_potion_s", 30)
	EventBus.toast_requested.connect(func(m: String, _c: Color) -> void:
		if m.begins_with("🐾 Xuất hiện"): appeared += 1)
	GameManager.travel_to_map("dao_linh_thu")
	for _i in range(20): await get_tree().physics_frame
	GameManager.toggle_auto_combat()
	var last_pos: Vector2 = GameManager.player_node.global_position
	var still := 0
	print("phut | cap | giet | xuat hien | chuong | xuat chien | sat thuong LT | chet | ket")
	for minute in range(1, MINUTES + 1):
		for f in range(3600):
			await get_tree().physics_frame
			var dead := PlayerManager.hp <= 0.0
			if dead and not was_dead:
				deaths += 1
				var pd: Node2D = GameManager.player_node
				var te0: Variant = pd.get("target_enemy")
				var near := []
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and not bool(e.get("is_dead")) and (e as Node2D).global_position.distance_to(pd.global_position) < 300.0:
						near.append("%s L%d" % [str(e.get("enemy_id")).substr(3), int(e.get("enemy_level"))])
				print("  CHET: cach tam %d, quanh: %s" % [int(pd.global_position.distance_to(GameManager.world_node.get("safe_center"))), str(near)])
			was_dead = dead
			if f % 60 == 0:
				var p: Node2D = GameManager.player_node
				var te_now: Variant = p.get("target_enemy")
				var te_hp := float(te_now.get("hp")) if te_now != null and is_instance_valid(te_now) else -1.0
				# Kẹt = đứng yên mà mục tiêu không mất máu (đứng bắn quái thì không tính)
				if p.global_position.distance_to(last_pos) < 4.0 and not dead and (te_now != null or p.get("pending_interactable") != null) and absf(te_hp - last_te_hp) < 0.5:
					still += 1
				else:
					still = 0
				if still >= 8:
					stuck += 1
					var te: Variant = p.get("target_enemy")
					var pi: Variant = p.get("pending_interactable")
					print("  KET: pos=%s cach tam %d target=%s pending=%s nav=%s" % [str(p.global_position.round()), int(p.global_position.distance_to(GameManager.world_node.get("safe_center"))), str((te as Node2D).global_position.round()) + " " + str(te.get("state")) + " L%d hp %d/%d" % [int(te.get("enemy_level")), int(te.get("hp")), int(te.get("max_hp"))] if te != null and is_instance_valid(te) else "-", str((pi as Node2D).global_position.round()) if pi != null and is_instance_valid(pi) else "-", str(p.get("_nav_path"))])
					still = 0
				last_pos = p.global_position
				inner_samples += 1
				var cc: Vector2 = GameManager.world_node.get("safe_center")
				for e in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(e) and not bool(e.get("is_dead")) and int(e.get("enemy_level")) >= 22 and (e as Node2D).global_position.distance_to(cc) < 900.0:
						inner_high += 1
				last_te_hp = te_hp
		if not GameManager.auto_combat: GameManager.toggle_auto_combat()
		var ap := PetManager.get_active_pet()
		var comp: Node2D = PetManager.get_companion()
		var parts: Array = []
		for pp in PetManager.pets:
			parts.append("%s L%d%s" % [str(pp.get("species")).substr(3), int(pp.get("level")), "(con %d)" % int(pp.get("growth")) if str(pp.get("stage")) == "baby" else ""])
		print("%d | %d | %d | %d | %d [%s] | %s | %d | %d | %d" % [minute, PlayerManager.level, PlayerManager.total_kills, appeared,
			PetManager.pets.size(), ", ".join(parts), PetManager.pet_display_name(ap) if not ap.is_empty() else "-",
			int(comp.get("total_damage")) if comp != null else 0, deaths, stuck])
	print("Bot Cap %d: trung binh %.2f thu Cap 22+ trong vong 900px quanh tam (moi giay)" % [START_LEVEL, float(inner_high) / maxf(1.0, float(inner_samples))])
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0)
