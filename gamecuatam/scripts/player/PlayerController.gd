extends CharacterBody2D
## Điều khiển Nhân Vật Chính Nữ Cung Thủ Isometric 8 Hướng (PlayerController)
## - Click-to-Move thông minh qua AStarGrid2D (tự động lách nhà, ra cổng làng, qua cầu gỗ bắc qua suối)
## - Hoạt ảnh 8 hướng (Chạy trước 8 frame + Chạy quay lưng 8 frame + Giương cung buông tiễn 4 frame)
## - Hào quang vũ khí & đạn đạo theo trang bị đang mặc, Tàn ảnh Khinh công & Rung Camera chiến đấu.

const ArrowProjScript := preload("res://scripts/combat/ArrowProjectile.gd")
const RainZoneScript := preload("res://scripts/skills/RainZoneEffect.gd")

var has_move_target: bool = false
var move_target: Vector2 = Vector2.ZERO
var target_enemy: Node2D = null
var pending_interactable: Node2D = null

var _nav_path: PackedVector2Array = PackedVector2Array()
var _nav_idx: int = 0
var _repath_timer: float = 0.0
var _stuck_t: float = 0.0
var _stuck_count: int = 0
var _unreachable_enemy: Node2D = null
var _unreachable_t: float = 0.0

var facing_right: bool = true
var facing_up: bool = false
var facing_dir: Vector2 = Vector2.RIGHT
var is_invulnerable: bool = false
var guaranteed_crit_shots: int = 0

var _sprite: Sprite2D
var _cam: Camera2D
var _tex_idle: Texture2D
var _tex_back_idle: Texture2D
var _tex_run: Texture2D
var _tex_back_run: Texture2D
var _tex_attack: Texture2D
var _tex_shoot: Texture2D
var _run_frames: int = 8
var _shoot_frames: int = 4
var _draw_h: float = 90.0
var _muzzle_x: float = 24.0
var _muzzle_y: float = -52.0

var _anim_time: float = 0.0
var _attack_cd: float = 0.0
var _attack_pose_t: float = 0.0
var _attack_pose_dur: float = 0.28
var _hit_flash_t: float = 0.0
var _dash_vel: Vector2 = Vector2.ZERO
var _dash_t: float = 0.0
var _dash_ghost_t: float = 0.0
var _invuln_t: float = 0.0
var _respawn_t: float = 0.0
var _click_marker_t: float = 0.0
var _click_marker_pos: Vector2 = Vector2.ZERO

var _shake_intensity: float = 0.0
var _shake_t: float = 0.0
var _shake_dur: float = 0.15

var skill_cooldowns: Dictionary = {} # skill_id -> seconds remaining

func _ready() -> void:
	GameManager.player_node = self
	collision_layer = 1
	collision_mask = 2 # Va chạm vật cản cứng StaticBody2D ở layer 2

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13.0
	col.shape = shape
	add_child(col)

	_sprite = Sprite2D.new()
	add_child(_sprite)

	_cam = Camera2D.new()
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 7.5
	add_child(_cam)

	reload_visuals()

func reload_visuals() -> void:
	var cls_id := str(PlayerManager.profile.get("class_id", "archer"))
	var cdata := DataManager.get_class_data(cls_id)
	var sp: Dictionary = cdata.get("sprites", {})
	_tex_idle = DataManager.get_texture(str(sp.get("idle", "res://assets/characters/player/archer_idle.png")))
	_tex_back_idle = DataManager.get_texture(str(sp.get("back_idle", "res://assets/characters/player/archer_back_idle.png")))
	_tex_run = DataManager.get_texture(str(sp.get("run_sheet", "res://assets/characters/player/archer_run_sheet.png")))
	_tex_back_run = DataManager.get_texture(str(sp.get("back_run_sheet", "res://assets/characters/player/archer_back_run_sheet.png")))
	_tex_attack = DataManager.get_texture(str(sp.get("attack", "res://assets/characters/player/archer_attack.png")))
	_tex_shoot = DataManager.get_texture(str(sp.get("shoot_sheet", "res://assets/characters/player/archer_shoot_sheet.png")))
	_run_frames = maxi(1, int(sp.get("run_frames", 8)))
	_shoot_frames = maxi(1, int(sp.get("shoot_frames", 4)))
	_draw_h = float(sp.get("draw_height", 90.0))
	_muzzle_x = float(sp.get("muzzle_x", 24.0))
	_muzzle_y = float(sp.get("muzzle_y", -52.0))

