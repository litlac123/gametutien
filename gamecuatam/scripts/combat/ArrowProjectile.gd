extends Node2D
## Đạn đạo Mũi Tên Linh Khí (với Đuôi Sáng Line2D + Tia Lửa Trúng Đòn) & Đạn Quái Vật (ArrowProjectile).

var from_player: bool = true
var velocity: Vector2 = Vector2.ZERO
var damage_mult: float = 1.0
var raw_enemy_atk: float = 10.0
var enemy_lv: int = 1
var pierce_left: int = 0
var force_crit: bool = false
var knock_force: float = 0.0
var tint_color: Color = Color(0.85, 1.0, 0.85)
var hit_radius: float = 18.0
var life_left: float = 1.15
var _hit_set: Dictionary = {}
var _sprite: Sprite2D
var _trail: Line2D
var _trail_pts: Array[Vector2] = []

func setup_player_arrow(dir: Vector2, speed: float, mult: float, pierce: int, crit_flag: bool, col: Color, knock: float = 0.0, big: bool = false) -> void:
	from_player = true
	var n := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	velocity = n * speed
	rotation = n.angle()
	damage_mult = mult
	pierce_left = pierce
	force_crit = crit_flag
	knock_force = knock
	tint_color = col
	hit_radius = 28.0 if big else 18.0
	life_left = 1.1
	z_index = 20

	# Vệt đuôi linh khí (top_level để tọa độ thế giới mượt mà)
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_index = 19
	_trail.width = 9.0 if big else 5.0
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.set_color(1, Color(col.r, col.g, col.b, 0.78))
	_trail.gradient = grad
	add_child(_trail)

	_sprite = Sprite2D.new()
	_sprite.texture = DataManager.get_texture("res://assets/effects/arrow.png")
	_sprite.modulate = col
	if big:
		_sprite.scale = Vector2(1.65, 1.85)
	add_child(_sprite)

func setup_enemy_orb(dir: Vector2, speed: float, atk_val: float, lv: int, col: Color) -> void:
	from_player = false
	var n := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	velocity = n * speed
	raw_enemy_atk = atk_val
	enemy_lv = lv
	tint_color = col
	hit_radius = 15.0
	life_left = 2.4
	z_index = 20
	queue_redraw()

func _draw() -> void:
	if not from_player:
		draw_circle(Vector2.ZERO, 10.0, Color(tint_color.r, tint_color.g, tint_color.b, 0.32))
		draw_circle(Vector2.ZERO, 5.5, tint_color)
		draw_circle(Vector2.ZERO, 2.5, Color.WHITE)

func _process(delta: float) -> void:
	life_left -= delta
	if life_left <= 0.0:
		queue_free()
		return
	global_position += velocity * delta

	if _trail != null:
		_trail_pts.append(global_position)
		if _trail_pts.size() > 8:
			_trail_pts.remove_at(0)
		_trail.points = PackedVector2Array(_trail_pts)

	if from_player:
		var enemies := get_tree().get_nodes_in_group("enemies")
		for e in enemies:
			if e == null or not is_instance_valid(e):
				continue
			var eid := e.get_instance_id()
			if _hit_set.has(eid) or bool(e.get("is_dead")):
				continue
			var enemy_node := e as Node2D
			var target_center := enemy_node.global_position + Vector2(0.0, -26.0)
			var er: float = float(enemy_node.get("body_radius")) if enemy_node.get("body_radius") != null else 24.0
			if global_position.distance_to(target_center) <= er + hit_radius:
				_hit_set[eid] = true
				var dealt := CombatManager.deal_player_damage_to_enemy(enemy_node, damage_mult, force_crit, velocity.normalized(), knock_force)
				if dealt > 0.0:
					CombatVFX.spawn_hit_sparks(global_position, tint_color, force_crit)
				if pierce_left <= 0:
					queue_free()
					return
				pierce_left -= 1
	else:
		var p := GameManager.player_node
		if p != null and is_instance_valid(p) and PlayerManager.hp > 0.0:
			if global_position.distance_to(p.global_position + Vector2(0.0, -34.0)) <= 24.0:
				CombatManager.deal_enemy_damage_to_player(raw_enemy_atk, enemy_lv)
				CombatVFX.spawn_hit_sparks(global_position, tint_color, false)
				queue_free()
