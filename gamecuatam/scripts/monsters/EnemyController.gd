extends CharacterBody2D
## AI Quái Vật & Boss Khu Vực với Máy Trạng Thái 8 Trạng Thái + Hoạt Ảnh Vồ Đòn / Nghiêng Thân / Ngã Gục & Tìm Đường Né Vật Cản.

enum State { IDLE, PATROL, DETECT, CHASE, ATTACK, TAKE_DAMAGE, RETURN, DEATH }

const ArrowProjScript := preload("res://scripts/combat/ArrowProjectile.gd")
const RainZoneScript := preload("res://scripts/skills/RainZoneEffect.gd")

var enemy_id: String = "rabbit"
var enemy_name: String = "Thỏ Yêu"
var is_boss: bool = false
var is_elite: bool = false
var is_dead: bool = false
var enemy_level: int = 1
var max_hp: float = 65.0
var hp: float = 65.0
var enemy_atk: float = 9.0
var enemy_def: float = 2.0
var exp_reward: int = 18
var detect_range: float = 200.0
var attack_range: float = 48.0
var move_speed: float = 110.0
var attack_cd_max: float = 1.3
var drop_table_id: String = "newbie_wildlife"
var ranged_color_hex: String = ""
var body_radius: float = 24.0
var base_tint: Color = Color.WHITE

var home_pos: Vector2 = Vector2.ZERO
var safe_center: Vector2 = Vector2.ZERO
var safe_radius: float = 0.0
var state: State = State.IDLE

var _sprite: Sprite2D
var _draw_h: float = 54.0
var _anim_t: float = 0.0
var _state_t: float = 1.2
var _patrol_target: Vector2 = Vector2.ZERO
var _atk_cd: float = 0.5
var _skill_cd: float = 5.0
var _flash_t: float = 0.0
var _knock_vel: Vector2 = Vector2.ZERO
var _lunge_t: float = 0.0
var _lunge_dir: Vector2 = Vector2.RIGHT
var _nav_timer: float = 0.0
var _nav_step: Vector2 = Vector2.ZERO

var _boss_phase_2: bool = false
var _boss_skills: Array = []
var _boss_skill_col: Color = Color(1.0, 0.4, 0.2)
var _summon_id: String = "serpent"

func setup_monster(mon_id: String, spawn_pos: Vector2, elite_flag: bool, map_safe_center: Vector2, map_safe_r: float) -> void:
	is_boss = false
	is_elite = elite_flag
	enemy_id = mon_id
	home_pos = spawn_pos
	global_position = spawn_pos
	safe_center = map_safe_center
	safe_radius = map_safe_r

	var d := DataManager.get_monster_data(mon_id)
	enemy_name = ("★ Tinh Anh · " if is_elite else "") + str(d.get("name", mon_id))
	enemy_level = int(d.get("level", 1)) + (2 if is_elite else 0)
	max_hp = float(d.get("hp", 70.0)) * (2.8 if is_elite else 1.0)
	hp = max_hp
	enemy_atk = float(d.get("atk", 10.0)) * (1.45 if is_elite else 1.0)
	enemy_def = float(d.get("def", 3.0)) * (1.4 if is_elite else 1.0)
	exp_reward = int(float(d.get("exp", 20)) * (2.6 if is_elite else 1.0))
	detect_range = float(d.get("detect_range", 210.0))
	attack_range = float(d.get("attack_range", 48.0))
	move_speed = float(d.get("move_speed", 110.0))
	attack_cd_max = float(d.get("attack_cd", 1.3))
	drop_table_id = str(d.get("drop_table", "newbie_wildlife"))
	ranged_color_hex = str(d.get("ranged_color", ""))
	_draw_h = float(d.get("draw_height", 54.0)) * (1.22 if is_elite else 1.0)
	body_radius = clampf(_draw_h * 0.36, 18.0, 44.0)
	base_tint = Color.from_string(str(d.get("tint", "#ffffff")), Color.WHITE)
	_build_nodes(str(d.get("sprite", "")))