func clear_nav_path() -> void:
	_nav_path.clear()
	_nav_idx = 0

func trigger_camera_shake(intensity: float, dur: float = 0.18) -> void:
	if intensity >= _shake_intensity or _shake_t <= 0.0:
		_shake_intensity = intensity
		_shake_dur = maxf(0.05, dur)
		_shake_t = _shake_dur

func set_world_bounds_on_camera(world_size: int) -> void:
	if _cam != null:
		_cam.limit_left = 0
		_cam.limit_top = 0
		_cam.limit_right = world_size
		_cam.limit_bottom = world_size

func _unhandled_input(event: InputEvent) -> void:
	if PlayerManager.hp <= 0.0:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var click_world := get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click(click_world)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			cast_skill_slot(0, click_world)
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var aim_pos := _get_smart_aim_position()
		match ke.keycode:
			KEY_1: cast_skill_slot(0, aim_pos)
			KEY_2: cast_skill_slot(1, aim_pos)
			KEY_3: cast_skill_slot(2, aim_pos)
			KEY_4: cast_skill_slot(3, aim_pos)
			KEY_Q: InventoryManager.use_potion(true)
			KEY_E: InventoryManager.use_potion(false)
			KEY_T: GameManager.toggle_auto_combat()
			KEY_F: _try_interact_nearest()

func _compute_path_to(goal: Vector2) -> void:
	move_target = goal
	has_move_target = true
	if GameManager.world_node != null and GameManager.world_node.has_method("find_world_path"):
		_nav_path = GameManager.world_node.call("find_world_path", global_position, goal)
		_nav_idx = 0
	else:
		_nav_path = PackedVector2Array([goal])
		_nav_idx = 0

func _handle_left_click(world_pos: Vector2) -> void:
	# 1. Kiểm tra click trúng Quái hoặc Boss
	var best_enemy: Node2D = null
	var best_ed := 48.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var en := e as Node2D
		var center := en.global_position + Vector2(0.0, -32.0)
		var pick_r: float = (float(en.get("body_radius")) if en.get("body_radius") != null else 24.0) + 22.0
		var d := world_pos.distance_to(center)
		if d <= pick_r and d < best_ed + pick_r:
			best_ed = d
			best_enemy = en
	if best_enemy != null:
		target_enemy = best_enemy
		pending_interactable = null
		has_move_target = false
		clear_nav_path()
		return

	# 2. Kiểm tra click trúng NPC / Trận Pháp / Rương / Lửa Trại / Kỳ Ngộ
	for it in get_tree().get_nodes_in_group("interactables"):
		if it == null or not is_instance_valid(it):
			continue
		var inode := it as Node2D
		if world_pos.distance_to(inode.global_position + Vector2(0.0, -28.0)) <= 70.0:
			pending_interactable = inode
			target_enemy = null
			_compute_path_to(inode.global_position)
			return

	# 3. Click xuống mặt đất -> Tìm đường AStarGrid2D lách vật cản & qua cầu
	target_enemy = null
	pending_interactable = null
	_compute_path_to(world_pos)
	_click_marker_pos = _nav_path[_nav_path.size() - 1] if not _nav_path.is_empty() else world_pos
	_click_marker_t = 0.60

func _follow_current_path(move_spd: float) -> bool:
	if _nav_path.is_empty():
		_nav_path = PackedVector2Array([move_target])
		_nav_idx = 0
	while _nav_idx < _nav_path.size() - 1 and global_position.distance_to(_nav_path[_nav_idx]) <= 16.0:
		_nav_idx += 1
	if _nav_idx >= _nav_path.size():
		has_move_target = false
		clear_nav_path()
		velocity = Vector2.ZERO
		return false
	var wp := _nav_path[_nav_idx]
	var diff := wp - global_position
	if _nav_idx == _nav_path.size() - 1 and diff.length() <= 10.0:
		has_move_target = false
		clear_nav_path()
		velocity = Vector2.ZERO
		return false
	facing_dir = diff.normalized()
	velocity = facing_dir * move_spd
	return true

