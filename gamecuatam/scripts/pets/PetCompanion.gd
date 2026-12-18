extends Node2D
## Linh thú đang xuất chiến: đi theo người chơi, linh thú trưởng thành tự đánh quái gần đó.
## Linh thú con chỉ đi theo (lớn nhanh hơn khi được dắt theo).

const FOLLOW_SPEED := 270.0
const ENGAGE_RADIUS := 340.0   # quanh người chơi

var pet_uid: String = ""
var _sprite: Sprite2D
var _label: Label
var _draw_h: float = 50.0
var _tint: Color = Color.WHITE
var _anim_t: float = 0.0
var _atk_cd: float = 0.6
var _target: Node2D = null
var _beam_t: float = 0.0
var _beam_to: Vector2 = Vector2.ZERO
var _beam_col: Color = Color.WHITE
var _facing_left: bool = false
var _moving: bool = false
var _nav_t: float = 0.0
var _nav_step: Vector2 = Vector2.ZERO

## Tổng sát thương đã gây ra (để kiểm thử)
var total_damage: float = 0.0

func setup(uid: String) -> void:
	pet_uid = uid
	add_to_group("pet_companions")
	var p := PetManager.get_pet(uid)
	var sp := PetManager.get_species(str(p.get("species", "")))
	var is_baby := str(p.get("stage", "")) == "baby"
	_draw_h = float(sp.get("draw_height", 60.0)) * (0.5 if is_baby else 0.78)
	_tint = Color.from_string(str(sp.get("tint", "#ffffff")), Color.WHITE)
	_beam_col = Color.from_string(str(sp.get("ranged_color", sp.get("tint", "#ffffff"))), Color.WHITE)
	_sprite = Sprite2D.new()
	var tex := DataManager.get_texture(str(sp.get("sprite", "")))
	if tex != null:
		_sprite.texture = tex
	_sprite.modulate = _tint
	add_child(_sprite)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(180.0, 18.0)
	_label.position = Vector2(-90.0, -_draw_h - 26.0)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color.from_string(str(PetManager.get_rarity(int(sp.get("rarity", 0))).get("color", "#ffffff")), Color.WHITE))
	_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	refresh_label()

func refresh_label() -> void:
	var p := PetManager.get_pet(pet_uid)
	if _label != null and not p.is_empty():
		_label.text = "🐾 Cấp %d %s" % [int(p.get("level", 1)), PetManager.pet_display_name(p)]

func _process(delta: float) -> void:
	_anim_t += delta
	if _atk_cd > 0.0: _atk_cd -= delta
	if _beam_t > 0.0: _beam_t -= delta
	var p := PetManager.get_pet(pet_uid)
	var player := GameManager.player_node
	if p.is_empty() or player == null or not is_instance_valid(player):
		queue_free()
		return
	var is_adult := str(p.get("stage", "")) == "adult"
	var sp := PetManager.get_species(str(p.get("species", "")))
	var rng := float(sp.get("pet_range", 70.0))

	# Lạc xa quá thì dịch chuyển về cạnh chủ nhân
	if global_position.distance_to(player.global_position) > 760.0:
		global_position = player.global_position + Vector2(-60.0, 30.0)
		_target = null

	if is_adult and PlayerManager.hp > 0.0 and not _player_in_safe_zone(player):
		_pick_target(player)
	else:
		_target = null

	var goal: Vector2
	if _target != null:
		goal = _target.global_position
		var d := global_position.distance_to(goal)
		if d <= rng:
			_moving = false
			_facing_left = goal.x < global_position.x
			if _atk_cd <= 0.0:
				_attack(p, sp)
			_update_visual()
			queue_redraw()
			return
	else:
		var side := -1.0 if bool(player.get("facing_right")) else 1.0
		goal = player.global_position + Vector2(64.0 * side, 26.0)
	var diff := goal - global_position
	_moving = diff.length() > (rng * 0.85 if _target != null else 22.0)
	if _moving:
		var spd := FOLLOW_SPEED * (1.35 if diff.length() > 300.0 else 1.0)
		# Đi theo đường A* của bản đồ để không xuyên nhà, rào, suối
		var world := GameManager.world_node
		_nav_t -= delta
		if world != null and world.has_method("get_next_path_step"):
			if _nav_t <= 0.0 or _nav_step.distance_to(global_position) <= 14.0:
				_nav_t = 0.3
				_nav_step = world.call("get_next_path_step", global_position, goal)
			var sd := _nav_step - global_position
			if sd.length_squared() > 4.0:
				diff = sd
		global_position += diff.normalized() * minf(spd * delta, diff.length())
		if absf(diff.x) > 2.0:
			_facing_left = diff.x < 0.0
	_update_visual()
	queue_redraw()

