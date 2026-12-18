extends Node
## Hệ thống Túi Đồ xếp chồng, Lọc, Khoá, Đan Dược & Ghép Ngọc (InventoryManager).

var max_bag_slots: int = 48
var equipment_bag: Array = [] # Mảng Dictionary trang bị
var stack_bag: Dictionary = {} # item_id (hoặc "gem_atk:0") -> số lượng int
var potion_cooldown: float = 0.0

func _process(delta: float) -> void:
	if potion_cooldown > 0.0:
		potion_cooldown = maxf(0.0, potion_cooldown - delta)
	if _full_toast_cd > 0.0:
		_full_toast_cd -= delta

func init_starter_items() -> void:
	equipment_bag.clear()
	stack_bag.clear()
	add_stack_item("hp_potion_s", 8)
	add_stack_item("mp_potion_s", 5)
	add_stack_item("enh_stone", 5)
	add_stack_item("gem_atk:0", 1)

const AUTO_SELL_MAX_RARITY := 2 # Chỉ tự bán đồ từ Hiếm trở xuống, không bao giờ đụng đồ Sử Thi+ hay đồ đã Khóa
var _full_toast_cd: float = 0.0

func add_equipment(item: Dictionary) -> bool:
	if equipment_bag.size() >= max_bag_slots:
		return _handle_full_bag(item)
	equipment_bag.append(item)
	EventBus.inventory_changed.emit()
	return true

## Túi đầy: tự bán món yếu nhất (Hiếm trở xuống, chưa Khóa) thay vì bỏ đồ dưới đất.
## - Đồ mới mạnh hơn món yếu nhất: bán món yếu nhất, cất đồ mới.
## - Đồ mới yếu hơn (và cũng chỉ Hiếm trở xuống): bán luôn đồ mới lấy Vàng.
## - Không còn món nào được phép bán: giữ đồ dưới đất và nhắc người chơi.
func _handle_full_bag(item: Dictionary) -> bool:
	var new_power := EquipmentManager.get_item_power(item)
	var weakest := -1
	var weakest_power := INF
	for i in range(equipment_bag.size()):
		var it: Dictionary = equipment_bag[i]
		if bool(it.get("locked", false)) or int(it.get("rarity", 0)) > AUTO_SELL_MAX_RARITY:
			continue
		var pw := float(EquipmentManager.get_item_power(it))
		if pw < weakest_power:
			weakest_power = pw
			weakest = i
	if weakest >= 0 and float(new_power) > weakest_power:
		var old: Dictionary = equipment_bag[weakest]
		var price := EquipmentManager.get_sell_price(old)
		equipment_bag.remove_at(weakest)
		equipment_bag.append(item)
		PlayerManager.add_currency(price, 0)
		EventBus.combat_log_added.emit("Túi đầy: tự bán [%s] +%d Vàng" % [str(old.get("name", "")), price])
		EventBus.inventory_changed.emit()
		return true
	if int(item.get("rarity", 0)) <= AUTO_SELL_MAX_RARITY:
		var price2 := EquipmentManager.get_sell_price(item)
		PlayerManager.add_currency(price2, 0)
		EventBus.combat_log_added.emit("Túi đầy: tự bán [%s] +%d Vàng" % [str(item.get("name", "")), price2])
		return true
	if _full_toast_cd <= 0.0:
		_full_toast_cd = 6.0
		EventBus.toast_requested.emit("Túi trang bị đã đầy đồ quý! Hãy mở Túi Đồ (I) bán bớt.", Color(1.0, 0.45, 0.45))
	return false

func add_stack_item(item_id: String, count: int = 1) -> void:
	if count <= 0:
		return
	stack_bag[item_id] = int(stack_bag.get(item_id, 0)) + count
	QuestManager.notify_item_collected(item_id)
	EventBus.inventory_changed.emit()

func remove_stack_item(item_id: String, count: int = 1) -> bool:
	var cur := int(stack_bag.get(item_id, 0))
	if cur < count:
		return false
	if cur == count:
		stack_bag.erase(item_id)
	else:
		stack_bag[item_id] = cur - count
	EventBus.inventory_changed.emit()
	return true

func get_item_count(item_id: String) -> int:
	return int(stack_bag.get(item_id, 0))