func _physics_process(delta: float) -> void:
	_anim_time += delta
	_update_timers(delta)

	if PlayerManager.hp <= 0.0:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			_respawn_player()
		return

	# Đang lướt Khinh công (Lướt Ảnh) kèm tàn ảnh ngọc bích
	if _dash_t > 0.0:
		_dash_t -= delta
		_dash_ghost_t -= delta
		if _dash_ghost_t <= 0.0 and _sprite != null and _sprite.texture != null:
			_dash_ghost_t = 0.045
			CombatVFX.spawn_dash_afterimage(global_position, _sprite.texture, _sprite.hframes, _sprite.frame, _sprite.flip_h, _sprite.scale, _sprite.position)
		velocity = _dash_vel
		move_and_slide()
		_clamp_to_world()
		_update_facing_flags()
		_update_sprite_frame(true)
		queue_redraw()
		return

	# Giữ chuột trái liên tục để dẫn đường mượt
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null and target_enemy == null and pending_interactable == null:
		if _repath_timer <= 0.0:
			_repath_timer = 0.12
			_compute_path_to(get_global_mouse_position())

	var key_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): key_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): key_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): key_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): key_dir.y += 1.0

	var move_spd := float(PlayerManager.stats.get("move_speed", 225.0))
	var atk_range := float(PlayerManager.stats.get("attack_range", 380.0))
	var is_moving := false

	if key_dir.length_squared() > 0.01:
		has_move_target = false
		pending_interactable = null
		clear_nav_path()
		facing_dir = key_dir.normalized()
		velocity = facing_dir * move_spd
		is_moving = true
	elif GameManager.auto_combat and not has_move_target and pending_interactable == null:
		is_moving = _process_auto_combat(move_spd, atk_range)
	elif pending_interactable != null and is_instance_valid(pending_interactable):
		var d_it := global_position.distance_to(pending_interactable.global_position)
		if d_it <= 98.0:
			velocity = Vector2.ZERO
			has_move_target = false
			clear_nav_path()
			var node_to_use := pending_interactable
			pending_interactable = null
			if node_to_use.has_method("interact"):
				node_to_use.call("interact")
		else:
			if _nav_path.is_empty():
				_compute_path_to(pending_interactable.global_position)
			is_moving = _follow_current_path(move_spd)
	elif target_enemy != null and is_instance_valid(target_enemy) and not bool(target_enemy.get("is_dead")):
		var d_en := global_position.distance_to(target_enemy.global_position)
		if d_en > atk_range * 0.88:
			if _repath_timer <= 0.0 or _nav_path.is_empty():
				_repath_timer = 0.25
				_compute_path_to(target_enemy.global_position)
			is_moving = _follow_current_path(move_spd)
		else:
			velocity = Vector2.ZERO
			clear_nav_path()
			facing_dir = (target_enemy.global_position - global_position).normalized()
			_try_basic_attack(target_enemy)
	elif has_move_target:
		is_moving = _follow_current_path(move_spd)
	else:
		velocity = Vector2.ZERO
		var near_e := _find_nearest_enemy(atk_range)
		if near_e != null:
			facing_dir = (near_e.global_position - global_position).normalized()
			_try_basic_attack(near_e)

	_update_facing_flags()

	if is_moving:
		var before := global_position
		move_and_slide()
		_clamp_to_world()
		_check_stuck(delta, before, move_spd, key_dir.length_squared() > 0.01)
	else:
		_stuck_t = 0.0

	_update_sprite_frame(is_moving)
	queue_redraw()