func setup_boss(boss_id: String, spawn_pos: Vector2, map_safe_center: Vector2, map_safe_r: float) -> void:
	is_boss = true
	is_elite = false
	enemy_id = boss_id
	home_pos = spawn_pos
	global_position = spawn_pos
	safe_center = map_safe_center
	safe_radius = map_safe_r

	var d := DataManager.get_boss_data(boss_id)
	enemy_name = "☠ " + str(d.get("name", boss_id))
	enemy_level = int(d.get("level", 10))
	max_hp = float(d.get("hp", 2600.0))
	hp = max_hp
	enemy_atk = float(d.get("atk", 46.0))
	enemy_def = float(d.get("def", 16.0))
	exp_reward = int(d.get("exp", 680))
	detect_range = float(d.get("detect_range", 420.0))
	attack_range = float(d.get("attack_range", 74.0))
	move_speed = float(d.get("move_speed", 120.0))
	attack_cd_max = 1.25
	drop_table_id = str(d.get("drop_table", "boss_fire_fox"))
	ranged_color_hex = str(d.get("ranged_color", ""))
	_draw_h = float(d.get("draw_height", 124.0))
	body_radius = 48.0
	_boss_skills = d.get("skills", [])
	_boss_skill_col = Color.from_string(str(d.get("skill_color", "#ff6a2b")), Color(1.0, 0.4, 0.2))
	_summon_id = str(d.get("summon_id", "serpent"))
	_build_nodes(str(d.get("sprite", "")))

func _build_nodes(sprite_path: String) -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 2 # Va chạm vật cản địa hình (StaticBody2D ở layer 2), không kẹt lẫn nhau
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = clampf(body_radius * 0.48, 10.0, 22.0)
	col.shape = sh
	add_child(col)

	_sprite = Sprite2D.new()
	var tex := DataManager.get_texture(sprite_path)
	if tex != null:
		_sprite.texture = tex
		var sc := _draw_h / maxf(1.0, float(tex.get_height()))
		_sprite.scale = Vector2(sc, sc)
		_sprite.position = Vector2(0.0, -_draw_h * 0.46)
	add_child(_sprite)

