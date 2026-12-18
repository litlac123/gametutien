extends Node
## Quản lý hồ sơ nhân vật, 10 chỉ số chiến đấu, Cấp độ, Tu luyện Cảnh giới, Kinh mạch & Tâm pháp (PlayerManager).

var profile: Dictionary = {}
var level: int = 1
var exp_val: int = 0
var gold: int = 200
var spirit_stones: int = 30
var stat_points: int = 0
var skill_points: int = 1
var play_time_sec: float = 0.0
var total_kills: int = 0
var boss_kills: int = 0

var allocated_stats: Dictionary = { "str": 0, "agi": 0, "vit": 0, "spi": 0 }
var skill_levels: Dictionary = {}
var realm_index: int = 0
var realm_stage: int = 1 # Tầng 1..9
var realm_pity: float = 0.0
var meridians: Dictionary = {}
var mental_arts: Dictionary = {}
var unlocked_maps: Array = ["tan_thu_thon"]

# 10 Chỉ số tổng hợp thực chiến
var stats: Dictionary = {
	"max_hp": 180.0, "max_mp": 100.0,
	"atk": 18.0, "def": 6.0,
	"crit": 14.0, "crit_dmg": 165.0,
	"aspd": 1.45, "move_speed": 225.0,
	"accuracy": 95.0, "evasion": 10.0,
	"attack_range": 380.0, "regen": 2.5,
	"combat_power": 120
}
var hp: float = 180.0
var mp: float = 100.0
var active_buffs: Dictionary = {} # id -> { atk_pct, def_pct, time_left }

func _process(delta: float) -> void:
	if not GameManager.is_in_game or hp <= 0.0:
		return
	var regen_val: float = float(stats.get("regen", 2.5))
	var changed := false
	if hp < float(stats["max_hp"]):
		hp = minf(float(stats["max_hp"]), hp + regen_val * delta)
		changed = true
	if mp < float(stats["max_mp"]):
		mp = minf(float(stats["max_mp"]), mp + (regen_val * 1.15 + 1.5) * delta)
		changed = true
	if changed:
		EventBus.player_vitals_changed.emit(hp, float(stats["max_hp"]), mp, float(stats["max_mp"]))

	# Cập nhật thời gian Buff tạm thời
	if not active_buffs.is_empty():
		var expired: Array = []
		for bid in active_buffs.keys():
			active_buffs[bid]["time_left"] = float(active_buffs[bid]["time_left"]) - delta
			if float(active_buffs[bid]["time_left"]) <= 0.0:
				expired.append(bid)
		if not expired.is_empty():
			for bid in expired:
				active_buffs.erase(bid)
			recalculate_stats()

func init_new_character(hero_name: String, cls_id: String) -> void:
	var start_res: Dictionary = DataManager.classes_cfg.get("starting_resources", {})
	profile = {
		"name": hero_name if not hero_name.strip_edges().is_empty() else "Thanh Ngọc",
		"class_id": cls_id,
		"current_map": "tan_thu_thon"
	}
	level = 1
	exp_val = 0
	gold = int(start_res.get("gold", 200))
	spirit_stones = int(start_res.get("spirit_stones", 30))
	stat_points = 0
	skill_points = 1
	play_time_sec = 0.0
	total_kills = 0
	boss_kills = 0
	allocated_stats = { "str": 0, "agi": 0, "vit": 0, "spi": 0 }
	realm_index = 0
	realm_stage = 1
	realm_pity = 0.0
	meridians = {}
	mental_arts = {}
	active_buffs = {}
	unlocked_maps = ["tan_thu_thon"]

	skill_levels = {}
	var cls_data := DataManager.get_class_data(cls_id)
	var sk_list: Array = cls_data.get("skills", [])
	for i in range(sk_list.size()):
		skill_levels[str(sk_list[i])] = 1 if i == 0 else 0
	recalculate_stats()
	heal_full()

