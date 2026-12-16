extends Node
## Hệ thống Nhiệm Vụ Chính Tuyến, Phụ Tuyến, Hằng Ngày & Hội Thoại Mở Khóa (QuestManager).

var active_quests: Dictionary = {} # quest_id -> { progress: int, completed: bool }
var finished_quests: Array = []

func _ready() -> void:
	EventBus.monster_killed.connect(_on_monster_killed)

func init_starter_quests() -> void:
	active_quests.clear()
	finished_quests.clear()
	accept_quest("q1_newbie_hunt")
	accept_quest("q_daily_hunt")

func accept_quest(quest_id: String) -> bool:
	if active_quests.has(quest_id):
		return false
	var qdef := get_quest_def(quest_id)
	if qdef.is_empty():
		return false
	if not bool(qdef.get("repeatable", false)) and finished_quests.has(quest_id):
		return false
	var init_prog := 0
	if str(qdef.get("objective_type", "")) == "collect_item":
		init_prog = mini(int(qdef.get("goal", 1)), InventoryManager.get_item_count(str(qdef.get("target_id", ""))))
	active_quests[quest_id] = {
		"progress": init_prog,
		"completed": init_prog >= int(qdef.get("goal", 1))
	}
	EventBus.quests_changed.emit()
	return true

func get_quest_def(quest_id: String) -> Dictionary:
	for q in DataManager.quests_cfg.get("quests", []):
		if str(q.get("id", "")) == quest_id:
			return q
	return {}

func _on_monster_killed(mon_id: String, is_boss: bool, map_id: String) -> void:
	var changed := false
	for qid in active_quests.keys():
		var st: Dictionary = active_quests[qid]
		if bool(st.get("completed", false)):
			continue
		var qdef := get_quest_def(qid)
		var otype := str(qdef.get("objective_type", ""))
		var matched := false
		match otype:
			"kill_any":
				matched = true
			"kill_any_in_map":
				matched = (map_id == str(qdef.get("target_map", "")))
			"kill_monster":
				matched = (not is_boss and mon_id == str(qdef.get("target_id", "")))
			"kill_boss":
				matched = (is_boss and mon_id == str(qdef.get("target_id", "")))
		if matched:
			var goal := int(qdef.get("goal", 1))
			st["progress"] = mini(goal, int(st.get("progress", 0)) + 1)
			if int(st["progress"]) >= goal:
				st["completed"] = true
				EventBus.toast_requested.emit("📜 Hoàn thành: %s (Nhấn J nhận thưởng)" % qdef.get("name", ""), Color(1.0, 0.86, 0.38))
			changed = true
	if changed:
		EventBus.quests_changed.emit()

func notify_item_collected(item_id: String) -> void:
	var changed := false
	for qid in active_quests.keys():
		var qdef := get_quest_def(qid)
		if str(qdef.get("objective_type", "")) == "collect_item" and str(qdef.get("target_id", "")) == item_id:
			var goal := int(qdef.get("goal", 1))
			var cur := mini(goal, InventoryManager.get_item_count(item_id))
			active_quests[qid]["progress"] = cur
			active_quests[qid]["completed"] = (cur >= goal)
			changed = true
	if changed:
		EventBus.quests_changed.emit()

func claim_quest_reward(quest_id: String) -> bool:
	if not active_quests.has(quest_id):
		return false
	var st: Dictionary = active_quests[quest_id]
	if not bool(st.get("completed", false)):
		return false
	var qdef := get_quest_def(quest_id)
	if str(qdef.get("objective_type", "")) == "collect_item":
		var tid := str(qdef.get("target_id", ""))
		var goal := int(qdef.get("goal", 1))
		if InventoryManager.get_item_count(tid) < goal:
			st["completed"] = false
			EventBus.quests_changed.emit()
			return false
		InventoryManager.remove_stack_item(tid, goal)

	var rew: Dictionary = qdef.get("rewards", {})
	PlayerManager.add_exp(int(rew.get("exp", 100)))
	PlayerManager.add_currency(int(rew.get("gold", 100)), int(rew.get("spirit_stones", 0)))
	if rew.has("item_id"):
		InventoryManager.add_stack_item(str(rew["item_id"]), int(rew.get("item_count", 1)))
	if rew.has("equip_rarity"):
		var eq := EquipmentManager.generate_equipment(PlayerManager.level, int(rew["equip_rarity"]))
		InventoryManager.add_equipment(eq)

	active_quests.erase(quest_id)
	if not bool(qdef.get("repeatable", false)):
		if not finished_quests.has(quest_id):
			finished_quests.append(quest_id)
		var nxt := str(qdef.get("next_quest", ""))
		if not nxt.is_empty():
			accept_quest(nxt)
	else:
		accept_quest(quest_id) # Nhận lại nhiệm vụ hằng ngày

	AudioManager.play_sfx("level_up")
	EventBus.banner_requested.emit("HOÀN THÀNH NHIỆM VỤ!", str(qdef.get("name", "")), Color(1.0, 0.86, 0.38))
	EventBus.quests_changed.emit()
	SaveManager.save_current_game()
	return true

func serialize() -> Dictionary:
	return { "active": active_quests, "finished": finished_quests }

func deserialize(d: Dictionary) -> void:
	active_quests = d.get("active", {})
	finished_quests = d.get("finished", [])
	if active_quests.is_empty() and finished_quests.is_empty():
		init_starter_quests()