func _physics_process(delta: float) -> void:
	_anim_t += delta
	if _atk_cd > 0.0: _atk_cd -= delta
	if _flash_t > 0.0: _flash_t -= delta
	if _lunge_t > 0.0: _lunge_t = maxf(0.0, _lunge_t - delta)
	if _nav_timer > 0.0: _nav_timer -= delta

	if state == State.DEATH:
		_state_t -= delta
		var collapse_prog := clampf(1.0 - (_state_t / 0.48), 0.0, 1.0)
		if _sprite != null and _sprite.texture != null:
			var base_sc := _draw_h / maxf(1.0, float(_sprite.texture.get_height()))
			var rot_sign := 1.0 if _sprite.flip_h else -1.0
			_sprite.rotation = lerpf(0.0, rot_sign * 1.42, collapse_prog)
			_sprite.scale = Vector2(base_sc * (1.0 + collapse_prog * 0.12), base_sc * (1.0 - collapse_prog * 0.28))
			_sprite.position = Vector2(0.0, lerpf(-_draw_h * 0.46, -_draw_h * 0.14, collapse_prog))
		modulate.a = clampf(_state_t / 0.36, 0.0, 1.0)
		queue_redraw()
		if _state_t <= 0.0:
			queue_free()
		return

	if _knock_vel.length_squared() > 4.0:
		velocity = _knock_vel
		move_and_slide()
		_knock_vel *= 0.80

	var p := GameManager.player_node
	var p_alive := p != null and is_instance_valid(p) and PlayerManager.hp > 0.0
	var dist_to_player := global_position.distance_to(p.global_position) if p_alive else 99999.0
	var player_in_safe := p_alive and safe_radius > 0.0 and p.global_position.distance_to(safe_center) < safe_radius

	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			_state_t -= delta
			if p_alive and not player_in_safe and dist_to_player <= detect_range:
				_enter_detect()
			elif _state_t <= 0.0:
				_patrol_target = _pick_walkable_patrol_point()
				state = State.PATROL
				_state_t = randf_range(2.0, 3.8)

		State.PATROL:
			if p_alive and not player_in_safe and dist_to_player <= detect_range:
				_enter_detect()
			else:
				var diff := _patrol_target - global_position
				_state_t -= delta
				if diff.length() <= 12.0 or _state_t <= 0.0:
					state = State.IDLE
					_state_t = randf_range(1.2, 2.6)
				else:
					velocity = diff.normalized() * (move_speed * 0.52)
					move_and_slide()

		State.DETECT:
			velocity = Vector2.ZERO
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.CHASE

		State.CHASE:
			if not p_alive or player_in_safe or global_position.distance_to(home_pos) > (860.0 if is_boss else 560.0):
				state = State.RETURN
			elif dist_to_player <= attack_range:
				state = State.ATTACK
			else:
				var steer_dir := _get_steered_dir(p.global_position)
				velocity = steer_dir * move_speed
				move_and_slide()

		State.ATTACK:
			velocity = Vector2.ZERO
			if not p_alive or player_in_safe:
				state = State.RETURN
			elif dist_to_player > attack_range * 1.18:
				state = State.CHASE
			elif _atk_cd <= 0.0:
				_perform_attack(p)

		State.TAKE_DAMAGE:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.CHASE

		State.RETURN:
			var diff_home := home_pos - global_position
			hp = minf(max_hp, hp + max_hp * 0.14 * delta)
			if diff_home.length() <= 16.0:
				state = State.IDLE
				_state_t = 1.2
			else:
				var steer_home := _get_steered_dir(home_pos)
				velocity = steer_home * (move_speed * 1.25)
				move_and_slide()

	# Giữ quái không bao giờ lọt vào nội thành Tân Thủ Thôn
	if safe_radius > 0.0 and global_position.distance_to(safe_center) < safe_radius + 30.0:
		var push_dir := (global_position - safe_center).normalized()
		global_position = safe_center + push_dir * (safe_radius + 32.0)
		state = State.RETURN

	# Kỹ năng đặc biệt của Boss khi đang giao tranh
	if is_boss and state in [State.CHASE, State.ATTACK] and p_alive:
		if not _boss_phase_2 and hp <= max_hp * 0.5:
			_boss_phase_2 = true
			attack_cd_max *= 0.78
			move_speed *= 1.15
			EventBus.banner_requested.emit(enemy_name + " CUỒNG NỘ!", "Bước vào giai đoạn 2 — Tốc độ & Sát thương tăng mạnh!", _boss_skill_col)
			if p.has_method("trigger_camera_shake"):
				p.call("trigger_camera_shake", 7.5, 0.30)
		_skill_cd -= delta
		if _skill_cd <= 0.0:
			_cast_boss_skill(p)
		EventBus.boss_hp_updated.emit(enemy_name, enemy_level, hp, max_hp)

	_update_visuals()
	queue_redraw()

func _pick_walkable_patrol_point() -> Vector2:
	for _i in range(6):
		var cand := home_pos + Vector2(randf_range(-130.0, 130.0), randf_range(-110.0, 110.0))
		if safe_radius > 0.0 and cand.distance_to(safe_center) < safe_radius + 50.0:
			continue
		if GameManager.world_node != null and GameManager.world_node.has_method("is_world_pos_walkable"):
			if not bool(GameManager.world_node.call("is_world_pos_walkable", cand)):
				continue
		return cand
	return home_pos

func _get_steered_dir(goal: Vector2) -> Vector2:
	if GameManager.world_node != null and GameManager.world_node.has_method("get_next_path_step"):
		if _nav_timer <= 0.0 or _nav_step.distance_to(global_position) <= 18.0:
			_nav_timer = 0.30
			_nav_step = GameManager.world_node.call("get_next_path_step", global_position, goal)
		var d := _nav_step - global_position
		if d.length_squared() > 4.0:
			return d.normalized()
	var raw := goal - global_position
	return raw.normalized() if raw.length_squared() > 1.0 else Vector2.RIGHT

