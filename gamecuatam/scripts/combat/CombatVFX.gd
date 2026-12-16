class_name CombatVFX
extends Node2D
## Hệ thống Hiệu Ứng Chiến Đấu 2D Anime (CombatVFX):
## Tia lửa va chạm (CPUParticles2D), Vệt chém Quái/Boss, Tàn ảnh Khinh công, Hồn lực tiêu tan & Thiên Lôi Độ Kiếp.

enum Mode { SPARK_RING, SLASH_ARC, AFTERIMAGE, TRIBULATION }

var _mode: Mode = Mode.SPARK_RING
var _age: float = 0.0
var _dur: float = 0.45
var _col: Color = Color.WHITE
var _radius: float = 28.0
var _dir: Vector2 = Vector2.RIGHT
var _bolts: Array = []
var _target_follow: Node2D = null

static func spawn_hit_sparks(world_pos: Vector2, col: Color, is_crit: bool = false) -> void:
	if GameManager.world_node == null:
		return
	var fx := CombatVFX.new()
	fx._mode = Mode.SPARK_RING
	fx._col = Color(1.0, 0.86, 0.28) if is_crit else col
	fx._radius = 44.0 if is_crit else 24.0
	fx._dur = 0.34 if is_crit else 0.24
	fx.z_index = 35
	fx.global_position = world_pos
	GameManager.world_node.add_child(fx)

	var pts := CPUParticles2D.new()
	pts.emitting = true
	pts.one_shot = true
	pts.explosiveness = 0.92
	pts.amount = 24 if is_crit else 12
	pts.lifetime = 0.32 if is_crit else 0.22
	pts.spread = 180.0
	pts.gravity = Vector2(0.0, 180.0)
	pts.initial_velocity_min = 95.0 if is_crit else 65.0
	pts.initial_velocity_max = 230.0 if is_crit else 145.0
	pts.scale_amount_min = 2.2
	pts.scale_amount_max = 4.6 if is_crit else 3.2
	pts.color = fx._col
	fx.add_child(pts)

	if is_crit and GameManager.player_node != null and GameManager.player_node.has_method("trigger_camera_shake"):
		GameManager.player_node.call("trigger_camera_shake", 3.6, 0.14)

static func spawn_slash_arc(world_pos: Vector2, dir: Vector2, col: Color = Color(1.0, 0.42, 0.32), radius: float = 38.0) -> void:
	if GameManager.world_node == null:
		return
	var fx := CombatVFX.new()
	fx._mode = Mode.SLASH_ARC
	fx._dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	fx._col = col
	fx._radius = radius
	fx._dur = 0.22
	fx.z_index = 34
	fx.global_position = world_pos
	GameManager.world_node.add_child(fx)

static func spawn_dash_afterimage(world_pos: Vector2, tex: Texture2D, hframes_cnt: int, frame_idx: int, flip_flag: bool, sc: Vector2, spr_offset: Vector2) -> void:
	if GameManager.world_node == null or tex == null:
		return
	var fx := CombatVFX.new()
	fx._mode = Mode.AFTERIMAGE
	fx._dur = 0.26
	fx.z_index = 8
	fx.global_position = world_pos

	var sp := Sprite2D.new()
	sp.texture = tex
	sp.hframes = maxi(1, hframes_cnt)
	sp.frame = clampi(frame_idx, 0, maxi(0, hframes_cnt - 1))
	sp.flip_h = flip_flag
	sp.scale = sc
	sp.position = spr_offset
	sp.modulate = Color(0.38, 1.0, 0.88, 0.58)
	fx.add_child(sp)
	GameManager.world_node.add_child(fx)

static func spawn_soul_wisps(world_pos: Vector2, col: Color = Color(0.55, 1.0, 0.88)) -> void:
	if GameManager.world_node == null:
		return
	var fx := CombatVFX.new()
	fx._mode = Mode.SPARK_RING
	fx._col = col
	fx._radius = 30.0
	fx._dur = 0.55
	fx.z_index = 32
	fx.global_position = world_pos
	GameManager.world_node.add_child(fx)

	var pts := CPUParticles2D.new()
	pts.emitting = true
	pts.one_shot = true
	pts.explosiveness = 0.75
	pts.amount = 14
	pts.lifetime = 0.50
	pts.direction = Vector2.UP
	pts.spread = 55.0
	pts.gravity = Vector2(0.0, -140.0)
	pts.initial_velocity_min = 35.0
	pts.initial_velocity_max = 85.0
	pts.scale_amount_min = 2.0
	pts.scale_amount_max = 3.8
	pts.color = col
	fx.add_child(pts)

