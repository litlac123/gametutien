extends Node2D
## Vật phẩm rơi trên mặt đất (LootDrop) — hiển thị Sprite2D vật phẩm 2D Anime, cột sáng phẩm chất & tự hút vào người chơi.

var payload: Dictionary = {}
var _age: float = 0.0
var _bounce_z: float = 0.0
var _vel_z: float = 185.0
var _sprite: Sprite2D
var _icon_draw_size: float = 34.0
var _label: Label
var _picked: bool = false

func setup(data: Dictionary) -> void:
	payload = data
	add_to_group("loot_drops")

	var ltype: String = str(data.get("type", "gold"))
	_icon_draw_size = 40.0 if ltype == "equipment" else 34.0

	var sp_path: String = str(data.get("sprite", ""))
	if not sp_path.is_empty():
		var tex := DataManager.get_texture(sp_path)
		if tex != null:
			_sprite = Sprite2D.new()
			_sprite.texture = tex
			var sc: float = _icon_draw_size / maxf(1.0, float(maxi(tex.get_width(), tex.get_height())))
			_sprite.scale = Vector2(sc, sc)
			_sprite.position = Vector2(0.0, -18.0)
			add_child(_sprite)

	_label = Label.new()
	_label.text = str(data.get("label", "Vật Phẩm"))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", data.get("color", Color.WHITE))
	_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(-90.0, -52.0)
	_label.custom_minimum_size = Vector2(180.0, 18.0)
	add_child(_label)

func _process(delta: float) -> void:
	if _picked:
		return
	_age += delta
	if _bounce_z > 0.0 or _vel_z > 0.0:
		_vel_z -= 640.0 * delta
		_bounce_z += _vel_z * delta
		if _bounce_z <= 0.0:
			_bounce_z = 0.0
			_vel_z = 0.0

	var bob: float = sin(_age * 4.0) * 3.0 + _bounce_z
	if _sprite != null:
		_sprite.position = Vector2(0.0, -18.0 - bob)
	if _label != null:
		_label.position = Vector2(-90.0, -50.0 - bob)
	queue_redraw()

	if _age >= 120.0:
		queue_free()
		return

	var p := GameManager.player_node
	if p != null and is_instance_valid(p) and _age > 0.35 and PlayerManager.hp > 0.0:
		var dist := global_position.distance_to(p.global_position)
		var magnet_r := 180.0 if str(payload.get("type", "")) in ["gold", "spirit_stone"] else 90.0
		if GameManager.auto_combat:
			# Auto đứng bắn ở ~0.82 tầm cung, hút đồ phải xa hơn tầm đó để không sót
			magnet_r = maxf(magnet_r, maxf(220.0, float(PlayerManager.stats.get("attack_range", 380.0)) * 0.92))
		if dist <= magnet_r:
			global_position = global_position.move_toward(p.global_position, (260.0 + (magnet_r - dist) * 3.0) * delta)
		if dist <= 26.0:
			collect()

func collect() -> void:
	if _picked:
		return
	var ltype := str(payload.get("type", "gold"))
	match ltype:
		"gold":
			var amt := int(payload.get("amount", 5))
			PlayerManager.add_currency(amt, 0)
			AudioManager.play_sfx("coin")
		"spirit_stone":
			var amt := int(payload.get("amount", 1))
			PlayerManager.add_currency(0, amt)
			AudioManager.play_sfx("coin")
			EventBus.combat_log_added.emit("Nhặt được [color=#5ef5e0]+%d Linh Thạch[/color]" % amt)
		"stack":
			var iid := str(payload.get("item_id", ""))
			var amt := int(payload.get("amount", 1))
			InventoryManager.add_stack_item(iid, amt)
			AudioManager.play_sfx("coin")
			EventBus.combat_log_added.emit("Nhặt được [color=#a8f5c8]%s[/color]" % str(payload.get("label", iid)))
		"equipment":
			var eq: Dictionary = payload.get("equipment", {})
			if not InventoryManager.add_equipment(eq):
				return # Giữ nguyên dưới đất nếu đầy túi
			AudioManager.play_sfx("coin")
			var col: Color = payload.get("color", Color.WHITE)
			EventBus.combat_log_added.emit("Nhặt trang bị [color=#%s][%s][/color]" % [col.to_html(false), eq.get("name", "")])
			if int(eq.get("rarity", 0)) >= 4:
				EventBus.banner_requested.emit("NHẶT BẢO VẬT QUÝ!", str(eq.get("name", "")), col)
	_picked = true
	queue_free()

func _draw() -> void:
	var col: Color = payload.get("color", Color.WHITE)
	var bob: float = sin(_age * 4.0) * 3.0 + _bounce_z
	# Bóng dưới mặt đất & vòng sáng phẩm chất
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.40))
	draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.55), 1.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Cột sáng cho đồ Tinh Xảo/Hiếm trở lên hoặc Linh Thạch
	var rar := int(payload.get("rarity", 0))
	if rar >= 1 or str(payload.get("type", "")) == "spirit_stone":
		var h := 44.0 + float(rar) * 14.0
		draw_line(Vector2(0.0, -4.0 - bob), Vector2(0.0, -4.0 - bob - h), Color(col.r, col.g, col.b, 0.36), 7.0)
		draw_line(Vector2(0.0, -4.0 - bob), Vector2(0.0, -4.0 - bob - h * 0.78), Color(1, 1, 1, 0.55), 2.0)

	# Hào quang nền phía sau Sprite2D vật phẩm
	draw_circle(Vector2(0.0, -18.0 - bob), 14.0, Color(col.r, col.g, col.b, 0.22))
	if _sprite == null:
		draw_circle(Vector2(0.0, -14.0 - bob), 6.0, col)
