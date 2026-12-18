extends Node
## Đóng cửa sổ game giữa lúc chơi: phải lưu game rồi thoát sạch (không "ObjectDB instances leaked").
## Chạy: Godot_v4.4-stable_win64_console.exe --headless --path gamecuatam res://tests/QuitTest.tscn
## rồi kiểm tra đầu ra không có chữ "leaked".

const TEST_SLOT := 8

func _ready() -> void:
	SaveManager.delete_slot(TEST_SLOT)
	var main: Node = load("res://scenes/main/Main.tscn").instantiate()
	add_child(main)
	for _i in range(5): await get_tree().process_frame
	main.get("_ui_instance").emit_signal("start_new_game_pressed", TEST_SLOT, "Thoat Game", "archer")
	for _i in range(30): await get_tree().process_frame
	for _i in range(20):
		AudioManager.play_sfx("hit")
		await get_tree().process_frame
	PlayerManager.gold = 4321
	print("Gui lenh dong cua so...")
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	for _i in range(300): await get_tree().process_frame
	print("=== QUIT TEST: LOI (game khong tu thoat) ===")
	get_tree().quit(1)
