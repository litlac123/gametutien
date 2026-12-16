extends Node2D
## Thực thể NPC, Kiến Trúc, Cầu Gỗ, Điểm Tương Tác & Kỳ Ngộ Tu Tiên (InteractableProp).

var prop_data: Dictionary = {}
var _sprite: Sprite2D
var _title_lbl: Label
var _anim_t: float = 0.0
var _draw_h: float = 88.0
var _is_npc: bool = false
var _is_ky_ngo: bool = false
var _cooldown_until: float = 0.0

func setup(data: Dictionary) -> void:
	prop_data = data
	_is_npc = bool(data.get("is_npc", false))
	_is_ky_ngo = bool(data.get("is_ky_ngo", false))
	_draw_h = float(data.get("draw_height", 88.0))
	if bool(data.get("is_bridge", false)):
		z_index = -6
	if not str(data.get("action", "")).is_empty():
		add_to_group("interactables")

	var tex_path := str(data.get("texture", ""))
	if not tex_path.is_empty():
		_sprite = Sprite2D.new()
		var tex := DataManager.get_texture(tex_path)
		if tex != null:
			_sprite.texture = tex
			var sc := _draw_h / maxf(1.0, float(tex.get_height()))
			_sprite.scale = Vector2(sc, sc)
			_sprite.flip_h = bool(data.get("flip_h", false))
			if data.has("tint"):
				_sprite.modulate = data["tint"]
			var y_off := -_draw_h * 0.48 if not bool(data.get("flat", false)) else 0.0
			_sprite.position = Vector2(0.0, y_off)
		add_child(_sprite)

	var title_txt := str(data.get("title", ""))
	if not title_txt.is_empty():
		_title_lbl = Label.new()
		_title_lbl.text = title_txt
		_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_lbl.add_theme_font_size_override("font_size", 13 if _is_ky_ngo else 12)
		var col := Color.from_string(str(data.get("color", "#ffe699")), Color(1.0, 0.9, 0.6))
		_title_lbl.add_theme_color_override("font_color", col)
		_title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
		_title_lbl.add_theme_constant_override("outline_size", 4)
		var top_y := -_draw_h - 18.0 if not bool(data.get("flat", false)) else -56.0
		_title_lbl.position = Vector2(-130.0, top_y)
		_title_lbl.custom_minimum_size = Vector2(260.0, 22.0)
		add_child(_title_lbl)

func _process(delta: float) -> void:
	_anim_t += delta
	if _is_npc and _sprite != null and _sprite.texture != null:
		var base_sc := _draw_h / maxf(1.0, float(_sprite.texture.get_height()))
		var breath := 1.0 + sin(_anim_t * 2.5 + global_position.x * 0.01) * 0.015
		_sprite.scale = Vector2(base_sc, base_sc * breath)
		if GameManager.player_node != null and global_position.distance_to(GameManager.player_node.global_position) < 220.0:
			_sprite.flip_h = GameManager.player_node.global_position.x < global_position.x
	elif _is_ky_ngo and _sprite != null and _sprite.texture != null:
		var base_sc2 := _draw_h / maxf(1.0, float(_sprite.texture.get_height()))
		var bob := sin(_anim_t * 3.2) * 4.0
		_sprite.position = Vector2(0.0, -_draw_h * 0.48 - bob)
		_sprite.scale = Vector2(base_sc2, base_sc2)
	if not str(prop_data.get("action", "")).is_empty() or _is_ky_ngo:
		queue_redraw()

