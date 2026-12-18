extends Node
## Chụp ảnh màn hình thật trên Godot 4.4 để nghiệm thu toàn bộ 5 hạng mục nâng cấp:
## Thanh kỹ năng Anime, Lưới Túi Đồ 48 Ô + So Sánh Kép, Cầu Gỗ qua suối, Hoạt ảnh Quay Lưng 8 hướng & Kỳ Ngộ Tu Tiên.

const OUT_DIR := "res://docs/screenshots"
const TEST_SLOT := 2

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + file_name))
	print("Saved ", file_name)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	await _shot("01_main_menu.png")

	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", TEST_SLOT, "Thanh Ngọc", "archer")
	await _frames(40)

	# Mở khoá đủ 4 Kỹ năng để thanh HUD sáng đẹp cả 4 ô 2D Anime + trang bị Cung Hỏa Linh để thấy hào quang vũ khí
	PlayerManager.level = 10
	PlayerManager.skill_points = 6
	PlayerManager.upgrade_skill("multi_arrow")
	PlayerManager.upgrade_skill("heaven_arrow_rain")
	PlayerManager.upgrade_skill("shadow_dash")
	var fire_bow := EquipmentManager.create_signature_equipment("bow_fire_spirit")
	fire_bow["enh"] = 9
	EquipmentManager.equipped["weapon"] = fire_bow
	PlayerManager.recalculate_stats()
	ui.call("refresh_all_hud")
	await _frames(15)
	await _shot("02_village_hud.png")

	# Ra ngoài Cổng Bắc: Thả đồ + Triệu hồi Kỳ Ngộ Linh Mạch + Bắn kỹ năng có đuôi sáng
	var p: Node2D = GameManager.player_node
	p.global_position = Vector2(1700, 1010)
	var entities_root: Node = GameManager.world_node.get("entities_root")
	DropManager.roll_and_spawn_drops("boss_fire_fox", 10, Vector2(1590, 945), entities_root)
	GameManager.world_node.call("spawn_fortuitous_encounter", Vector2(1820, 930))
	p.call("cast_skill_slot", 1, Vector2(1700, 760))
	await _frames(20)
	await _shot("03_hunting_field.png")

	# Nạp trang bị mẫu vào túi để nghiệm thu Lưới 48 Ô (8x6) + Bảng Đối Chiếu So Sánh Kép
	InventoryManager.add_equipment(EquipmentManager.create_signature_equipment("armor_ancient_wood"))
	InventoryManager.add_equipment(EquipmentManager.create_signature_equipment("jade_frost_heart"))
	var high_bow := EquipmentManager.generate_equipment(18, 5, "weapon")
	high_bow["enh"] = 12
	InventoryManager.add_equipment(high_bow)
	InventoryManager.add_equipment(EquipmentManager.generate_equipment(14, 4, "helmet"))
	InventoryManager.add_equipment(EquipmentManager.generate_equipment(12, 3, "ring"))
	InventoryManager.add_equipment(EquipmentManager.generate_equipment(15, 4, "boots"))
	InventoryManager.add_equipment(EquipmentManager.generate_equipment(16, 5, "relic"))
	InventoryManager.add_stack_item("spirit_herb", 6)
	InventoryManager.add_stack_item("wolf_fang", 4)
	InventoryManager.add_stack_item("black_iron", 3)
	InventoryManager.add_stack_item("ancient_relic_shard", 1)
	InventoryManager.add_stack_item("gem_crit:1", 3)
	InventoryManager.add_stack_item("gem_hp:0", 2)

	ui.call("open_window", "char")
	await _frames(15)
	await _shot("04_inventory_window.png")

	ui.call("open_window", "skills")
	await _frames(15)
	await _shot("10_skills_window.png")

	ui.call("open_window", "forge")
	await _frames(15)
	await _shot("08_forge_window.png")

	ui.call("open_window", "shop")
	await _frames(15)
	await _shot("09_shop_window.png")
	ui.call("close_window")

	# Rừng Trúc Linh Khí: Đứng gần Cầu Gỗ bắc qua suối & chạy hướng Đông-Bắc (kiểm tra hoạt ảnh chạy Quay Lưng + đường đi qua cầu!)
	PlayerManager.level = 20
	GameManager.travel_to_map("rung_truc")
	await _frames(25)
	p.global_position = Vector2(1310, 1900)
	p.call("_compute_path_to", Vector2(1380, 1620))
	await _frames(18)
	await _shot("05_bamboo_forest.png")

	GameManager.travel_to_map("son_coc_hang_dong")
	await _frames(35)
	CombatVFX.spawn_heavenly_tribulation(p, Color(0.42, 0.98, 0.92))
	await _frames(8)
	await _shot("06_crystal_cave.png")

	GameManager.is_in_game = false
	SaveManager.delete_slot(TEST_SLOT)
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0)