func _enter_detect() -> void:
	state = State.DETECT
	_state_t = 0.16
	if is_boss:
		EventBus.boss_hp_updated.emit(enemy_name, enemy_level, hp, max_hp)

func _perform_attack(p: Node2D) -> void:
	_atk_cd = attack_cd_max
	_lunge_dir = (p.global_position - global_position).normalized()
	_lunge_t = 0.26
	if not ranged_color_hex.is_empty() and attack_range > 100.0:
		var proj := Node2D.new()
		proj.set_script(ArrowProjScript)
		proj.global_position = global_position + Vector2(0.0, -30.0)
		GameManager.world_node.add_child(proj)
		var dir := ((p.global_position + Vector2(0.0, -30.0)) - proj.global_position).normalized()
		proj.call("setup_enemy_orb", dir, 285.0, enemy_atk, enemy_level, Color.from_string(ranged_color_hex, Color.GREEN))
	else:
		var slash_col := _boss_skill_col if is_boss else (Color(1.0, 0.82, 0.28) if is_elite else Color(1.0, 0.42, 0.34))
		CombatVFX.spawn_slash_arc(p.global_position + Vector2(0.0, -32.0), _lunge_dir, slash_col, 46.0 if is_boss else 32.0)
		CombatManager.deal_enemy_damage_to_player(enemy_atk, enemy_level)

func _cast_boss_skill(p: Node2D) -> void:
	_skill_cd = 4.2 if _boss_phase_2 else 5.8
	if _boss_skills.is_empty():
		return
	_lunge_dir = (p.global_position - global_position).normalized()
	_lunge_t = 0.30
	var sk_name := str(_boss_skills[randi() % _boss_skills.size()])
	match sk_name:
		"flame_nova":
			var cnt := 14 if _boss_phase_2 else 10
			for i in range(cnt):
				var a := TAU * float(i) / float(cnt)
				var proj := Node2D.new()
				proj.set_script(ArrowProjScript)
				proj.global_position = global_position + Vector2(0.0, -36.0)
				GameManager.world_node.add_child(proj)
				proj.call("setup_enemy_orb", Vector2.from_angle(a), 240.0, enemy_atk * 0.9, enemy_level, _boss_skill_col)
		"meteor_aoe", "vine_slam", "frost_storm":
			var circles := 4 if _boss_phase_2 else 3
			for i in range(circles):
				var offset := Vector2.ZERO if i == 0 else Vector2(randf_range(-160.0, 160.0), randf_range(-120.0, 120.0))
				var tele := Node2D.new()
				tele.set_script(RainZoneScript)
				tele.global_position = p.global_position + offset
				GameManager.world_node.add_child(tele)
				tele.call("setup_boss_telegraph", 105.0, 1.15 + float(i) * 0.15, enemy_atk * 1.85, enemy_level, _boss_skill_col)
		"summon_minions":
			if GameManager.world_node != null and GameManager.world_node.has_method("spawn_minion_near"):
				for _i in range(2):
					GameManager.world_node.call("spawn_minion_near", _summon_id, global_position + Vector2(randf_range(-90.0, 90.0), randf_range(-70.0, 70.0)))
				EventBus.toast_requested.emit(enemy_name + " triệu hồi yêu thú hộ vệ!", _boss_skill_col)