func recalculate_stats() -> void:
	var cls_id := str(profile.get("class_id", "archer"))
	var cls_data := DataManager.get_class_data(cls_id)
	var b: Dictionary = cls_data.get("base_stats", {})
	var g: Dictionary = cls_data.get("growth_per_level", {})
	var lv_off := float(maxi(0, level - 1))

	var max_hp := float(b.get("hp", 180.0)) + float(g.get("hp", 22.0)) * lv_off
	var max_mp := float(b.get("mp", 100.0)) + float(g.get("mp", 8.0)) * lv_off
	var atk := float(b.get("atk", 18.0)) + float(g.get("atk", 3.4)) * lv_off
	var def_val := float(b.get("def", 6.0)) + float(g.get("def", 1.2)) * lv_off
	var crit := float(b.get("crit", 14.0))
	var crit_dmg := float(b.get("crit_dmg", 165.0))
	var base_aspd := float(b.get("aspd", 1.45))
	var aspd_pct := 0.0
	var move_spd := float(b.get("move_speed", 225.0))
	var acc := float(b.get("accuracy", 95.0)) + float(g.get("accuracy", 0.4)) * lv_off
	var eva := float(b.get("evasion", 10.0)) + float(g.get("evasion", 0.25)) * lv_off
	var regen_val := 2.5 + lv_off * 0.4
	var atk_pct := 0.0
	var def_pct := 0.0

	# 1. Điểm tiềm năng phân bổ
	atk += float(allocated_stats.get("str", 0)) * 2.5
	crit += float(allocated_stats.get("agi", 0)) * 0.35
	aspd_pct += float(allocated_stats.get("agi", 0)) * 1.0
	eva += float(allocated_stats.get("agi", 0)) * 0.25
	max_hp += float(allocated_stats.get("vit", 0)) * 18.0
	def_val += float(allocated_stats.get("vit", 0)) * 0.6
	max_mp += float(allocated_stats.get("spi", 0)) * 10.0
	atk += float(allocated_stats.get("spi", 0)) * 1.2

	# 2. Cảnh giới Tu luyện
	var realms: Array = DataManager.realms_cfg.get("realms", [])
	for r_i in range(mini(realm_index + 1, realms.size())):
		var r_def: Dictionary = realms[r_i]
		var stages_done: int = int(r_def.get("sub_stages", 9)) if r_i < realm_index else realm_stage
		var bonus: Dictionary = r_def.get("bonus_per_stage", {})
		max_hp += float(bonus.get("hp", 0.0)) * stages_done
		max_mp += float(bonus.get("mp", 0.0)) * stages_done
		atk += float(bonus.get("atk", 0.0)) * stages_done
		def_val += float(bonus.get("def", 0.0)) * stages_done
		crit += float(bonus.get("crit", 0.0)) * stages_done
		crit_dmg += float(bonus.get("crit_dmg", 0.0)) * stages_done
		eva += float(bonus.get("evasion", 0.0)) * stages_done

	# 3. Kinh Mạch
	for m_def in DataManager.realms_cfg.get("meridians", []):
		var mid := str(m_def.get("id", ""))
		var mlv := int(meridians.get(mid, 0))
		if mlv <= 0:
			continue
		var val := float(m_def.get("per_level", 0.0)) * mlv
		match str(m_def.get("stat", "")):
			"hp": max_hp += val
			"atk": atk += val
			"def": def_val += val
			"crit": crit += val
			"aspd_pct": aspd_pct += val
			"evasion": eva += val

	# 4. Tâm Pháp
	for tp_def in DataManager.realms_cfg.get("mental_arts", []):
		var tid := str(tp_def.get("id", ""))
		var tlv := int(mental_arts.get(tid, 0))
		if tlv <= 0:
			continue
		var val := float(tp_def.get("per_level", 0.0)) * tlv
		match str(tp_def.get("stat", "")):
			"atk_pct": atk_pct += val
			"def_pct": def_pct += val
			"crit_dmg": crit_dmg += val
			"regen": regen_val += val
			"move_speed": move_spd += val

	# 5. 9 Ô Trang Bị & Ngọc Khảm
	var eq_totals := EquipmentManager.get_total_equipped_stats()
	max_hp += float(eq_totals.get("hp", 0.0))
	max_mp += float(eq_totals.get("mp", 0.0))
	atk += float(eq_totals.get("atk", 0.0))
	def_val += float(eq_totals.get("def", 0.0))
	crit += float(eq_totals.get("crit", 0.0))
	crit_dmg += float(eq_totals.get("crit_dmg", 0.0))
	aspd_pct += float(eq_totals.get("aspd_pct", 0.0))
	move_spd += float(eq_totals.get("move_speed", 0.0))
	acc += float(eq_totals.get("accuracy", 0.0))
	eva += float(eq_totals.get("evasion", 0.0))

	# 6. Buff tạm thời (Bia Đá Cổ, Võ Sư chúc phúc)
	for b_info in active_buffs.values():
		atk_pct += float(b_info.get("atk_pct", 0.0))
		def_pct += float(b_info.get("def_pct", 0.0))

	atk *= (1.0 + atk_pct / 100.0)
	def_val *= (1.0 + def_pct / 100.0)
	crit = clampf(crit, 0.0, 80.0)
	eva = clampf(eva, 0.0, 60.0)
	var final_aspd := base_aspd * (1.0 + aspd_pct / 100.0)
	move_spd = clampf(move_spd, 140.0, 380.0)

	var power := int(round(
		atk * 3.2 * (1.0 + (crit / 100.0) * (crit_dmg / 100.0 - 1.0)) * (final_aspd / maxf(0.5, base_aspd))
		+ max_hp * 0.35 + def_val * 2.4 + eva * 4.0
	))

	stats = {
		"max_hp": round(max_hp),
		"max_mp": round(max_mp),
		"atk": round(atk),
		"def": round(def_val),
		"crit": snappedf(crit, 0.1),
		"crit_dmg": round(crit_dmg),
		"aspd": snappedf(final_aspd, 0.01),
		"move_speed": round(move_spd),
		"accuracy": snappedf(acc, 0.1),
		"evasion": snappedf(eva, 0.1),
		"attack_range": float(b.get("attack_range", 380.0)),
		"regen": snappedf(regen_val, 0.1),
		"combat_power": power
	}
	hp = minf(hp, float(stats["max_hp"]))
	mp = minf(mp, float(stats["max_mp"]))
	EventBus.player_stats_changed.emit()
	EventBus.player_vitals_changed.emit(hp, float(stats["max_hp"]), mp, float(stats["max_mp"]))