## Gỡ kẹt: nếu đang muốn đi mà gần như không nhích được (cạ vào gốc cây, cột, góc nhà...)
## thì tìm đường lại; kẹt lâu thì đẩy ra ô trống gần nhất và bỏ mục tiêu không tới được.
func _check_stuck(delta: float, before: Vector2, move_spd: float, by_keys: bool) -> void:
	if by_keys:
		_stuck_t = 0.0
		return
	var moved := global_position.distance_to(before)
	if moved >= move_spd * delta * 0.25:
		_stuck_t = 0.0
		_stuck_count = 0
		return
	_stuck_t += delta
	if _stuck_t < 0.35:
		return
	_stuck_t = 0.0
	_stuck_count += 1
	var world := GameManager.world_node
	if _stuck_count >= 3 and world != null and world.has_method("get_nearest_walkable_point"):
		# Kẹt lâu: đẩy nhân vật ra ô đi được gần nhất, bỏ mục tiêu hiện tại để Auto chọn con khác
		global_position = world.call("get_nearest_walkable_point", global_position)
		_stuck_count = 0
		if target_enemy != null:
			_unreachable_enemy = target_enemy
			_unreachable_t = 4.0
		target_enemy = null
		has_move_target = false
		clear_nav_path()
		return
	# Kẹt ngắn: bắt buộc tìm đường A* lại (bỏ qua đường thẳng)
	var goal := move_target
	if target_enemy != null and is_instance_valid(target_enemy):
		goal = target_enemy.global_position
	elif pending_interactable != null and is_instance_valid(pending_interactable):
		goal = pending_interactable.global_position
	if world != null and world.has_method("find_world_path_astar"):
		_nav_path = world.call("find_world_path_astar", global_position, goal)
		_nav_idx = 0
		move_target = goal
		has_move_target = true
		_repath_timer = 0.8 # giữ đường mới một lúc, không bị đường thẳng cũ ghi đè ngay

func _update_facing_flags() -> void:
	if absf(facing_dir.x) > 0.05:
		facing_right = facing_dir.x >= 0.0
	if absf(facing_dir.y) > 0.18:
		facing_up = facing_dir.y < -0.26

func _process_auto_combat(move_spd: float, atk_range: float) -> bool:
	if PlayerManager.hp < float(PlayerManager.stats["max_hp"]) * 0.45:
		InventoryManager.use_potion(true)
	if PlayerManager.mp < float(PlayerManager.stats["max_mp"]) * 0.25:
		InventoryManager.use_potion(false)

	# Auto: thấy linh thú vừa xuất hiện (Đảo Linh Thú) thì chạy tới thu phục
	if not PetManager.is_full():
		var cap := PetManager.find_nearest_capturable(global_position, 900.0)
		if cap != null:
			target_enemy = null
			pending_interactable = cap
			_compute_path_to(cap.global_position)
			return _follow_current_path(move_spd)

	if target_enemy == null or not is_instance_valid(target_enemy) or bool(target_enemy.get("is_dead")):
		target_enemy = _find_auto_target(1600.0)
	if target_enemy == null:
		velocity = Vector2.ZERO
		return false

	var d := global_position.distance_to(target_enemy.global_position)
	if d > atk_range * 0.82:
		if _repath_timer <= 0.0 or _nav_path.is_empty():
			_repath_timer = 0.28
			_compute_path_to(target_enemy.global_position)
		return _follow_current_path(move_spd)

	velocity = Vector2.ZERO
	clear_nav_path()
	facing_dir = (target_enemy.global_position - global_position).normalized()
	_try_basic_attack(target_enemy)
	for slot_i in [2, 1, 0]:
		if _can_cast_slot(slot_i):
			cast_skill_slot(slot_i, target_enemy.global_position)
			break
	return false

func _get_equipped_weapon_arrow_color() -> Color:
	var wp: Dictionary = EquipmentManager.equipped.get("weapon", {})
	if wp.is_empty():
		return Color(0.75, 1.0, 0.86)
	var wname := str(wp.get("name", ""))
	if wname.contains("Hỏa Linh"):
		return Color(1.0, 0.52, 0.22)
	var rar := int(wp.get("rarity", 0))
	if rar >= 5:
		return Color(0.45, 0.98, 0.98)
	elif rar == 4:
		return Color(1.0, 0.82, 0.32)
	elif rar == 3:
		return Color(0.82, 0.52, 1.0)
	return Color(0.75, 1.0, 0.86)

