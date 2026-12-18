class_name PetTabUI
extends RefCounted
## Tab "🐾 Linh Thú (P)": chuồng linh thú, nuôi linh thú con, cho xuất chiến, phóng sinh & sổ 20 loài.

## uid linh thú vừa bấm "Phóng Sinh" lần 1, chờ bấm lần 2 để xác nhận
static var pending_release_uid: String = ""

static func render(ui: Node, box: VBoxContainer) -> void:
	var cfg: Dictionary = PetManager.cfg()
	var head := Label.new()
	head.text = "Chuồng: %d/%d con  ·  Sổ Linh Thú: đã thu phục %d/%d loài  ·  Thanh Linh Thảo trong túi: %d" % [
		PetManager.pets.size(), int(cfg.get("max_pets", 12)), PetManager.captured_species_count(),
		PetManager.all_species_ids().size(), _herb_count()]
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	box.add_child(head)

	var tip := Label.new()
	tip.text = "Đến Đảo Linh Thú (Cấp 8+) hạ linh thú: đôi khi xuất hiện linh thú trưởng thành (bắt được %d%%) hoặc linh thú con (bắt chắc chắn). Linh thú con lớn dần khi bạn đánh quái hoặc cho ăn, đủ %d điểm trưởng thành thì xuất chiến được và có tư chất cao hơn." % [
		int(float(cfg.get("adult_capture_rate", 0.6)) * 100.0), int(cfg.get("growth_to_adult", 100))]
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
	box.add_child(tip)

	if PetManager.pets.is_empty():
		var empty := Label.new()
		empty.text = "Chưa có linh thú nào. Mở Bản Đồ (M) → Đảo Linh Thú để bắt con đầu tiên!"
		empty.add_theme_font_size_override("font_size", 15)
		empty.add_theme_color_override("font_color", Color(0.6, 1.0, 0.85))
		box.add_child(empty)
	for p in PetManager.pets:
		box.add_child(_make_pet_card(ui, p))

	box.add_child(HSeparator.new())
	box.add_child(_make_codex())

static func _herb_count() -> int:
	return InventoryManager.get_item_count("spirit_herb")

