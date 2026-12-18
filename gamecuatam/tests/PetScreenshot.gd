extends Node
## Chụp ảnh Đảo Linh Thú & tab Linh Thú vào docs/screenshots (chạy KHÔNG có --headless).

func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("Da chup: ", path)

func _ready() -> void:
	SaveManager.delete_slot(5)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	var ui: Node = main.get("_ui_instance")
	ui.emit_signal("start_new_game_pressed", 5, "Thu Su", "archer")
	await _frames(20)
	PlayerManager.level = 22
	PlayerManager.recalculate_stats()
	PlayerManager.heal_full()
	GameManager.travel_to_map("dao_linh_thu")
	await _frames(40)
	var p: Node2D = GameManager.player_node
	p.global_position = GameManager.world_node.get("safe_center") + Vector2(-420, 260)
	PetManager.add_pet("lt_cuu_vi", "adult")
	PetManager.add_pet("lt_bang_long", "baby")
	PetManager.add_pet("lt_hoa_ho_au", "adult")
	PetManager.add_pet("lt_ngoc_tho", "baby")
	PetManager.pets[1]["growth"] = 62
	PetManager.set_active(str(PetManager.pets[0]["uid"]))
	PetManager.spawn_capturable("lt_that_sac", "baby", p.global_position + Vector2(170, -40))
	PetManager.spawn_capturable("lt_huyet_lang", "adult", p.global_position + Vector2(-190, 60))
	await _frames(150)
	await _shot("res://docs/screenshots/10_dao_linh_thu.png")
	ui.call("open_window", "pets")
	await _frames(20)
	await _shot("res://docs/screenshots/11_linh_thu_tab.png")
	GameManager.is_in_game = false
	SaveManager.delete_slot(5)
	await AudioManager.shutdown_for_quit()
	get_tree().quit(0)