func take_damage(amount: float, knock_impulse: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	_flash_t = 0.13
	if not is_boss and knock_impulse.length_squared() > 1.0:
		_knock_vel = knock_impulse
	if is_boss:
		EventBus.boss_hp_updated.emit(enemy_name, enemy_level, hp, max_hp)
	if hp <= 0.0:
		_die()
	elif state in [State.IDLE, State.PATROL]:
		state = State.TAKE_DAMAGE
		_state_t = 0.08

func _die() -> void:
	is_dead = true
	state = State.DEATH
	_state_t = 0.48
	PlayerManager.total_kills += 1
	CombatVFX.spawn_soul_wisps(global_position + Vector2(0.0, -24.0), _boss_skill_col if is_boss else Color(0.55, 1.0, 0.86))
	if is_boss:
		PlayerManager.boss_kills += 1
		EventBus.boss_cleared.emit()
		EventBus.banner_requested.emit("TIÊU DIỆT BOSS!", "Đã hạ gục %s!" % enemy_name, Color(1.0, 0.85, 0.35))
		if GameManager.player_node != null and GameManager.player_node.has_method("trigger_camera_shake"):
			GameManager.player_node.call("trigger_camera_shake", 9.0, 0.38)
	PlayerManager.add_exp(exp_reward)
	DropManager.roll_and_spawn_drops(drop_table_id, enemy_level, global_position, get_parent())
	EventBus.monster_killed.emit(enemy_id, is_boss, GameManager.current_map_id)
	if not is_boss:
		EventBus.monster_died_at.emit(enemy_id, global_position, enemy_level, is_elite, exp_reward)

func _update_visuals() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	if absf(velocity.x) > 3.0:
		_sprite.flip_h = velocity.x < 0.0
	elif GameManager.player_node != null and state in [State.ATTACK, State.DETECT]:
		_sprite.flip_h = GameManager.player_node.global_position.x < global_position.x

	_sprite.modulate = Color(2.2, 1.9, 1.8) if _flash_t > 0.0 else base_tint
	var base_sc := _draw_h / maxf(1.0, float(_sprite.texture.get_height()))
	var moving := velocity.length_squared() > 25.0

	var lunge_offset := Vector2.ZERO
	var sx := base_sc
	var sy := base_sc
	var rot := 0.0

	if _lunge_t > 0.0:
		# Hoạt ảnh lấy đà & vồ đòn tấn công 2 nhịp sống động
		var prog := 1.0 - (_lunge_t / 0.26)
		if prog < 0.35:
			var w := prog / 0.35
			lunge_offset = -_lunge_dir * (9.0 * w)
			sx = base_sc * (1.0 + 0.12 * w)
			sy = base_sc * (1.0 - 0.12 * w)
		else:
			var s := sin(((prog - 0.35) / 0.65) * PI)
			lunge_offset = _lunge_dir * (22.0 * s)
			sx = base_sc * (1.0 - 0.08 * s)
			sy = base_sc * (1.0 + 0.11 * s)
			rot = (0.14 if not _sprite.flip_h else -0.14) * s
	elif _flash_t > 0.0:
		rot = -0.11 if not _sprite.flip_h else 0.11
	elif moving:
		var stride := sin(_anim_t * 11.5)
		var hop := absf(stride) * 5.5
		rot = stride * 0.075
		sx = base_sc * (1.0 + absf(stride) * 0.04)
		sy = base_sc * (1.0 - absf(stride) * 0.03 + 0.02)
		lunge_offset.y = -hop
	else:
		var breath := sin(_anim_t * 3.0) * 0.028
		sx = base_sc * (1.0 - breath * 0.5)
		sy = base_sc * (1.0 + breath)

	_sprite.rotation = rot
	_sprite.scale = Vector2(sx, sy)
	_sprite.position = Vector2(lunge_offset.x, -_draw_h * 0.46 + lunge_offset.y)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, body_radius * 0.9, Color(0, 0, 0, 0.34))
	if is_boss or is_elite:
		var acol := Color(1.0, 0.25, 0.28, 0.68) if is_boss else Color(1.0, 0.82, 0.25, 0.62)
		draw_arc(Vector2.ZERO, body_radius * (1.15 + sin(_anim_t * 4.0) * 0.05), 0.0, TAU, 32, acol, 2.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not is_dead and (hp < max_hp or is_elite or is_boss):
		var bw := 78.0 if is_boss else (56.0 if is_elite else 44.0)
		var by := -_draw_h - 12.0
		var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, by - 1.0, bw + 2.0, 7.0), Color(0, 0, 0, 0.78))
		var bar_col := Color(1.0, 0.78, 0.22) if is_elite else Color(0.95, 0.24, 0.28)
		draw_rect(Rect2(-bw * 0.5, by, bw * ratio, 5.0), bar_col)