func heal_full() -> void:
	hp = float(stats["max_hp"])
	mp = float(stats["max_mp"])
	EventBus.player_vitals_changed.emit(hp, float(stats["max_hp"]), mp, float(stats["max_mp"]))

func apply_buff(buff_id: String, atk_pct_bonus: float, def_pct_bonus: float, duration: float) -> void:
	active_buffs[buff_id] = { "atk_pct": atk_pct_bonus, "def_pct": def_pct_bonus, "time_left": duration }
	recalculate_stats()

func add_exp(amount: int) -> void:
	if amount <= 0:
		return
	exp_val += amount
	var curve: Dictionary = DataManager.classes_cfg.get("exp_curve", {})
	var leveled := false
	while exp_val >= DataManager.get_exp_needed(level):
		exp_val -= DataManager.get_exp_needed(level)
		level += 1
		stat_points += int(curve.get("stat_points_per_level", 4))
		skill_points += int(curve.get("skill_points_per_level", 1))
		leveled = true
	if leveled:
		recalculate_stats()
		heal_full()
		AudioManager.play_sfx("level_up")
		if GameManager.player_node != null:
			CombatVFX.spawn_heavenly_tribulation(GameManager.player_node, Color(1.0, 0.88, 0.38))
		EventBus.player_leveled_up.emit(level)
		EventBus.banner_requested.emit("ĐẠT CẤP %d!" % level, "Sinh lực hồi đầy · Nhận điểm Tiềm Năng & Kỹ Năng", Color(1.0, 0.85, 0.35))
		EventBus.combat_log_added.emit("[color=#ffd76a]⭐ Đạo hữu đã đột phá lên Cấp %d![/color]" % level)
	EventBus.player_exp_changed.emit(level, exp_val, DataManager.get_exp_needed(level))

func add_currency(gold_delta: int, stone_delta: int = 0) -> void:
	gold = maxi(0, gold + gold_delta)
	spirit_stones = maxi(0, spirit_stones + stone_delta)
	EventBus.currency_changed.emit(gold, spirit_stones)

func allocate_stat(key: String, pts: int = 1) -> bool:
	var use_pts := mini(pts, stat_points)
	if use_pts <= 0 or not allocated_stats.has(key):
		return false
	allocated_stats[key] = int(allocated_stats[key]) + use_pts
	stat_points -= use_pts
	recalculate_stats()
	AudioManager.play_sfx("click")
	return true

func upgrade_skill(skill_id: String) -> bool:
	var sk := DataManager.get_skill_data(skill_id)
	if sk.is_empty() or skill_points <= 0:
		return false
	var req_lv := int(sk.get("unlock_level", 1))
	var cur_lv := int(skill_levels.get(skill_id, 0))
	var max_lv := int(DataManager.skills_cfg.get("max_skill_level", 10))
	if level < req_lv or cur_lv >= max_lv:
		return false
	skill_points -= 1
	skill_levels[skill_id] = cur_lv + 1
	AudioManager.play_sfx("breakthrough")
	EventBus.skills_changed.emit()
	return true

