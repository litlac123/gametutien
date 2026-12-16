extends Node
## Hệ thống Rơi Vật Phẩm từ Quái, Boss & Rương Kho Báu (DropManager).

const LootDropScript := preload("res://scripts/inventory/LootDrop.gd")

func roll_and_spawn_drops(table_id: String, enemy_lv: int, world_pos: Vector2, parent_node: Node) -> void:
	var table: Dictionary = DataManager.drop_tables_cfg.get("tables", {}).get(table_id, {})
	if table.is_empty() or parent_node == null:
		return

	# 1. Vàng
	var gold_rng: Array = table.get("gold", [5, 12])
	var gold_amt := randi_range(int(gold_rng[0]), int(gold_rng[1]))
	_spawn_drop_node({
		"type": "gold", "amount": gold_amt, "label": "%d Vàng" % gold_amt,
		"sprite": DataManager.get_item_sprite_path("gold"),
		"color": Color(1.0, 0.85, 0.3)
	}, world_pos, parent_node)

	# 2. Linh Thạch
	if randf() <= float(table.get("spirit_stones_chance", 0.0)):
		var st_rng: Array = table.get("spirit_stones", [1, 2])
		var st_amt := randi_range(int(st_rng[0]), int(st_rng[1]))
		_spawn_drop_node({
			"type": "spirit_stone", "amount": st_amt, "label": "%d Linh Thạch" % st_amt,
			"sprite": DataManager.get_item_sprite_path("spirit_stone"),
			"color": Color(0.35, 0.96, 0.88)
		}, world_pos, parent_node)

	# 3. Trang bị ngẫu nhiên hoặc nhiều món từ Boss
	var eq_count := int(table.get("equip_count", 0))
	if eq_count > 0:
		var min_rar := int(table.get("min_rarity", 2))
		for _i in range(eq_count):
			var rar := EquipmentManager.roll_rarity(min_rar, 1.5)
			var eq := EquipmentManager.generate_equipment(enemy_lv, rar)
			_spawn_equipment_drop(eq, world_pos, parent_node)
	elif randf() <= float(table.get("equip_chance", 0.0)):
		var eq := EquipmentManager.generate_equipment(enemy_lv)
		_spawn_equipment_drop(eq, world_pos, parent_node)

	# 4. Trang bị Độc Quyền của Boss (Cung Hỏa Linh, Thanh Mộc Giáp, Ngọc Băng Tâm)
	var sig_id := str(table.get("signature_id", ""))
	if not sig_id.is_empty() and randf() <= float(table.get("signature_chance", 0.45)):
		var sig_eq := EquipmentManager.create_signature_equipment(sig_id)
		_spawn_equipment_drop(sig_eq, world_pos, parent_node)

	# 5. Ngọc Khảm
	if randf() <= float(table.get("gem_chance", 0.0)):
		var g_keys: Array = DataManager.equipment_cfg.get("gems", {}).keys()
		if not g_keys.is_empty():
			var gid := str(g_keys[randi() % g_keys.size()])
			var g_key := "%s:0" % gid
			_spawn_drop_node({
				"type": "stack", "item_id": g_key, "amount": 1,
				"label": InventoryManager.get_gem_display_name(g_key),
				"sprite": DataManager.get_item_sprite_path(g_key),
				"color": Color(0.85, 0.55, 1.0)
			}, world_pos, parent_node)

	# 6. Nguyên liệu, Đan dược, Vật phẩm nhiệm vụ
	for entry in table.get("items", []):
		if randf() <= float(entry.get("chance", 0.0)):
			var iid := str(entry.get("id", ""))
			var amt := randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
			var def := DataManager.get_item_def(iid)
			var col := Color.from_string(str(def.get("color", "#9ef5c8")), Color(0.6, 0.95, 0.8))
			_spawn_drop_node({
				"type": "stack", "item_id": iid, "amount": amt,
				"label": "%s x%d" % [def.get("name", iid), amt],
				"sprite": DataManager.get_item_sprite_path(iid),
				"color": col
			}, world_pos, parent_node)

func _spawn_equipment_drop(eq: Dictionary, pos: Vector2, parent_node: Node) -> void:
	var rarities: Array = DataManager.equipment_cfg.get("rarities", [])
	var r_idx := clampi(int(eq.get("rarity", 0)), 0, rarities.size() - 1)
	var col_str := str(rarities[r_idx].get("color", "#ffffff"))
	_spawn_drop_node({
		"type": "equipment",
		"equipment": eq,
		"rarity": r_idx,
		"label": str(eq.get("name", "Trang Bị")),
		"sprite": DataManager.get_equip_sprite_path(eq),
		"color": Color.from_string(col_str, Color.WHITE)
	}, pos, parent_node)

func _spawn_drop_node(payload: Dictionary, pos: Vector2, parent_node: Node) -> void:
	var drop := Node2D.new()
	drop.set_script(LootDropScript)
	drop.position = pos + Vector2(randf_range(-64.0, 64.0), randf_range(-42.0, 42.0))
	parent_node.add_child(drop)
	drop.call("setup", payload)
