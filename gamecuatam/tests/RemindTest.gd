extends Node
## Kiểm thử nhắc việc: chấm đỏ trên nút menu, Auto tự cộng điểm & nhận thưởng, báo mở kỹ năng mới.
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/RemindTest.tscn

const TEST_SLOT := 7
var _fails := 0
var _banners: Array = []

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
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Nhac Viec", "archer")
	for _i in range(20): await get_tree().process_frame
	EventBus.banner_requested.connect(func(t: String, s: String, _c: Color) -> void: _banners.append(t + " " + s))

	# Lên cấp 7 bằng EXP thật: phải có báo mở kỹ năng mới và điểm chờ cộng
	var need := 0
	for lv in range(1, 7):
		need += DataManager.get_exp_needed(lv)
	PlayerManager.add_exp(need)
	await get_tree().process_frame
	_check(PlayerManager.level == 7, "Len cap 7 (cap hien tai %d)" % PlayerManager.level)
	var unlock_banner := false
	for b in _banners:
		if str(b).contains("MỞ KHÓA KỸ NĂNG"):
			unlock_banner = true
	_check(unlock_banner, "Co bao MO KHOA KY NANG MOI khi len cap")
	var rem: Dictionary = ui.call("get_pending_reminders")
	_check(bool(rem.get("char", false)) and bool(rem.get("skills", false)), "Cham do o nut Tui Do va Ky Nang khi con diem")
	var nav: Dictionary = ui.get("_nav_btns")
	_check(str((nav["skills"] as Button).text).begins_with("🔴"), "Nut Ky Nang hien cham do")

	# Bật Auto: sau ~1 giây phải tự cộng hết điểm, mở khóa các kỹ năng đủ cấp
	GameManager.toggle_auto_combat()
	await get_tree().create_timer(1.6).timeout
	_check(PlayerManager.skill_points == 0, "Auto tu cong het diem ky nang")
	_check(PlayerManager.stat_points == 0, "Auto tu cong het diem tiem nang")
	var unlocked := 0
	for sid in ["pierce_arrow", "multi_arrow", "heaven_arrow_rain", "shadow_dash"]:
		if int(PlayerManager.skill_levels.get(sid, 0)) > 0:
			unlocked += 1
	_check(unlocked >= 3, "Auto mo khoa cac ky nang du cap (%d/4)" % unlocked)

	# Nhiệm vụ xong -> Auto tự nhận thưởng
	var qid := "q1_newbie_hunt"
	if QuestManager.active_quests.has(qid):
		QuestManager.active_quests[qid]["completed"] = true
		EventBus.quests_changed.emit()
		var rem2: Dictionary = ui.call("get_pending_reminders")
		_check(bool(rem2.get("quests", false)), "Cham do o nut Nhiem Vu khi co thuong cho nhan")
		await get_tree().create_timer(1.6).timeout
		_check(not QuestManager.active_quests.has(qid) or not bool(QuestManager.active_quests[qid].get("completed", false)), "Auto tu nhan thuong nhiem vu")
	var rem3: Dictionary = ui.call("get_pending_reminders")
	_check(not bool(rem3.get("char", true)) and not bool(rem3.get("skills", true)), "Het cham do sau khi da cong diem")
	GameManager.toggle_auto_combat()

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	print("=== REMIND TEST: %s ===" % ("DAT" if _fails == 0 else "%d LOI" % _fails))
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0 if _fails == 0 else 1)
