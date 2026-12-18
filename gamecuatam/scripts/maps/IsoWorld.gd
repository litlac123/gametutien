extends Node2D
## Bộ dựng Thế Giới Isometric 2.5D (IsoWorld):
## - Địa hình Shader SplatMap liền mạch (IsoTerrainShader)
## - Vật cản cứng StaticBody2D (Nhà, Trụ Cổng, Hàng Rào, Đá, Cây Cổ Thụ, Dòng Suối) & Cầu Gỗ/Cầu Đá qua suối
## - Tìm đường thông minh AStarGrid2D tự động lách chướng ngại vật cho Click-to-Move & AI Quái
## - Hệ thống Kỳ Ngộ Tu Tiên (Linh Mạch Xuất Thế, Vân Du Tiên Thương, Thiên Giáng Bảo Rương).

const PlayerScene := preload("res://scenes/player/PlayerArcher.tscn")
const EnemyScene := preload("res://scenes/monsters/EnemyUnit.tscn")
const PropScript := preload("res://scripts/maps/InteractableProp.gd")
const TerrainShader := preload("res://scripts/maps/IsoTerrainShader.gdshader")

const NAV_CELL := 32

var terrain_sprite: Sprite2D
var _terrain_mat: ShaderMaterial
var _blank_quad_tex: ImageTexture
var _obstacles_root: Node2D
var entities_root: Node2D # Bật y_sort_enabled = true
var player: CharacterBody2D

var map_id: String = "tan_thu_thon"
var map_data: Dictionary = {}
var world_size: int = 3400
var safe_center: Vector2 = Vector2(1700.0, 1700.0)
var safe_radius: float = 650.0

var _astar: AStarGrid2D
var _grid_dim: int = 108

var _spawn_timer: float = 0.0
var _boss_node: Node2D = null
var _boss_respawn_t: float = 0.0
var _ky_ngo_node: Node2D = null
var _ky_ngo_timer: float = 12.0

func _ready() -> void:
	GameManager.world_node = self
	var blank_img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	blank_img.fill(Color.WHITE)
	_blank_quad_tex = ImageTexture.create_from_image(blank_img)

	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TerrainShader

	terrain_sprite = Sprite2D.new()
	terrain_sprite.name = "SeamlessIsoTerrain"
	terrain_sprite.centered = false
	terrain_sprite.z_index = -10
	terrain_sprite.texture = _blank_quad_tex
	terrain_sprite.material = _terrain_mat
	add_child(terrain_sprite)

	_obstacles_root = Node2D.new()
	_obstacles_root.name = "StaticObstacles"
	add_child(_obstacles_root)

	entities_root = Node2D.new()
	entities_root.name = "YSortEntities"
	entities_root.y_sort_enabled = true
	add_child(entities_root)

	player = PlayerScene.instantiate() as CharacterBody2D
	player.name = "PlayerArcher"
	entities_root.add_child(player)

	load_map(GameManager.current_map_id)

func get_spawn_point() -> Vector2:
	var c := float(world_size) * 0.5
	if str(map_data.get("theme", "village")) == "village":
		return Vector2(c, c + 125.0)
	return Vector2(c, c + 180.0)

func load_map(new_map_id: String) -> void:
	map_id = new_map_id
	map_data = DataManager.get_map_data(map_id)
	world_size = int(map_data.get("world_size", 3400))
	safe_center = Vector2(float(world_size) * 0.5, float(world_size) * 0.5)
	safe_radius = float(map_data.get("safe_radius", 0.0))

	for ch in entities_root.get_children():
		if ch != player:
			ch.queue_free()
	for ch in _obstacles_root.get_children():
		ch.queue_free()
	for ch in get_children():
		if ch != terrain_sprite and ch != _obstacles_root and ch != entities_root:
			ch.queue_free()

	_boss_node = null
	_boss_respawn_t = 0.0
	_ky_ngo_node = null
	_ky_ngo_timer = 10.0
	EventBus.boss_cleared.emit()

	_init_astar_grid()

	var theme := str(map_data.get("theme", "village"))
	_setup_seamless_terrain(theme)
	if theme == "village":
		_populate_village_architecture_and_npcs()
	elif theme == "forest":
		_populate_bamboo_forest()
	elif theme == "island":
		_populate_spirit_island()
	else:
		_populate_crystal_cave()

	# Bảo đảm vùng xuất phát của người chơi luôn thông thoáng
	_clear_astar_circle(get_spawn_point(), 56.0)

	player.global_position = get_spawn_point()
	player.has_move_target = false
	player.target_enemy = null
	player.pending_interactable = null
	if player.has_method("clear_nav_path"):
		player.call("clear_nav_path")
	player.call("set_world_bounds_on_camera", world_size)

	for _i in range(14):
		_spawn_one_monster()
	_spawn_area_boss()

	EventBus.map_changed.emit(map_id, map_data)
	EventBus.banner_requested.emit(str(map_data.get("name", "")), "Cấp đề xuất: " + str(map_data.get("level_range", "1–10")), Color(0.55, 1.0, 0.85))

# ==============================================================================
# HỆ THỐNG VẬT CẢN STATICBODY2D & TÌM ĐƯỜNG THÔNG MINH ASTARGRID2D
# ==============================================================================
func _init_astar_grid() -> void:
	_grid_dim = int(ceil(float(world_size) / float(NAV_CELL))) + 1
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, _grid_dim, _grid_dim)
	_astar.cell_size = Vector2(float(NAV_CELL), float(NAV_CELL))
	_astar.offset = Vector2(float(NAV_CELL) * 0.5, float(NAV_CELL) * 0.5)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	# Viền bản đồ: nhân vật bị giữ trong [65, size-65] x [85, size-65] (PlayerController._clamp_to_world).
	# Ô nằm ngoài vùng đó phải là vật cản, nếu không A* chỉ đường ra mép rồi nhân vật đứng đẩy mãi.
	var ws := float(world_size)
	for gy in range(_grid_dim):
		for gx in range(_grid_dim):
			var wc := _cell_to_world(Vector2i(gx, gy))
			if wc.x < 65.0 or wc.x > ws - 65.0 or wc.y < 85.0 or wc.y > ws - 65.0:
				_astar.set_point_solid(Vector2i(gx, gy), true)