const SPIRIT_STONE_PRICE := 40 # Vàng cho 1 Linh Thạch ở Thương Hội

## Đổi Vàng lấy Linh Thạch tại Thương Hội
func buy_spirit_stones(count: int) -> bool:
	var cost := SPIRIT_STONE_PRICE * count
	if count <= 0 or gold < cost:
		return false
	add_currency(-cost, count)
	return true
## Còn kỹ năng nào đã đủ cấp mở mà chưa đạt cấp tối đa không
func has_upgradable_skill() -> bool:
	return not _upgradable_skill_ids().is_empty()

func _upgradable_skill_ids() -> Array:
	var max_lv := int(DataManager.skills_cfg.get("max_skill_level", 10))
	var out: Array = []
	for sk in DataManager.skills_cfg.get("skills", {}).values():
		var sid := str(sk.get("id", ""))
		if level >= int(sk.get("unlock_level", 1)) and int(skill_levels.get(sid, 0)) < max_lv:
			out.append(sid)
	return out

## Auto: cộng điểm kỹ năng, ưu tiên kỹ năng đang thấp cấp nhất (mở khóa kỹ năng mới trước). Trả về số điểm đã cộng.
func auto_spend_skill_points() -> int:
	var spent := 0
	while skill_points > 0:
		var ids := _upgradable_skill_ids()
		if ids.is_empty():
			break
		ids.sort_custom(func(a: String, b: String) -> bool:
			return int(skill_levels.get(a, 0)) < int(skill_levels.get(b, 0))
		)
		if not upgrade_skill(str(ids[0])):
			break
		spent += 1
	return spent

## Auto: cộng điểm tiềm năng theo tỉ lệ Thân Pháp 2 : Sức Mạnh 1 : Thể Phách 1. Trả về số điểm đã cộng.
func auto_allocate_stats() -> int:
	var order := ["agi", "str", "agi", "vit"]
	var spent := 0
	while stat_points > 0:
		var key: String = order[(int(allocated_stats.get("agi", 0)) + int(allocated_stats.get("str", 0)) + int(allocated_stats.get("vit", 0)) + int(allocated_stats.get("spi", 0))) % order.size()]
		if not allocate_stat(key, 1):
			break
		spent += 1
	return spent

func get_realm_display_name() -> String:
	var realms: Array = DataManager.realms_cfg.get("realms", [])
	if realms.is_empty():
		return "Phàm Nhân"
	var r: Dictionary = realms[clampi(realm_index, 0, realms.size() - 1)]
	var max_st := int(r.get("sub_stages", 9))
	if realm_stage >= max_st:
		return "%s · Đại Viên Mãn" % r.get("name", "Luyện Khí")
	return "%s · Tầng %d" % [r.get("name", "Luyện Khí"), realm_stage]

func get_breakthrough_info() -> Dictionary:
	var realms: Array = DataManager.realms_cfg.get("realms", [])
	if realm_index >= realms.size():
		return { "maxed": true }
	var r: Dictionary = realms[realm_index]
	var max_st := int(r.get("sub_stages", 9))
	var is_major := realm_stage >= max_st
	if is_major and realm_index >= realms.size() - 1:
		return { "maxed": true }
	var target_r: Dictionary = realms[realm_index + 1] if is_major else r
	var req_lv := int(target_r.get("min_level", 1))
	var cost := int(r.get("stone_cost_base", 15)) + (realm_stage - 1) * int(r.get("stone_cost_step", 10))
	if is_major:
		cost = int(target_r.get("stone_cost_base", 100))
	var chance := clampf(float(target_r.get("base_chance", 0.8)) + realm_pity, 0.15, 1.0)
	return {
		"maxed": false,
		"is_major": is_major,
		"req_level": req_lv,
		"stone_cost": cost,
		"chance": chance
	}

