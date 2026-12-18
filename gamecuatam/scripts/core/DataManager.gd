extends Node
## Bộ nạp dữ liệu JSON tập trung (DataManager). Mọi chỉ số cân bằng đọc từ res://data/.

var classes_cfg: Dictionary = {}
var skills_cfg: Dictionary = {}
var realms_cfg: Dictionary = {}
var equipment_cfg: Dictionary = {}
var items_cfg: Dictionary = {}
var monsters_cfg: Dictionary = {}
var bosses_cfg: Dictionary = {}
var maps_cfg: Dictionary = {}
var quests_cfg: Dictionary = {}
var drop_tables_cfg: Dictionary = {}
var pets_cfg: Dictionary = {}

var _tex_cache: Dictionary = {}

func _ready() -> void:
	load_all_data()

func load_all_data() -> void:
	classes_cfg = _read_json("res://data/characters/classes.json")
	skills_cfg = _read_json("res://data/skills/skills.json")
	realms_cfg = _read_json("res://data/cultivation/realms.json")
	equipment_cfg = _read_json("res://data/equipment/equipment.json")
	items_cfg = _read_json("res://data/items/items.json")
	monsters_cfg = _read_json("res://data/monsters/monsters.json")
	bosses_cfg = _read_json("res://data/bosses/bosses.json")
	maps_cfg = _read_json("res://data/maps/maps.json")
	quests_cfg = _read_json("res://data/quests/quests.json")
	drop_tables_cfg = _read_json("res://data/drop_tables/drop_tables.json")
	pets_cfg = _read_json("res://data/pets/pets.json")

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Không tìm thấy file dữ liệu: " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Không thể mở file dữ liệu: " + path)
		return {}
	var txt := file.get_as_text()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Lỗi cú pháp JSON tại: " + path)
		return {}
	return parsed

func get_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_tex_cache[path] = tex
		return tex
	# Fallback đọc trực tiếp bằng Image nếu file mới thêm chưa kịp import
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			_tex_cache[path] = itex
			return itex
	return null

func get_class_data(cls_id: String) -> Dictionary:
	var all_cls: Dictionary = classes_cfg.get("classes", {})
	return all_cls.get(cls_id, all_cls.get("archer", {}))

func get_skill_data(skill_id: String) -> Dictionary:
	return skills_cfg.get("skills", {}).get(skill_id, {})

func get_monster_data(mon_id: String) -> Dictionary:
	var mons: Dictionary = monsters_cfg.get("monsters", {})
	if mons.has(mon_id):
		return mons[mon_id]
	if pets_cfg.get("species", {}).has(mon_id):
		return get_spirit_beast_monster_data(mon_id)
	return {}

func get_pet_species(species_id: String) -> Dictionary:
	return pets_cfg.get("species", {}).get(species_id, {})

## Chỉ số quái của Linh Thú (Đảo Linh Thú) tính từ cấp + hệ số trong data/pets/pets.json
func get_spirit_beast_monster_data(species_id: String) -> Dictionary:
	var sp := get_pet_species(species_id)
	if sp.is_empty():
		return {}
	var lv := int(sp.get("level", 10))
	var ranged := not str(sp.get("ranged_color", "")).is_empty()
	var d := {
		"id": species_id, "name": str(sp.get("name", species_id)), "sprite": str(sp.get("sprite", "")),
		"tint": str(sp.get("tint", "#ffffff")), "draw_height": float(sp.get("draw_height", 60.0)),
		"level": lv,
		"hp": int(round((40.0 * lv + 40.0) * float(sp.get("hp_m", 1.0)))),
		"atk": int(round((4.0 * lv + 6.0) * float(sp.get("atk_m", 1.0)))),
		"def": int(round(1.1 * lv + 2.0)),
		"exp": int(11 * lv + 12),
		"detect_range": 270.0, "attack_range": 230.0 if ranged else 52.0,
		"move_speed": 125.0, "attack_cd": 1.4,
		"drop_table": "spirit_island", "pet_species": species_id
	}
	if ranged:
		d["ranged_color"] = str(sp.get("ranged_color", ""))
	return d

func get_boss_data(boss_id: String) -> Dictionary:
	return bosses_cfg.get("bosses", {}).get(boss_id, {})

func get_item_def(item_id: String) -> Dictionary:
	return items_cfg.get("items", {}).get(item_id, {})

func get_item_sprite_path(item_key: String) -> String:
	var specials: Dictionary = items_cfg.get("special_icons", {})
	if specials.has(item_key):
		return str(specials[item_key])
	if item_key.begins_with("gem_"):
		var gid: String = item_key.split(":")[0]
		var gdef: Dictionary = equipment_cfg.get("gems", {}).get(gid, {})
		return str(gdef.get("sprite", "res://assets/items/gem_atk.png"))
	var idef: Dictionary = get_item_def(item_key)
	return str(idef.get("sprite", ""))

func get_item_icon(item_key: String) -> Texture2D:
	return get_texture(get_item_sprite_path(item_key))

func get_slot_sprite_path(slot_id: String, req_lv: int = 1, rarity_idx: int = 0) -> String:
	for s in equipment_cfg.get("slots", []):
		if str(s.get("id", "")) == slot_id:
			if (req_lv >= 15 or rarity_idx >= 5) and s.has("high_tier_sprite"):
				return str(s["high_tier_sprite"])
			return str(s.get("sprite", ""))
	return ""

func get_equip_sprite_path(item: Dictionary) -> String:
	var sp: String = str(item.get("sprite", ""))
	if not sp.is_empty():
		return sp
	# Tương thích ngược cho trang bị từ file lưu cũ
	var item_name: String = str(item.get("name", ""))
	var sigs: Dictionary = equipment_cfg.get("signature_drops", {})
	for sig_def in sigs.values():
		if str(sig_def.get("name", "")) == item_name and sig_def.has("sprite"):
			return str(sig_def["sprite"])
	return get_slot_sprite_path(str(item.get("slot", "weapon")), int(item.get("req_lv", 1)), int(item.get("rarity", 0)))

func get_equip_icon(item: Dictionary) -> Texture2D:
	return get_texture(get_equip_sprite_path(item))

func get_map_data(map_id: String) -> Dictionary:
	for m in maps_cfg.get("maps", []):
		if m.get("id", "") == map_id:
			return m
	var list: Array = maps_cfg.get("maps", [])
	return list[0] if not list.is_empty() else {}

func get_exp_needed(level: int) -> int:
	var curve: Dictionary = classes_cfg.get("exp_curve", {})
	var base: float = float(curve.get("base", 80.0))
	var factor: float = float(curve.get("factor", 55.0))
	var exponent: float = float(curve.get("exponent", 1.65))
	return int(floor(base + factor * pow(float(level), exponent)))