func _try_basic_attack(enemy: Node2D) -> void:
	if _attack_cd > 0.0 or enemy == null or not is_instance_valid(enemy):
		return
	var aspd := maxf(0.4, float(PlayerManager.stats.get("aspd", 1.45)))
	_attack_cd = 1.0 / aspd
	_attack_pose_dur = clampf(_attack_cd * 0.72, 0.20, 0.32)
	_attack_pose_t = _attack_pose_dur
	facing_dir = (enemy.global_position - global_position).normalized()
	_update_facing_flags()

	var muz := get_muzzle_global_pos()
	var aim_dir := ((enemy.global_position + Vector2(0.0, -28.0)) - muz).normalized()
	var crit_flag := guaranteed_crit_shots > 0
	if guaranteed_crit_shots > 0:
		guaranteed_crit_shots -= 1

	var arrow_col := _get_equipped_weapon_arrow_color()
	_spawn_arrow(muz, aim_dir, 840.0, 1.0, 0, crit_flag, arrow_col, 25.0, false)
	AudioManager.play_sfx("bow")

func _can_cast_slot(slot_idx: int) -> bool:
	var cls_data := DataManager.get_class_data(str(PlayerManager.profile.get("class_id", "archer")))
	var sk_ids: Array = cls_data.get("skills", [])
	if slot_idx < 0 or slot_idx >= sk_ids.size():
		return false
	var sid := str(sk_ids[slot_idx])
	var lv := int(PlayerManager.skill_levels.get(sid, 0))
	if lv <= 0 or float(skill_cooldowns.get(sid, 0.0)) > 0.0:
		return false
	var sk := DataManager.get_skill_data(sid)
	return PlayerManager.mp >= float(sk.get("mp_cost", 10.0))

func cast_skill_slot(slot_idx: int, target_world_pos: Vector2) -> bool:
	var cls_data := DataManager.get_class_data(str(PlayerManager.profile.get("class_id", "archer")))
	var sk_ids: Array = cls_data.get("skills", [])
	if slot_idx < 0 or slot_idx >= sk_ids.size():
		return false
	var sid := str(sk_ids[slot_idx])
	var sk := DataManager.get_skill_data(sid)
	var lv := int(PlayerManager.skill_levels.get(sid, 0))
	if lv <= 0:
		EventBus.toast_requested.emit("Chưa học [%s]! Mở Kỹ Năng (K) để nâng cấp." % sk.get("name", ""), Color(1.0, 0.78, 0.35))
		return false
	if float(skill_cooldowns.get(sid, 0.0)) > 0.0:
		return false
	var mp_cost := float(sk.get("mp_cost", 10.0))
	if PlayerManager.mp < mp_cost:
		EventBus.toast_requested.emit("Không đủ Nội Lực!", Color(0.45, 0.75, 1.0))
		return false

	PlayerManager.mp -= mp_cost
	EventBus.player_vitals_changed.emit(PlayerManager.hp, float(PlayerManager.stats["max_hp"]), PlayerManager.mp, float(PlayerManager.stats["max_mp"]))
	var cd := CombatManager.get_skill_cooldown(sid, lv)
	skill_cooldowns[sid] = cd
	EventBus.skill_casted.emit(slot_idx, cd)

	var dir := (target_world_pos - global_position)
	dir = dir.normalized() if dir.length_squared() > 1.0 else facing_dir
	facing_dir = dir
	_update_facing_flags()
	var mult := CombatManager.get_skill_damage_mult(sid, lv)
	var col := Color.from_string(str(sk.get("color", "#7dff9b")), Color(0.5, 1.0, 0.7))
	var muz := get_muzzle_global_pos()

	match str(sk.get("type", "")):
		"pierce":
			_attack_pose_dur = 0.32
			_attack_pose_t = 0.32
			_spawn_arrow(muz, (target_world_pos - muz).normalized(), 1020.0, mult, int(sk.get("pierce_count", 8)), guaranteed_crit_shots > 0, col, float(sk.get("knockback", 180.0)), true)
			trigger_camera_shake(3.0, 0.14)
			AudioManager.play_sfx("skill")
		"fan":
			_attack_pose_dur = 0.30
			_attack_pose_t = 0.30
			var cnt := int(sk.get("arrow_count", 7)) + int(lv / 3)
			var spread := float(sk.get("spread_rad", 0.92))
			var base_a := (target_world_pos - muz).angle()
			for i in range(cnt):
				var a := base_a - spread * 0.5 + spread * (float(i) / float(maxi(1, cnt - 1)))
				_spawn_arrow(muz, Vector2.from_angle(a), 880.0, mult, 1, false, col, 40.0, false)
			AudioManager.play_sfx("skill")
		"rain":
			_attack_pose_dur = 0.32
			_attack_pose_t = 0.32
			var max_r := float(sk.get("range", 430.0))
			var offset := target_world_pos - global_position
			if offset.length() > max_r:
				offset = offset.normalized() * max_r
			var rain := Node2D.new()
			rain.set_script(RainZoneScript)
			rain.global_position = global_position + offset
			GameManager.world_node.add_child(rain)
			rain.call("setup_arrow_rain", float(sk.get("aoe_radius", 185.0)), mult, int(sk.get("waves", 8)), float(sk.get("duration", 2.8)), col)
			trigger_camera_shake(3.8, 0.18)
			AudioManager.play_sfx("skill")
		"dash":
			var dist := float(sk.get("dash_distance", 240.0))
			_dash_t = 0.22
			_dash_ghost_t = 0.0
			_dash_vel = dir * (dist / _dash_t)
			_invuln_t = float(sk.get("invuln_time", 0.45))
			is_invulnerable = true
			guaranteed_crit_shots = int(sk.get("guaranteed_crits", 3))
			has_move_target = false
			clear_nav_path()
			AudioManager.play_sfx("skill")
	return true

