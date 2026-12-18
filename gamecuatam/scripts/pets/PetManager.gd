extends Node
## Hệ thống Linh Thú (PetManager): thu phục linh thú trưởng thành / linh thú con trên Đảo Linh Thú,
## nuôi linh thú con lớn dần, cho linh thú xuất chiến đi theo đánh quái. Dữ liệu: res://data/pets/pets.json

signal pets_changed()

const CapturableScript := preload("res://scripts/pets/CapturableBeast.gd")
const CompanionScript := preload("res://scripts/pets/PetCompanion.gd")

var pets: Array = []            # mỗi phần tử: { uid, species, stage ("baby"/"adult"), level, exp, growth, quality }
var active_uid: String = ""
var codex: Dictionary = {}      # species_id -> số lần đã thu phục
var _uid_counter: int = 0
var _companion: Node2D = null

## Dùng cho kiểm thử: ép kết quả lần tung xúc xắc xuất hiện linh thú ("adult" / "baby" / "")
var debug_force_appear: String = ""

func _ready() -> void:
	EventBus.monster_died_at.connect(_on_monster_died_at)
	EventBus.map_changed.connect(func(_id: String, _d: Dictionary) -> void: refresh_companion())

func cfg() -> Dictionary:
	return DataManager.pets_cfg.get("config", {})

func reset() -> void:
	pets.clear()
	active_uid = ""
	codex.clear()
	_uid_counter = 0
	pets_changed.emit()

# ==============================================================================
# LƯU / TẢI
# ==============================================================================
func serialize() -> Dictionary:
	return { "pets": pets.duplicate(true), "active_uid": active_uid, "codex": codex.duplicate(), "uid_counter": _uid_counter }

func deserialize(data: Dictionary) -> void:
	pets.clear()
	for p in data.get("pets", []):
		if typeof(p) == TYPE_DICTIONARY and not get_species(str(p.get("species", ""))).is_empty():
			var pd: Dictionary = p
			pd["level"] = int(pd.get("level", 1))
			pd["exp"] = int(pd.get("exp", 0))
			pd["growth"] = int(pd.get("growth", 0))
			pets.append(pd)
	active_uid = str(data.get("active_uid", ""))
	if get_pet(active_uid).is_empty():
		active_uid = ""
	codex = data.get("codex", {}).duplicate()
	_uid_counter = int(data.get("uid_counter", pets.size()))
	pets_changed.emit()

# ==============================================================================
# TRA CỨU
# ==============================================================================
func get_species(species_id: String) -> Dictionary:
	return DataManager.get_pet_species(species_id)

func all_species_ids() -> Array:
	return DataManager.pets_cfg.get("species", {}).keys()

func get_rarity(rarity_idx: int) -> Dictionary:
	var rs: Array = cfg().get("rarities", [])
	if rs.is_empty():
		return {}
	return rs[clampi(rarity_idx, 0, rs.size() - 1)]

func get_pet(uid: String) -> Dictionary:
	for p in pets:
		if str(p.get("uid", "")) == uid:
			return p
	return {}

func get_active_pet() -> Dictionary:
	return get_pet(active_uid)

func is_full() -> bool:
	return pets.size() >= int(cfg().get("max_pets", 12))

func pet_display_name(p: Dictionary) -> String:
	var sp := get_species(str(p.get("species", "")))
	var nm := str(sp.get("name", "Linh Thú"))
	if str(p.get("stage", "adult")) == "baby":
		nm += " (Con)"
	return nm

func get_pet_exp_needed(lv: int) -> int:
	return int(40.0 + 30.0 * pow(float(lv), 1.6))

func get_pet_atk(p: Dictionary) -> float:
	var sp := get_species(str(p.get("species", "")))
	var rar := get_rarity(int(sp.get("rarity", 0)))
	return (8.0 + 4.5 * float(int(p.get("level", 1)))) * float(sp.get("pet_atk_m", 1.0)) * float(rar.get("power", 1.0)) * float(p.get("quality", 1.0))

func get_feed_gold_cost(p: Dictionary) -> int:
	return int(cfg().get("feed_gold_base", 40)) + int(cfg().get("feed_gold_per_level", 6)) * int(p.get("level", 1))

func captured_species_count() -> int:
	return codex.size()

