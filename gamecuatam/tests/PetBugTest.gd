extends Node
## Kiểm thử các lỗi Linh Thú đã sửa (báo cáo 18/12): cho ăn khi chạm trần cấp, phóng sinh phải xác nhận,
## bấm bắt 2 lần, chuồng đầy + Auto, phóng sinh con đang xuất chiến, save cũ không có linh thú,
## tải lại thì linh thú tự đi theo, đổi bản đồ liên tục không nhân đôi linh thú.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/PetBugTest.tscn

const TEST_SLOT := 7
var _fails := 0
var ui: Node

func _check(cond: bool, msg: String) -> void:
	print("  [%s] %s" % ["OK" if cond else "FAIL", msg])
	if not cond:
		_fails += 1

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _companions() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("pet_companions"):
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			n += 1
	return n

func _find_button(prefix: String) -> Button:
	for n in ui.get("_modal_content_vbox").find_children("*", "Button", true, false):
		if str((n as Button).text).begins_with(prefix):
			return n
	return null

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	ui = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Sua Loi", "archer")
	await _frames(20)
	PlayerManager.level = 12
	PlayerManager.recalculate_stats()
	PlayerManager.heal_full()
	GameManager.travel_to_map("dao_linh_thu")
	await _frames(20)

	# 1. Cho ăn khi chạm trần cấp không mất Vàng / Linh Thảo
	var p := PetManager.add_pet("lt_hoa_tru", "adult")
	p["level"] = PlayerManager.level + 5
	p["exp"] = PetManager.get_pet_exp_needed(int(p["level"]))
	PlayerManager.gold = 5000
	InventoryManager.add_stack_item("spirit_herb", 3)
	var herbs := InventoryManager.get_item_count("spirit_herb")
	_check(PetManager.is_feed_capped(p), "Linh thu dat tran cap duoc nhan ra")
	_check(not PetManager.feed_gold(str(p["uid"])) and PlayerManager.gold == 5000, "Cho an bang Vang khi dat tran: khong tru Vang")
	_check(not PetManager.feed_herb(str(p["uid"])) and InventoryManager.get_item_count("spirit_herb") == herbs, "Cho an Linh Thao khi dat tran: khong tru Linh Thao")
	p["level"] = 10
	p["exp"] = 0
	_check(PetManager.feed_gold(str(p["uid"])) and PlayerManager.gold < 5000, "Chua dat tran thi van cho an binh thuong")
	p["level"] = PlayerManager.level + 5
	p["exp"] = PetManager.get_pet_exp_needed(int(p["level"]))
	ui.call("open_window", "pets")
	await _frames(3)
	var lock_btn := _find_button("🔒 Đạt Trần Cấp")
	_check(lock_btn != null and lock_btn.disabled, "Tab Linh Thu khoa nut cho an khi dat tran")

	# 2. Phóng sinh phải bấm 2 lần
	var n0 := PetManager.pets.size()
	var rel := _find_button("🕊 Phóng Sinh")
	_check(rel != null, "Co nut Phong Sinh")
	if rel != null:
		rel.emit_signal("pressed")
		await _frames(2)
		_check(PetManager.pets.size() == n0, "Bam Phong Sinh lan 1: chua mat linh thu")
		var confirm := _find_button("⚠ Bấm lần nữa")
		_check(confirm != null, "Nut doi thanh 'Bam lan nua de tha'")
		# Đóng rồi mở lại tab: hủy lượt chờ xác nhận
		ui.call("close_window")
		ui.call("open_window", "pets")
		await _frames(2)
		_check(_find_button("⚠ Bấm lần nữa") == null and PetTabUI.pending_release_uid == "", "Dong/mo lai tab thi huy cho xac nhan phong sinh")
		ui.call("open_window", "char")
		ui.call("open_window", "pets")
		await _frames(2)
		var rel2 := _find_button("🕊 Phóng Sinh")
		rel2.emit_signal("pressed")
		await _frames(2)
		ui.call("open_window", "shop")
		_check(PetTabUI.pending_release_uid == "", "Doi sang tab khac thi huy cho xac nhan phong sinh")
		ui.call("open_window", "pets")
		await _frames(2)
		_find_button("🕊 Phóng Sinh").emit_signal("pressed")
		await _frames(2)
		confirm = _find_button("⚠ Bấm lần nữa")
		if confirm != null:
			confirm.emit_signal("pressed")
			await _frames(2)
			_check(PetManager.pets.size() == n0 - 1, "Bam lan 2 moi phong sinh")
	ui.call("close_window")
	await _frames(2)

	# 3. Bấm bắt 2 lần cùng lúc không nhân đôi
	var cap: Node2D = PetManager.spawn_capturable("lt_ngoc_tho", "baby", GameManager.player_node.global_position + Vector2(120, 0))
	var before := PetManager.pets.size()
	cap.call("interact")
	cap.call("interact")
	cap.call("interact")
	await _frames(2)
	_check(PetManager.pets.size() == before + 1, "Bam bat 3 lan lien tiep chi duoc 1 con")
	# Linh thú biến mất khi đang chạy tới: không lỗi
	var cap2: Node2D = PetManager.spawn_capturable("lt_kim_ke", "baby", GameManager.player_node.global_position + Vector2(500, 0))
	GameManager.player_node.set("pending_interactable", cap2)
	cap2.queue_free()
	await _frames(10)
	_check(GameManager.player_node.get("pending_interactable") == null or not is_instance_valid(GameManager.player_node.get("pending_interactable")), "Linh thu bien mat khi dang chay toi: khong loi")
	GameManager.player_node.set("pending_interactable", null)

	# 4. Phóng sinh con đang xuất chiến: linh thú đi theo biến mất
	var fighter := PetManager.add_pet("lt_phong_lang", "adult")
	PetManager.set_active(str(fighter["uid"]))
	await _frames(3)
	_check(_companions() == 1, "Co 1 linh thu di theo")
	PetManager.release_pet(str(fighter["uid"]))
	await _frames(3)
	_check(_companions() == 0 and PetManager.active_uid == "", "Phong sinh con xuat chien: khong con linh thu di theo")

	# 5. Chuồng đầy + Auto: không đứng chờ trước linh thú trên đất
	while not PetManager.is_full():
		PetManager.add_pet("lt_ngoc_tho", "baby")
	var cap3: Node2D = PetManager.spawn_capturable("lt_kim_ke", "baby", GameManager.player_node.global_position + Vector2(200, 0))
	if not GameManager.auto_combat:
		GameManager.toggle_auto_combat()
	await _frames(120)
	_check(GameManager.player_node.get("pending_interactable") != cap3, "Chuong day: Auto khong chay toi bat")
	GameManager.toggle_auto_combat()
	if is_instance_valid(cap3):
		cap3.queue_free()

	# 6. Tải lại: linh thú tự đi theo, giữ đúng chỉ số
	PetManager.reset()
	var baby := PetManager.add_pet("lt_bang_long", "baby")
	baby["growth"] = 50
	var adult := PetManager.add_pet("lt_cuu_vi", "adult")
	PetManager.set_active(str(adult["uid"]))
	var q := float(adult["quality"])
	SaveManager.save_current_game()
	ui.emit_signal("continue_slot_pressed", TEST_SLOT)
	await _frames(30)
	var b2 := PetManager.get_pet(str(baby["uid"]))
	var a2 := PetManager.get_pet(str(adult["uid"]))
	_check(int(b2.get("growth", -1)) == 50 and str(b2.get("stage")) == "baby", "Tai lai: linh thu con giu growth 50")
	_check(PetManager.active_uid == str(adult["uid"]) and is_equal_approx(float(a2.get("quality", 0.0)), q), "Tai lai: giu con xuat chien va tu chat")
	_check(_companions() == 1, "Tai lai: linh thu tu xuat hien di theo")
	_check(PetManager.codex.has("lt_cuu_vi") and PetManager.codex.has("lt_bang_long"), "Tai lai: giu so linh thu")

	# 7. Đổi bản đồ liên tục 20 lần: không nhân đôi linh thú đi theo
	PlayerManager.level = 20
	PlayerManager.recalculate_stats()
	var maps := ["tan_thu_thon", "rung_truc", "son_coc_hang_dong", "dao_linh_thu"]
	var max_comp := 0
	for i in range(20):
		GameManager.travel_to_map(maps[i % 4])
		await _frames(4)
		max_comp = maxi(max_comp, _companions())
	await _frames(10)
	_check(max_comp <= 1 and _companions() == 1, "Doi ban do 20 lan: luon chi 1 linh thu di theo (toi da %d)" % max_comp)

	# 8. Save cũ không có khóa "pets"
	var raw := FileAccess.get_file_as_string(SaveManager.get_slot_path(TEST_SLOT))
	var data: Dictionary = JSON.parse_string(raw)
	data.erase("pets")
	var f := FileAccess.open(SaveManager.get_slot_path(TEST_SLOT), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_check(SaveManager.load_slot(TEST_SLOT), "Tai save cu (khong co linh thu)")
	_check(PetManager.pets.is_empty() and PetManager.active_uid == "", "Save cu: chuong rong, khong loi")

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== PET BUG TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