static func spawn_heavenly_tribulation(target: Node2D, col: Color = Color(0.48, 0.98, 0.92)) -> void:
	if GameManager.world_node == null or target == null:
		return
	var fx := CombatVFX.new()
	fx._mode = Mode.TRIBULATION
	fx._target_follow = target
	fx._col = col
	fx._radius = 86.0
	fx._dur = 0.75
	fx.z_index = 45
	fx.global_position = target.global_position
	fx._rebuild_lightning_bolts()
	GameManager.world_node.add_child(fx)

	var pts := CPUParticles2D.new()
	pts.emitting = true
	pts.one_shot = true
	pts.explosiveness = 0.88
	pts.amount = 34
	pts.lifetime = 0.65
	pts.direction = Vector2.UP
	pts.spread = 180.0
	pts.gravity = Vector2(0.0, -90.0)
	pts.initial_velocity_min = 80.0
	pts.initial_velocity_max = 220.0
	pts.scale_amount_min = 2.5
	pts.scale_amount_max = 5.0
	pts.color = Color(1.0, 0.92, 0.48)
	fx.add_child(pts)

	AudioManager.play_sfx("thunder")
	if target.has_method("trigger_camera_shake"):
		target.call("trigger_camera_shake", 8.5, 0.35)

func _rebuild_lightning_bolts() -> void:
	_bolts.clear()
	for b in range(3):
		var pts: PackedVector2Array = PackedVector2Array()
		var cur := Vector2(randf_range(-38.0, 38.0), -460.0)
		pts.append(cur)
		var steps := 10
		for i in range(1, steps):
			var t := float(i) / float(steps)
			var nx := lerpf(cur.x, 0.0, 0.35) + randf_range(-26.0, 26.0) * (1.0 - t * 0.6)
			var ny := lerpf(-460.0, -12.0, t)
			cur = Vector2(nx, ny)
			pts.append(cur)
		pts.append(Vector2(randf_range(-8.0, 8.0), 0.0))
		_bolts.append(pts)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _dur:
		queue_free()
		return
	if _mode == Mode.TRIBULATION:
		if _target_follow != null and is_instance_valid(_target_follow):
			global_position = _target_follow.global_position
		if int(_age * 30.0) != int((_age - delta) * 30.0):
			_rebuild_lightning_bolts()
	elif _mode == Mode.AFTERIMAGE:
		modulate.a = clampf(1.0 - _age / _dur, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	var t := clampf(_age / maxf(0.01, _dur), 0.0, 1.0)
	var alpha := 1.0 - t
	match _mode:
		Mode.SPARK_RING:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, _radius * (0.35 + t * 0.85), 0.0, TAU, 28, Color(_col.r, _col.g, _col.b, alpha * 0.85), 3.0 * (1.0 - t * 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Mode.SLASH_ARC:
			var base_a := _dir.angle()
			var sweep := PI * 0.78
			var a0 := base_a - sweep * 0.5
			var a1 := a0 + sweep * clampf(t * 1.6, 0.2, 1.0)
			draw_arc(Vector2.ZERO, _radius, a0, a1, 20, Color(_col.r, _col.g, _col.b, alpha * 0.92), 6.0 * alpha + 1.5)
			draw_arc(Vector2.ZERO, _radius * 0.88, a0, a1, 20, Color(1.0, 0.98, 0.90, alpha * 0.85), 2.4)
		Mode.TRIBULATION:
			# Vòng Bát Quái Độ Kiếp dưới chân
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.48))
			var r_wave := _radius * (0.4 + t * 1.1)
			draw_circle(Vector2.ZERO, r_wave * 0.65, Color(1.0, 0.92, 0.45, alpha * 0.24))
			draw_arc(Vector2.ZERO, r_wave, 0.0, TAU, 40, Color(1.0, 0.88, 0.38, alpha * 0.95), 4.0)
			draw_arc(Vector2.ZERO, r_wave * 0.68, _age * 6.0, _age * 6.0 + PI * 1.5, 28, Color(_col.r, _col.g, _col.b, alpha * 0.9), 2.8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# Tia Thiên Lôi giáng xuống từ cửu thiên
			if t < 0.68:
				var b_alpha := clampf(1.0 - t / 0.68, 0.0, 1.0)
				for pts in _bolts:
					var p_arr: PackedVector2Array = pts
					for i in range(p_arr.size() - 1):
						draw_line(p_arr[i], p_arr[i + 1], Color(_col.r, _col.g, _col.b, b_alpha * 0.55), 7.5)
						draw_line(p_arr[i], p_arr[i + 1], Color(1.0, 0.96, 0.72, b_alpha * 0.95), 2.8)