# ==============================================================================
# LINH THÚ XUẤT HIỆN KHI HẠ LINH THÚ HOANG
# ==============================================================================
func _on_monster_died_at(monster_id: String, world_pos: Vector2, _level: int, is_elite: bool, exp_reward: int) -> void:
	_gain_kill_growth(exp_reward)
	var sp := get_species(monster_id)
	if sp.is_empty():
		return
	var stage := roll_appear(int(sp.get("rarity", 0)), is_elite)
	if stage.is_empty():
		return
	spawn_capturable(monster_id, stage, world_pos)

func roll_appear(rarity_idx: int, is_elite: bool) -> String:
	if not debug_force_appear.is_empty():
		return debug_force_appear
	var mult := float(get_rarity(rarity_idx).get("capture_mult", 1.0))
	if is_elite:
		mult *= float(cfg().get("elite_chance_mult", 2.0))
	var adult_c := float(cfg().get("adult_chance", 0.05)) * mult
	var baby_c := float(cfg().get("baby_chance", 0.09)) * mult
	var r := randf()
	if r < adult_c:
		return "adult"
	if r < adult_c + baby_c:
		return "baby"
	return ""

func spawn_capturable(species_id: String, stage: String, world_pos: Vector2) -> Node2D:
	var world := GameManager.world_node
	if world == null:
		return null
	var parent: Node = world.get("entities_root")
	if parent == null:
		parent = world
	var sp := get_species(species_id)
	var rar := get_rarity(int(sp.get("rarity", 0)))
	var is_baby := stage == "baby"
	var title := "🐾 %s%s [%s] — bấm để thu phục" % [str(sp.get("name", "")), " Con" if is_baby else " Trưởng Thành", str(rar.get("name", ""))]
	var node := Node2D.new()
	node.set_script(CapturableScript)
	node.position = world_pos
	parent.add_child(node)
	node.call("setup", {
		"texture": str(sp.get("sprite", "")),
		"draw_height": float(sp.get("draw_height", 60.0)) * (0.6 if is_baby else 1.0),
		"tint": Color.from_string(str(sp.get("tint", "#ffffff")), Color.WHITE),
		"title": title,
		"color": str(rar.get("color", "#ffe699")),
		"is_ky_ngo": true,
		"action": "capture_pet",
		"species": species_id,
		"stage": stage,
		"lifetime": float(cfg().get("appear_seconds", 45.0))
	})
	EventBus.toast_requested.emit("🐾 Xuất hiện %s %s! Bấm vào để thu phục." % [str(sp.get("name", "")), "Con" if is_baby else "Trưởng Thành"], Color.from_string(str(rar.get("color", "#ffe699")), Color(1.0, 0.9, 0.6)))
	return node