func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(pos.x / float(NAV_CELL)), 0, _grid_dim - 1),
		clampi(int(pos.y / float(NAV_CELL)), 0, _grid_dim - 1)
	)

func _cell_to_world(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * float(NAV_CELL), (float(c.y) + 0.5) * float(NAV_CELL))

func _add_obstacle_circle(center: Vector2, radius: float, nav_padding: float = 12.0) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = center
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius
	cs.shape = sh
	sb.add_child(cs)
	_obstacles_root.add_child(sb)
	_mark_astar_circle(center, radius + nav_padding, true)

func _add_obstacle_box(center: Vector2, size_vec: Vector2, nav_padding: float = 12.0) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = center
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size_vec
	cs.shape = sh
	sb.add_child(cs)
	_obstacles_root.add_child(sb)

	var half := size_vec * 0.5 + Vector2(nav_padding, nav_padding)
	var c_min := _world_to_cell(center - half)
	var c_max := _world_to_cell(center + half)
	for gy in range(c_min.y, c_max.y + 1):
		for gx in range(c_min.x, c_max.x + 1):
			_astar.set_point_solid(Vector2i(gx, gy), true)

func _mark_astar_circle(center: Vector2, r: float, solid: bool) -> void:
	var c_min := _world_to_cell(center - Vector2(r, r))
	var c_max := _world_to_cell(center + Vector2(r, r))
	var r2 := r * r
	for gy in range(c_min.y, c_max.y + 1):
		for gx in range(c_min.x, c_max.x + 1):
			var cell := Vector2i(gx, gy)
			if _cell_to_world(cell).distance_squared_to(center) <= r2:
				_astar.set_point_solid(cell, solid)

func _clear_astar_circle(center: Vector2, r: float) -> void:
	_mark_astar_circle(center, r, false)

func is_world_pos_walkable(pos: Vector2) -> bool:
	if pos.x < 60.0 or pos.x > float(world_size) - 60.0 or pos.y < 75.0 or pos.y > float(world_size) - 60.0:
		return false
	var c := _world_to_cell(pos)
	return not _astar.is_point_solid(c)

func _nearest_walkable_cell(target_c: Vector2i) -> Vector2i:
	if not _astar.is_point_solid(target_c):
		return target_c
	for rad in range(1, 14):
		var best := target_c
		var best_d2 := 999999
		var found := false
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if absi(dx) != rad and absi(dy) != rad:
					continue
				var c := Vector2i(clampi(target_c.x + dx, 0, _grid_dim - 1), clampi(target_c.y + dy, 0, _grid_dim - 1))
				if not _astar.is_point_solid(c):
					var d2 := dx * dx + dy * dy
					if d2 < best_d2:
						best_d2 = d2
						best = c
						found = true
		if found:
			return best
	return target_c

const BODY_CLEARANCE := 14.0 # ~ bán kính thân nhân vật (13) để đường thẳng không cạ mép vật cản

func _has_grid_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var dist := a.distance_to(b)
	if dist <= 16.0:
		return true
	# Kiểm tra cả 2 mép thân nhân vật, không chỉ đường tâm: tránh đi thẳng rồi kẹt vào gốc cây / cột
	var side := (b - a).orthogonal().normalized() * BODY_CLEARANCE
	var steps := maxi(2, int(ceil(dist / 12.0)))
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		if _astar.is_point_solid(_world_to_cell(p)):
			return false
		if _astar.is_point_solid(_world_to_cell(p + side)) or _astar.is_point_solid(_world_to_cell(p - side)):
			return false
	return true

## Điểm đi được gần nhất (tâm ô trống) — dùng để gỡ kẹt nhân vật
func get_nearest_walkable_point(pos: Vector2) -> Vector2:
	var c := _world_to_cell(pos)
	if not _astar.is_point_solid(c):
		# Ô hiện tại trống nhưng thân vẫn cạ vật cản: đẩy về tâm ô cho thoát mép
		return _cell_to_world(c)
	return _cell_to_world(_nearest_walkable_cell(c))