func get_muzzle_global_pos() -> Vector2:
	var sx := _muzzle_x if facing_right else -_muzzle_x
	return global_position + Vector2(sx, _muzzle_y)

func _spawn_arrow(pos: Vector2, dir: Vector2, spd: float, mult: float, pierce: int, crit_flag: bool, col: Color, knock: float, big: bool) -> void:
	if GameManager.world_node == null:
		return
	var proj := Node2D.new()
	proj.set_script(ArrowProjScript)
	proj.global_position = pos
	GameManager.world_node.add_child(proj)
	proj.call("setup_player_arrow", dir, spd, mult, pierce, crit_flag, col, knock, big)

## Auto: trên bản đồ chia vùng theo cấp (Đảo Linh Thú) ưu tiên quái không quá Cấp người chơi + 3
## Auto chọn mục tiêu, không chạy đi tìm kẻ địch quá mạnh:
## - Boss vượt Cấp người chơi + 3 (mọi bản đồ)
## - Mọi quái vượt Cấp + 3 trên bản đồ chia vùng theo cấp (Đảo Linh Thú)
## Kẻ địch đó đang đuổi / đánh mình ở gần (< 450px) thì vẫn đánh trả.
func _find_auto_target(max_dist: float) -> Node2D:
	var mdata := DataManager.get_map_data(GameManager.current_map_id)
	var zoned := bool(mdata.get("zone_by_level", false))
	var best: Node2D = null
	var bd := max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var en := e as Node2D
		if max_dist > 1000.0 and _unreachable_t > 0.0 and en == _unreachable_enemy:
			continue
		var d := global_position.distance_to(en.global_position)
		var over := int(e.get("enemy_level")) > PlayerManager.level + 3
		if over and (zoned or bool(e.get("is_boss"))):
			var engaging := int(e.get("state")) in [3, 4] and d < 450.0
			if not engaging:
				continue
		if d < bd:
			bd = d
			best = en
	if best == null and zoned:
		return _find_nearest_enemy(420.0)
	return best

func _find_nearest_enemy(max_dist: float) -> Node2D:
	var best: Node2D = null
	var bd := max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var en := e as Node2D
		# Auto tìm quái xa: tạm bỏ qua con vừa không tới được (đứng sau vật cản/suối)
		if max_dist > 1000.0 and _unreachable_t > 0.0 and en == _unreachable_enemy:
			continue
		var d := global_position.distance_to(en.global_position)
		if d < bd:
			bd = d
			best = en
	return best

func _get_smart_aim_position() -> Vector2:
	if target_enemy != null and is_instance_valid(target_enemy) and not bool(target_enemy.get("is_dead")):
		return target_enemy.global_position
	return get_global_mouse_position()