func find_nearest_capturable(from_pos: Vector2, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("capturables"):
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var d := from_pos.distance_to((n as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

## Thu phục. Trả về "ok" / "fail" (linh thú bỏ chạy) / "full" (chuồng đầy).
func try_capture(species_id: String, stage: String) -> String:
	var sp := get_species(species_id)
	if sp.is_empty():
		return "fail"
	if is_full():
		EventBus.toast_requested.emit("Chuồng Linh Thú đã đầy (%d con)! Mở Linh Thú (P) để phóng sinh bớt." % int(cfg().get("max_pets", 12)), Color(1.0, 0.55, 0.45))
		return "full"
	var rate := float(cfg().get("baby_capture_rate", 1.0)) if stage == "baby" else float(cfg().get("adult_capture_rate", 0.6))
	if randf() > rate:
		EventBus.toast_requested.emit("%s vùng thoát và bỏ chạy mất!" % str(sp.get("name", "")), Color(1.0, 0.6, 0.45))
		return "fail"
	var p := add_pet(species_id, stage)
	AudioManager.play_sfx("level_up")
	EventBus.banner_requested.emit("THU PHỤC LINH THÚ!", "%s — Cấp %d · Tư chất %.2f" % [pet_display_name(p), int(p["level"]), float(p["quality"])], Color.from_string(str(get_rarity(int(sp.get("rarity", 0))).get("color", "#ffe699")), Color(1.0, 0.9, 0.6)))
	EventBus.combat_log_added.emit("[color=#ffd866]🐾 Thu phục %s (Cấp %d). Mở Linh Thú (P) để nuôi / xuất chiến.[/color]" % [pet_display_name(p), int(p["level"])])
	return "ok"

func add_pet(species_id: String, stage: String) -> Dictionary:
	var sp := get_species(species_id)
	_uid_counter += 1
	var is_baby := stage == "baby"
	var q_rng: Array = cfg().get("baby_quality" if is_baby else "adult_quality", [1.0, 1.0])
	var p := {
		"uid": "pet_%d_%d" % [_uid_counter, randi() % 100000],
		"species": species_id,
		"stage": "baby" if is_baby else "adult",
		"level": 1 if is_baby else int(sp.get("level", 10)),
		"exp": 0,
		"growth": 0,
		"quality": snappedf(randf_range(float(q_rng[0]), float(q_rng[1])), 0.01)
	}
	pets.append(p)
	codex[species_id] = int(codex.get(species_id, 0)) + 1
	if active_uid.is_empty() or (not is_baby and str(get_active_pet().get("stage", "")) == "baby"):
		set_active(str(p["uid"]))
	pets_changed.emit()
	return p

# ==============================================================================
# NUÔI LỚN, LÊN CẤP, XUẤT CHIẾN, PHÓNG SINH
# ==============================================================================
func set_active(uid: String) -> void:
	if not uid.is_empty() and get_pet(uid).is_empty():
		return
	active_uid = uid
	pets_changed.emit()
	refresh_companion()

func release_pet(uid: String) -> bool:
	var p := get_pet(uid)
	if p.is_empty():
		return false
	var sp := get_species(str(p.get("species", "")))
	var st_tbl: Array = cfg().get("release_stones", [3, 8, 18, 40])
	var stones := int(st_tbl[clampi(int(sp.get("rarity", 0)), 0, st_tbl.size() - 1)])
	pets.erase(p)
	if active_uid == uid:
		active_uid = ""
		refresh_companion()
	PlayerManager.add_currency(0, stones)
	EventBus.toast_requested.emit("Phóng sinh %s, nhận %d Linh Thạch." % [pet_display_name(p), stones], Color(0.6, 0.95, 0.85))
	pets_changed.emit()
	return true

## Linh thú trưởng thành đã chạm trần cấp (Cấp người chơi + 5) và đầy EXP thì ăn cũng không lớn thêm
func is_feed_capped(p: Dictionary) -> bool:
	if p.is_empty() or str(p.get("stage", "")) == "baby":
		return false
	var cap := PlayerManager.level + int(cfg().get("pet_level_over_player", 5))
	return int(p.get("level", 1)) >= cap and int(p.get("exp", 0)) >= get_pet_exp_needed(int(p.get("level", 1)))

func _refuse_if_capped(p: Dictionary) -> bool:
	if not is_feed_capped(p):
		return false
	EventBus.toast_requested.emit("%s đã đạt trần Cấp %d (Cấp bạn + %d) và đầy EXP, cho ăn không tăng thêm. Hãy lên cấp trước!" % [pet_display_name(p), int(p.get("level", 1)), int(cfg().get("pet_level_over_player", 5))], Color(1.0, 0.75, 0.4))
	return true

func feed_gold(uid: String) -> bool:
	var p := get_pet(uid)
	if p.is_empty() or _refuse_if_capped(p):
		return false
	var cost := get_feed_gold_cost(p)
	if PlayerManager.gold < cost:
		EventBus.toast_requested.emit("Không đủ Vàng (cần %d)!" % cost, Color(1.0, 0.5, 0.45))
		return false
	PlayerManager.add_currency(-cost, 0)
	_apply_food(p, int(cfg().get("feed_gold_growth", 20)))
	return true

func feed_herb(uid: String) -> bool:
	var p := get_pet(uid)
	if p.is_empty() or _refuse_if_capped(p):
		return false
	if not InventoryManager.remove_stack_item("spirit_herb", 1):
		EventBus.toast_requested.emit("Cần 1 Thanh Linh Thảo trong túi!", Color(1.0, 0.5, 0.45))
		return false
	_apply_food(p, int(cfg().get("feed_herb_growth", 35)))
	return true

func _apply_food(p: Dictionary, growth_pts: int) -> void:
	AudioManager.play_sfx("potion")
	if str(p.get("stage", "")) == "baby":
		add_growth(p, growth_pts)
	else:
		# Linh thú trưởng thành ăn vào thành kinh nghiệm
		add_pet_exp(p, int(float(get_pet_exp_needed(int(p.get("level", 1)))) * float(growth_pts) / 100.0))
	pets_changed.emit()

func add_growth(p: Dictionary, pts: int) -> void:
	if str(p.get("stage", "")) != "baby":
		return
	p["growth"] = int(p.get("growth", 0)) + pts
	var need := int(cfg().get("growth_to_adult", 100))
	if int(p["growth"]) >= need:
		var sp := get_species(str(p.get("species", "")))
		p["stage"] = "adult"
		p["growth"] = need
		p["level"] = maxi(int(p.get("level", 1)), int(float(sp.get("level", 10)) * 0.5))
		EventBus.banner_requested.emit("LINH THÚ TRƯỞNG THÀNH!", "%s đã lớn, Cấp %d — có thể xuất chiến!" % [str(sp.get("name", "")), int(p["level"])], Color(1.0, 0.86, 0.4))
		if uid_is_active(str(p.get("uid", ""))):
			refresh_companion()
	pets_changed.emit()

func uid_is_active(uid: String) -> bool:
	return not uid.is_empty() and uid == active_uid

func add_pet_exp(p: Dictionary, amount: int) -> void:
	if amount <= 0:
		return
	var cap := PlayerManager.level + int(cfg().get("pet_level_over_player", 5))
	p["exp"] = int(p.get("exp", 0)) + amount
	var leveled := false
	while int(p["level"]) < cap and int(p["exp"]) >= get_pet_exp_needed(int(p["level"])):
		p["exp"] = int(p["exp"]) - get_pet_exp_needed(int(p["level"]))
		p["level"] = int(p["level"]) + 1
		leveled = true
	if int(p["level"]) >= cap:
		p["exp"] = mini(int(p["exp"]), get_pet_exp_needed(int(p["level"])))
	if leveled:
		EventBus.combat_log_added.emit("[color=#7affc8]🐾 %s lên Cấp %d![/color]" % [pet_display_name(p), int(p["level"])])
		if uid_is_active(str(p.get("uid", ""))) and _companion != null and is_instance_valid(_companion):
			_companion.call("refresh_label")

func _gain_kill_growth(exp_reward: int) -> void:
	if pets.is_empty():
		return
	var g_active := int(cfg().get("kill_growth_active", 3))
	var g_stable := int(cfg().get("kill_growth_stable", 1))
	var changed := false
	for p in pets.duplicate():
		if str(p.get("stage", "")) == "baby":
			add_growth(p, g_active if uid_is_active(str(p.get("uid", ""))) else g_stable)
			changed = true
	var ap := get_active_pet()
	if not ap.is_empty() and str(ap.get("stage", "")) == "adult":
		add_pet_exp(ap, int(float(exp_reward) * float(cfg().get("pet_exp_share", 0.6))))
		changed = true
	if changed:
		pets_changed.emit()

## Auto: chưa có linh thú xuất chiến (hoặc đang dắt con) thì cho con trưởng thành mạnh nhất ra đánh
func auto_upkeep() -> void:
	var cur := get_active_pet()
	var cur_atk := get_pet_atk(cur) if not cur.is_empty() and str(cur.get("stage", "")) == "adult" else -1.0
	var best: Dictionary = {}
	var best_atk := -1.0
	for p in pets:
		if str(p.get("stage", "")) == "adult" and get_pet_atk(p) > best_atk:
			best_atk = get_pet_atk(p)
			best = p
	if not best.is_empty() and best_atk > cur_atk * 1.1 and str(best["uid"]) != active_uid:
		set_active(str(best["uid"]))
		EventBus.combat_log_added.emit("[color=#ffd866]Auto: cho %s xuất chiến[/color]" % pet_display_name(best))

# ==============================================================================
# LINH THÚ ĐI THEO NGƯỜI CHƠI TRÊN BẢN ĐỒ
# ==============================================================================
func refresh_companion() -> void:
	if _companion != null and is_instance_valid(_companion):
		_companion.queue_free()
	_companion = null
	var p := get_active_pet()
	var world := GameManager.world_node
	if p.is_empty() or world == null or not is_instance_valid(world) or GameManager.player_node == null:
		return
	var parent: Node = world.get("entities_root")
	if parent == null:
		return
	_companion = Node2D.new()
	_companion.set_script(CompanionScript)
	_companion.position = GameManager.player_node.global_position + Vector2(-60.0, 30.0)
	parent.add_child(_companion)
	_companion.call("setup", str(p["uid"]))

func get_companion() -> Node2D:
	return _companion if _companion != null and is_instance_valid(_companion) else null
