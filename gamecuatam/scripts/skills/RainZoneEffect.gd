extends Node2D
## Vùng hiệu ứng kỹ năng diện rộng: Tuyệt Kỹ Thiên Vũ Tiễn (Sprite Mũi Tên Rơi + Hạt Linh Khí) & Vòng Cảnh Báo Boss (RainZoneEffect).

var is_player_rain: bool = true
var radius: float = 180.0
var zone_color: Color = Color(0.35, 0.96, 0.84)
var damage_mult: float = 0.9
var waves_total: int = 8
var waves_done: int = 0
var duration: float = 2.6
var elapsed: float = 0.0
var _wave_timer: float = 0.0

var boss_raw_atk: float = 40.0
var boss_lv: int = 10
var _exploded: bool = false
var _rain_streaks: Array = []
var _arrow_tex: Texture2D

func setup_arrow_rain(aoe_r: float, mult: float, waves: int, dur: float, col: Color) -> void:
	is_player_rain = true
	radius = aoe_r
	damage_mult = mult
	waves_total = maxi(1, waves)
	duration = maxf(0.5, dur)
	zone_color = col
	z_index = 6
	_arrow_tex = DataManager.get_texture("res://assets/effects/arrow.png")

func setup_boss_telegraph(aoe_r: float, delay_sec: float, raw_atk: float, lv: int, col: Color) -> void:
	is_player_rain = false
	radius = aoe_r
	duration = maxf(0.4, delay_sec)
	boss_raw_atk = raw_atk
	boss_lv = lv
	zone_color = col
	z_index = 4

func _process(delta: float) -> void:
	elapsed += delta
	if is_player_rain:
		var interval := duration / float(waves_total)
		_wave_timer += delta
		while _wave_timer >= interval and waves_done < waves_total:
			_wave_timer -= interval
			waves_done += 1
			_trigger_arrow_wave()
		for st in _rain_streaks:
			var prev_t := float(st["t"])
			var new_t := prev_t + delta * 4.0
			st["t"] = new_t
			if prev_t < 1.0 and new_t >= 1.0 and randf() < 0.35:
				var end_pt: Vector2 = st["end"]
				CombatVFX.spawn_hit_sparks(global_position + end_pt, zone_color, false)
		_rain_streaks = _rain_streaks.filter(func(x: Dictionary) -> bool: return float(x["t"]) < 1.05)
		queue_redraw()
		if elapsed >= duration + 0.30:
			queue_free()
	else:
		queue_redraw()
		if elapsed >= duration and not _exploded:
			_exploded = true
			_trigger_boss_explosion()
		elif elapsed >= duration + 0.25:
			queue_free()

func _trigger_arrow_wave() -> void:
	AudioManager.play_sfx("bow")
	for _i in range(11):
		var a := randf() * TAU
		var d := sqrt(randf()) * radius
		_rain_streaks.append({
			"end": Vector2(cos(a) * d, sin(a) * d * 0.56),
			"t": randf_range(-0.15, 0.1)
		})
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var en := e as Node2D
		var diff := en.global_position - global_position
		var norm_d := Vector2(diff.x / radius, diff.y / (radius * 0.58)).length()
		if norm_d <= 1.08:
			var dealt := CombatManager.deal_player_damage_to_enemy(en, damage_mult, false)
			if dealt > 0.0:
				CombatVFX.spawn_hit_sparks(en.global_position + Vector2(0.0, -24.0), zone_color, false)

func _trigger_boss_explosion() -> void:
	AudioManager.play_sfx("boss")
	CombatVFX.spawn_hit_sparks(global_position, zone_color, true)
	if GameManager.player_node != null and GameManager.player_node.has_method("trigger_camera_shake"):
		GameManager.player_node.call("trigger_camera_shake", 6.5, 0.24)
	var p := GameManager.player_node
	if p != null and is_instance_valid(p):
		var diff := p.global_position - global_position
		var norm_d := Vector2(diff.x / radius, diff.y / (radius * 0.58)).length()
		if norm_d <= 1.05:
			CombatManager.deal_enemy_damage_to_player(boss_raw_atk, boss_lv)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.56))
	if is_player_rain:
		# Trận pháp Bát Quái Thiên Vũ xoay kép
		draw_circle(Vector2.ZERO, radius, Color(zone_color.r, zone_color.g, zone_color.b, 0.13))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(zone_color.r, zone_color.g, zone_color.b, 0.88), 3.2)
		draw_arc(Vector2.ZERO, radius * 0.76, elapsed * 2.8, elapsed * 2.8 + PI * 1.35, 32, Color(1.0, 0.96, 0.72, 0.85), 2.4)
		draw_arc(Vector2.ZERO, radius * 0.52, -elapsed * 3.4, -elapsed * 3.4 + PI * 1.35, 28, Color.WHITE, 1.8)
	else:
		var prog := clampf(elapsed / duration, 0.0, 1.0)
		if not _exploded:
			draw_circle(Vector2.ZERO, radius, Color(zone_color.r, zone_color.g, zone_color.b, 0.16))
			draw_circle(Vector2.ZERO, radius * prog, Color(zone_color.r, zone_color.g, zone_color.b, 0.38))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, zone_color, 3.2)
		else:
			draw_circle(Vector2.ZERO, radius, Color(1.0, 0.9, 0.7, 0.68))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_player_rain:
		var fall_vec := Vector2(-34.0, 260.0)
		var fall_angle := fall_vec.angle()
		for st in _rain_streaks:
			var t := float(st["t"])
			if t < 0.0 or t > 1.0:
				continue
			var end_pt: Vector2 = st["end"]
			var cur := end_pt - fall_vec * (1.0 - t)
			draw_line(cur - fall_vec.normalized() * 44.0, cur, Color(zone_color.r, zone_color.g, zone_color.b, 0.75), 3.0)
			if _arrow_tex != null:
				draw_set_transform(cur, fall_angle, Vector2(0.95, 0.95))
				draw_texture(_arrow_tex, -_arrow_tex.get_size() * 0.5, zone_color.lightened(0.25))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