## Luôn chạy A* (không đi đường thẳng tắt) — dùng khi nhân vật bị kẹt
func find_world_path_astar(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	return find_world_path(from_pos, to_pos, true)

func find_world_path(from_pos: Vector2, to_pos: Vector2, force_astar: bool = false) -> PackedVector2Array:
	var clamped_to := Vector2(
		clampf(to_pos.x, 68.0, float(world_size) - 68.0),
		clampf(to_pos.y, 88.0, float(world_size) - 68.0)
	)
	if not force_astar and is_world_pos_walkable(clamped_to) and _has_grid_line_of_sight(from_pos, clamped_to):
		return PackedVector2Array([clamped_to])

	var c_start := _nearest_walkable_cell(_world_to_cell(from_pos))
	var c_end := _nearest_walkable_cell(_world_to_cell(clamped_to))
	var raw_pts: PackedVector2Array = _astar.get_point_path(c_start, c_end)
	if raw_pts.is_empty():
		return PackedVector2Array([_cell_to_world(c_end)])

	if not _astar.is_point_solid(_world_to_cell(clamped_to)):
		raw_pts[raw_pts.size() - 1] = clamped_to

	# Rút gọn đường gấp khúc bằng kiểm tra tầm nhìn thẳng (String-Pulling) giúp di chuyển mượt tự nhiên
	var smooth: PackedVector2Array = PackedVector2Array()
	var anchor := from_pos
	var idx := 0
	while idx < raw_pts.size():
		var furthest := idx
		var probe := mini(raw_pts.size() - 1, idx + 12)
		while probe > idx:
			if _has_grid_line_of_sight(anchor, raw_pts[probe]):
				furthest = probe
				break
			probe -= 1
		smooth.append(raw_pts[furthest])
		anchor = raw_pts[furthest]
		idx = furthest + 1
	return smooth

func get_next_path_step(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	var path := find_world_path(from_pos, to_pos)
	if path.is_empty():
		return to_pos
	if path.size() >= 2 and from_pos.distance_to(path[0]) < 18.0:
		return path[1]
	return path[0]

# ==============================================================================
# VÒNG LẶP SPAWN QUÁI, BOSS & KỲ NGỘ TU TIÊN
# ==============================================================================
func _process(delta: float) -> void:
	if not GameManager.is_in_game:
		return
	if safe_radius > 0.0 and player.global_position.distance_to(safe_center) < safe_radius and PlayerManager.hp > 0.0:
		PlayerManager.hp = minf(float(PlayerManager.stats["max_hp"]), PlayerManager.hp + float(PlayerManager.stats["max_hp"]) * 0.12 * delta)
		PlayerManager.mp = minf(float(PlayerManager.stats["max_mp"]), PlayerManager.mp + float(PlayerManager.stats["max_mp"]) * 0.15 * delta)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 2.0
		var max_m := int(map_data.get("max_monsters", 26))
		var cur_m := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != null and is_instance_valid(e) and not bool(e.get("is_boss")):
				cur_m += 1
		if cur_m < max_m:
			for _k in range(mini(3, max_m - cur_m)):
				_spawn_one_monster()
		elif bool(map_data.get("zone_by_level", false)):
			_recycle_far_monster()

	if _boss_node == null or not is_instance_valid(_boss_node):
		var bid := str(map_data.get("boss_id", ""))
		if not bid.is_empty():
			if _boss_respawn_t <= 0.0:
				var bdef := DataManager.get_boss_data(bid)
				_boss_respawn_t = float(bdef.get("respawn_sec", 75.0))
			else:
				_boss_respawn_t -= delta
				if _boss_respawn_t <= 0.0:
					_spawn_area_boss()

	# Hệ thống Kỳ Ngộ Tu Tiên xuất hiện định kỳ trên bản đồ
	if _ky_ngo_node == null or not is_instance_valid(_ky_ngo_node):
		_ky_ngo_timer -= delta
		if _ky_ngo_timer <= 0.0:
			_ky_ngo_timer = 65.0
			spawn_fortuitous_encounter()

func spawn_fortuitous_encounter(force_near_pos: Vector2 = Vector2.ZERO) -> Node2D:
	if _ky_ngo_node != null and is_instance_valid(_ky_ngo_node):
		_ky_ngo_node.queue_free()

	var spot := force_near_pos
	if spot == Vector2.ZERO:
		for _i in range(30):
			var cand := Vector2(randf_range(260.0, float(world_size) - 260.0), randf_range(260.0, float(world_size) - 260.0))
			if safe_radius > 0.0 and cand.distance_to(safe_center) < safe_radius + 140.0:
				continue
			if is_world_pos_walkable(cand):
				spot = cand
				break
	if spot == Vector2.ZERO:
		spot = get_spawn_point() + Vector2(160.0, 40.0)

	var roll := randi() % 3
	if roll == 0:
		_ky_ngo_node = _add_prop(spot, "res://assets/maps/cave/crystal.png", 112.0, {
			"is_ky_ngo": true,
			"title": "✦ KỲ NGỘ: Linh Mạch Thượng Cổ",
			"color": "#4ff8e8",
			"action": "ky_ngo_spirit_vein"
		})
		EventBus.toast_requested.emit("✦ Kỳ Ngộ xuất hiện: Linh Mạch Thượng Cổ vừa trỗi dậy (xem ngôi sao vàng trên Bản Đồ Nhỏ)!", Color(0.42, 1.0, 0.90))
	elif roll == 1:
		_ky_ngo_node = _add_prop(spot, "res://assets/maps/cave/chest.png", 96.0, {
			"is_ky_ngo": true,
			"title": "✦ KỲ NGỘ: Thiên Giáng Bảo Rương",
			"color": "#ffd85a",
			"action": "ky_ngo_chest"
		})
		EventBus.toast_requested.emit("✦ Kỳ Ngộ xuất hiện: Thiên Giáng Bảo Rương vừa giáng thế!", Color(1.0, 0.86, 0.38))
	else:
		_ky_ngo_node = _add_prop(spot, "res://assets/characters/npcs/master.png", 94.0, {
			"is_npc": true,
			"is_ky_ngo": true,
			"npc_id": "wandering_immortal",
			"title": "✦ KỲ NGỘ: Vân Du Tiên Thương",
			"color": "#ffe066",
			"tint": Color(1.12, 1.06, 0.88),
			"action": "ky_ngo_merchant",
			"greeting": "Hữu duyên thiên lý năng tương ngộ! Lão phu tặng tiểu hữu 3 Đá Cường Hóa & 1 Linh Ngọc Cấp 2, mời ghé xem bảo vật!",
			"service": "open_shop",
			"service_label": "🏪 Mở Bảo Các Vân Du"
		})
		EventBus.toast_requested.emit("✦ Kỳ Ngộ xuất hiện: Vân Du Tiên Thương đang ghé qua vùng này!", Color(1.0, 0.88, 0.42))
	return _ky_ngo_node

# ==============================================================================
# DỰNG ĐỊA HÌNH SHADER & KIẾN TRÚC CÓ VẬT CẢN
# ==============================================================================
func _setup_seamless_terrain(theme: String) -> void:
	terrain_sprite.position = Vector2.ZERO
	terrain_sprite.scale = Vector2(float(world_size) / 4.0, float(world_size) / 4.0)
	_terrain_mat.set_shader_parameter("world_size", Vector2(float(world_size), float(world_size)))

	if theme == "village":
		_terrain_mat.set_shader_parameter("tex_base", DataManager.get_texture("res://assets/maps/seamless/grass_meadow.png"))
		_terrain_mat.set_shader_parameter("tex_layer1", DataManager.get_texture("res://assets/maps/seamless/dirt_road.png"))
		_terrain_mat.set_shader_parameter("tex_layer2", DataManager.get_texture("res://assets/maps/seamless/stone_courtyard.png"))
		_terrain_mat.set_shader_parameter("tex_layer3", DataManager.get_texture("res://assets/maps/seamless/forest_grass.png"))
		_terrain_mat.set_shader_parameter("splat_map", DataManager.get_texture("res://assets/maps/seamless/splat_village.png"))
		_terrain_mat.set_shader_parameter("tile_scale", 340.0)
		_terrain_mat.set_shader_parameter("layer2_iso_paved", true)
		_terrain_mat.set_shader_parameter("layer3_is_water", false)
		_terrain_mat.set_shader_parameter("layer2_glows", false)
		_terrain_mat.set_shader_parameter("ambient_dapple", 0.08)
	elif theme == "forest":
		_terrain_mat.set_shader_parameter("tex_base", DataManager.get_texture("res://assets/maps/seamless/forest_grass.png"))
		_terrain_mat.set_shader_parameter("tex_layer1", DataManager.get_texture("res://assets/maps/seamless/dirt_road.png"))
		_terrain_mat.set_shader_parameter("tex_layer2", DataManager.get_texture("res://assets/maps/seamless/moss_stone.png"))
		_terrain_mat.set_shader_parameter("tex_layer3", DataManager.get_texture("res://assets/maps/seamless/water_stream.png"))
		_terrain_mat.set_shader_parameter("splat_map", DataManager.get_texture("res://assets/maps/seamless/splat_forest.png"))
		_terrain_mat.set_shader_parameter("tile_scale", 330.0)
		_terrain_mat.set_shader_parameter("layer2_iso_paved", true)
		_terrain_mat.set_shader_parameter("layer3_is_water", true)
		_terrain_mat.set_shader_parameter("layer2_glows", false)
		_terrain_mat.set_shader_parameter("ambient_dapple", 0.10)
	elif theme == "island":
		_terrain_mat.set_shader_parameter("tex_base", DataManager.get_texture("res://assets/maps/seamless/grass_meadow.png"))
		_terrain_mat.set_shader_parameter("tex_layer1", DataManager.get_texture("res://assets/maps/seamless/dirt_road.png"))
		_terrain_mat.set_shader_parameter("tex_layer2", DataManager.get_texture("res://assets/maps/seamless/stone_courtyard.png"))
		_terrain_mat.set_shader_parameter("tex_layer3", DataManager.get_texture("res://assets/maps/seamless/water_stream.png"))
		_terrain_mat.set_shader_parameter("splat_map", _build_island_splat())
		_terrain_mat.set_shader_parameter("tile_scale", 340.0)
		_terrain_mat.set_shader_parameter("layer2_iso_paved", true)
		_terrain_mat.set_shader_parameter("layer3_is_water", true)
		_terrain_mat.set_shader_parameter("layer2_glows", false)
		_terrain_mat.set_shader_parameter("ambient_dapple", 0.09)
	else:
		_terrain_mat.set_shader_parameter("tex_base", DataManager.get_texture("res://assets/maps/seamless/cave_slate.png"))
		_terrain_mat.set_shader_parameter("tex_layer1", DataManager.get_texture("res://assets/maps/seamless/moss_stone.png"))
		_terrain_mat.set_shader_parameter("tex_layer2", DataManager.get_texture("res://assets/maps/seamless/cave_rift.png"))
		_terrain_mat.set_shader_parameter("tex_layer3", DataManager.get_texture("res://assets/maps/seamless/water_stream.png"))
		_terrain_mat.set_shader_parameter("splat_map", DataManager.get_texture("res://assets/maps/seamless/splat_cave.png"))
		_terrain_mat.set_shader_parameter("tile_scale", 340.0)
		_terrain_mat.set_shader_parameter("layer2_iso_paved", false)
		_terrain_mat.set_shader_parameter("layer3_is_water", true)
		_terrain_mat.set_shader_parameter("layer2_glows", true)
		_terrain_mat.set_shader_parameter("ambient_dapple", 0.06)

func _add_prop(pos: Vector2, tex_path: String, draw_h: float, extra: Dictionary = {}) -> Node2D:
	var p := Node2D.new()
	p.set_script(PropScript)
	p.position = pos
	var d := extra.duplicate()
	d["texture"] = tex_path
	d["draw_height"] = draw_h
	entities_root.add_child(p)
	p.call("setup", d)
	return p

func _populate_village_architecture_and_npcs() -> void:
	var cx := safe_center.x
	var cy := safe_center.y

	_add_prop(Vector2(cx, cy - 25.0), "res://assets/maps/village/portal.png", 165.0, {
		"flat": true, "title": "🌀 Trận Pháp Bát Quái", "color": "#4ff0b8", "action": "open_map"
	})

	# 4 Ngôi nhà lớn trong Nội thành + Khung va chạm thân nhà (chừa sân phía trước cho NPC đứng)
	for h_pos in [Vector2(cx - 380, cy + 185), Vector2(cx + 380, cy + 185), Vector2(cx - 380, cy - 210), Vector2(cx + 380, cy - 210)]:
		_add_prop(h_pos, "res://assets/maps/village/house.png", 255.0)
		_add_obstacle_box(h_pos + Vector2(0.0, -52.0), Vector2(180.0, 92.0))

	_add_prop(Vector2(cx - 265, cy + 265), "res://assets/maps/village/jars.png", 72.0)
	_add_obstacle_circle(Vector2(cx - 265, cy + 255), 22.0)
	_add_prop(Vector2(cx + 270, cy + 268), "res://assets/maps/village/rack.png", 115.0)
	_add_obstacle_circle(Vector2(cx + 270, cy + 255), 24.0)

	# 4 Cổng Làng Đông - Tây - Nam - Bắc: Đặt va chạm ở 2 trụ đá hai bên để nhân vật đi lọt qua chính giữa vòm cổng!
	var ns_gates := [Vector2(cx, cy - 585), Vector2(cx, cy + 585)]
	for gp in ns_gates:
		_add_prop(gp, "res://assets/maps/village/gate.png", 225.0)
		_add_obstacle_circle(gp + Vector2(-68.0, -10.0), 22.0)
		_add_obstacle_circle(gp + Vector2(68.0, -10.0), 22.0)
	var ew_gates := [Vector2(cx - 635, cy + 10), Vector2(cx + 635, cy + 10)]
	for gp2 in ew_gates:
		_add_prop(gp2, "res://assets/maps/village/gate.png", 225.0)
		_add_obstacle_circle(gp2 + Vector2(0.0, -68.0), 22.0)
		_add_obstacle_circle(gp2 + Vector2(0.0, 52.0), 22.0)

	for lpos in [Vector2(cx - 130, cy - 575), Vector2(cx + 130, cy - 575), Vector2(cx - 130, cy + 595), Vector2(cx + 130, cy + 595)]:
		_add_prop(lpos, "res://assets/maps/village/lantern.png", 126.0)
		_add_obstacle_circle(lpos + Vector2(0.0, -6.0), 14.0)

	# Hàng rào tre có vật cản thật chặn đi xuyên tường làng (buộc ra/vào qua 4 Cổng Đông-Tây-Nam-Bắc)
	for k in range(3):
		var f_list := [
			Vector2(cx - 230 - k * 125, cy - 560 + k * 55),
			Vector2(cx + 230 + k * 125, cy - 560 + k * 55),
			Vector2(cx - 230 - k * 125, cy + 560 - k * 55),
			Vector2(cx + 230 + k * 125, cy + 560 - k * 55)
		]
		for fp in f_list:
			_add_prop(fp, "res://assets/maps/village/fence.png", 86.0)
			_add_obstacle_circle(fp + Vector2(0.0, -8.0), 34.0)

	# 7 NPC Kiếm Hiệp
	_add_prop(Vector2(cx + 108, cy - 10), "res://assets/characters/npcs/elder.png", 90.0, {
		"is_npc": true, "npc_id": "elder", "title": "Trưởng Lão Huyền Giới", "color": "#5ef2d6", "action": "npc_dialogue",
		"greeting": "Cổ Ngọc Huyền Giới đang cộng hưởng với linh lực của con! Hãy rèn luyện rồi bước vào Trận Pháp khám phá thiên hạ.",
		"service": "open_map", "service_label": "🌀 Mở Bản Đồ Dịch Chuyển"
	})
	_add_prop(Vector2(cx - 305, cy + 245), "res://assets/characters/npcs/merchant.png", 88.0, {
		"is_npc": true, "npc_id": "merchant", "title": "Chủ Thương Hội", "color": "#ffd76a", "action": "npc_dialogue",
		"greeting": "Thương hội mới nhập về nhiều Hồi Huyết Đan, Đá Cường Hóa và Bảo Rương quý, mời thiếu hiệp ghé xem!",
		"service": "open_shop", "service_label": "🏪 Mở Cửa Hàng Thương Hội"
	})
	_add_prop(Vector2(cx + 305, cy + 245), "res://assets/characters/npcs/blacksmith.png", 92.0, {
		"is_npc": true, "npc_id": "blacksmith", "title": "Thợ Rèn Thần Khí", "color": "#ff9a3c", "action": "npc_dialogue",
		"greeting": "Muốn bảo cung xuyên thấu yêu ma thì phải chịu khó cường hóa và khảm ngọc vào!",
		"service": "open_forge", "service_label": "🔨 Mở Cường Hóa & Khảm Ngọc"
	})
	_add_prop(Vector2(cx - 300, cy - 130), "res://assets/characters/npcs/healer.png", 88.0, {
		"is_npc": true, "npc_id": "healer", "title": "Y Nữ Dược Sư", "color": "#7affb8", "action": "npc_dialogue",
		"greeting": "Đi săn bị thương cứ quay về đây, ta sẽ chữa trị đầy Sinh lực & Nội lực miễn phí cho con.",
		"service": "heal_player", "service_label": "🌿 Trị Thương Hồi 100% HP & MP"
	})
	_add_prop(Vector2(cx + 300, cy - 130), "res://assets/characters/npcs/master.png", 90.0, {
		"is_npc": true, "npc_id": "master", "title": "Võ Sư Truyền Nghệ", "color": "#7ab8ff", "action": "npc_dialogue",
		"greeting": "Cung đạo lấy tĩnh chế động! Đừng quên nâng cấp Kỹ Năng và khai thông Kinh Mạch mỗi khi lên cấp.",
		"service": "open_skills", "service_label": "⚡ Mở Bí Kíp Kỹ Năng"
	})
	_add_prop(Vector2(cx - 165, cy + 435), "res://assets/characters/npcs/innkeeper.png", 88.0, {
		"is_npc": true, "npc_id": "innkeeper", "title": "Chủ Quán Trà (Nhiệm Vụ)", "color": "#ffcf70", "action": "npc_dialogue",
		"greeting": "Uống chén trà nóng đi! Ngoài 4 cổng thôn có rất nhiều Thỏ, Gà, Nhím, Heo, Hươu để tân thủ luyện tiễn!",
		"service": "open_quests", "service_label": "📜 Xem Bảng Nhiệm Vụ"
	})
	for g_guard in [Vector2(cx + 95, cy + 530), Vector2(cx - 95, cy - 525), Vector2(cx - 565, cy + 75), Vector2(cx + 565, cy + 75)]:
		_add_prop(g_guard, "res://assets/characters/npcs/guard.png", 92.0, {
			"is_npc": true, "npc_id": "guard", "title": "Lính Gác Thôn", "color": "#cfd8e8", "action": "npc_dialogue",
			"greeting": "Ngoài cổng làng có yêu thú cấp 1–8 và sào huyệt Hỏa Hồ ở cực Bắc. Nguy hiểm thì lùi vào cổng nhé!",
			"service": "", "service_label": ""
		})

	var rng := RandomNumberGenerator.new()
	rng.seed = 202601
	var tree_pool := [
		"res://assets/maps/village/peach_tree.png",
		"res://assets/maps/village/pine_tree.png",
		"res://assets/maps/forest/bamboo.png",
		"res://assets/maps/forest/moss_rock.png",
		"res://assets/maps/forest/fern_bush.png"
	]
	for _i in range(85):
		var p := Vector2(rng.randf_range(140.0, float(world_size) - 140.0), rng.randf_range(160.0, float(world_size) - 140.0))
		if p.distance_to(safe_center) < 770.0:
			continue
		if absf(p.x - cx) < 145.0 or absf(p.y - cy) < 135.0:
			continue
		var tpath: String = tree_pool[rng.randi() % tree_pool.size()]
		var is_bush := tpath.ends_with("bush.png")
		var is_rock := tpath.ends_with("rock.png")
		var dh := 72.0 if (is_bush or is_rock) else rng.randf_range(185.0, 225.0)
		_add_prop(p, tpath, dh)
		if not is_bush:
			_add_obstacle_circle(p + Vector2(0.0, -10.0), 24.0 if is_rock else 18.0)

func _forest_stream_y(wx: float) -> float:
	var push := 210.0 * exp(-pow((wx - 1600.0) / 340.0, 2.0))
	return 1850.0 + sin(wx * 0.0036) * 175.0 + push

func _populate_bamboo_forest() -> void:
	var cx := safe_center.x
	var cy := safe_center.y

	# 2 Cây Cầu Gỗ Kiếm Hiệp bắc vuông góc qua dòng suối Linh Khí (Tây & Đông)
	var bridge_w := Vector2(1310.0, _forest_stream_y(1310.0))
	var bridge_e := Vector2(1910.0, _forest_stream_y(1910.0))
	_add_prop(bridge_w, "res://assets/maps/forest/bridge.png", 175.0, {
		"flat": true, "is_bridge": true, "flip_h": false
	})
	_add_prop(bridge_e, "res://assets/maps/forest/bridge.png", 175.0, {
		"flat": true, "is_bridge": true, "flip_h": true
	})

	# Chặn vật cản dọc theo lòng suối trừ khu vực 2 cây cầu gỗ để người chơi & quái tự động đi qua cầu!
	var x_step := 44.0
	var wx := 60.0
	while wx <= float(world_size) - 60.0:
		var sy := _forest_stream_y(wx)
		var pt := Vector2(wx, sy)
		if pt.distance_to(bridge_w) > 105.0 and pt.distance_to(bridge_e) > 105.0:
			_add_obstacle_circle(pt, 42.0, 10.0)
		wx += x_step

	_add_prop(Vector2(cx + 40, cy - 620), "res://assets/maps/forest/cave.png", 235.0, {
		"title": "⛰ Lối Vào Hang Động Linh Thạch", "color": "#8ae8ff", "action": "enter_cave"
	})
	_add_prop(Vector2(cx - 260, cy - 115), "res://assets/maps/forest/stele.png", 148.0, {
		"title": "🗿 Bia Đá Cổ Tu Tiên", "color": "#7affc8", "action": "stele_buff"
	})
	_add_obstacle_circle(Vector2(cx - 260, cy - 122), 20.0, 6.0)

	_add_prop(Vector2(cx, cy + 280), "res://assets/maps/village/portal.png", 155.0, {
		"flat": true, "title": "🌀 Trận Pháp Về Thôn", "color": "#4ff0b8", "action": "open_map"
	})

	var rng := RandomNumberGenerator.new()
	rng.seed = 202602
	var pool := [
		"res://assets/maps/forest/bamboo.png",
		"res://assets/maps/forest/bamboo.png",
		"res://assets/maps/forest/ancient_tree.png",
		"res://assets/maps/forest/moss_rock.png",
		"res://assets/maps/forest/fern_bush.png",
		"res://assets/maps/forest/spirit_herb.png"
	]
	for _i in range(115):
		var p := Vector2(rng.randf_range(130.0, float(world_size) - 130.0), rng.randf_range(150.0, float(world_size) - 130.0))
		if p.distance_to(get_spawn_point()) < 230.0 or p.distance_to(Vector2(cx + 40, cy - 620)) < 240.0:
			continue
		if absf(p.y - _forest_stream_y(p.x)) < 125.0:
			continue
		var tpath: String = pool[rng.randi() % pool.size()]
		var passable := tpath.ends_with("herb.png") or tpath.ends_with("bush.png")
		var is_rock := tpath.ends_with("rock.png")
		var dh := 64.0 if passable else (92.0 if is_rock else rng.randf_range(180.0, 225.0))
		_add_prop(p, tpath, dh)
		if not passable:
			_add_obstacle_circle(p + Vector2(0.0, -10.0), 24.0 if is_rock else 18.0)

func _cave_stream_y(wx: float) -> float:
	return 1380.0 + sin(wx * 0.004) * 175.0

func _populate_crystal_cave() -> void:
	var cx := safe_center.x
	var cy := safe_center.y

	# Chặn dòng suối ngầm trong hang trừ hành lang Cầu Đá Cổ trung tâm (x = 1480..1720)
	var wx := 60.0
	while wx <= float(world_size) - 60.0:
		if absf(wx - 1600.0) > 125.0:
			_add_obstacle_circle(Vector2(wx, _cave_stream_y(wx)), 40.0, 10.0)
		wx += 44.0

	_add_prop(Vector2(cx, cy + 240), "res://assets/maps/cave/portal.png", 155.0, {
		"flat": true, "title": "🌀 Trận Pháp Rời Hang", "color": "#4ff0b8", "action": "open_map"
	})
	_add_prop(Vector2(cx - 210, cy + 95), "res://assets/maps/cave/campfire.png", 102.0, {
		"title": "🔥 Lửa Trại Hồi Phục", "color": "#ff9a3c", "action": "campfire_heal"
	})
	_add_prop(Vector2(cx + 460, cy - 320), "res://assets/maps/cave/chest.png", 92.0, {
		"title": "🎁 Rương Kho Báu Linh Thạch", "color": "#ffd76a", "action": "treasure_chest"
	})
	_add_prop(Vector2(cx - 480, cy - 380), "res://assets/maps/cave/chest.png", 92.0, {
		"title": "🎁 Rương Kho Báu Thượng Cổ", "color": "#ffd76a", "action": "treasure_chest"
	})

	var rng := RandomNumberGenerator.new()
	rng.seed = 202603
	var pool := [
		"res://assets/maps/cave/crystal.png",
		"res://assets/maps/cave/crystal.png",
		"res://assets/maps/cave/stalagmite.png",
		"res://assets/maps/cave/pillar.png",
		"res://assets/maps/cave/wall.png"
	]
	for _i in range(100):
		var p := Vector2(rng.randf_range(150.0, float(world_size) - 150.0), rng.randf_range(160.0, float(world_size) - 150.0))
		if p.distance_to(get_spawn_point()) < 240.0 or p.distance_to(Vector2(cx + 460, cy - 320)) < 165.0 or p.distance_to(Vector2(cx - 480, cy - 380)) < 165.0:
			continue
		if absf(p.x - cx) < 115.0 or absf(p.y - _cave_stream_y(p.x)) < 110.0:
			continue
		var tpath: String = pool[rng.randi() % pool.size()]
		var dh := rng.randf_range(120.0, 165.0)
		_add_prop(p, tpath, dh)
		var rad := 34.0 if tpath.ends_with("wall.png") else 20.0
		_add_obstacle_circle(p + Vector2(0.0, -10.0), rad)

# ==============================================================================
# ĐẢO LINH THÚ: hòn đảo giữa biển, 20 loài linh thú, càng ra xa bờ thú càng mạnh
# ==============================================================================
var _island_splat_tex: ImageTexture = null

func island_radius_at(angle: float) -> float:
	return 1330.0 + 110.0 * sin(3.0 * angle + 0.6) + 60.0 * sin(5.0 * angle + 1.9)

func island_shore_dist(pos: Vector2) -> float:
	## > 0: còn trong đảo (cách bờ bao nhiêu), < 0: dưới nước
	var rel := pos - safe_center
	return island_radius_at(rel.angle()) - rel.length()

func _build_island_splat() -> ImageTexture:
	if _island_splat_tex != null:
		return _island_splat_tex
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ws := float(world_size)
	for py in range(n):
		for px in range(n):
			var wp := Vector2((float(px) + 0.5) / float(n) * ws, (float(py) + 0.5) / float(n) * ws)
			var sd := island_shore_dist(wp)
			var dc := wp.distance_to(safe_center)
			var water := clampf(0.5 - sd / 110.0, 0.0, 1.0)
			var sand := clampf(1.0 - (sd - 40.0) / 150.0, 0.0, 1.0)
			# 4 lối mòn đất từ quảng trường ra biển
			var a := fmod((wp - safe_center).angle() + TAU, PI * 0.5)
			var path_w := absf(a - PI * 0.25) * dc
			if dc > 200.0 and path_w < 34.0:
				sand = maxf(sand, 0.85)
			var plaza := clampf(1.0 - (dc - 190.0) / 40.0, 0.0, 1.0)
			img.set_pixel(px, py, Color(sand, plaza, water, 1.0))
	_island_splat_tex = ImageTexture.create_from_image(img)
	return _island_splat_tex

func _populate_spirit_island() -> void:
	var cx := safe_center.x
	var cy := safe_center.y
	# Biển quanh đảo: đánh dấu A* không đi được + vật cản thật dọc bờ biển
	for gy in range(_grid_dim):
		for gx in range(_grid_dim):
			var c := Vector2i(gx, gy)
			if island_shore_dist(_cell_to_world(c)) < 40.0:
				_astar.set_point_solid(c, true)
	var steps := 170
	for i in range(steps):
		var ang := TAU * float(i) / float(steps)
		var r := island_radius_at(ang) + 30.0
		var sb := StaticBody2D.new()
		sb.collision_layer = 2
		sb.collision_mask = 0
		sb.position = safe_center + Vector2.from_angle(ang) * (r + 20.0)
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 48.0
		cs.shape = sh
		sb.add_child(cs)
		_obstacles_root.add_child(sb)

	_add_prop(Vector2(cx, cy + 250.0), "res://assets/maps/village/portal.png", 155.0, {
		"flat": true, "title": "🌀 Trận Pháp Rời Đảo", "color": "#4ff0b8", "action": "open_map"
	})
	_add_prop(Vector2(cx + 165.0, cy + 20.0), "res://assets/characters/npcs/healer.png", 90.0, {
		"is_npc": true, "npc_id": "beast_tamer", "title": "Linh Thú Sư", "color": "#ffd76a", "action": "npc_dialogue",
		"tint": Color(1.0, 0.95, 0.78),
		"greeting": "Đảo này có 20 loài linh thú. Hạ chúng đôi khi sẽ gặp linh thú trưởng thành hoặc linh thú con: bấm vào để thu phục. Con non nuôi lâu nhưng tư chất cao hơn!",
		"service": "open_pets", "service_label": "🐾 Mở Chuồng Linh Thú"
	})
	_add_prop(Vector2(cx - 170.0, cy + 40.0), "res://assets/maps/cave/campfire.png", 96.0, {
		"title": "🔥 Lửa Trại Hồi Phục", "color": "#ff9a3c", "action": "campfire_heal"
	})
	_add_obstacle_circle(Vector2(cx - 170.0, cy + 34.0), 18.0, 6.0)
	for lp in [Vector2(cx - 120.0, cy - 170.0), Vector2(cx + 120.0, cy - 170.0)]:
		_add_prop(lp, "res://assets/maps/village/lantern.png", 120.0)
		_add_obstacle_circle(lp + Vector2(0.0, -6.0), 14.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	var pool := [
		"res://assets/maps/village/peach_tree.png",
		"res://assets/maps/village/pine_tree.png",
		"res://assets/maps/forest/ancient_tree.png",
		"res://assets/maps/forest/bamboo.png",
		"res://assets/maps/forest/moss_rock.png",
		"res://assets/maps/forest/fern_bush.png",
		"res://assets/maps/forest/spirit_herb.png"
	]
	for _i in range(110):
		var p := Vector2(rng.randf_range(150.0, float(world_size) - 150.0), rng.randf_range(160.0, float(world_size) - 150.0))
		if p.distance_to(safe_center) < 330.0 or island_shore_dist(p) < 150.0:
			continue
		var a := fmod((p - safe_center).angle() + TAU, PI * 0.5)
		if absf(a - PI * 0.25) * p.distance_to(safe_center) < 70.0:
			continue
		var tpath: String = pool[rng.randi() % pool.size()]
		var passable := tpath.ends_with("herb.png") or tpath.ends_with("bush.png")
		var is_rock := tpath.ends_with("rock.png")
		var dh := 64.0 if passable else (90.0 if is_rock else rng.randf_range(180.0, 225.0))
		_add_prop(p, tpath, dh)
		if not passable:
			_add_obstacle_circle(p + Vector2(0.0, -10.0), 24.0 if is_rock else 18.0)

## Đảo Linh Thú: đủ quái rồi thì cho 1 con đứng yên ở xa (ngoài màn hình) biến mất để quái mới sinh ra,
## tránh việc thú mạnh ở vùng ngoài dồn kín số lượng trong khi người chơi đang luyện ở vùng trong.
func _recycle_far_monster() -> void:
	if player == null:
		return
	# Ưu tiên dọn thú vượt Cấp người chơi + 5 đang đứng yên ngoài màn hình
	for e in entities_root.get_children():
		if e == null or not e.is_in_group("enemies") or bool(e.get("is_boss")) or bool(e.get("is_dead")):
			continue
		if int(e.get("state")) > 1 or int(e.get("enemy_level")) <= PlayerManager.level + 5:
			continue
		if (e as Node2D).global_position.distance_to(player.global_position) > 750.0:
			e.remove_from_group("enemies")
			e.queue_free()
			return
	for e in entities_root.get_children():
		if e == null or not e.is_in_group("enemies") or bool(e.get("is_boss")) or bool(e.get("is_dead")):
			continue
		if int(e.get("state")) > 1: # chỉ IDLE / PATROL
			continue
		if (e as Node2D).global_position.distance_to(player.global_position) > 1300.0:
			e.remove_from_group("enemies")
			e.queue_free()
			return

## Điểm trên đảo ứng với một cấp quái (nghịch đảo của _pick_island_species): 65% quái mới sinh ở vùng hợp cấp người chơi
func _island_pos_for_level(lv: float) -> Vector2:
	var t := pow(clampf((lv - 8.0) / 20.0, 0.0, 1.0), 1.0 / 1.3)
	var ang := randf() * TAU
	var shore := island_radius_at(ang)
	var dc := 470.0 + t * maxf(1.0, shore - 620.0) + randf_range(-40.0, 40.0)
	return safe_center + Vector2.from_angle(ang) * maxf(480.0, dc)

## Đảo Linh Thú: chọn loài theo khoảng cách tới quảng trường (gần = yếu, gần bờ = mạnh)
func _pick_island_species(mlist: Array, pos: Vector2) -> String:
	var dc := pos.distance_to(safe_center)
	var shore := island_radius_at((pos - safe_center).angle())
	var t := pow(clampf((dc - 470.0) / maxf(1.0, shore - 620.0), 0.0, 1.0), 1.3)
	var target_lv := 8.0 + t * 20.0
	var cands: Array = []
	for mid in mlist:
		var lv := float(DataManager.get_pet_species(str(mid)).get("level", 10))
		if absf(lv - target_lv) <= 4.0:
			cands.append(mid)
	if cands.is_empty():
		cands = mlist
	return str(cands[randi() % cands.size()])

func _spawn_one_monster() -> void:
	var mlist: Array = map_data.get("monsters", [])
	if mlist.is_empty():
		return
	var pos := Vector2.ZERO
	var valid := false
	var zoned := bool(map_data.get("zone_by_level", false))
	var biased := zoned and randf() < 0.65
	for _attempt in range(35):
		pos = Vector2(randf_range(180.0, float(world_size) - 180.0), randf_range(180.0, float(world_size) - 180.0))
		if biased:
			pos = _island_pos_for_level(float(PlayerManager.level) + randf_range(-3.0, 2.0))
		if safe_radius > 0.0 and pos.distance_to(safe_center) < safe_radius + 170.0:
			continue
		if player != null and pos.distance_to(player.global_position) < 260.0:
			continue
		if not is_world_pos_walkable(pos):
			continue
		valid = true
		break
	if not valid:
		return

	var mon_id := str(mlist[randi() % mlist.size()])
	if bool(map_data.get("zone_by_level", false)):
		mon_id = _pick_island_species(mlist, pos)
	if map_id == "tan_thu_thon" and mon_id == "wolf" and pos.distance_to(safe_center) < 1150.0:
		mon_id = str(["rabbit", "chicken", "hedgehog", "boar", "deer"][randi() % 5])

	var elite := randf() < (0.04 if map_id == "tan_thu_thon" else 0.08)
	var enemy := EnemyScene.instantiate() as CharacterBody2D
	entities_root.add_child(enemy)
	enemy.call("setup_monster", mon_id, pos, elite, safe_center, safe_radius)

func spawn_minion_near(mon_id: String, pos: Vector2) -> void:
	var spawn_p := pos
	if not is_world_pos_walkable(spawn_p):
		spawn_p = _cell_to_world(_nearest_walkable_cell(_world_to_cell(pos)))
	var enemy := EnemyScene.instantiate() as CharacterBody2D
	entities_root.add_child(enemy)
	enemy.call("setup_monster", mon_id, spawn_p, false, safe_center, safe_radius)

func _spawn_area_boss() -> void:
	var bid := str(map_data.get("boss_id", ""))
	if bid.is_empty():
		return
	var bpos_arr: Array = map_data.get("boss_pos", [1700, 350])
	var bpos := Vector2(float(bpos_arr[0]), float(bpos_arr[1]))
	_clear_astar_circle(bpos, 72.0)
	var boss := EnemyScene.instantiate() as CharacterBody2D
	entities_root.add_child(boss)
	boss.call("setup_boss", bid, bpos, safe_center, safe_radius)
	_boss_node = boss
	EventBus.boss_spawned.emit(boss)