func interact() -> void:
	var act := str(prop_data.get("action", ""))
	if act.is_empty():
		return
	AudioManager.play_sfx("click")
	match act:
		"npc_dialogue":
			EventBus.npc_interacted.emit(prop_data)
		"open_map":
			EventBus.window_requested.emit("map")
		"open_shop":
			EventBus.window_requested.emit("shop")
		"open_forge":
			EventBus.window_requested.emit("forge")
		"enter_cave":
			GameManager.travel_to_map("son_coc_hang_dong")
		"stele_buff":
			var now := Time.get_ticks_msec() / 1000.0
			if now < _cooldown_until:
				EventBus.toast_requested.emit("Bia Đá đang tụ lại linh khí (%ds)..." % int(_cooldown_until - now), Color(0.6, 0.95, 0.85))
				return
			_cooldown_until = now + 40.0
			PlayerManager.apply_buff("ancient_stele", 25.0, 20.0, 25.0)
			PlayerManager.heal_full()
			if GameManager.player_node != null:
				CombatVFX.spawn_heavenly_tribulation(GameManager.player_node, Color(0.45, 1.0, 0.85))
			EventBus.toast_requested.emit("🗿 Hấp thụ Linh Khí Cổ Bia: Hồi đầy HP/MP & +25% Công, +20% Thủ (25s)!", Color(0.45, 1.0, 0.85))
		"campfire_heal":
			PlayerManager.heal_full()
			AudioManager.play_sfx("potion")
			EventBus.toast_requested.emit("🔥 Nghỉ bên lửa trại: Đã hồi phục 100% Sinh lực & Nội lực!", Color(1.0, 0.78, 0.38))
		"treasure_chest":
			var now2 := Time.get_ticks_msec() / 1000.0
			if now2 < _cooldown_until:
				EventBus.toast_requested.emit("Rương đang tái tụ bảo vật (%ds)..." % int(_cooldown_until - now2), Color(1.0, 0.8, 0.4))
				return
			_cooldown_until = now2 + 75.0
			DropManager.roll_and_spawn_drops("crystal_cave", maxi(PlayerManager.level + 2, 16), global_position, get_parent())
			var bonus_eq := EquipmentManager.generate_equipment(maxi(PlayerManager.level + 1, 15), EquipmentManager.roll_rarity(2, 1.8))
			InventoryManager.add_equipment(bonus_eq)
			AudioManager.play_sfx("level_up")
			CombatVFX.spawn_hit_sparks(global_position + Vector2(0, -24), Color(1.0, 0.86, 0.35), true)
			EventBus.toast_requested.emit("🎁 Mở Rương Kho Báu nhận [%s]!" % str(bonus_eq.get("name", "")), Color(1.0, 0.86, 0.35))
		"ky_ngo_spirit_vein":
			var exp_g := 90 + PlayerManager.level * 55
			var st_g := 14 + PlayerManager.level * 2
			PlayerManager.add_exp(exp_g)
			PlayerManager.add_currency(0, st_g)
			PlayerManager.heal_full()
			PlayerManager.apply_buff("ky_ngo_vein", 30.0, 25.0, 40.0)
			if GameManager.player_node != null:
				CombatVFX.spawn_heavenly_tribulation(GameManager.player_node, Color(0.38, 0.98, 0.95))
			EventBus.banner_requested.emit("KỲ NGỘ: HẤP THỤ LINH MẠCH!", "+%d EXP · +%d Linh Thạch · +30%% Công Kích (40s)" % [exp_g, st_g], Color(0.42, 1.0, 0.90))
			EventBus.combat_log_added.emit("[color=#5ef5e0]✦ Kỳ Ngộ Linh Mạch: Nhận +%d EXP, +%d Linh Thạch & Linh Khí Hộ Thể![/color]" % [exp_g, st_g])
			queue_free()
		"ky_ngo_chest":
			var rar := EquipmentManager.roll_rarity(3, 2.2)
			var k_eq := EquipmentManager.generate_equipment(maxi(1, PlayerManager.level + 1), rar)
			DropManager.roll_and_spawn_drops("crystal_cave", maxi(PlayerManager.level + 1, 8), global_position, get_parent())
			InventoryManager.add_equipment(k_eq)
			CombatVFX.spawn_hit_sparks(global_position + Vector2(0, -20), Color(1.0, 0.85, 0.32), true)
			AudioManager.play_sfx("level_up")
			EventBus.banner_requested.emit("KỲ NGỘ: THIÊN GIÁNG BẢO RƯƠNG!", "Nhận thần trang [%s]" % str(k_eq.get("name", "")), Color(1.0, 0.86, 0.36))
			queue_free()
		"ky_ngo_merchant":
			if not bool(prop_data.get("gift_claimed", false)):
				prop_data["gift_claimed"] = true
				InventoryManager.add_stack_item("enh_stone", 3)
				var g_ids: Array = ["gem_atk:1", "gem_crit:1", "gem_hp:1", "gem_aspd:1"]
				var pick_g: String = str(g_ids[randi() % g_ids.size()])
				InventoryManager.add_stack_item(pick_g, 1)
				AudioManager.play_sfx("level_up")
				EventBus.toast_requested.emit("🏮 Vân Du Tiên Thương tặng hữu duyên: 3 Đá Cường Hóa & 1 Ngọc Cấp 2!", Color(1.0, 0.88, 0.42))
			EventBus.npc_interacted.emit(prop_data)

func _draw() -> void:
	var act := str(prop_data.get("action", ""))
	if act.is_empty():
		return
	var col := Color.from_string(str(prop_data.get("color", "#5ef2d6")), Color(0.4, 0.95, 0.8))
	var near := GameManager.player_node != null and global_position.distance_to(GameManager.player_node.global_position) <= 135.0
	if _is_ky_ngo:
		# Cột hào quang Kỳ Ngộ vàng kim - ngọc bích rực rỡ từ xa
		draw_line(Vector2(0, -10), Vector2(0, -165), Color(col.r, col.g, col.b, 0.26 + sin(_anim_t * 4.0) * 0.08), 16.0)
		draw_line(Vector2(0, -10), Vector2(0, -140), Color(1.0, 0.98, 0.85, 0.55), 3.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	var base_r := 52.0 if _is_ky_ngo else 42.0
	draw_arc(Vector2.ZERO, base_r + sin(_anim_t * 3.2) * 2.5, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.92 if (near or _is_ky_ngo) else 0.38), 2.8 if (near or _is_ky_ngo) else 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
