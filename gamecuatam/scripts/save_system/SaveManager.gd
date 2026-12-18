extends Node
## Hệ thống Lưu & Tải tiến trình (SaveManager) — Lưu JSON tại user://saves/ kèm sao lưu .bak tự động.

const SAVE_DIR := "user://saves"
const MAX_SLOTS := 3

var current_slot: int = 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func get_slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot)) or FileAccess.file_exists(get_slot_path(slot) + ".bak")

func peek_slot(slot: int) -> Dictionary:
	return _read_with_backup(get_slot_path(slot))

func delete_slot(slot: int) -> void:
	var p := get_slot_path(slot)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	if FileAccess.file_exists(p + ".bak"):
		DirAccess.remove_absolute(p + ".bak")

func save_current_game() -> bool:
	if PlayerManager.profile.is_empty():
		return false
	var payload := {
		"version": 1,
		"saved_unix": int(Time.get_unix_time_from_system()),
		"player": PlayerManager.serialize(),
		"inventory": InventoryManager.serialize(),
		"equipment": EquipmentManager.serialize(),
		"quests": QuestManager.serialize(),
		"pets": PetManager.serialize()
	}
	var path := get_slot_path(current_slot)
	# Tạo bản sao lưu .bak trước khi ghi đè
	if FileAccess.file_exists(path):
		var old_bytes := FileAccess.get_file_as_bytes(path)
		var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if bak != null:
			bak.store_buffer(old_bytes)
			bak.close()

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Không thể ghi file lưu game: " + path)
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true

func load_slot(slot: int) -> bool:
	var data := _read_with_backup(get_slot_path(slot))
	if data.is_empty() or not data.has("player"):
		return false
	current_slot = slot
	PlayerManager.deserialize(data.get("player", {}))
	InventoryManager.deserialize(data.get("inventory", {}))
	EquipmentManager.deserialize(data.get("equipment", {}))
	QuestManager.deserialize(data.get("quests", {}))
	PetManager.deserialize(data.get("pets", {}))
	PlayerManager.recalculate_stats()
	return true

func _read_with_backup(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var f := FileAccess.open(candidate, FileAccess.READ)
			if f != null:
				var json := JSON.new()
				var err := json.parse(f.get_as_text())
				f.close()
				if err != OK:
					push_warning("File lưu lỗi, thử bản sao lưu: " + candidate)
					continue
				var parsed: Variant = json.data
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("player"):
					return parsed
	return {}
