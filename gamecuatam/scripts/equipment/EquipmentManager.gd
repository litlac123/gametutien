extends Node
## Hệ thống 9 Ô Trang Bị, 7 Phẩm Chất, Cường Hóa & Khảm Ngọc (EquipmentManager).

var equipped: Dictionary = {} # slot_id -> Dictionary trang bị

func init_starter_equipment(_cls_id: String) -> void:
	equipped.clear()
	equipped["weapon"] = generate_equipment(1, 0, "weapon")
	equipped["armor"] = generate_equipment(1, 0, "armor")

func roll_rarity(min_rarity: int = 0, luck_bonus: float = 1.0) -> int:
	var rarities: Array = DataManager.equipment_cfg.get("rarities", [])
	var total_w := 0.0
	var weights: Array[float] = []
	for i in range(rarities.size()):
		if i < min_rarity:
			weights.append(0.0)
			continue
		var r: Dictionary = rarities[i]
		var w := float(r.get("weight", 10.0)) * (1.0 if i == 0 else pow(luck_bonus, float(i) * 0.45))
		weights.append(w)
		total_w += w
	var pick := randf() * total_w
	for i in range(weights.size()):
		pick -= weights[i]
		if pick <= 0.0:
			return i
	return clampi(min_rarity, 0, maxi(0, rarities.size() - 1))

func generate_equipment(req_lv: int, rarity_idx: int = -1, force_slot: String = "") -> Dictionary:
	req_lv = maxi(1, req_lv)
	var rarities: Array = DataManager.equipment_cfg.get("rarities", [])
	var slots: Array = DataManager.equipment_cfg.get("slots", [])
	if rarity_idx < 0:
		rarity_idx = roll_rarity(0)
	rarity_idx = clampi(rarity_idx, 0, rarities.size() - 1)
	var r_def: Dictionary = rarities[rarity_idx]
	var slot_def: Dictionary = slots[randi() % slots.size()]
	if not force_slot.is_empty():
		for s in slots:
			if str(s.get("id", "")) == force_slot:
				slot_def = s
				break

	var mult := float(r_def.get("mult", 1.0)) * randf_range(0.92, 1.08)
	var main_stats: Dictionary = {}
	var main_cfg: Dictionary = slot_def.get("main", {})
	for st_key in main_cfg.keys():
		var pair: Array = main_cfg[st_key]
		var val := (float(pair[0]) + float(pair[1]) * float(req_lv)) * mult
		main_stats[st_key] = snappedf(val, 0.1) if st_key in ["crit", "evasion", "accuracy", "crit_dmg"] else round(val)

	var affixes: Array = []
	var pool: Array = DataManager.equipment_cfg.get("affix_pool", []).duplicate()
	pool.shuffle()
	var aff_cnt := mini(int(r_def.get("affix_count", 0)), pool.size())
	for i in range(aff_cnt):
		var af: Dictionary = pool[i]
		var raw := randf_range(float(af.get("min", 1.0)), float(af.get("max", 3.0))) + float(req_lv) * float(af.get("per_lv", 0.0))
		raw *= (1.0 + float(rarity_idx) * 0.1)
		var st_name := str(af.get("stat", "atk"))
		var val: float = snappedf(raw, 0.1) if bool(af.get("pct", false)) else roundf(raw)
		affixes.append({ "stat": st_name, "label": str(af.get("name", st_name)), "val": val, "pct": bool(af.get("pct", false)) })

	var tiers: Array = DataManager.equipment_cfg.get("tiers", ["Thanh Trúc"])
	var prefixes: Array = DataManager.equipment_cfg.get("prefixes", ["Thanh Phong"])
	var tier_idx := clampi(int((req_lv - 1) / 5), 0, tiers.size() - 1)
	var base_name := "%s %s" % [slot_def.get("name", "Trang Bị"), tiers[tier_idx]]
	if str(slot_def.get("id", "")) == "weapon":
		base_name = "Bảo Cung %s" % tiers[tier_idx]
	if rarity_idx >= 3:
		base_name = "%s · %s" % [base_name, prefixes[randi() % prefixes.size()]]

	var slot_id_str: String = str(slot_def.get("id", "weapon"))
	var sp_path: String = DataManager.get_slot_sprite_path(slot_id_str, req_lv, rarity_idx)

	return {
		"uid": "%d_%d" % [Time.get_ticks_usec(), randi() % 99999],
		"kind": "equipment",
		"slot": slot_id_str,
		"slot_name": str(slot_def.get("name", "Vũ Khí")),
		"icon": str(slot_def.get("icon", "🏹")),
		"sprite": sp_path,
		"name": base_name,
		"req_lv": req_lv,
		"rarity": rarity_idx,
		"main": main_stats,
		"affixes": affixes,
		"enh": 0,
		"gem": {}, # { id: "gem_atk", tier: 0 }
		"locked": false
	}