func use_potion(is_hp: bool) -> bool:
	if potion_cooldown > 0.0 or PlayerManager.hp <= 0.0:
		return false
	var pid := "hp_potion_s" if is_hp else "mp_potion_s"
	if get_item_count(pid) <= 0:
		EventBus.toast_requested.emit("Đã hết %s!" % ("Hồi Huyết Đan" if is_hp else "Tụ Khí Đan"), Color(1.0, 0.55, 0.45))
		return false
	var def := DataManager.get_item_def(pid)
	if is_hp:
		if PlayerManager.hp >= float(PlayerManager.stats["max_hp"]):
			return false
		var heal := float(PlayerManager.stats["max_hp"]) * float(def.get("heal_hp_pct", 0.42))
		PlayerManager.hp = minf(float(PlayerManager.stats["max_hp"]), PlayerManager.hp + heal)
	else:
		if PlayerManager.mp >= float(PlayerManager.stats["max_mp"]):
			return false
		var rec := float(PlayerManager.stats["max_mp"]) * float(def.get("heal_mp_pct", 0.50))
		PlayerManager.mp = minf(float(PlayerManager.stats["max_mp"]), PlayerManager.mp + rec)

	remove_stack_item(pid, 1)
	potion_cooldown = 0.85
	AudioManager.play_sfx("potion")
	EventBus.player_vitals_changed.emit(PlayerManager.hp, float(PlayerManager.stats["max_hp"]), PlayerManager.mp, float(PlayerManager.stats["max_mp"]))
	return true

func toggle_lock_equipment(bag_index: int) -> void:
	if bag_index >= 0 and bag_index < equipment_bag.size():
		var cur := bool(equipment_bag[bag_index].get("locked", false))
		equipment_bag[bag_index]["locked"] = not cur
		EventBus.inventory_changed.emit()

func sell_equipment(bag_index: int) -> int:
	if bag_index < 0 or bag_index >= equipment_bag.size():
		return 0
	var it: Dictionary = equipment_bag[bag_index]
	if bool(it.get("locked", false)):
		EventBus.toast_requested.emit("Trang bị đang được Khóa bảo vệ!", Color(1.0, 0.8, 0.35))
		return 0
	var price := EquipmentManager.get_sell_price(it)
	equipment_bag.remove_at(bag_index)
	PlayerManager.add_currency(price, 0)
	AudioManager.play_sfx("coin")
	EventBus.inventory_changed.emit()
	return price

func bulk_sell_up_to_rarity(max_rarity: int) -> Dictionary:
	var kept: Array = []
	var sold_cnt := 0
	var gold_earned := 0
	for it in equipment_bag:
		if not bool(it.get("locked", false)) and int(it.get("rarity", 0)) <= max_rarity:
			sold_cnt += 1
			gold_earned += EquipmentManager.get_sell_price(it)
		else:
			kept.append(it)
	equipment_bag = kept
	if sold_cnt > 0:
		PlayerManager.add_currency(gold_earned, 0)
		AudioManager.play_sfx("coin")
		EventBus.inventory_changed.emit()
	return { "count": sold_cnt, "gold": gold_earned }

func sort_equipment_bag() -> void:
	equipment_bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := int(a.get("rarity", 0))
		var rb := int(b.get("rarity", 0))
		if ra != rb:
			return ra > rb
		return EquipmentManager.get_item_power(a) > EquipmentManager.get_item_power(b)
	)
	EventBus.inventory_changed.emit()

func fuse_gems(gem_key: String) -> bool:
	# Ghép 3 viên ngọc cùng bậc lên bậc kế tiếp (tối đa bậc 3)
	var parts := gem_key.split(":")
	if parts.size() < 2:
		return false
	var gid := parts[0]
	var tier := int(parts[1])
	if tier >= 3 or get_item_count(gem_key) < 3:
		return false
	remove_stack_item(gem_key, 3)
	add_stack_item("%s:%d" % [gid, tier + 1], 1)
	AudioManager.play_sfx("breakthrough")
	return true

func get_gem_display_name(gem_key: String) -> String:
	var parts := gem_key.split(":")
	var g_defs: Dictionary = DataManager.equipment_cfg.get("gems", {})
	if parts.size() < 2 or not g_defs.has(parts[0]):
		return gem_key
	var g: Dictionary = g_defs[parts[0]]
	var tier := int(parts[1])
	var vals: Array = g.get("values", [5])
	var v := float(vals[clampi(tier, 0, vals.size() - 1)])
	return "%s Cấp %d (+%s)" % [g.get("name", "Ngọc"), tier + 1, str(v)]

func serialize() -> Dictionary:
	return {
		"max_bag_slots": max_bag_slots,
		"equipment_bag": equipment_bag,
		"stack_bag": stack_bag
	}

func deserialize(d: Dictionary) -> void:
	max_bag_slots = int(d.get("max_bag_slots", 48))
	equipment_bag = d.get("equipment_bag", [])
	stack_bag = d.get("stack_bag", {})