func _player_in_safe_zone(player: Node2D) -> bool:
	var world := GameManager.world_node
	if world == null:
		return false
	var sr := float(world.get("safe_radius"))
	return sr > 0.0 and player.global_position.distance_to(world.get("safe_center")) < sr + 40.0

func _pick_target(player: Node2D) -> void:
	if _target != null and (not is_instance_valid(_target) or bool(_target.get("is_dead")) or _target.global_position.distance_to(player.global_position) > ENGAGE_RADIUS * 1.6):
		_target = null
	var pt: Variant = player.get("target_enemy")
	if pt != null and is_instance_valid(pt) and not bool((pt as Node2D).get("is_dead")) and (pt as Node2D).global_position.distance_to(player.global_position) <= ENGAGE_RADIUS * 1.6:
		_target = pt
		return
	if _target != null:
		return
	var best: Node2D = null
	var best_d := ENGAGE_RADIUS
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var d := (e as Node2D).global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	_target = best

func _attack(p: Dictionary, sp: Dictionary) -> void:
	_atk_cd = float(sp.get("pet_cd", 1.2))
	if _target == null or not is_instance_valid(_target) or not _target.has_method("take_damage"):
		return
	var atk := PetManager.get_pet_atk(p)
	var edef: float = float(_target.get("enemy_def")) if _target.get("enemy_def") != null else 4.0
	var mitig := edef / (edef + 90.0 + float(int(p.get("level", 1))) * 8.0)
	var crit := randf() < 0.10
	var dmg := maxf(1.0, round(atk * randf_range(0.9, 1.1) * (1.6 if crit else 1.0) * (1.0 - mitig)))
	var hit_pos := _target.global_position + Vector2(0.0, -30.0)
	_target.call("take_damage", dmg, Vector2.ZERO)
	total_damage += dmg
	_beam_t = 0.16
	_beam_to = hit_pos
	CombatVFX.spawn_hit_sparks(hit_pos, _beam_col, crit)
	CombatManager.spawn_floating_text(hit_pos + Vector2(randf_range(-12.0, 12.0), -22.0), ("🐾%d!" if crit else "🐾%d") % int(dmg), _beam_col.lerp(Color.WHITE, 0.35), crit)

func _update_visual() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	var base_sc := _draw_h / maxf(1.0, float(_sprite.texture.get_height()))
	var hop := absf(sin(_anim_t * 10.0)) * 5.0 if _moving else 0.0
	var breath := sin(_anim_t * 3.0) * 0.03
	_sprite.flip_h = _facing_left
	_sprite.scale = Vector2(base_sc * (1.0 - breath * 0.5), base_sc * (1.0 + breath))
	_sprite.position = Vector2(0.0, -_draw_h * 0.46 - hop)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, _draw_h * 0.32, Color(0, 0, 0, 0.30))
	draw_arc(Vector2.ZERO, _draw_h * 0.40 + sin(_anim_t * 4.0) * 1.5, 0.0, TAU, 28, Color(_tint.r, _tint.g, _tint.b, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _beam_t > 0.0:
		var from := Vector2(0.0, -_draw_h * 0.5)
		draw_line(from, to_local(_beam_to), Color(_beam_col.r, _beam_col.g, _beam_col.b, 0.85), 3.0)