func _try_interact_nearest() -> void:
	var best: Node2D = null
	var bd := 115.0
	for it in get_tree().get_nodes_in_group("interactables"):
		if it == null or not is_instance_valid(it):
			continue
		var inode := it as Node2D
		var d := global_position.distance_to(inode.global_position)
		if d <= bd:
			bd = d
			best = inode
	if best != null and best.has_method("interact"):
		best.call("interact")

func _update_timers(delta: float) -> void:
	if _attack_cd > 0.0: _attack_cd -= delta
	if _attack_pose_t > 0.0: _attack_pose_t -= delta
	if _hit_flash_t > 0.0: _hit_flash_t -= delta
	if _click_marker_t > 0.0: _click_marker_t -= delta
	if _repath_timer > 0.0: _repath_timer -= delta
	if _unreachable_t > 0.0: _unreachable_t -= delta
	if _invuln_t > 0.0:
		_invuln_t -= delta
		if _invuln_t <= 0.0:
			is_invulnerable = false
	if _shake_t > 0.0 and _cam != null:
		_shake_t = maxf(0.0, _shake_t - delta)
		if _shake_t <= 0.0:
			_cam.offset = Vector2.ZERO
			_shake_intensity = 0.0
		else:
			var damp := _shake_t / maxf(0.05, _shake_dur)
			var mag := _shake_intensity * damp
			_cam.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	for sid in skill_cooldowns.keys():
		if float(skill_cooldowns[sid]) > 0.0:
			skill_cooldowns[sid] = maxf(0.0, float(skill_cooldowns[sid]) - delta)

func _update_sprite_frame(is_moving: bool) -> void:
	if _sprite == null:
		return
	_sprite.flip_h = not facing_right
	_sprite.modulate = Color(1.9, 0.75, 0.75) if _hit_flash_t > 0.0 else (Color(0.55, 1.0, 0.92, 0.78) if _dash_t > 0.0 else Color.WHITE)

	if _attack_pose_t > 0.0 and _tex_shoot != null:
		# Hoạt ảnh 4 khung hình: Nắp tên -> Kéo căng cung tụ linh khí -> Buông tiễn -> Thu thế
		_sprite.texture = _tex_shoot
		_sprite.hframes = _shoot_frames
		var prog := clampf(1.0 - (_attack_pose_t / maxf(0.05, _attack_pose_dur)), 0.0, 0.999)
		_sprite.frame = clampi(int(prog * float(_shoot_frames)), 0, _shoot_frames - 1)
		var sc := _draw_h / maxf(1.0, float(_tex_shoot.get_height()))
		_sprite.scale = Vector2(sc, sc)
		_sprite.position = Vector2(0.0, -_draw_h * 0.48)
	elif _attack_pose_t > 0.0 and _tex_attack != null:
		_sprite.texture = _tex_attack
		_sprite.hframes = 1
		_sprite.frame = 0
		var sc0 := _draw_h / maxf(1.0, float(_tex_attack.get_height()))
		_sprite.scale = Vector2(sc0, sc0)
		_sprite.position = Vector2(0.0, -_draw_h * 0.48)
	elif is_moving:
		var use_run_tex := _tex_back_run if (facing_up and _tex_back_run != null) else _tex_run
		if use_run_tex != null:
			_sprite.texture = use_run_tex
			_sprite.hframes = _run_frames
			_sprite.frame = int(_anim_time * 12.5) % _run_frames
			var sc2 := _draw_h / maxf(1.0, float(use_run_tex.get_height()))
			_sprite.scale = Vector2(sc2, sc2)
			_sprite.position = Vector2(0.0, -_draw_h * 0.48)
	else:
		var use_idle_tex := _tex_back_idle if (facing_up and _tex_back_idle != null) else _tex_idle
		if use_idle_tex != null:
			_sprite.texture = use_idle_tex
			_sprite.hframes = 1
			_sprite.frame = 0
			var sc3 := _draw_h / maxf(1.0, float(use_idle_tex.get_height()))
			var breath := 1.0 + sin(_anim_time * 2.8) * 0.015
			_sprite.scale = Vector2(sc3, sc3 * breath)
			_sprite.position = Vector2(0.0, -_draw_h * 0.48)

func on_hit_flash() -> void:
	_hit_flash_t = 0.14

