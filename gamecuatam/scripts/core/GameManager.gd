extends Node
## Quản lý luồng trò chơi, chuyển bản đồ, Auto cày cuốc & thưởng AFK ngoại tuyến (GameManager).

var is_in_game: bool = false
var auto_combat: bool = false
var current_map_id: String = "tan_thu_thon"
var world_node: Node = null
var player_node: Node2D = null

var _autosave_timer: float = 0.0
var _auto_upkeep_t: float = 0.0

var _quitting: bool = false

func _ready() -> void:
	get_tree().auto_accept_quit = false # tự thoát sau khi dọn âm thanh (_quit_cleanly)
	EventBus.player_leveled_up.connect(_on_player_leveled_up)

func _process(delta: float) -> void:
	if not is_in_game:
		return
	PlayerManager.play_time_sec += delta
	_autosave_timer += delta
	if _autosave_timer >= 25.0:
		_autosave_timer = 0.0
		SaveManager.save_current_game()
	if auto_combat:
		_auto_upkeep_t += delta
		if _auto_upkeep_t >= 1.0:
			_auto_upkeep_t = 0.0
			run_auto_upkeep()

## Khi bật Auto: tự cộng điểm kỹ năng, điểm tiềm năng và nhận thưởng nhiệm vụ đã xong.
func run_auto_upkeep() -> void:
	var sk := PlayerManager.auto_spend_skill_points()
	if sk > 0:
		EventBus.combat_log_added.emit("[color=#ffd866]Auto: đã cộng %d điểm kỹ năng[/color]" % sk)
	EquipmentManager.auto_equip_best()
	var st := PlayerManager.auto_allocate_stats()
	if st > 0:
		EventBus.combat_log_added.emit("[color=#ffd866]Auto: đã cộng %d điểm tiềm năng[/color]" % st)
	PetManager.auto_upkeep()
	for qid in QuestManager.active_quests.keys():
		if bool(QuestManager.active_quests[qid].get("completed", false)):
			var qname := str(QuestManager.get_quest_def(qid).get("name", qid))
			if QuestManager.claim_quest_reward(qid):
				EventBus.combat_log_added.emit("[color=#ffd866]Auto: đã nhận thưởng nhiệm vụ %s[/color]" % qname)

## Lên cấp mở kỹ năng mới: báo to giữa màn hình để người chơi biết bấm K
func _on_player_leveled_up(new_level: int) -> void:
	for sk in DataManager.skills_cfg.get("skills", {}).values():
		if int(sk.get("unlock_level", 1)) == new_level:
			EventBus.banner_requested.emit("MỞ KHÓA KỸ NĂNG MỚI!", "%s — bấm K để học (Auto sẽ tự học)" % str(sk.get("name", "")), Color(1.0, 0.85, 0.35))

func start_new_game(slot: int, hero_name: String, cls_id: String) -> void:
	SaveManager.current_slot = slot
	PlayerManager.init_new_character(hero_name, cls_id)
	InventoryManager.init_starter_items()
	EquipmentManager.init_starter_equipment(cls_id)
	QuestManager.init_starter_quests()
	PetManager.reset()
	PlayerManager.recalculate_stats()
	PlayerManager.heal_full()
	current_map_id = "tan_thu_thon"
	auto_combat = false
	is_in_game = true
	SaveManager.save_current_game()

func continue_game(slot: int) -> Dictionary:
	var raw := SaveManager.peek_slot(slot)
	var saved_unix: int = int(raw.get("saved_unix", 0))
	if not SaveManager.load_slot(slot):
		return {}
	current_map_id = str(PlayerManager.profile.get("current_map", "tan_thu_thon"))
	auto_combat = false
	is_in_game = true
	return _compute_afk_rewards(saved_unix)

func travel_to_map(map_id: String) -> bool:
	var mdata := DataManager.get_map_data(map_id)
	if mdata.is_empty():
		return false
	if not bool(mdata.get("playable_mvp", false)):
		EventBus.toast_requested.emit("Khu vực này sẽ mở trong bản cập nhật tiếp theo!", Color(1.0, 0.75, 0.35))
		return false
	var req_lv: int = int(mdata.get("min_level", 1))
	if PlayerManager.level < req_lv:
		EventBus.toast_requested.emit("Cần đạt Cấp %d để tiến vào %s!" % [req_lv, mdata.get("name", "")], Color(1.0, 0.45, 0.45))
		return false
	current_map_id = map_id
	PlayerManager.profile["current_map"] = map_id
	if not PlayerManager.unlocked_maps.has(map_id):
		PlayerManager.unlocked_maps.append(map_id)
	if world_node != null and world_node.has_method("load_map"):
		world_node.call("load_map", map_id)
	SaveManager.save_current_game()
	return true

func toggle_auto_combat() -> void:
	auto_combat = not auto_combat
	EventBus.auto_mode_toggled.emit(auto_combat)
	var msg := "⚔ Tự Động Cày Cuốc: BẬT" if auto_combat else "✋ Tự Động Cày Cuốc: TẮT"
	EventBus.toast_requested.emit(msg, Color(0.45, 1.0, 0.65) if auto_combat else Color(0.9, 0.88, 0.8))

func _compute_afk_rewards(saved_unix: int) -> Dictionary:
	if saved_unix <= 0:
		return {}
	var now_unix := int(Time.get_unix_time_from_system())
	var elapsed := clampi(now_unix - saved_unix, 0, 8 * 3600) # Tối đa 8 giờ AFK
	if elapsed < 120:
		return {}
	var minutes := int(elapsed / 60)
	var exp_gain := minutes * (12 + PlayerManager.level * 6)
	var gold_gain := minutes * (8 + PlayerManager.level * 4)
	var stone_gain := maxi(1, int(minutes / 6))
	PlayerManager.add_exp(exp_gain)
	PlayerManager.add_currency(gold_gain, stone_gain)
	return { "minutes": minutes, "exp": exp_gain, "gold": gold_gain, "stones": stone_gain }

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_cleanly()

## Đóng cửa sổ game: lưu, nhả âm thanh, chờ luồng âm thanh dọn xong rồi mới thoát
## (tránh "ObjectDB instances leaked at exit" và lỗi khi thoát).
func _quit_cleanly() -> void:
	if _quitting:
		return
	_quitting = true
	if is_in_game:
		SaveManager.save_current_game()
	await AudioManager.shutdown_for_quit()
	get_tree().quit()
