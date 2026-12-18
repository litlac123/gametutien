extends Node
## Chơi thử tự động (bot) để đo nhịp game: bật Auto, tiêu điểm kỹ năng/tiềm năng, nhận thưởng nhiệm vụ,
## đổi bản đồ khi đủ cấp. Ghi lại mỗi phút. Chạy với --fixed-fps 60 để chạy nhanh hơn thời gian thật.

const TEST_SLOT := 4
const MINUTES := 13
const SKILLS := ["multi_arrow", "heaven_arrow_rain", "shadow_dash", "pierce_arrow", "basic_arrow"]

var deaths := 0
var was_dead := false
var stuck_events := 0

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	for _i in range(5): await get_tree().physics_frame
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Bot", "archer")
	for _i in range(20): await get_tree().physics_frame
	GameManager.toggle_auto_combat()
	var map_id := "tan_thu_thon"
	var last_pos: Vector2 = GameManager.player_node.global_position
	var still_t := 0.0
	print("phut | map | cap | exp% | vang | linh thach | giet | boss | chet | ket | hp%")
	for minute in range(1, MINUTES + 1):
		for f in range(3600):
			await get_tree().physics_frame
			var dead := PlayerManager.hp <= 0.0
			if dead and not was_dead:
				deaths += 1
			was_dead = dead
			if f % 60 == 0:
				var p: Node2D = GameManager.player_node
				if p == null: continue
				if p.global_position.distance_to(last_pos) < 4.0 and not dead and p.get("target_enemy") != null:
					still_t += 1.0
				else:
					still_t = 0.0
				if still_t >= 8.0:
					stuck_events += 1
					if stuck_events <= 4:
						var te: Node2D = p.get("target_enemy")
						print("  KET: pos=%s target=%s id=%s dist=%.0f hp=%s dead=%s state=%s boss=%s auto=%s has_move=%s nav=%s atk_cd=%s" % [str(p.global_position.round()), str(te), str(te.get("enemy_id")), p.global_position.distance_to(te.global_position), str(te.get("hp")), str(te.get("is_dead")), str(te.get("state")), str(te.get("is_boss")), str(GameManager.auto_combat), str(p.get("has_move_target")), str(p.get("_nav_path")), str(p.get("_attack_cd"))])
					still_t = 0.0
				last_pos = p.global_position
		# Hành vi người chơi bình thường mỗi phút
		if not GameManager.auto_combat:
			GameManager.toggle_auto_combat()
		for s in SKILLS:
			while PlayerManager.skill_points > 0 and PlayerManager.upgrade_skill(s):
				pass
		if PlayerManager.stat_points > 0:
			PlayerManager.allocate_stat("agi", PlayerManager.stat_points)
		for qid in QuestManager.active_quests.keys():
			if bool(QuestManager.active_quests[qid].get("completed", false)):
				QuestManager.claim_quest_reward(qid)
		var br: Dictionary = PlayerManager.attempt_breakthrough()
		var next_map := map_id
		if PlayerManager.level >= 16: next_map = "son_coc_hang_dong"
		elif PlayerManager.level >= 9: next_map = "rung_truc"
		if next_map != map_id and GameManager.travel_to_map(next_map):
			map_id = next_map
			for _i in range(15): await get_tree().physics_frame
			if not GameManager.auto_combat: GameManager.toggle_auto_combat()
		var need := float(DataManager.get_exp_needed(PlayerManager.level))
		print("%d | %s | %d | %d | %d | %d | %d | %d | %d | %d | %d" % [minute, map_id, PlayerManager.level,
			int(100.0 * PlayerManager.exp_val / need), PlayerManager.gold, PlayerManager.spirit_stones,
			PlayerManager.total_kills, PlayerManager.boss_kills, deaths, stuck_events,
			int(100.0 * PlayerManager.hp / float(PlayerManager.stats["max_hp"]))])
	print("Ky nang: ", PlayerManager.skill_levels, " | Canh gioi: ", PlayerManager.get_realm_display_name())
	print("Tui do: ", InventoryManager.equipment_bag.size(), " trang bi, mac: ", EquipmentManager.equipped.keys())
	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0)
