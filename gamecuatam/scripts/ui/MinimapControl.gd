extends Control
## Bản đồ nhỏ thời gian thực (MinimapControl) — hiển thị Người chơi, Nội thành, NPC, Kỳ Ngộ (★), Quái & Boss.

var _pulse_t: float = 0.0

func _process(delta: float) -> void:
	if visible and GameManager.is_in_game:
		_pulse_t += delta
		queue_redraw()

func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.08, 0.10, 0.92))
	if GameManager.world_node == null:
		return
	var ws := float(GameManager.world_node.get("world_size"))
	if ws <= 1.0:
		ws = 3400.0
	var scale_k := sz.x / ws
	var safe_r := float(GameManager.world_node.get("safe_radius"))

	if safe_r > 0.0:
		var c := Vector2(ws * 0.5, ws * 0.5) * scale_k
		draw_arc(c, safe_r * scale_k, 0.0, TAU, 36, Color(0.35, 0.95, 0.72, 0.45), 1.5)

	# Điểm tương tác, NPC & Kỳ Ngộ Tu Tiên
	for it in get_tree().get_nodes_in_group("interactables"):
		if it != null and is_instance_valid(it):
			var p := (it as Node2D).global_position * scale_k
			var pdata: Variant = it.get("prop_data")
			var is_kn := typeof(pdata) == TYPE_DICTIONARY and bool((pdata as Dictionary).get("is_ky_ngo", false))
			if is_kn:
				var r_kn := 4.8 + sin(_pulse_t * 5.0) * 1.2
				draw_circle(p, r_kn, Color(1.0, 0.88, 0.25))
				draw_arc(p, r_kn + 2.0, 0.0, TAU, 16, Color(0.45, 1.0, 0.92, 0.9), 1.3)
			else:
				draw_circle(p, 2.5, Color(0.38, 0.95, 0.85))

	# Quái & Boss
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var p := (e as Node2D).global_position * scale_k
		if bool(e.get("is_boss")):
			draw_circle(p, 5.0, Color(1.0, 0.22, 0.35))
			draw_arc(p, 6.0, 0.0, TAU, 16, Color.WHITE, 1.0)
		elif bool(e.get("is_elite")):
			draw_circle(p, 3.0, Color(1.0, 0.82, 0.25))
		else:
			draw_rect(Rect2(p - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(1.0, 0.36, 0.36))

	# Nhân vật chính
	if GameManager.player_node != null and is_instance_valid(GameManager.player_node):
		var pp := GameManager.player_node.global_position * scale_k
		draw_circle(pp, 3.8, Color.WHITE)
		draw_circle(pp, 2.2, Color(0.3, 1.0, 0.7))

	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.92, 0.76, 0.38, 0.55), false, 1.5)