static func _make_pet_card(ui: Node, p: Dictionary) -> PanelContainer:
	var uid := str(p.get("uid", ""))
	var sp := PetManager.get_species(str(p.get("species", "")))
	var rar := PetManager.get_rarity(int(sp.get("rarity", 0)))
	var rar_col := Color.from_string(str(rar.get("color", "#ffffff")), Color.WHITE)
	var is_active := PetManager.uid_is_active(uid)
	var is_baby := str(p.get("stage", "")) == "baby"

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95), Color(0.45, 1.0, 0.82, 0.9) if is_active else Color(rar_col.r, rar_col.g, rar_col.b, 0.5), 9, 2 if is_active else 1))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(64.0, 64.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = DataManager.get_texture(str(sp.get("sprite", "")))
	icon.modulate = Color.from_string(str(sp.get("tint", "#ffffff")), Color.WHITE)
	hb.add_child(icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var t := Label.new()
	t.text = "%s%s  [%s]  ·  Cấp %d  ·  Tư chất %.2f" % ["⚔ " if is_active else "", PetManager.pet_display_name(p), str(rar.get("name", "")), int(p.get("level", 1)), float(p.get("quality", 1.0))]
	t.add_theme_font_size_override("font_size", 15)
	t.add_theme_color_override("font_color", rar_col)
	vb.add_child(t)
	var info := Label.new()
	if is_baby:
		info.text = "Linh thú con — Trưởng thành: %d/%d (đánh quái +%d mỗi con khi dắt theo, +%d khi ở chuồng)  ·  %s" % [
			int(p.get("growth", 0)), int(PetManager.cfg().get("growth_to_adult", 100)),
			int(PetManager.cfg().get("kill_growth_active", 3)), int(PetManager.cfg().get("kill_growth_stable", 1)), str(sp.get("desc", ""))]
	else:
		var range_txt := "đánh xa" if float(sp.get("pet_range", 70.0)) > 120.0 else "cận chiến"
		info.text = "Công: %d (%s)  ·  EXP %d/%d  ·  %s" % [int(PetManager.get_pet_atk(p)), range_txt, int(p.get("exp", 0)), PetManager.get_pet_exp_needed(int(p.get("level", 1))), str(sp.get("desc", ""))]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	vb.add_child(info)
	if is_baby:
		var bar := UIThemeHelper.make_bar(Color(0.45, 1.0, 0.6), 10.0)
		bar.max_value = float(PetManager.cfg().get("growth_to_adult", 100))
		bar.value = float(p.get("growth", 0))
		vb.add_child(bar)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 4)
	hb.add_child(btns)
	var row1 := HBoxContainer.new()
	var row2 := HBoxContainer.new()
	btns.add_child(row1)
	btns.add_child(row2)

	_add_btn(ui, row1, "🏠 Cho Nghỉ" if is_active else ("🐾 Dắt Theo" if is_baby else "⚔ Xuất Chiến"), not is_active, func() -> void:
		PetManager.set_active("" if is_active else uid))
	var capped := PetManager.is_feed_capped(p)
	_add_btn(ui, row1, "🔒 Đạt Trần Cấp" if capped else "🍖 Cho Ăn (%d Vàng)" % PetManager.get_feed_gold_cost(p), false, func() -> void:
		PetManager.feed_gold(uid), capped)
	_add_btn(ui, row2, "🔒 Đạt Trần Cấp" if capped else "🌿 Cho Ăn Linh Thảo", false, func() -> void:
		PetManager.feed_herb(uid), capped)
	var confirming := pending_release_uid == uid
	_add_btn(ui, row2, "⚠ Bấm lần nữa để thả" if confirming else "🕊 Phóng Sinh", false, func() -> void:
		if pending_release_uid == uid:
			pending_release_uid = ""
			PetManager.release_pet(uid)
		else:
			pending_release_uid = uid
			EventBus.toast_requested.emit("Bấm Phóng Sinh lần nữa để thả %s (không lấy lại được)." % PetManager.pet_display_name(p), Color(1.0, 0.7, 0.4)))
	return card

static func _add_btn(ui: Node, parent: Node, text: String, gold: bool, cb: Callable, disabled: bool = false) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.custom_minimum_size = Vector2(150.0, 32.0)
	b.add_theme_font_size_override("font_size", 13)
	if gold:
		UIThemeHelper.style_gold_button(b)
	else:
		UIThemeHelper.style_button(b)
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		if not text.begins_with("⚠") and not text.begins_with("🕊"):
			pending_release_uid = ""
		cb.call()
		ui.call("_render_current_tab")
	)
	parent.add_child(b)

static func _make_codex() -> Control:
	var vb := VBoxContainer.new()
	var title := Label.new()
	title.text = "📖 Sổ 20 Loài Linh Thú (Đảo Linh Thú)"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
	vb.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	for sid in PetManager.all_species_ids():
		var sp := PetManager.get_species(str(sid))
		var rar := PetManager.get_rarity(int(sp.get("rarity", 0)))
		var got := PetManager.codex.has(sid)
		var cell := HBoxContainer.new()
		cell.custom_minimum_size = Vector2(210.0, 40.0)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(36.0, 36.0)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = DataManager.get_texture(str(sp.get("sprite", "")))
		ic.modulate = Color.from_string(str(sp.get("tint", "#ffffff")), Color.WHITE) if got else Color(0.15, 0.15, 0.2, 0.9)
		cell.add_child(ic)
		var l := Label.new()
		l.text = "%s\nCấp %d · %s" % [str(sp.get("name", sid)) if got else "???", int(sp.get("level", 1)), str(rar.get("name", ""))]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color.from_string(str(rar.get("color", "#ffffff")), Color.WHITE) if got else Color(0.6, 0.62, 0.68))
		cell.add_child(l)
		grid.add_child(cell)
	return vb