func on_player_death() -> void:
	has_move_target = false
	clear_nav_path()
	target_enemy = null
	_respawn_t = 3.0
	var lost := int(floor(float(PlayerManager.gold) * 0.05))
	PlayerManager.add_currency(-lost, 0)
	EventBus.banner_requested.emit("TRỌNG THƯƠNG!", "Hồi phục tại doanh trại sau 3 giây (-%d Vàng)" % lost, Color(1.0, 0.35, 0.38))

func _respawn_player() -> void:
	PlayerManager.heal_full()
	if GameManager.world_node != null and GameManager.world_node.has_method("get_spawn_point"):
		global_position = GameManager.world_node.call("get_spawn_point")
	_invuln_t = 2.0
	is_invulnerable = true

func _clamp_to_world() -> void:
	var mdata := DataManager.get_map_data(GameManager.current_map_id)
	var ws := float(mdata.get("world_size", 3400))
	global_position.x = clampf(global_position.x, 65.0, ws - 65.0)
	global_position.y = clampf(global_position.y, 85.0, ws - 65.0)

func _draw() -> void:
	# 1. Bóng chân nhân vật & Hào quang Cảnh giới
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.35))
	if PlayerManager.realm_index >= 1 or guaranteed_crit_shots > 0:
		var acol := Color(0.35, 0.98, 0.85, 0.58) if guaranteed_crit_shots > 0 else Color(1.0, 0.84, 0.35, 0.42)
		draw_arc(Vector2.ZERO, 26.0 + sin(_anim_time * 4.0) * 2.0, 0.0, TAU, 32, acol, 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Hào quang Vũ Khí & Tinh Cầu Linh Khí xoay quanh theo trang bị đang mặc & cấp Cường hóa!
	var wp: Dictionary = EquipmentManager.equipped.get("weapon", {})
	if not wp.is_empty():
		var w_rar := int(wp.get("rarity", 0))
		var w_enh := int(wp.get("enh", 0))
		var w_col := _get_equipped_weapon_arrow_color()
		if w_rar >= 3 or w_enh >= 3 or str(wp.get("name", "")).contains("Hỏa Linh"):
			var hand_pos := Vector2(16.0 if facing_right else -16.0, -44.0)
			draw_circle(hand_pos, 9.0 + sin(_anim_time * 5.5) * 2.0, Color(w_col.r, w_col.g, w_col.b, 0.24))
			var orb_cnt := clampi(1 + int(w_enh / 4) + (1 if w_rar >= 4 else 0), 1, 4)
			for oi in range(orb_cnt):
				var ang := _anim_time * 2.6 + TAU * float(oi) / float(orb_cnt)
				var opos := Vector2(cos(ang) * 24.0, -34.0 + sin(ang) * 9.0)
				draw_circle(opos, 4.2, Color(w_col.r, w_col.g, w_col.b, 0.38))
				draw_circle(opos, 2.0, Color.WHITE)

	# 3. Đường dẫn AStarGrid2D tinh tế khi di chuyển qua nhiều chướng ngại vật
	if has_move_target and _nav_idx < _nav_path.size() and _nav_path.size() >= 2:
		var prev_local := Vector2.ZERO
		for pi in range(_nav_idx, _nav_path.size()):
			var cur_local := _nav_path[pi] - global_position
			draw_line(prev_local, cur_local, Color(0.45, 1.0, 0.80, 0.26), 2.0)
			prev_local = cur_local

	# 4. Vòng chỉ điểm Click-to-Move trên mặt đất
	if _click_marker_t > 0.0:
		var local_mk := _click_marker_pos - global_position
		var r := 18.0 * (1.0 - _click_marker_t / 0.60) + 6.0
		draw_set_transform(local_mk, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(0.45, 1.0, 0.78, _click_marker_t * 1.5), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Vòng khoá mục tiêu dưới chân Quái đang chọn
	if target_enemy != null and is_instance_valid(target_enemy) and not bool(target_enemy.get("is_dead")):
		var local_en := target_enemy.global_position - global_position
		draw_set_transform(local_en, 0.0, Vector2(1.0, 0.48))
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 28, Color(1.0, 0.32, 0.32, 0.85), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