func attempt_breakthrough() -> Dictionary:
	var info := get_breakthrough_info()
	if bool(info.get("maxed", false)):
		return { "ok": false, "msg": "Đã đạt đỉnh phong cảnh giới hiện tại!" }
	var req_lv := int(info.get("req_level", 1))
	var cost := int(info.get("stone_cost", 15))
	if level < req_lv:
		return { "ok": false, "msg": "Cần đạt Cấp %d để đột phá!" % req_lv }
	if spirit_stones < cost:
		return { "ok": false, "msg": "Không đủ Linh Thạch (cần %d)!" % cost }

	add_currency(0, -cost)
	var chance := float(info.get("chance", 0.8))
	if randf() <= chance:
		if bool(info.get("is_major", false)):
			realm_index += 1
			realm_stage = 1
		else:
			realm_stage += 1
		realm_pity = 0.0
		recalculate_stats()
		heal_full()
		AudioManager.play_sfx("breakthrough")
		if GameManager.player_node != null:
			CombatVFX.spawn_heavenly_tribulation(GameManager.player_node, Color(0.38, 0.98, 0.88))
		var rname := get_realm_display_name()
		EventBus.cultivation_changed.emit()
		EventBus.banner_requested.emit("ĐỘT PHÁ THÀNH CÔNG!", rname, Color(0.35, 0.98, 0.85))
		return { "ok": true, "success": true, "msg": "Đột phá thành công lên %s!" % rname }
	else:
		var realms: Array = DataManager.realms_cfg.get("realms", [])
		var r: Dictionary = realms[clampi(realm_index, 0, realms.size() - 1)]
		realm_pity += float(r.get("pity_bonus", 0.12))
		EventBus.cultivation_changed.emit()
		return { "ok": true, "success": false, "msg": "Đột phá thất bại! Tích luỹ Chúc Phúc +12% cho lần kế." }

func upgrade_meridian(mid: String) -> bool:
	for m_def in DataManager.realms_cfg.get("meridians", []):
		if str(m_def.get("id", "")) == mid:
			var cur := int(meridians.get(mid, 0))
			var max_lv := int(m_def.get("max_level", 20))
			var cost := int(m_def.get("stone_cost_base", 10)) * (cur + 1)
			if cur >= max_lv or spirit_stones < cost:
				return false
			add_currency(0, -cost)
			meridians[mid] = cur + 1
			recalculate_stats()
			AudioManager.play_sfx("breakthrough")
			EventBus.cultivation_changed.emit()
			return true
	return false

func upgrade_mental_art(tid: String) -> bool:
	for tp_def in DataManager.realms_cfg.get("mental_arts", []):
		if str(tp_def.get("id", "")) == tid:
			var cur := int(mental_arts.get(tid, 0))
			var max_lv := int(tp_def.get("max_level", 10))
			var cost := int(tp_def.get("gold_cost_base", 160)) * (cur + 1)
			if cur >= max_lv or gold < cost:
				return false
			add_currency(-cost, 0)
			mental_arts[tid] = cur + 1
			recalculate_stats()
			AudioManager.play_sfx("breakthrough")
			EventBus.cultivation_changed.emit()
			return true
	return false

func serialize() -> Dictionary:
	return {
		"profile": profile,
		"level": level,
		"exp_val": exp_val,
		"gold": gold,
		"spirit_stones": spirit_stones,
		"stat_points": stat_points,
		"skill_points": skill_points,
		"play_time_sec": play_time_sec,
		"total_kills": total_kills,
		"boss_kills": boss_kills,
		"allocated_stats": allocated_stats,
		"skill_levels": skill_levels,
		"realm_index": realm_index,
		"realm_stage": realm_stage,
		"realm_pity": realm_pity,
		"meridians": meridians,
		"mental_arts": mental_arts,
		"unlocked_maps": unlocked_maps
	}

func deserialize(d: Dictionary) -> void:
	profile = d.get("profile", { "name": "Thanh Ngọc", "class_id": "archer", "current_map": "tan_thu_thon" })
	level = int(d.get("level", 1))
	exp_val = int(d.get("exp_val", 0))
	gold = int(d.get("gold", 200))
	spirit_stones = int(d.get("spirit_stones", 30))
	stat_points = int(d.get("stat_points", 0))
	skill_points = int(d.get("skill_points", 0))
	play_time_sec = float(d.get("play_time_sec", 0.0))
	total_kills = int(d.get("total_kills", 0))
	boss_kills = int(d.get("boss_kills", 0))
	allocated_stats = d.get("allocated_stats", { "str": 0, "agi": 0, "vit": 0, "spi": 0 })
	skill_levels = d.get("skill_levels", { "pierce_arrow": 1 })
	realm_index = int(d.get("realm_index", 0))
	realm_stage = int(d.get("realm_stage", 1))
	realm_pity = float(d.get("realm_pity", 0.0))
	meridians = d.get("meridians", {})
	mental_arts = d.get("mental_arts", {})
	unlocked_maps = d.get("unlocked_maps", ["tan_thu_thon"])
	active_buffs = {}
	recalculate_stats()
	heal_full()
