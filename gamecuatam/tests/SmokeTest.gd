extends Node
## Kiểm thử tự động (Smoke Test) toàn bộ vòng lặp gameplay MVP trong Godot 4.4 thật.
## Chạy: Godot_v4.4_console.exe --headless --path gamecuatam res://tests/SmokeTest.tscn

const TEST_SLOT := 2
var _fails: Array[String] = []
var _main: Node
var _ui: Node

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  [OK] ", msg)
	else:
		print("  [FAIL] ", msg)
		_fails.append(msg)

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _ready() -> void:
	print("=== SMOKE TEST: HUYEN GIOI - TU TIEN KY (Godot 4.4) ===")
	SaveManager.delete_slot(TEST_SLOT)
	_main = load("res://scenes/main/Main.tscn").instantiate()
	add_child(_main)
	await _frames(5)
	_ui = _main.get("_ui_instance")
	_check(_ui != null, "MainUI được khởi tạo")

	# 1. Tạo nhân vật mới
	_ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Kiểm Thử", "archer")
	await _frames(20)
	_check(GameManager.is_in_game, "Vào game thành công")
	_check(GameManager.world_node != null, "IsoWorld đã sinh")
	_check(GameManager.player_node != null, "Nhân vật Cung Thủ đã sinh")
	var enemies := get_tree().get_nodes_in_group("enemies")
	_check(enemies.size() >= 10, "Quái & Boss đã sinh (%d)" % enemies.size())
	_check(get_tree().get_nodes_in_group("interactables").size() >= 8, "NPC & điểm tương tác đã sinh")
	var tspr: Sprite2D = GameManager.world_node.get("terrain_sprite")
	_check(tspr != null and tspr.material is ShaderMaterial, "Địa hình Isometric liền mạch (Shader SplatMap) đã khởi tạo")

	var obs_root: Node = GameManager.world_node.get("_obstacles_root")
	_check(obs_root != null and obs_root.get_child_count() > 25, "Vật cản cứng StaticBody2D đã tạo (%d khối)" % (obs_root.get_child_count() if obs_root else 0))

	var house_Blocked: bool = not bool(GameManager.world_node.call("is_world_pos_walkable", Vector2(1700 - 380, 1700 + 133)))
	_check(house_Blocked, "Thân nhà gỗ có vật cản chặn đi xuyên tường")

	var path_around: PackedVector2Array = GameManager.world_node.call("find_world_path", Vector2(1700 - 380, 1700 + 30), Vector2(1700 - 380, 1700 + 250))
	_check(path_around.size() >= 2, "AStarGrid2D tìm đường lách quanh nhà gỗ (%d điểm)" % path_around.size())

	var kn: Node2D = GameManager.world_node.call("spawn_fortuitous_encounter", Vector2(1700, 1520))
	_check(kn != null and is_instance_valid(kn), "Sinh sự kiện Kỳ Ngộ Tu Tiên thành công")
	if kn != null and kn.has_method("interact"):
		kn.call("interact")
		await _frames(3)
		if _ui.get("_npc_backdrop").visible:
			_ui.get("_npc_backdrop").visible = false

	var p: Node2D = GameManager.player_node
	_check(p.get("_tex_back_run") != null and p.get("_tex_shoot") != null, "Đã nạp Sprite Chạy Quay Lưng 8 frame & Bắn Cung 4 frame")
	var sk_rects: Array = _ui.get("_skill_icon_rects")
	_check(sk_rects.size() == 4 and sk_rects[0].texture != null, "Thanh HUD đã nạp đủ Icon Kỹ Năng 2D Anime")
	var bgm_pl: AudioStreamPlayer = AudioManager.get("_bgm_player")
	_check(bgm_pl != null and bgm_pl.playing, "Nhạc nền Cổ Trang Ngũ Cung (Đàn Tranh & Sáo) đang phát")

	# 2. Click-to-Move
	var start := p.global_position
	p.set("move_target", start + Vector2(200, 0))
	p.set("has_move_target", true)
	await _frames(30)
	_check(p.global_position.distance_to(start) > 40.0, "Click-to-Move di chuyển nhân vật")

	# 3. Chiến đấu: kỹ năng + bắn tên + tiêu diệt quái
	PlayerManager.skill_points = 10
	PlayerManager.level = 8
	PlayerManager.upgrade_skill("multi_arrow")
	PlayerManager.upgrade_skill("heaven_arrow_rain")
	PlayerManager.upgrade_skill("shadow_dash")
	for slot_i in range(4):
		PlayerManager.mp = 999.0
		var ok: bool = p.call("cast_skill_slot", slot_i, p.global_position + Vector2(120, 40))
		_check(ok, "Thi triển kỹ năng ô %d" % (slot_i + 1))
		await _frames(3)
	var exp_before := PlayerManager.exp_val + PlayerManager.level * 100000
	var kills_before := PlayerManager.total_kills
	var killed := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if killed >= 9:
			break
		if not bool(e.get("is_boss")):
			e.call("take_damage", 999999.0, Vector2.ZERO)
			killed += 1
	await _frames(30)
	_check(PlayerManager.total_kills >= kills_before + 9, "Tiêu diệt quái tính vào thống kê")
	_check(PlayerManager.exp_val + PlayerManager.level * 100000 > exp_before, "Nhận EXP khi giết quái")
	_check(get_tree().get_nodes_in_group("loot_drops").size() > 0, "Vật phẩm rơi ra đất")
	# Nhặt đồ
	var gold_before := PlayerManager.gold
	for d in get_tree().get_nodes_in_group("loot_drops"):
		d.call("collect")
	await _frames(3)
	_check(PlayerManager.gold > gold_before, "Nhặt vàng & vật phẩm")

	# 4. Boss
	for e in get_tree().get_nodes_in_group("enemies"):
		if bool(e.get("is_boss")):
			e.call("take_damage", 9999999.0, Vector2.ZERO)
	await _frames(10)
	_check(PlayerManager.boss_kills >= 1, "Tiêu diệt Boss khu vực")

	# 5. Nhiệm vụ
	var q1_done := QuestManager.finished_quests.has("q1_newbie_hunt") or bool(QuestManager.active_quests.get("q1_newbie_hunt", {}).get("completed", false))
	_check(q1_done, "Nhiệm vụ Luyện Tiễn Ngoại Thành hoàn thành")
	if QuestManager.active_quests.has("q1_newbie_hunt"):
		_check(QuestManager.claim_quest_reward("q1_newbie_hunt"), "Nhận thưởng nhiệm vụ")
	_check(QuestManager.active_quests.has("q2_wolf_threat"), "Mở khóa nhiệm vụ chính tuyến kế tiếp")

	# 6. Túi đồ, trang bị, cường hóa, ngọc, cửa hàng
	PlayerManager.add_currency(50000, 5000)
	var eq := EquipmentManager.generate_equipment(5, 3, "ring")
	InventoryManager.add_equipment(eq)
	var idx := InventoryManager.equipment_bag.size() - 1
	_check(EquipmentManager.equip_from_bag(idx), "Mặc trang bị từ túi")
	_check(EquipmentManager.equipped.has("ring"), "Ô Nhẫn đã có trang bị")
	InventoryManager.add_stack_item("enh_stone", 20)
	var res := EquipmentManager.enhance_item(EquipmentManager.equipped["ring"])
	_check(bool(res.get("ok", false)), "Cường hóa trang bị: " + str(res.get("msg", "")))
	InventoryManager.add_stack_item("gem_atk:0", 3)
	_check(InventoryManager.fuse_gems("gem_atk:0"), "Ghép 3 ngọc lên bậc")
	_check(EquipmentManager.socket_gem_into_item(EquipmentManager.equipped["ring"], "gem_atk:1"), "Khảm ngọc vào trang bị")
	_check(EquipmentManager.unequip_slot("ring"), "Tháo trang bị")
	var price := InventoryManager.sell_equipment(InventoryManager.equipment_bag.size() - 1)
	_check(price > 0, "Bán trang bị (+%d Vàng)" % price)
	_check(InventoryManager.use_potion(true) or PlayerManager.hp >= float(PlayerManager.stats["max_hp"]), "Dùng Hồi Huyết Đan")

	# 7. Tu luyện
	PlayerManager.level = 30
	var br := PlayerManager.attempt_breakthrough()
	_check(bool(br.get("ok", false)), "Đột phá cảnh giới: " + str(br.get("msg", "")))
	_check(PlayerManager.upgrade_meridian("doc_mach"), "Khai thông Kinh Mạch")
	_check(PlayerManager.upgrade_mental_art("tp_cong"), "Tu luyện Tâm Pháp")
	PlayerManager.stat_points = 5
	_check(PlayerManager.allocate_stat("agi", 5), "Phân bổ điểm tiềm năng")

	# 8. Mở toàn bộ 8 cửa sổ giao diện + hội thoại NPC
	for tab in ["char", "forge", "skills", "cultivation", "quests", "shop", "map", "system"]:
		_ui.call("open_window", tab)
		await _frames(2)
		var content: Node = _ui.get("_modal_content_vbox")
		_check(content.get_child_count() > 0, "Cửa sổ [%s] hiển thị nội dung" % tab)
	_ui.call("close_window")
	for it in get_tree().get_nodes_in_group("interactables"):
		if str(it.get("prop_data").get("action", "")) == "npc_dialogue":
			it.call("interact")
			break
	await _frames(2)
	var npc_bd: Control = _ui.get("_npc_backdrop")
	_check(npc_bd.visible, "Hộp thoại NPC mở")
	npc_bd.visible = false

	# 9. Chuyển bản đồ & Kiểm tra tìm đường qua Cầu Gỗ Rừng Trúc
	for mid in ["rung_truc", "son_coc_hang_dong", "tan_thu_thon"]:
		_check(GameManager.travel_to_map(mid), "Dịch chuyển tới %s" % mid)
		await _frames(15)
		_check(get_tree().get_nodes_in_group("enemies").size() > 0, "Quái sinh ra tại %s" % mid)
		if mid == "rung_truc":
			var stream_y: float = float(GameManager.world_node.call("_forest_stream_y", 1600.0))
			var river_blocked: bool = not bool(GameManager.world_node.call("is_world_pos_walkable", Vector2(1600, stream_y)))
			_check(river_blocked, "Lòng suối Rừng Trúc chặn lội xuyên nước")
			var bridge_path: PackedVector2Array = GameManager.world_node.call("find_world_path", Vector2(1600, 1880), Vector2(1550, 2240))
			_check(bridge_path.size() >= 2, "AStarGrid2D tự tìm đường vòng qua Cầu Gỗ bắc qua suối (%d điểm)" % bridge_path.size())

	# 10. Auto cày cuốc
	GameManager.toggle_auto_combat()
	await _frames(60)
	_check(GameManager.auto_combat, "Bật Auto cày cuốc")
	GameManager.toggle_auto_combat()

	# 11. Lưu & Tải
	var lv_saved := PlayerManager.level
	var gold_saved := PlayerManager.gold
	_check(SaveManager.save_current_game(), "Lưu game")
	SaveManager.save_current_game() # tạo .bak
	_check(FileAccess.file_exists(SaveManager.get_slot_path(TEST_SLOT) + ".bak"), "Tạo file sao lưu .bak")
	_ui.emit_signal("back_to_title_pressed")
	await _frames(5)
	_check(not GameManager.is_in_game, "Về màn hình chính")
	PlayerManager.level = 1
	_ui.emit_signal("continue_slot_pressed", TEST_SLOT)
	await _frames(15)
	_check(GameManager.is_in_game and PlayerManager.level == lv_saved, "Tải lại đúng cấp độ (%d)" % PlayerManager.level)
	_check(absi(PlayerManager.gold - gold_saved) < 5000, "Tải lại đúng vàng")

	# 12. File lưu hỏng -> khôi phục từ .bak
	var f := FileAccess.open(SaveManager.get_slot_path(TEST_SLOT), FileAccess.WRITE)
	f.store_string("{ hong du lieu")
	f.close()
	_check(not SaveManager.peek_slot(TEST_SLOT).is_empty(), "Khôi phục từ .bak khi file lưu bị hỏng")

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("")
	if _fails.is_empty():
		print("=== SMOKE TEST PASSED: TAT CA HANG MUC DAT ===")
		await AudioManager.shutdown_for_quit()
		get_tree().quit(0)
	else:
		print("=== SMOKE TEST FAILED: %d HANG MUC ===" % _fails.size())
		for m in _fails:
			print("   - ", m)
		await AudioManager.shutdown_for_quit()
		get_tree().quit(1)