func create_signature_equipment(sig_id: String) -> Dictionary:
	var sigs: Dictionary = DataManager.equipment_cfg.get("signature_drops", {})
	if not sigs.has(sig_id):
		return generate_equipment(10, 3)
	var s: Dictionary = sigs[sig_id]
	var slot_id := str(s.get("slot", "weapon"))
	var item := generate_equipment(int(s.get("req_lv", 10)), int(s.get("rarity", 4)), slot_id)
	item["name"] = str(s.get("name", item["name"]))
	item["desc"] = str(s.get("desc", ""))
	if s.has("sprite"):
		item["sprite"] = str(s["sprite"])
	var bonus: Dictionary = s.get("bonus", {})
	for k in bonus.keys():
		item["main"][k] = float(item["main"].get(k, 0.0)) + float(bonus[k])
	return item

func get_item_stats(item: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var enh_cfg: Dictionary = DataManager.equipment_cfg.get("enhancement", {})
	var enh_mult := 1.0 + float(int(item.get("enh", 0))) * float(enh_cfg.get("bonus_per_level", 0.10))
	var main_dict: Dictionary = item.get("main", {})
	for k in main_dict.keys():
		var is_pct: bool = str(k) in ["crit", "crit_dmg", "aspd_pct", "evasion", "accuracy"]
		out[k] = float(out.get(k, 0.0)) + float(main_dict[k]) * (1.0 if is_pct else enh_mult)
	for af in item.get("affixes", []):
		var k := str(af.get("stat", ""))
		out[k] = float(out.get(k, 0.0)) + float(af.get("val", 0.0))
	var gem_info: Dictionary = item.get("gem", {})
	if not gem_info.is_empty():
		var g_defs: Dictionary = DataManager.equipment_cfg.get("gems", {})
		var gid := str(gem_info.get("id", ""))
		if g_defs.has(gid):
			var g_def: Dictionary = g_defs[gid]
			var vals: Array = g_def.get("values", [5])
			var t := clampi(int(gem_info.get("tier", 0)), 0, vals.size() - 1)
			var st := str(g_def.get("stat", "atk"))
			out[st] = float(out.get(st, 0.0)) + float(vals[t])
	return out

func get_item_power(item: Dictionary) -> int:
	var st := get_item_stats(item)
	var p := float(st.get("atk", 0.0)) * 3.2 + float(st.get("def", 0.0)) * 2.4 + float(st.get("hp", 0.0)) * 0.35
	p += float(st.get("mp", 0.0)) * 0.2 + float(st.get("crit", 0.0)) * 6.5 + float(st.get("crit_dmg", 0.0)) * 1.6
	p += float(st.get("aspd_pct", 0.0)) * 3.5 + float(st.get("evasion", 0.0)) * 4.5 + float(st.get("accuracy", 0.0)) * 2.5
	return int(round(p))

func get_sell_price(item: Dictionary) -> int:
	var lv := int(item.get("req_lv", 1))
	var rar := int(item.get("rarity", 0))
	var enh := int(item.get("enh", 0))
	return int(floor((10.0 + lv * 3.5) * pow(1.45, rar) * (1.0 + enh * 0.25)))

func get_total_equipped_stats() -> Dictionary:
	var totals: Dictionary = {}
	for slot_id in equipped.keys():
		var it: Dictionary = equipped[slot_id]
		if it.is_empty():
			continue
		var st := get_item_stats(it)
		for k in st.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(st[k])
	return totals

func equip_from_bag(bag_index: int) -> bool:
	if bag_index < 0 or bag_index >= InventoryManager.equipment_bag.size():
		return false
	var item: Dictionary = InventoryManager.equipment_bag[bag_index]
	var req_lv := int(item.get("req_lv", 1))
	if PlayerManager.level < req_lv:
		EventBus.toast_requested.emit("Cần đạt Cấp %d để mặc trang bị này!" % req_lv, Color(1.0, 0.45, 0.45))
		return false
	var slot_id := str(item.get("slot", "weapon"))
	var prev: Dictionary = equipped.get(slot_id, {})
	equipped[slot_id] = item
	if not prev.is_empty():
		InventoryManager.equipment_bag[bag_index] = prev
	else:
		InventoryManager.equipment_bag.remove_at(bag_index)
	PlayerManager.recalculate_stats()
	AudioManager.play_sfx("click")
	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	return true

## Auto: mặc món mạnh nhất trong túi cho từng ô (đủ cấp, mạnh hơn món đang mặc). Trả về số món đã thay.
func auto_equip_best() -> int:
	var changed := 0
	var guard := 0
	while guard < 12:
		guard += 1
		var best_i := -1
		var best_gain := 0
		for i in range(InventoryManager.equipment_bag.size()):
			var it: Dictionary = InventoryManager.equipment_bag[i]
			if PlayerManager.level < int(it.get("req_lv", 1)):
				continue
			var cur: Dictionary = equipped.get(str(it.get("slot", "weapon")), {})
			var gain := get_item_power(it) - (0 if cur.is_empty() else get_item_power(cur))
			if gain > best_gain:
				best_gain = gain
				best_i = i
		if best_i < 0:
			break
		var name := str(InventoryManager.equipment_bag[best_i].get("name", ""))
		if not equip_from_bag(best_i):
			break
		changed += 1
		EventBus.combat_log_added.emit("[color=#ffd866]Auto: đã mặc [%s] (+%d Chiến lực)[/color]" % [name, best_gain])
	return changed

func unequip_slot(slot_id: String) -> bool:
	if not equipped.has(slot_id):
		return false
	if InventoryManager.equipment_bag.size() >= InventoryManager.max_bag_slots:
		EventBus.toast_requested.emit("Túi trang bị đã đầy!", Color(1.0, 0.5, 0.4))
		return false
	InventoryManager.equipment_bag.append(equipped[slot_id])
	equipped.erase(slot_id)
	PlayerManager.recalculate_stats()
	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	return true

func get_enhance_requirement(item: Dictionary) -> Dictionary:
	var cfg: Dictionary = DataManager.equipment_cfg.get("enhancement", {})
	var enh := int(item.get("enh", 0))
	var max_lv := int(cfg.get("max_level", 15))
	var lv := int(item.get("req_lv", 1))
	var gold_cost := int((float(cfg.get("gold_base", 45)) + lv * float(cfg.get("gold_per_lv", 14))) * pow(float(enh + 1), 1.45))
	var stone_cost := 1 + int(enh / 3)
	var chance := maxf(float(cfg.get("min_chance", 0.30)), float(cfg.get("base_chance", 0.95)) - enh * float(cfg.get("chance_decay", 0.045)))
	return { "maxed": enh >= max_lv, "gold": gold_cost, "stones": stone_cost, "chance": chance }

func enhance_item(item: Dictionary) -> Dictionary:
	var req := get_enhance_requirement(item)
	if bool(req.get("maxed", false)):
		return { "ok": false, "msg": "Trang bị đã đạt cấp cường hóa tối đa!" }
	var g_cost := int(req["gold"])
	var s_cost := int(req["stones"])
	if PlayerManager.gold < g_cost:
		return { "ok": false, "msg": "Không đủ Vàng để cường hóa!" }
	if InventoryManager.get_item_count("enh_stone") < s_cost:
		return { "ok": false, "msg": "Cần %d Đá Cường Hóa!" % s_cost }

	PlayerManager.add_currency(-g_cost, 0)
	InventoryManager.remove_stack_item("enh_stone", s_cost)
	if randf() <= float(req["chance"]):
		item["enh"] = int(item.get("enh", 0)) + 1
		PlayerManager.recalculate_stats()
		AudioManager.play_sfx("breakthrough")
		EventBus.equipment_changed.emit()
		EventBus.inventory_changed.emit()
		return { "ok": true, "success": true, "msg": "Cường hóa thành công lên +%d!" % int(item["enh"]) }
	else:
		EventBus.inventory_changed.emit()
		return { "ok": true, "success": false, "msg": "Cường hóa thất bại! Trang bị không bị giảm cấp." }

func socket_gem_into_item(item: Dictionary, gem_key: String) -> bool:
	# gem_key định dạng "gem_atk:0"
	if InventoryManager.get_item_count(gem_key) <= 0:
		return false
	var parts := gem_key.split(":")
	if parts.size() < 2:
		return false
	# Hoàn trả ngọc cũ nếu đã khảm
	var old_gem: Dictionary = item.get("gem", {})
	if not old_gem.is_empty():
		var old_key := "%s:%d" % [old_gem.get("id", "gem_atk"), int(old_gem.get("tier", 0))]
		InventoryManager.add_stack_item(old_key, 1)
	InventoryManager.remove_stack_item(gem_key, 1)
	item["gem"] = { "id": parts[0], "tier": int(parts[1]) }
	PlayerManager.recalculate_stats()
	AudioManager.play_sfx("breakthrough")
	EventBus.equipment_changed.emit()
	EventBus.inventory_changed.emit()
	return true

func serialize() -> Dictionary:
	return { "equipped": equipped }

func deserialize(d: Dictionary) -> void:
	equipped = d.get("equipped", {})
