extends Node
## Kiểm thử Đảo Linh Thú & hệ thống Linh Thú (thu phục, nuôi lớn, xuất chiến, lưu/tải, giao diện).
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/PetTest.tscn

const TEST_SLOT := 7
var _fails := 0

func _check(cond: bool, msg: String) -> void:
	print("  [%s] %s" % ["OK" if cond else "FAIL", msg])
	if not cond:
		_fails += 1

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _kill_one_beast() -> Node2D:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion() and not bool(e.get("is_dead")) and str(e.get("enemy_id")).begins_with("lt_"):
			e.call("take_damage", 999999.0, Vector2.ZERO)
			return e
	return null

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Thu Su", "archer")
	await _frames(20)

	_check(PetManager.all_species_ids().size() == 20, "Co 20 loai linh thu (%d)" % PetManager.all_species_ids().size())
	var mdata := DataManager.get_map_data("dao_linh_thu")
	_check(str(mdata.get("id", "")) == "dao_linh_thu", "Ban do Dao Linh Thu co trong maps.json")
	_check(not GameManager.travel_to_map("dao_linh_thu"), "Cap 1 chua vao duoc dao (can cap 8)")

	PlayerManager.level = 20
	PlayerManager.recalculate_stats()
	PlayerManager.heal_full()
	_check(GameManager.travel_to_map("dao_linh_thu"), "Cap 20 dich chuyen toi Dao Linh Thu")
	await _frames(30)
	var world: Node = GameManager.world_node
	_check(str(world.get("map_id")) == "dao_linh_thu", "Dang o Dao Linh Thu")
	var sp_pt: Vector2 = world.call("get_spawn_point")
	_check(bool(world.call("is_world_pos_walkable", sp_pt)), "Diem xuat phat di duoc")
	_check(not bool(world.call("is_world_pos_walkable", Vector2(150, 1700))), "Bien quanh dao khong di duoc")
	var beasts := 0
	var others := 0
	var lv_near := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if str(e.get("enemy_id")).begins_with("lt_"): beasts += 1
		else: others += 1
	_check(beasts >= 10 and others == 0, "Quai tren dao deu la linh thu (%d linh thu, %d khac)" % [beasts, others])
	var near_lv := 0.0
	var far_lv := 0.0
	var nn := 0
	var nf := 0
	var c: Vector2 = world.get("safe_center")
	for _k in range(60):
		world.call("_spawn_one_monster")
	for e in get_tree().get_nodes_in_group("enemies"):
		var d := (e as Node2D).global_position.distance_to(c)
		if d < 800.0:
			near_lv += float(e.get("enemy_level")); nn += 1
		elif d > 1050.0:
			far_lv += float(e.get("enemy_level")); nf += 1
	if nn > 0 and nf > 0:
		_check(far_lv / nf > near_lv / nn + 4.0, "Gan bo thu manh hon gan quang truong (TB cap %.1f vs %.1f)" % [far_lv / nf, near_lv / nn])
	else:
		_check(false, "Khong du quai de so cap theo vung (%d gan, %d xa)" % [nn, nf])

	# --- Linh thu con xuat hien & thu phuc ---
	PetManager.debug_force_appear = "baby"
	_check(_kill_one_beast() != null, "Ha 1 linh thu hoang")
	await _frames(3)
	var caps := get_tree().get_nodes_in_group("capturables")
	_check(caps.size() == 1, "Xuat hien 1 linh thu con de bat (%d)" % caps.size())
	PetManager.debug_force_appear = ""
	if caps.size() > 0:
		caps[0].call("interact")
	await _frames(3)
	_check(PetManager.pets.size() == 1 and str(PetManager.pets[0].get("stage")) == "baby", "Bat duoc linh thu con")
	_check(int(PetManager.pets[0].get("level")) == 1, "Linh thu con bat dau o cap 1")
	var baby_uid := str(PetManager.pets[0].get("uid"))

	# --- Linh thu truong thanh xuat hien & thu phuc ---
	PetManager.debug_force_appear = "adult"
	var killed := _kill_one_beast()
	var adult_species := str(killed.get("enemy_id")) if killed != null else ""
	await _frames(3)
	PetManager.debug_force_appear = ""
	var old_rate := float(PetManager.cfg().get("adult_capture_rate", 0.6))
	PetManager.cfg()["adult_capture_rate"] = 1.0
	caps = get_tree().get_nodes_in_group("capturables")
	_check(caps.size() >= 1, "Xuat hien linh thu truong thanh")
	if caps.size() > 0:
		caps[0].call("interact")
	await _frames(3)
	PetManager.cfg()["adult_capture_rate"] = old_rate
	var ap := PetManager.get_active_pet()
	_check(PetManager.pets.size() == 2, "Chuong co 2 con")
	_check(str(ap.get("stage")) == "adult" and str(ap.get("species")) == adult_species, "Con truong thanh tu dong xuat chien (%s)" % adult_species)
	_check(int(ap.get("level")) == int(PetManager.get_species(adult_species).get("level")), "Con truong thanh mang cap cua loai")

	# --- Bat that bai: linh thu bo chay ---
	PetManager.cfg()["adult_capture_rate"] = 0.0
	PetManager.debug_force_appear = "adult"
	_kill_one_beast()
	await _frames(3)
	PetManager.debug_force_appear = ""
	for cp in get_tree().get_nodes_in_group("capturables"):
		cp.call("interact")
	await _frames(3)
	PetManager.cfg()["adult_capture_rate"] = old_rate
	_check(PetManager.pets.size() == 2, "Bat that bai thi khong them linh thu")
	_check(get_tree().get_nodes_in_group("capturables").is_empty(), "Linh thu bat hut thi bo chay")

	# --- Linh thu xuat chien danh quai ---
	var comp: Node2D = PetManager.get_companion()
	_check(comp != null, "Linh thu xuat chien dang di theo nguoi choi")
	var player: Node2D = GameManager.player_node
	var dummy: Node2D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if not bool(e.get("is_dead")):
			dummy = e
			break
	if dummy != null and comp != null:
		# Ra khỏi khu an toàn (trong khu an toàn linh thú không đánh)
		player.global_position = world.get("safe_center") + Vector2(0, 620)
		dummy.set_physics_process(false)
		dummy.set("max_hp", 99999999.0)
		dummy.set("hp", 99999999.0)
		dummy.global_position = player.global_position + Vector2(120, 0)
		comp.global_position = player.global_position + Vector2(-40, 0)
		await _frames(240)
		_check(float(comp.get("total_damage")) > 0.0, "Linh thu gay sat thuong len quai (%d)" % int(comp.get("total_damage")))
		dummy.queue_free()

	# --- Nuoi linh thu con lon dan ---
	var baby := PetManager.get_pet(baby_uid)
	var g0 := int(baby.get("growth"))
	_kill_one_beast()
	await _frames(3)
	_check(int(baby.get("growth")) >= g0 + int(PetManager.cfg().get("kill_growth_stable", 1)), "Danh quai thi linh thu con o chuong lon them")
	PlayerManager.gold = 100000
	var gold0 := PlayerManager.gold
	_check(PetManager.feed_gold(baby_uid), "Cho an bang Vang")
	_check(PlayerManager.gold < gold0, "Tru Vang khi cho an")
	InventoryManager.add_stack_item("spirit_herb", 2)
	_check(PetManager.feed_herb(baby_uid), "Cho an Thanh Linh Thao")
	_check(InventoryManager.get_item_count("spirit_herb") == 1, "Tru 1 Thanh Linh Thao")
	var guard := 0
	while str(baby.get("stage")) == "baby" and guard < 20:
		PetManager.feed_gold(baby_uid)
		guard += 1
	_check(str(baby.get("stage")) == "adult", "Linh thu con lon thanh truong thanh")
	_check(int(baby.get("level")) >= int(int(PetManager.get_species(str(baby.get("species"))).get("level")) * 0.5), "Lon len co cap >= nua cap loai (%d)" % int(baby.get("level")))
	_check(float(baby.get("quality")) >= 1.05, "Con nuoi tu nho co tu chat cao (%.2f)" % float(baby.get("quality")))

	# --- Luu / tai ---
	var active0 := PetManager.active_uid
	var n0 := PetManager.pets.size()
	_check(SaveManager.save_current_game(), "Luu game")
	PetManager.reset()
	_check(SaveManager.load_slot(TEST_SLOT), "Tai game")
	_check(PetManager.pets.size() == n0 and PetManager.active_uid == active0, "Linh thu & con xuat chien con nguyen sau khi tai")
	_check(PetManager.captured_species_count() >= 1, "So linh thu duoc luu")

	# --- Giao dien ---
	ui.call("open_window", "pets")
	await _frames(3)
	var content: Node = ui.get("_modal_content_vbox")
	var has_head := false
	var has_feed := false
	for n in content.find_children("*", "Label", true, false):
		if str((n as Label).text).begins_with("Chuồng:"): has_head = true
	for n in content.find_children("*", "Button", true, false):
		if str((n as Button).text).begins_with("🍖 Cho Ăn"): has_feed = true
	_check(has_head and has_feed, "Tab Linh Thu hien chuong va nut cho an")
	ui.call("close_window")

	# --- Phong sinh ---
	var st0 := PlayerManager.spirit_stones
	_check(PetManager.release_pet(baby_uid), "Phong sinh 1 con")
	_check(PlayerManager.spirit_stones > st0 and PetManager.pets.size() == n0 - 1, "Phong sinh nhan Linh Thach")

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== PET TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
