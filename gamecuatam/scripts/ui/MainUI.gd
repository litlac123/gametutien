extends CanvasLayer
## Giao diện tổng hợp RPG Kiếm Hiệp – Tiên Hiệp Tiếng Việt (MainUI)
## Bao gồm: Màn hình chính (3 Ô Lưu & Tạo Nhân Vật), HUD Chiến Đấu, Bản Đồ Nhỏ, Theo Dõi Nhiệm Vụ,
## Hội Thoại NPC và Cửa Sổ Đa Năng 8 Phân Hệ (Nhân Vật/Túi Đồ, Lò Rèn, Kỹ Năng, Tu Luyện, Nhiệm Vụ, Thương Hội, Bản Đồ, Hệ Thống).

signal start_new_game_pressed(slot: int, hero_name: String, cls_id: String)
signal continue_slot_pressed(slot: int)
signal back_to_title_pressed()

const MinimapScript := preload("res://scripts/ui/MinimapControl.gd")

const STAT_LABELS: Dictionary = {
	"hp": "Sinh lực",
	"mp": "Nội lực",
	"atk": "Công kích",
	"def": "Phòng thủ",
	"crit": "Tỷ lệ Chí mạng",
	"crit_dmg": "ST Chí mạng",
	"aspd_pct": "Tốc độ đánh",
	"move_speed": "Tốc độ chạy",
	"accuracy": "Chính xác",
	"evasion": "Né tránh"
}

const TAB_ORDER: Array[String] = ["char", "forge", "skills", "cultivation", "pets", "quests", "shop", "map", "system"]
const TAB_TITLES: Dictionary = {
	"char": "🎒 Nhân Vật & Túi Đồ (I)",
	"forge": "🔨 Cường Hóa & Ngọc (G)",
	"skills": "⚡ Kỹ Năng (K)",
	"cultivation": "☯ Tu Luyện (U)",
	"pets": "🐾 Linh Thú (P)",
	"quests": "📜 Nhiệm Vụ (J)",
	"shop": "🏪 Thương Hội (B)",
	"map": "🗺 Bản Đồ (M)",
	"system": "⚙ Hệ Thống (ESC)"
}

# --- Trạng thái Menu Chính ---
var _menu_root: Control
var _slots_vbox: VBoxContainer
var _name_input: LineEdit
var _slot_indicator_lbl: Label
var _class_cards_vbox: VBoxContainer
var _selected_slot: int = 0
var _selected_class: String = "archer"

# --- Trạng thái HUD Trong Game ---
var _hud_root: Control
var _portrait_rect: TextureRect
var _hero_name_lbl: Label
var _realm_lbl: Label
var _power_lbl: Label
var _gold_lbl: Label
var _stone_lbl: Label
var _unspent_btn: Button
var _nav_btns: Dictionary = {}   # tab_id -> Button ở góc phải dưới
var _nav_labels: Dictionary = {} # tab_id -> chữ gốc của nút
var _badge_t: float = 0.0
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _mp_bar: ProgressBar
var _mp_lbl: Label
var _exp_bar: ProgressBar
var _exp_lbl: Label

var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label

var _banner_panel: PanelContainer
var _banner_title_lbl: Label
var _banner_sub_lbl: Label
var _banner_timer: float = 0.0

var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _map_title_lbl: Label
var _sound_btn: Button
var _quest_tracker_vbox: VBoxContainer
var _quest_fold_btn: Button
var _combat_log_rtl: RichTextLabel
var _log_lines: Array[String] = []

var _skill_buttons: Array[Button] = []
var _skill_icon_rects: Array[TextureRect] = []
var _skill_cd_overlays: Array[ColorRect] = []
var _skill_cd_labels: Array[Label] = []
var _hp_pot_btn: Button
var _mp_pot_btn: Button
var _auto_btn: Button

# --- Cửa sổ Đa Năng 8 Tab ---
var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_title_lbl: Label
var _modal_gold_lbl: Label
var _modal_stone_lbl: Label
var _tab_buttons: Dictionary = {}
var _modal_content_vbox: VBoxContainer
var _current_tab: String = ""
var _bag_filter: String = "all"
var _selected_bag_idx: int = 0
var _compare_hbox: HBoxContainer = null
var _forge_selected_uid: String = ""

# --- Cửa sổ Hội Thoại NPC ---
var _npc_backdrop: ColorRect
var _npc_panel: PanelContainer
var _npc_content_vbox: VBoxContainer

func _ready() -> void:
	layer = 10
	_build_main_menu()
	_build_hud()
	_build_modal_window()
	_build_npc_dialogue_window()
	_connect_event_bus()
	show_main_menu()

func _connect_event_bus() -> void:
	EventBus.player_stats_changed.connect(_on_player_stats_changed)
	EventBus.player_vitals_changed.connect(_on_player_vitals_changed)
	EventBus.player_exp_changed.connect(_on_player_exp_changed)
	EventBus.currency_changed.connect(_on_currency_changed)
	EventBus.inventory_changed.connect(_on_inventory_or_equip_changed)
	EventBus.equipment_changed.connect(_on_inventory_or_equip_changed)
	EventBus.skills_changed.connect(_on_skills_changed)
	EventBus.cultivation_changed.connect(_on_cultivation_changed)
	EventBus.quests_changed.connect(_on_quests_changed)
	EventBus.map_changed.connect(_on_map_changed)
	EventBus.auto_mode_toggled.connect(_on_auto_mode_toggled)
	EventBus.boss_hp_updated.connect(_on_boss_hp_updated)
	EventBus.boss_cleared.connect(_on_boss_cleared)
	EventBus.toast_requested.connect(show_toast)
	EventBus.banner_requested.connect(show_banner)
	EventBus.combat_log_added.connect(append_combat_log)
	EventBus.window_requested.connect(open_window)
	EventBus.npc_interacted.connect(_on_npc_interacted)

func _process(delta: float) -> void:
	_pulse_nav_badges(delta)
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.4:
			_banner_panel.modulate.a = clampf(_banner_timer / 0.4, 0.0, 1.0)
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.35:
			_toast_panel.modulate.a = clampf(_toast_timer / 0.35, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	if GameManager.is_in_game:
		_update_skill_cooldown_labels()

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.is_in_game:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		match ke.keycode:
			KEY_I, KEY_C:
				_toggle_tab("char")
				get_viewport().set_input_as_handled()
			KEY_G:
				_toggle_tab("forge")
				get_viewport().set_input_as_handled()
			KEY_K:
				_toggle_tab("skills")
				get_viewport().set_input_as_handled()
			KEY_U:
				_toggle_tab("cultivation")
				get_viewport().set_input_as_handled()
			KEY_P:
				_toggle_tab("pets")
				get_viewport().set_input_as_handled()
			KEY_J:
				_toggle_tab("quests")
				get_viewport().set_input_as_handled()
			KEY_B:
				_toggle_tab("shop")
				get_viewport().set_input_as_handled()
			KEY_M:
				_toggle_tab("map")
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if _npc_backdrop.visible:
					_npc_backdrop.visible = false
				elif _modal_backdrop.visible:
					close_window()
				else:
					open_window("system")
				get_viewport().set_input_as_handled()

# ==============================================================================
# 1. MÀN HÌNH CHÍNH (TẠO NHÂN VẬT & 3 Ô LƯU GAME)
# ==============================================================================
func _build_main_menu() -> void:
	_menu_root = Control.new()
	_menu_root.name = "MainMenuRoot"
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_root)

	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture = DataManager.get_texture("res://assets/ui/title_bg.jpg")
	_menu_root.add_child(bg_tex)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.08, 0.68)
	_menu_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.add_child(center)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 16)
	center.add_child(outer_vbox)

	var title_lbl := Label.new()
	title_lbl.text = "HUYỀN GIỚI – TU TIÊN KÝ"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 38)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.87, 0.45))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.95))
	title_lbl.add_theme_constant_override("outline_size", 6)
	outer_vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "RPG 2D ISOMETRIC CÀY CUỐC · KIẾM HIỆP – TIÊN HIỆP · CLICK-TO-MOVE (GODOT 4.4)"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.84))
	outer_vbox.add_child(sub_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	outer_vbox.add_child(cols)

	# Cột trái: 3 Ô Lưu Tiến Trình
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(460.0, 480.0)
	left_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.94), Color(0.88, 0.72, 0.35, 0.7), 12, 2))
	cols.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	var left_hdr := Label.new()
	left_hdr.text = "💾 HỒ SƠ TU LUYỆN (3 Ô LƯU KÈM SAO LƯU .BAK)"
	left_hdr.add_theme_font_size_override("font_size", 16)
	left_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
	left_vbox.add_child(left_hdr)

	_slots_vbox = VBoxContainer.new()
	_slots_vbox.add_theme_constant_override("separation", 10)
	left_vbox.add_child(_slots_vbox)

	# Cột phải: Khởi Tạo Nhân Vật Mới
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(560.0, 480.0)
	right_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.94), Color(0.36, 0.92, 0.76, 0.65), 12, 2))
	cols.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vbox)

	var right_hdr := Label.new()
	right_hdr.text = "⚔ KHỞI TẠO NHÂN VẬT MỚI"
	right_hdr.add_theme_font_size_override("font_size", 16)
	right_hdr.add_theme_color_override("font_color", Color(0.52, 0.98, 0.84))
	right_vbox.add_child(right_hdr)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(name_row)

	_slot_indicator_lbl = Label.new()
	_slot_indicator_lbl.text = "[Ô Lưu 1] Đạo hiệu:"
	_slot_indicator_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.68))
	name_row.add_child(_slot_indicator_lbl)

	_name_input = LineEdit.new()
	_name_input.text = "Thanh Ngọc"
	_name_input.placeholder_text = "Nhập tên nhân vật..."
	_name_input.max_length = 20
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_input)

	var cls_scroll := ScrollContainer.new()
	cls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(cls_scroll)

	_class_cards_vbox = VBoxContainer.new()
	_class_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_cards_vbox.add_theme_constant_override("separation", 8)
	cls_scroll.add_child(_class_cards_vbox)

	var start_btn := Button.new()
	start_btn.text = "⚔ BƯỚC VÀO HUYỀN GIỚI (KHỞI TẠO TẠI Ô ĐANG CHỌN)"
	start_btn.custom_minimum_size = Vector2(0.0, 44.0)
	start_btn.add_theme_font_size_override("font_size", 16)
	UIThemeHelper.style_gold_button(start_btn)
	start_btn.pressed.connect(_on_start_new_game_btn)
	right_vbox.add_child(start_btn)

func show_main_menu() -> void:
	_menu_root.visible = true
	_hud_root.visible = false
	_modal_backdrop.visible = false
	_npc_backdrop.visible = false
	refresh_main_menu()

func show_hud() -> void:
	_menu_root.visible = false
	_hud_root.visible = true
	_modal_backdrop.visible = false
	_npc_backdrop.visible = false
	refresh_all_hud()

func refresh_main_menu() -> void:
	_slot_indicator_lbl.text = "[Ô Lưu %d] Đạo hiệu:" % (_selected_slot + 1)
	_clear_children(_slots_vbox)
	for s_i in range(SaveManager.MAX_SLOTS):
		var card := PanelContainer.new()
		var is_sel: bool = (s_i == _selected_slot)
		var b_col := Color(0.45, 0.98, 0.82, 0.9) if is_sel else Color(0.85, 0.70, 0.35, 0.45)
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.09, 0.10, 0.17, 0.95), b_col, 8, 2 if is_sel else 1))
		_slots_vbox.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var peek: Dictionary = SaveManager.peek_slot(s_i)
		if not peek.is_empty() and peek.has("player"):
			var p: Dictionary = peek.get("player", {})
			var prof: Dictionary = p.get("profile", {})
			var h_name: String = str(prof.get("name", "Thanh Ngọc"))
			var lv: int = int(p.get("level", 1))
			var r_idx: int = int(p.get("realm_index", 0))
			var r_stg: int = int(p.get("realm_stage", 1))
			var realms: Array = DataManager.realms_cfg.get("realms", [])
			var r_name: String = "Luyện Khí"
			if r_idx >= 0 and r_idx < realms.size():
				r_name = str(realms[r_idx].get("name", "Luyện Khí"))
			var m_data: Dictionary = DataManager.get_map_data(str(prof.get("current_map", "tan_thu_thon")))

			var t_lbl := Label.new()
			t_lbl.text = "Ô %d · %s (Cấp %d · %s Tầng %d)" % [s_i + 1, h_name, lv, r_name, r_stg]
			t_lbl.add_theme_font_size_override("font_size", 15)
			t_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
			vb.add_child(t_lbl)

			var info_lbl := Label.new()
			info_lbl.text = "📍 %s   |   💰 %d Vàng   |   💎 %d Linh Thạch" % [
				str(m_data.get("name", "Tân Thủ Thôn")), int(p.get("gold", 0)), int(p.get("spirit_stones", 0))
			]
			info_lbl.add_theme_font_size_override("font_size", 13)
			info_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
			vb.add_child(info_lbl)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			vb.add_child(hb)

			var cont_btn := Button.new()
			cont_btn.text = "▶ Tiếp Tục Hành Trình"
			cont_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIThemeHelper.style_gold_button(cont_btn)
			var slot_capture := s_i
			cont_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("click")
				continue_slot_pressed.emit(slot_capture)
			)
			hb.add_child(cont_btn)

			var sel_btn := Button.new()
			sel_btn.text = "Chọn Ô"
			UIThemeHelper.style_button(sel_btn)
			sel_btn.pressed.connect(func() -> void:
				_selected_slot = slot_capture
				AudioManager.play_sfx("click")
				refresh_main_menu()
			)
			hb.add_child(sel_btn)

			var del_btn := Button.new()
			del_btn.text = "🗑 Xóa"
			UIThemeHelper.style_button(del_btn, Color(0.32, 0.10, 0.12, 0.95), Color(1.0, 0.45, 0.45, 0.7))
			del_btn.pressed.connect(func() -> void:
				SaveManager.delete_slot(slot_capture)
				AudioManager.play_sfx("click")
				refresh_main_menu()
			)
			hb.add_child(del_btn)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "Ô Lưu %d — [ Chưa có nhân vật ]" % (s_i + 1)
			empty_lbl.add_theme_font_size_override("font_size", 14)
			empty_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84))
			vb.add_child(empty_lbl)

			var pick_btn := Button.new()
			pick_btn.text = "✦ Đang chọn Ô này để tạo mới" if is_sel else "Chọn Ô %d để tạo nhân vật mới" % (s_i + 1)
			UIThemeHelper.style_button(pick_btn, Color(0.12, 0.26, 0.24, 0.95) if is_sel else Color(0.14, 0.15, 0.24, 0.95))
			var slot_capture2 := s_i
			pick_btn.pressed.connect(func() -> void:
				_selected_slot = slot_capture2
				AudioManager.play_sfx("click")
				refresh_main_menu()
			)
			vb.add_child(pick_btn)

	# Dựng danh sách 4 Nghề Nghiệp từ classes.json
	_clear_children(_class_cards_vbox)
	var classes_dict: Dictionary = DataManager.classes_cfg.get("classes", {})
	for cid in ["archer", "swordsman", "mage", "warrior"]:
		if not classes_dict.has(cid):
			continue
		var cdef: Dictionary = classes_dict[cid]
		var playable: bool = bool(cdef.get("playable_mvp", false))
		var is_chosen: bool = (cid == _selected_class)

		var c_panel := PanelContainer.new()
		var brd := Color(0.38, 1.0, 0.80, 0.95) if is_chosen else Color(0.6, 0.55, 0.4, 0.35)
		c_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.09, 0.11, 0.18, 0.95), brd, 8, 2 if is_chosen else 1))
		_class_cards_vbox.add_child(c_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		c_panel.add_child(hb)

		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(64.0, 64.0)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		port.texture = DataManager.get_texture(str(cdef.get("portrait", "")))
		hb.add_child(port)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_vb)

		var name_lbl := Label.new()
		var badge := " [CHƠI NGAY - MVP]" if playable else " [Mở khóa Giai đoạn Mở rộng]"
		name_lbl.text = "%s — %s%s" % [str(cdef.get("name", "")), str(cdef.get("title", "")), badge]
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.82) if playable else Color(0.75, 0.75, 0.80))
		info_vb.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(cdef.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.92))
		info_vb.add_child(desc_lbl)

func _on_start_new_game_btn() -> void:
	AudioManager.play_sfx("click")
	var hero_name := _name_input.text.strip_edges()
	if hero_name.is_empty():
		hero_name = "Thanh Ngọc"
	start_new_game_pressed.emit(_selected_slot, hero_name, _selected_class)

# ==============================================================================
# 2. HUD CHIẾN ĐẤU TRONG GAME (CLICK-TO-MOVE PASS-THROUGH)
# ==============================================================================
func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.name = "InGameHUD"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- GÓC TRÊN TRÁI: HỒ SƠ NHÂN VẬT, HP/MP, VÀNG & LINH THẠCH ---
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(14.0, 14.0)
	tl_panel.custom_minimum_size = Vector2(345.0, 0.0)
	tl_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.92), Color(0.90, 0.73, 0.36, 0.7), 10, 2))
	_hud_root.add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 6)
	tl_panel.add_child(tl_vbox)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	tl_vbox.add_child(top_hb)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(64.0, 64.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_rect.texture = DataManager.get_texture("res://assets/characters/player/archer_portrait.jpg")
	top_hb.add_child(_portrait_rect)

	var meta_vb := VBoxContainer.new()
	meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_vb.add_theme_constant_override("separation", 2)
	top_hb.add_child(meta_vb)

	_hero_name_lbl = Label.new()
	_hero_name_lbl.text = "Thanh Ngọc · Cấp 1"
	_hero_name_lbl.add_theme_font_size_override("font_size", 16)
	_hero_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52))
	meta_vb.add_child(_hero_name_lbl)

	_realm_lbl = Label.new()
	_realm_lbl.text = "☯ Luyện Khí · Tầng 1"
	_realm_lbl.add_theme_font_size_override("font_size", 14)
	_realm_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.84))
	meta_vb.add_child(_realm_lbl)

	_power_lbl = Label.new()
	_power_lbl.text = "⚜ Chiến Lực: 120"
	_power_lbl.add_theme_font_size_override("font_size", 13)
	_power_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	meta_vb.add_child(_power_lbl)

	# Thanh HP
	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(0.0, 18.0)
	tl_vbox.add_child(hp_wrap)
	_hp_bar = UIThemeHelper.make_bar(Color(0.86, 0.18, 0.26), 18.0)
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_wrap.add_child(_hp_bar)
	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.add_theme_font_size_override("font_size", 13)
	hp_wrap.add_child(_hp_lbl)

	# Thanh MP
	var mp_wrap := Control.new()
	mp_wrap.custom_minimum_size = Vector2(0.0, 16.0)
	tl_vbox.add_child(mp_wrap)
	_mp_bar = UIThemeHelper.make_bar(Color(0.20, 0.54, 0.94), 16.0)
	_mp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	mp_wrap.add_child(_mp_bar)
	_mp_lbl = Label.new()
	_mp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mp_lbl.add_theme_font_size_override("font_size", 13)
	mp_wrap.add_child(_mp_lbl)

	var cur_hb := HBoxContainer.new()
	cur_hb.add_theme_constant_override("separation", 6)
	tl_vbox.add_child(cur_hb)
	cur_hb.add_child(UIThemeHelper.make_inline_icon(DataManager.get_item_icon("gold"), 20.0))
	_gold_lbl = Label.new()
	_gold_lbl.text = "200 Vàng"
	_gold_lbl.add_theme_font_size_override("font_size", 14)
	_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50))
	cur_hb.add_child(_gold_lbl)

	var cur_spacer := Control.new()
	cur_spacer.custom_minimum_size = Vector2(8.0, 0.0)
	cur_hb.add_child(cur_spacer)

	cur_hb.add_child(UIThemeHelper.make_inline_icon(DataManager.get_item_icon("spirit_stone"), 20.0))
	_stone_lbl = Label.new()
	_stone_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stone_lbl.text = "30 Linh Thạch"
	_stone_lbl.add_theme_font_size_override("font_size", 14)
	_stone_lbl.add_theme_color_override("font_color", Color(0.48, 0.98, 0.88))
	cur_hb.add_child(_stone_lbl)

	_unspent_btn = Button.new()
	_unspent_btn.text = "+Điểm!"
	_unspent_btn.visible = false
	_unspent_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_gold_button(_unspent_btn)
	_unspent_btn.pressed.connect(func() -> void:
		if PlayerManager.stat_points > 0:
			open_window("char")
		else:
			open_window("skills")
	)
	cur_hb.add_child(_unspent_btn)

	# --- GIỮA TRÊN: THANH MÁU BOSS, BANNER & TOAST ---
	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -220.0
	_boss_panel.offset_right = 220.0
	_boss_panel.offset_top = 14.0
	_boss_panel.offset_bottom = 78.0
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.12, 0.04, 0.07, 0.94), Color(1.0, 0.35, 0.42, 0.9), 10, 2))
	_hud_root.add_child(_boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vb.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(boss_vb)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.42))
	boss_vb.add_child(_boss_name_lbl)

	var boss_bar_wrap := Control.new()
	boss_bar_wrap.custom_minimum_size = Vector2(0.0, 18.0)
	boss_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vb.add_child(boss_bar_wrap)

	_boss_hp_bar = UIThemeHelper.make_bar(Color(0.95, 0.22, 0.30), 18.0)
	_boss_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_wrap.add_child(_boss_hp_bar)

	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp_lbl.add_theme_font_size_override("font_size", 13)
	boss_bar_wrap.add_child(_boss_hp_lbl)

	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.offset_left = -240.0
	_banner_panel.offset_right = 240.0
	_banner_panel.offset_top = 88.0
	_banner_panel.offset_bottom = 152.0
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.07, 0.13, 0.92), Color(1.0, 0.85, 0.42, 0.85), 10, 2))
	_hud_root.add_child(_banner_panel)

	var ban_vb := VBoxContainer.new()
	ban_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(ban_vb)
	_banner_title_lbl = Label.new()
	_banner_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title_lbl.add_theme_font_size_override("font_size", 18)
	ban_vb.add_child(_banner_title_lbl)
	_banner_sub_lbl = Label.new()
	_banner_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub_lbl.add_theme_font_size_override("font_size", 13)
	_banner_sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	ban_vb.add_child(_banner_sub_lbl)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -230.0
	_toast_panel.offset_right = 230.0
	_toast_panel.offset_top = 160.0
	_toast_panel.offset_bottom = 198.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.08, 0.14, 0.92), Color(0.55, 0.92, 0.80, 0.6), 8, 1))
	_hud_root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_panel.add_child(_toast_lbl)

	# --- GÓC TRÊN PHẢI: MINIMAP & NÚT VỀ THÔN / ÂM THANH ---
	var tr_panel := PanelContainer.new()
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -210.0
	tr_panel.offset_right = -14.0
	tr_panel.offset_top = 14.0
	tr_panel.offset_bottom = 256.0
	tr_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.92), Color(0.88, 0.72, 0.35, 0.7), 10, 2))
	_hud_root.add_child(tr_panel)

	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 6)
	tr_panel.add_child(tr_vb)

	_map_title_lbl = Label.new()
	_map_title_lbl.text = "Tân Thủ Thôn"
	_map_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_title_lbl.add_theme_font_size_override("font_size", 13)
	_map_title_lbl.add_theme_color_override("font_color", Color(0.52, 1.0, 0.84))
	tr_vb.add_child(_map_title_lbl)

	var minimap := Control.new()
	minimap.set_script(MinimapScript)
	minimap.custom_minimum_size = Vector2(164.0, 164.0)
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr_vb.add_child(minimap)

	var mm_btns := HBoxContainer.new()
	mm_btns.add_theme_constant_override("separation", 4)
	tr_vb.add_child(mm_btns)

	var town_btn := Button.new()
	town_btn.text = "🏮 Về Thôn"
	town_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	town_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(town_btn)
	town_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		GameManager.travel_to_map("tan_thu_thon")
	)
	mm_btns.add_child(town_btn)

	_sound_btn = Button.new()
	_sound_btn.text = "🔊"
	_sound_btn.tooltip_text = "Bật / Tắt Âm Thanh"
	_sound_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(_sound_btn)
	_sound_btn.pressed.connect(func() -> void:
		var on := AudioManager.toggle_sound()
		_sound_btn.text = "🔊" if on else "🔇"
	)
	mm_btns.add_child(_sound_btn)

	# --- BÊN PHẢI GIỮA: BẢNG THEO DÕI NHIỆM VỤ TRỰC TIẾP ---
	var qt_panel := PanelContainer.new()
	qt_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qt_panel.offset_left = -280.0
	qt_panel.offset_right = -14.0
	qt_panel.offset_top = 274.0
	qt_panel.offset_bottom = 480.0
	qt_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	qt_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.88), Color(0.88, 0.72, 0.35, 0.55), 9, 1))
	_hud_root.add_child(qt_panel)

	var qt_outer := VBoxContainer.new()
	qt_outer.add_theme_constant_override("separation", 6)
	qt_panel.add_child(qt_outer)

	var qt_hdr_hb := HBoxContainer.new()
	qt_outer.add_child(qt_hdr_hb)
	var qt_lbl := Label.new()
	qt_lbl.text = "📜 NHIỆM VỤ"
	qt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qt_lbl.add_theme_font_size_override("font_size", 14)
	qt_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	qt_hdr_hb.add_child(qt_lbl)

	var qt_open_btn := Button.new()
	qt_open_btn.text = "Mở (J)"
	qt_open_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(qt_open_btn)
	qt_open_btn.pressed.connect(func() -> void: open_window("quests"))
	qt_hdr_hb.add_child(qt_open_btn)

	var qt_scroll := ScrollContainer.new()
	qt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qt_outer.add_child(qt_scroll)

	# Nút thu gọn / mở rộng khung nhiệm vụ để không che bản đồ
	var qt_fold_btn := Button.new()
	qt_fold_btn.text = "▲ Thu gọn"
	qt_fold_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(qt_fold_btn)
	qt_fold_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		qt_scroll.visible = not qt_scroll.visible
		qt_fold_btn.text = "▲ Thu gọn" if qt_scroll.visible else "▼ Mở rộng"
		qt_panel.offset_bottom = 480.0 if qt_scroll.visible else 274.0 + 44.0
	)
	qt_hdr_hb.add_child(qt_fold_btn)
	_quest_fold_btn = qt_fold_btn

	_quest_tracker_vbox = VBoxContainer.new()
	_quest_tracker_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_tracker_vbox.add_theme_constant_override("separation", 6)
	qt_scroll.add_child(_quest_tracker_vbox)

	# --- GÓC DƯỚI TRÁI: NHẬT KÝ CHIẾN ĐẤU & HƯỚNG DẪN CLICK-TO-MOVE ---
	var log_panel := PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	log_panel.offset_left = 14.0
	log_panel.offset_right = 374.0
	log_panel.offset_top = -156.0
	log_panel.offset_bottom = -14.0
	log_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.04, 0.05, 0.09, 0.86), Color(0.75, 0.65, 0.38, 0.45), 9, 1))
	_hud_root.add_child(log_panel)

	var log_vb := VBoxContainer.new()
	log_vb.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_vb)

	_combat_log_rtl = RichTextLabel.new()
	_combat_log_rtl.bbcode_enabled = true
	_combat_log_rtl.scroll_following = true
	_combat_log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat_log_rtl.add_theme_font_size_override("normal_font_size", 12)
	log_vb.add_child(_combat_log_rtl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Chuột Trái: Đi/Bắn/NPC · Phải/1-4: Kỹ năng · Q/E: Đan · T: Auto"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.82, 0.78))
	log_vb.add_child(hint_lbl)

	# --- GIỮA DƯỚI: THANH KỸ NĂNG 1-4, ĐAN DƯỢC Q/E, AUTO (T) & THANH EXP ---
	var act_panel := PanelContainer.new()
	act_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	act_panel.offset_left = -336.0
	act_panel.offset_right = 336.0
	act_panel.offset_top = -114.0
	act_panel.offset_bottom = -14.0
	act_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	act_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	act_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.94), Color(0.92, 0.75, 0.36, 0.8), 11, 2))
	_hud_root.add_child(act_panel)

	var act_vb := VBoxContainer.new()
	act_vb.add_theme_constant_override("separation", 6)
	act_panel.add_child(act_vb)

	var sk_hb := HBoxContainer.new()
	sk_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sk_hb.add_theme_constant_override("separation", 6)
	act_vb.add_child(sk_hb)

	_skill_buttons.clear()
	_skill_icon_rects.clear()
	_skill_cd_overlays.clear()
	_skill_cd_labels.clear()
	for idx in range(4):
		var sbtn := Button.new()
		sbtn.custom_minimum_size = Vector2(64.0, 60.0)
		UIThemeHelper.style_button(sbtn, Color(0.08, 0.10, 0.16, 0.96), Color(0.92, 0.76, 0.38, 0.85))
		var slot_capture := idx
		sbtn.pressed.connect(func() -> void:
			if GameManager.player_node != null and GameManager.player_node.has_method("cast_skill_slot"):
				var aim: Vector2 = GameManager.player_node.call("_get_smart_aim_position")
				GameManager.player_node.call("cast_skill_slot", slot_capture, aim)
		)
		sk_hb.add_child(sbtn)
		_skill_buttons.append(sbtn)

		var ic_rect := TextureRect.new()
		ic_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic_rect.offset_left = 3.0
		ic_rect.offset_top = 3.0
		ic_rect.offset_right = -3.0
		ic_rect.offset_bottom = -3.0
		ic_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ic_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sbtn.add_child(ic_rect)
		_skill_icon_rects.append(ic_rect)

		var cd_ov := ColorRect.new()
		cd_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_ov.offset_left = 3.0
		cd_ov.offset_top = 3.0
		cd_ov.offset_right = -3.0
		cd_ov.offset_bottom = -3.0
		cd_ov.color = Color(0.02, 0.03, 0.06, 0.68)
		cd_ov.visible = false
		cd_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sbtn.add_child(cd_ov)
		_skill_cd_overlays.append(cd_ov)

		var hk_lbl := Label.new()
		hk_lbl.text = "[%d]" % (idx + 1)
		hk_lbl.position = Vector2(5.0, 2.0)
		hk_lbl.add_theme_font_size_override("font_size", 12)
		hk_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68))
		hk_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
		hk_lbl.add_theme_constant_override("outline_size", 4)
		hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sbtn.add_child(hk_lbl)

		var cd_lbl := Label.new()
		cd_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cd_lbl.offset_top = -17.0
		cd_lbl.offset_bottom = -2.0
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.add_theme_font_size_override("font_size", 12)
		cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		cd_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
		cd_lbl.add_theme_constant_override("outline_size", 4)
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sbtn.add_child(cd_lbl)
		_skill_cd_labels.append(cd_lbl)

	_hp_pot_btn = Button.new()
	_hp_pot_btn.custom_minimum_size = Vector2(92.0, 58.0)
	_hp_pot_btn.icon = DataManager.get_item_icon("hp_potion_s")
	_hp_pot_btn.expand_icon = true
	_hp_pot_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(_hp_pot_btn, Color(0.26, 0.10, 0.14, 0.95), Color(1.0, 0.45, 0.55, 0.7))
	_hp_pot_btn.pressed.connect(func() -> void: InventoryManager.use_potion(true))
	sk_hb.add_child(_hp_pot_btn)

	_mp_pot_btn = Button.new()
	_mp_pot_btn.custom_minimum_size = Vector2(92.0, 58.0)
	_mp_pot_btn.icon = DataManager.get_item_icon("mp_potion_s")
	_mp_pot_btn.expand_icon = true
	_mp_pot_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(_mp_pot_btn, Color(0.10, 0.18, 0.32, 0.95), Color(0.45, 0.75, 1.0, 0.7))
	_mp_pot_btn.pressed.connect(func() -> void: InventoryManager.use_potion(false))
	sk_hb.add_child(_mp_pot_btn)

	_auto_btn = Button.new()
	_auto_btn.custom_minimum_size = Vector2(82.0, 58.0)
	_auto_btn.text = "⚔ AUTO\n[T] TẮT"
	_auto_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(_auto_btn)
	_auto_btn.pressed.connect(func() -> void: GameManager.toggle_auto_combat())
	sk_hb.add_child(_auto_btn)

	var exp_wrap := Control.new()
	exp_wrap.custom_minimum_size = Vector2(0.0, 14.0)
	act_vb.add_child(exp_wrap)
	_exp_bar = UIThemeHelper.make_bar(Color(0.32, 0.88, 0.64), 14.0)
	_exp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	exp_wrap.add_child(_exp_bar)
	_exp_lbl = Label.new()
	_exp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exp_lbl.add_theme_font_size_override("font_size", 12)
	exp_wrap.add_child(_exp_lbl)

	# --- GÓC DƯỚI PHẢI: CỤM NÚT MỞ 8 CỬA SỔ HỆ THỐNG ---
	var nav_panel := PanelContainer.new()
	nav_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nav_panel.offset_left = -290.0
	nav_panel.offset_right = -14.0
	nav_panel.offset_top = -170.0
	nav_panel.offset_bottom = -14.0
	nav_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	nav_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	nav_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.92), Color(0.88, 0.72, 0.35, 0.65), 10, 1))
	_hud_root.add_child(nav_panel)

	var nav_grid := GridContainer.new()
	nav_grid.columns = 2
	nav_grid.add_theme_constant_override("h_separation", 5)
	nav_grid.add_theme_constant_override("v_separation", 5)
	nav_panel.add_child(nav_grid)

	var nav_defs: Array = [
		["char", "🎒 Túi Đồ (I)"],
		["forge", "🔨 Lò Rèn (G)"],
		["skills", "⚡ Kỹ Năng (K)"],
		["cultivation", "☯ Tu Luyện (U)"],
		["pets", "🐾 Linh Thú (P)"],
		["quests", "📜 Nhiệm Vụ (J)"],
		["shop", "🏪 Thương Hội (B)"],
		["map", "🗺 Bản Đồ (M)"],
		["system", "⚙ Hệ Thống (ESC)"]
	]
	for nd in nav_defs:
		var nb := Button.new()
		nb.text = str(nd[1])
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		nb.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(nb)
		var tid := str(nd[0])
		nb.pressed.connect(func() -> void:
			AudioManager.play_sfx("click")
			_toggle_tab(tid)
		)
		nav_grid.add_child(nb)
		_nav_btns[tid] = nb
		_nav_labels[tid] = str(nd[1])

# ==============================================================================
# 3. CẬP NHẬT DỮ LIỆU HUD THEO TÍN HIỆU EVENTBUS
# ==============================================================================
func refresh_all_hud() -> void:
	_on_player_stats_changed()
	_on_player_vitals_changed(PlayerManager.hp, float(PlayerManager.stats["max_hp"]), PlayerManager.mp, float(PlayerManager.stats["max_mp"]))
	_on_player_exp_changed(PlayerManager.level, PlayerManager.exp_val, DataManager.get_exp_needed(PlayerManager.level))
	_on_currency_changed(PlayerManager.gold, PlayerManager.spirit_stones)
	_refresh_skill_bar()
	_refresh_potion_buttons()
	_refresh_quest_tracker()
	_on_auto_mode_toggled(GameManager.auto_combat)
	var mdata := DataManager.get_map_data(GameManager.current_map_id)
	_on_map_changed(GameManager.current_map_id, mdata)

func _on_player_stats_changed() -> void:
	var hname := str(PlayerManager.profile.get("name", "Thanh Ngọc"))
	_hero_name_lbl.text = "%s · Cấp %d" % [hname, PlayerManager.level]
	_realm_lbl.text = "☯ %s" % PlayerManager.get_realm_display_name()
	_power_lbl.text = "⚜ Chiến Lực: %d" % int(PlayerManager.stats.get("combat_power", 120))
	var unspent := PlayerManager.stat_points + PlayerManager.skill_points
	_unspent_btn.visible = unspent > 0
	if unspent > 0:
		_unspent_btn.text = "+%d Điểm!" % unspent
	refresh_nav_badges()
	if _modal_backdrop.visible and _current_tab in ["char", "cultivation"]:
		_render_current_tab()

func _on_player_vitals_changed(hp_val: float, max_hp: float, mp_val: float, max_mp: float) -> void:
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = clampf(hp_val, 0.0, max_hp)
	_hp_lbl.text = "HP: %d / %d" % [int(round(hp_val)), int(round(max_hp))]

	_mp_bar.max_value = maxf(1.0, max_mp)
	_mp_bar.value = clampf(mp_val, 0.0, max_mp)
	_mp_lbl.text = "MP: %d / %d" % [int(round(mp_val)), int(round(max_mp))]

func _on_player_exp_changed(lv: int, exp_v: int, exp_need: int) -> void:
	_hero_name_lbl.text = "%s · Cấp %d" % [str(PlayerManager.profile.get("name", "Thanh Ngọc")), lv]
	_exp_bar.max_value = maxf(1.0, float(exp_need))
	_exp_bar.value = clampf(float(exp_v), 0.0, float(exp_need))
	var pct := int(round(float(exp_v) * 100.0 / maxf(1.0, float(exp_need))))
	_exp_lbl.text = "Kinh Nghiệm Cấp %d: %d / %d (%d%%)" % [lv, exp_v, exp_need, pct]

func _on_currency_changed(gold_val: int, stones_val: int) -> void:
	if _gold_lbl != null:
		_gold_lbl.text = "%d Vàng" % gold_val
	if _stone_lbl != null:
		_stone_lbl.text = "%d Linh Thạch" % stones_val
	if _modal_gold_lbl != null:
		_modal_gold_lbl.text = "%d Vàng" % gold_val
	if _modal_stone_lbl != null:
		_modal_stone_lbl.text = "%d Linh Thạch" % stones_val

func _on_inventory_or_equip_changed() -> void:
	_refresh_potion_buttons()
	if _modal_backdrop.visible and _current_tab in ["char", "forge", "shop"]:
		_render_current_tab()

func _on_skills_changed() -> void:
	_refresh_skill_bar()
	_on_player_stats_changed()
	refresh_nav_badges()
	if _modal_backdrop.visible and _current_tab == "skills":
		_render_current_tab()

func _on_cultivation_changed() -> void:
	_on_player_stats_changed()
	if _modal_backdrop.visible and _current_tab == "cultivation":
		_render_current_tab()

## Chấm đỏ nhắc việc trên các nút menu: còn điểm tiềm năng, điểm kỹ năng dùng được, nhiệm vụ chờ nhận thưởng.
func get_pending_reminders() -> Dictionary:
	var can_skill := PlayerManager.skill_points > 0 and PlayerManager.has_upgradable_skill()
	var claimable := 0
	for qid in QuestManager.active_quests.keys():
		if bool(QuestManager.active_quests[qid].get("completed", false)):
			claimable += 1
	return { "char": PlayerManager.stat_points > 0, "skills": can_skill, "quests": claimable > 0 }

func refresh_nav_badges() -> void:
	if _nav_btns.is_empty():
		return
	var rem := get_pending_reminders()
	for tid in _nav_btns.keys():
		var b: Button = _nav_btns[tid]
		var on := bool(rem.get(tid, false))
		b.text = ("🔴 " if on else "") + str(_nav_labels[tid])
		b.set_meta("badge_on", on)
		if not on:
			b.modulate = Color.WHITE

func _pulse_nav_badges(delta: float) -> void:
	# Nút có việc chờ nhấp nháy nhẹ cho người chơi để ý
	_badge_t += delta
	var pulse := 0.78 + 0.22 * sin(_badge_t * 5.0)
	for tid in _nav_btns.keys():
		var b: Button = _nav_btns[tid]
		if bool(b.get_meta("badge_on", false)):
			b.modulate = Color(1.0, pulse, pulse)
	if _unspent_btn != null and _unspent_btn.visible:
		_unspent_btn.modulate = Color(1.0, 1.0, pulse)

func _on_quests_changed() -> void:
	_refresh_quest_tracker()
	refresh_nav_badges()
	if _modal_backdrop.visible and _current_tab == "quests":
		_render_current_tab()

func _on_map_changed(_map_id: String, map_data: Dictionary) -> void:
	_map_title_lbl.text = "%s (Cấp %s)" % [str(map_data.get("name", "Tân Thủ Thôn")), str(map_data.get("level_range", "1-10"))]
	if _modal_backdrop.visible and _current_tab == "map":
		_render_current_tab()

func _on_auto_mode_toggled(enabled: bool) -> void:
	if enabled:
		_auto_btn.text = "⚔ AUTO\n[T] BẬT"
		UIThemeHelper.style_button(_auto_btn, Color(0.10, 0.36, 0.24, 0.96), Color(0.45, 1.0, 0.78, 0.95))
	else:
		_auto_btn.text = "⚔ AUTO\n[T] TẮT"
		UIThemeHelper.style_button(_auto_btn)

func _on_boss_hp_updated(b_name: String, b_lv: int, hp_v: float, max_hp: float) -> void:
	_boss_panel.visible = true
	_boss_name_lbl.text = "👹 BOSS KHU VỰC: %s (Cấp %d)" % [b_name, b_lv]
	_boss_hp_bar.max_value = maxf(1.0, max_hp)
	_boss_hp_bar.value = clampf(hp_v, 0.0, max_hp)
	_boss_hp_lbl.text = "%d / %d (%d%%)" % [int(round(hp_v)), int(round(max_hp)), int(round(hp_v * 100.0 / maxf(1.0, max_hp)))]

func _on_boss_cleared() -> void:
	_boss_panel.visible = false

func show_banner(title: String, subtitle: String, col: Color) -> void:
	_banner_title_lbl.text = title
	_banner_title_lbl.add_theme_color_override("font_color", col)
	_banner_sub_lbl.text = subtitle
	_banner_panel.modulate.a = 1.0
	_banner_panel.visible = true
	_banner_timer = 3.2

func show_toast(message: String, col: Color) -> void:
	_toast_lbl.text = message
	_toast_lbl.add_theme_color_override("font_color", col)
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	_toast_timer = 2.5

func append_combat_log(bbcode: String) -> void:
	_log_lines.append(bbcode)
	if _log_lines.size() > 45:
		_log_lines.remove_at(0)
	if _combat_log_rtl != null:
		_combat_log_rtl.text = "\n".join(_log_lines)

func _refresh_skill_bar() -> void:
	var cls_data := DataManager.get_class_data(str(PlayerManager.profile.get("class_id", "archer")))
	var sk_ids: Array = cls_data.get("skills", [])
	for i in range(_skill_buttons.size()):
		var btn := _skill_buttons[i]
		if i >= sk_ids.size():
			btn.text = ""
			continue
		var sid := str(sk_ids[i])
		var sk := DataManager.get_skill_data(sid)
		var lv := int(PlayerManager.skill_levels.get(sid, 0))
		var sname := str(sk.get("name", sid))
		btn.text = ""
		if i < _skill_icon_rects.size():
			_skill_icon_rects[i].texture = DataManager.get_texture(str(sk.get("icon", "")))
			_skill_icon_rects[i].modulate = Color.WHITE if lv > 0 else Color(0.55, 0.58, 0.65, 0.75)
		var mult_pct := int(round(CombatManager.get_skill_damage_mult(sid, maxi(1, lv)) * 100.0))
		var cd_val := CombatManager.get_skill_cooldown(sid, maxi(1, lv))
		btn.tooltip_text = "[Phím %d] %s (Cấp %d)\nNội lực: %d | Hồi chiêu: %.1fs | Uy lực: %d%% ATK\n%s" % [
			i + 1, sname, lv, int(sk.get("mp_cost", 0)), cd_val, mult_pct, str(sk.get("desc", ""))
		]

func _update_skill_cooldown_labels() -> void:
	if GameManager.player_node == null:
		return
	var cds: Dictionary = GameManager.player_node.get("skill_cooldowns") if GameManager.player_node.get("skill_cooldowns") != null else {}
	var cls_data := DataManager.get_class_data(str(PlayerManager.profile.get("class_id", "archer")))
	var sk_ids: Array = cls_data.get("skills", [])
	for i in range(_skill_cd_labels.size()):
		if i >= sk_ids.size():
			continue
		var sid := str(sk_ids[i])
		var lv := int(PlayerManager.skill_levels.get(sid, 0))
		var rem := float(cds.get(sid, 0.0))
		var ov: ColorRect = _skill_cd_overlays[i] if i < _skill_cd_overlays.size() else null
		if lv <= 0:
			_skill_cd_labels[i].text = "Khóa"
			if ov != null:
				ov.visible = true
				ov.offset_top = 3.0
		elif rem > 0.05:
			_skill_cd_labels[i].text = "%.1fs" % rem
			if ov != null:
				var max_cd := maxf(0.2, CombatManager.get_skill_cooldown(sid, lv))
				var ratio := clampf(rem / max_cd, 0.0, 1.0)
				ov.visible = true
				ov.offset_top = 3.0 + (1.0 - ratio) * 54.0
		else:
			_skill_cd_labels[i].text = "Lv.%d" % lv
			if ov != null:
				ov.visible = false

func _refresh_potion_buttons() -> void:
	var hp_cnt := InventoryManager.get_item_count("hp_potion_s")
	var mp_cnt := InventoryManager.get_item_count("mp_potion_s")
	_hp_pot_btn.text = "[Q]\nHP x%d" % hp_cnt
	_mp_pot_btn.text = "[E]\nMP x%d" % mp_cnt

func _refresh_quest_tracker() -> void:
	_clear_children(_quest_tracker_vbox)
	if QuestManager.active_quests.is_empty():
		var done_lbl := Label.new()
		done_lbl.text = "Đã hoàn thành mọi nhiệm vụ hiện tại!"
		done_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		done_lbl.add_theme_font_size_override("font_size", 13)
		_quest_tracker_vbox.add_child(done_lbl)
		return

	for qid in QuestManager.active_quests.keys():
		var st: Dictionary = QuestManager.active_quests[qid]
		var qdef: Dictionary = QuestManager.get_quest_def(str(qid))
		var goal := int(qdef.get("goal", 1))
		var prog := int(st.get("progress", 0))
		var done := bool(st.get("completed", false))

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		_quest_tracker_vbox.add_child(box)

		var qlbl := Label.new()
		qlbl.text = "• %s (%d/%d)" % [str(qdef.get("name", "")), prog, goal]
		qlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qlbl.add_theme_font_size_override("font_size", 13)
		qlbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.78) if done else Color(0.92, 0.90, 0.84))
		box.add_child(qlbl)

		if done:
			var cbtn := Button.new()
			cbtn.text = "🎁 Nhận Thưởng Ngay"
			cbtn.add_theme_font_size_override("font_size", 13)
			UIThemeHelper.style_gold_button(cbtn)
			var qid_cap := str(qid)
			cbtn.pressed.connect(func() -> void: QuestManager.claim_quest_reward(qid_cap))
			box.add_child(cbtn)

# ==============================================================================
# 4. CỬA SỔ ĐA NĂNG 8 PHÂN HỆ (MODAL WINDOW)
# ==============================================================================
func _build_modal_window() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.visible = false
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.02, 0.05, 0.68)
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(1140.0, 665.0)
	_modal_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.97), Color(0.94, 0.76, 0.38, 0.9), 12, 2))
	center.add_child(_modal_panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_modal_panel.add_child(root_vb)

	# Thanh tiêu đề & tiền tệ
	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr_hb)

	_modal_title_lbl = Label.new()
	_modal_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_title_lbl.add_theme_font_size_override("font_size", 20)
	_modal_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	hdr_hb.add_child(_modal_title_lbl)

	hdr_hb.add_child(UIThemeHelper.make_inline_icon(DataManager.get_item_icon("gold"), 22.0))
	_modal_gold_lbl = Label.new()
	_modal_gold_lbl.add_theme_font_size_override("font_size", 14)
	_modal_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50))
	hdr_hb.add_child(_modal_gold_lbl)

	hdr_hb.add_child(UIThemeHelper.make_inline_icon(DataManager.get_item_icon("spirit_stone"), 22.0))
	_modal_stone_lbl = Label.new()
	_modal_stone_lbl.add_theme_font_size_override("font_size", 14)
	_modal_stone_lbl.add_theme_color_override("font_color", Color(0.48, 0.98, 0.88))
	hdr_hb.add_child(_modal_stone_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕ Đóng [ESC]"
	UIThemeHelper.style_button(close_btn, Color(0.30, 0.10, 0.14, 0.95), Color(1.0, 0.5, 0.5, 0.7))
	close_btn.pressed.connect(close_window)
	hdr_hb.add_child(close_btn)

	# Hàng nút chuyển 8 Tab
	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 5)
	root_vb.add_child(tab_hb)

	_tab_buttons.clear()
	for tid in TAB_ORDER:
		var tb := Button.new()
		tb.text = str(TAB_TITLES.get(tid, tid))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(tb)
		var tab_cap := tid
		tb.pressed.connect(func() -> void:
			AudioManager.play_sfx("click")
			open_window(tab_cap)
		)
		tab_hb.add_child(tb)
		_tab_buttons[tid] = tb

	var sep := HSeparator.new()
	root_vb.add_child(sep)

	var body_scroll := ScrollContainer.new()
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(body_scroll)

	_modal_content_vbox = VBoxContainer.new()
	_modal_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content_vbox.add_theme_constant_override("separation", 10)
	body_scroll.add_child(_modal_content_vbox)

func _toggle_tab(tab_id: String) -> void:
	if _modal_backdrop.visible and _current_tab == tab_id:
		close_window()
	else:
		open_window(tab_id)

func open_window(tab_id: String) -> void:
	if not TAB_TITLES.has(tab_id):
		tab_id = "char"
	_npc_backdrop.visible = false
	if tab_id != _current_tab or not _modal_backdrop.visible:
		PetTabUI.pending_release_uid = "" # đổi tab / mở lại thì hủy lượt "bấm lần nữa để thả"
	_current_tab = tab_id
	_modal_title_lbl.text = str(TAB_TITLES[tab_id])
	_modal_gold_lbl.text = "%d Vàng" % PlayerManager.gold
	_modal_stone_lbl.text = "%d Linh Thạch" % PlayerManager.spirit_stones

	for tid in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid]
		if tid == tab_id:
			UIThemeHelper.style_gold_button(btn)
		else:
			UIThemeHelper.style_button(btn)

	_modal_backdrop.visible = true
	_modal_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_modal_panel, "modulate:a", 1.0, 0.14)
	_render_current_tab()

func close_window() -> void:
	AudioManager.play_sfx("click")
	PetTabUI.pending_release_uid = ""
	_modal_backdrop.visible = false

func _render_current_tab() -> void:
	_clear_children(_modal_content_vbox)
	match _current_tab:
		"char":
			_render_tab_character_and_bag()
		"forge":
			_render_tab_forge()
		"skills":
			_render_tab_skills()
		"cultivation":
			_render_tab_cultivation()
		"pets":
			PetTabUI.render(self, _modal_content_vbox)
		"quests":
			_render_tab_quests()
		"shop":
			_render_tab_shop()
		"map":
			_render_tab_map()
		"system":
			_render_tab_system()

# --- TAB 1: NHÂN VẬT, 10 CHỈ SỐ, 9 Ô TRANG BỊ & TÚI ĐỒ ---
func _render_tab_character_and_bag() -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_modal_content_vbox.add_child(cols)

	# CỘT TRÁI: 10 Chỉ Số + Tiềm Năng + 9 Ô Trang Bị Đang Mặc
	var left_vb := VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(440.0, 0.0)
	left_vb.add_theme_constant_override("separation", 10)
	cols.add_child(left_vb)

	var st_card := PanelContainer.new()
	st_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	left_vb.add_child(st_card)
	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 6)
	st_card.add_child(st_vb)

	var st := PlayerManager.stats
	var st_hdr := Label.new()
	st_hdr.text = "⚔ CHỈ SỐ CHIẾN ĐẤU (%s · Chiến Lực %d)" % [PlayerManager.get_realm_display_name(), int(st["combat_power"])]
	st_hdr.add_theme_font_size_override("font_size", 14)
	st_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	st_vb.add_child(st_hdr)

	var st_grid := GridContainer.new()
	st_grid.columns = 2
	st_grid.add_theme_constant_override("h_separation", 16)
	st_grid.add_theme_constant_override("v_separation", 4)
	st_vb.add_child(st_grid)

	var stat_lines: Array[String] = [
		"♥ Sinh lực (HP): %d" % int(st["max_hp"]),
		"💧 Nội lực (MP): %d" % int(st["max_mp"]),
		"⚔ Công kích (ATK): %d" % int(st["atk"]),
		"🛡 Phòng thủ (DEF): %d" % int(st["def"]),
		"💥 Chí mạng: %.1f%%" % float(st["crit"]),
		"🔥 ST Chí mạng: %d%%" % int(st["crit_dmg"]),
		"🏹 Tốc độ đánh: %.2f/s" % float(st["aspd"]),
		"👟 Tốc độ chạy: %d" % int(st["move_speed"]),
		"🎯 Chính xác: %.1f%%" % float(st["accuracy"]),
		"🍃 Né tránh: %.1f%%" % float(st["evasion"])
	]
	for line in stat_lines:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 13)
		st_grid.add_child(l)

	# Phân bổ điểm Tiềm Năng
	var alloc_hdr := Label.new()
	alloc_hdr.text = "✦ PHÂN BỔ TIỀM NĂNG (Còn %d điểm)" % PlayerManager.stat_points
	alloc_hdr.add_theme_font_size_override("font_size", 14)
	alloc_hdr.add_theme_color_override("font_color", Color(0.48, 1.0, 0.82))
	st_vb.add_child(alloc_hdr)

	var attr_defs: Array = [
		["str", "Sức Mạnh (+2.5 ATK)"],
		["agi", "Thân Pháp (+Chí mạng, Tốc đánh, Né)"],
		["vit", "Thể Phách (+18 HP, +0.6 DEF)"],
		["spi", "Linh Lực (+10 MP, +1.2 ATK)"]
	]
	for ad in attr_defs:
		var akey := str(ad[0])
		var row := HBoxContainer.new()
		st_vb.add_child(row)
		var albl := Label.new()
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		albl.text = "%s: %d" % [str(ad[1]), int(PlayerManager.allocated_stats.get(akey, 0))]
		albl.add_theme_font_size_override("font_size", 13)
		row.add_child(albl)

		for add_n in [1, 5]:
			var abtn := Button.new()
			abtn.text = "+%d" % add_n
			abtn.disabled = PlayerManager.stat_points <= 0
			abtn.add_theme_font_size_override("font_size", 13)
			UIThemeHelper.style_button(abtn)
			var k_cap := akey
			var n_cap: int = add_n
			abtn.pressed.connect(func() -> void: PlayerManager.allocate_stat(k_cap, n_cap))
			row.add_child(abtn)

	# 9 Ô Trang Bị Đang Mặc (Lưới 3x3 Chuẩn RPG gọn đẹp)
	var eq_card := PanelContainer.new()
	eq_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	left_vb.add_child(eq_card)
	var eq_vb := VBoxContainer.new()
	eq_vb.add_theme_constant_override("separation", 8)
	eq_card.add_child(eq_vb)

	var eq_hdr := Label.new()
	eq_hdr.text = "🥋 9 Ô TRANG BỊ ĐANG MẶC (Click Rèn / Tháo)"
	eq_hdr.add_theme_font_size_override("font_size", 14)
	eq_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	eq_vb.add_child(eq_hdr)

	var eq_grid := GridContainer.new()
	eq_grid.columns = 3
	eq_grid.add_theme_constant_override("h_separation", 6)
	eq_grid.add_theme_constant_override("v_separation", 6)
	eq_vb.add_child(eq_grid)

	for s_def in DataManager.equipment_cfg.get("slots", []):
		var sid: String = str(s_def.get("id", "weapon"))
		var sname: String = str(s_def.get("name", "Vũ Khí"))
		var scard := PanelContainer.new()
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		if EquipmentManager.equipped.has(sid):
			var it: Dictionary = EquipmentManager.equipped[sid]
			var rar_col: Color = _get_rarity_color(int(it.get("rarity", 0)))
			scard.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.08, 0.14, 0.96), rar_col * Color(1, 1, 1, 0.65), 7, 1))
			scard.tooltip_text = _format_equip_details(it)
			eq_grid.add_child(scard)

			var cell_vb := VBoxContainer.new()
			cell_vb.add_theme_constant_override("separation", 4)
			scard.add_child(cell_vb)

			var top_hb2 := HBoxContainer.new()
			top_hb2.add_theme_constant_override("separation", 6)
			cell_vb.add_child(top_hb2)
			top_hb2.add_child(UIThemeHelper.make_icon_box(DataManager.get_equip_icon(it), 38.0, rar_col, false))

			var meta_lbl := Label.new()
			meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var enh_v: int = int(it.get("enh", 0))
			var enh_tag: String = " +%d" % enh_v if enh_v > 0 else ""
			meta_lbl.text = "%s%s\n⚜%d" % [sname, enh_tag, EquipmentManager.get_item_power(it)]
			meta_lbl.add_theme_font_size_override("font_size", 13)
			meta_lbl.add_theme_color_override("font_color", rar_col)
			top_hb2.add_child(meta_lbl)

			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 4)
			cell_vb.add_child(act_row)

			var fbtn := Button.new()
			fbtn.text = "🔨Rèn"
			fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fbtn.add_theme_font_size_override("font_size", 12)
			UIThemeHelper.style_button(fbtn)
			var uid_cap: String = str(it.get("uid", ""))
			fbtn.pressed.connect(func() -> void:
				_forge_selected_uid = uid_cap
				open_window("forge")
			)
			act_row.add_child(fbtn)

			var ubtn := Button.new()
			ubtn.text = "Tháo"
			ubtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ubtn.add_theme_font_size_override("font_size", 12)
			UIThemeHelper.style_button(ubtn)
			var slot_cap: String = sid
			ubtn.pressed.connect(func() -> void: EquipmentManager.unequip_slot(slot_cap))
			act_row.add_child(ubtn)
		else:
			scard.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.78), Color(0.45, 0.48, 0.56, 0.28), 7, 1))
			eq_grid.add_child(scard)
			var empty_hb := HBoxContainer.new()
			empty_hb.add_theme_constant_override("separation", 6)
			scard.add_child(empty_hb)
			var ghost_tex: Texture2D = DataManager.get_texture(DataManager.get_slot_sprite_path(sid, 1, 0))
			empty_hb.add_child(UIThemeHelper.make_icon_box(ghost_tex, 38.0, Color(0.5, 0.5, 0.6), true))
			var elbl := Label.new()
			elbl.text = "%s\n[Trống]" % sname
			elbl.add_theme_font_size_override("font_size", 13)
			elbl.add_theme_color_override("font_color", Color(0.56, 0.60, 0.68))
			empty_hb.add_child(elbl)

	# CỘT PHẢI: LƯỚI TÚI TRANG BỊ 48 Ô (8x6) + BẢNG ĐỐI CHIẾU SO SÁNH KÉP + LƯỚI ĐAN DƯỢC/NGỌC
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	cols.add_child(right_vb)

	var bag_hdr_hb := HBoxContainer.new()
	bag_hdr_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(bag_hdr_hb)

	var bag_lbl := Label.new()
	bag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_lbl.text = "🎒 LƯỚI TÚI TRANG BỊ (%d / %d) — Rê chuột so sánh · Chuột phải mặc nhanh" % [InventoryManager.equipment_bag.size(), InventoryManager.max_bag_slots]
	bag_lbl.add_theme_font_size_override("font_size", 14)
	bag_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	bag_hdr_hb.add_child(bag_lbl)

	var sort_btn := Button.new()
	sort_btn.text = "⇅ Sắp Xếp"
	sort_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(sort_btn)
	sort_btn.pressed.connect(func() -> void:
		_selected_bag_idx = 0
		InventoryManager.sort_equipment_bag()
	)
	bag_hdr_hb.add_child(sort_btn)

	var sell0_btn := Button.new()
	sell0_btn.text = "💰 Bán Trắng"
	sell0_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(sell0_btn)
	sell0_btn.pressed.connect(func() -> void:
		var res := InventoryManager.bulk_sell_up_to_rarity(0)
		show_toast("Đã bán %d đồ Phổ Thông (+%d Vàng)" % [int(res["count"]), int(res["gold"])], Color(1.0, 0.86, 0.4))
	)
	bag_hdr_hb.add_child(sell0_btn)

	var sell1_btn := Button.new()
	sell1_btn.text = "💰 Bán Trắng+Lục"
	sell1_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(sell1_btn)
	sell1_btn.pressed.connect(func() -> void:
		var res := InventoryManager.bulk_sell_up_to_rarity(1)
		show_toast("Đã bán %d trang bị (+%d Vàng)" % [int(res["count"]), int(res["gold"])], Color(1.0, 0.86, 0.4))
	)
	bag_hdr_hb.add_child(sell1_btn)

	# Bộ lọc túi trang bị
	var filter_hb := HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(filter_hb)
	for fpair in [["all", "Tất Cả (48 Ô)"], ["weapon", "Vũ Khí"], ["armor_group", "Giáp Trụ"], ["accessory", "Trang Sức & Pháp Bảo"]]:
		var fb := Button.new()
		var fid := str(fpair[0])
		fb.text = str(fpair[1])
		fb.add_theme_font_size_override("font_size", 13)
		if _bag_filter == fid:
			UIThemeHelper.style_gold_button(fb)
		else:
			UIThemeHelper.style_button(fb)
		fb.pressed.connect(func() -> void:
			_bag_filter = fid
			_render_current_tab()
		)
		filter_hb.add_child(fb)

	# Lưới 8 cột x 6 hàng = 48 Ô Vuông Trang Bị Chuẩn ARPG
	var grid_panel := PanelContainer.new()
	grid_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.05, 0.06, 0.11, 0.95), Color(0.85, 0.70, 0.35, 0.45), 8, 1))
	right_vb.add_child(grid_panel)

	var bag_grid := GridContainer.new()
	bag_grid.columns = 8
	bag_grid.add_theme_constant_override("h_separation", 6)
	bag_grid.add_theme_constant_override("v_separation", 6)
	grid_panel.add_child(bag_grid)

	var visible_indices: Array[int] = []
	for idx in range(InventoryManager.equipment_bag.size()):
		var it0: Dictionary = InventoryManager.equipment_bag[idx]
		var slot_id0 := str(it0.get("slot", "weapon"))
		if _bag_filter == "weapon" and slot_id0 != "weapon":
			continue
		if _bag_filter == "armor_group" and not (slot_id0 in ["helmet", "armor", "pants", "boots"]):
			continue
		if _bag_filter == "accessory" and not (slot_id0 in ["ring", "necklace", "jade", "relic"]):
			continue
		visible_indices.append(idx)

	if not visible_indices.is_empty() and not (visible_indices.has(_selected_bag_idx)):
		_selected_bag_idx = visible_indices[0]

	var total_cells: int = InventoryManager.max_bag_slots if _bag_filter == "all" else maxi(16, int(ceil(float(visible_indices.size()) / 8.0)) * 8)
	for cell_i in range(total_cells):
		if cell_i < visible_indices.size():
			var real_idx: int = visible_indices[cell_i]
			var it: Dictionary = InventoryManager.equipment_bag[real_idx]
			var rar_col2: Color = _get_rarity_color(int(it.get("rarity", 0)))
			var is_sel_cell: bool = (real_idx == _selected_bag_idx)

			var slot_btn := Button.new()
			slot_btn.custom_minimum_size = Vector2(68.0, 62.0)
			var cell_bg := Color(0.14, 0.16, 0.26, 0.98) if is_sel_cell else Color(0.07, 0.08, 0.14, 0.96)
			var cell_brd := Color(1.0, 0.94, 0.52, 1.0) if is_sel_cell else rar_col2
			UIThemeHelper.style_button(slot_btn, cell_bg, cell_brd)
			slot_btn.tooltip_text = _format_equip_details(it)
			bag_grid.add_child(slot_btn)

			var tex_r := TextureRect.new()
			tex_r.set_anchors_preset(Control.PRESET_FULL_RECT)
			tex_r.offset_left = 5.0
			tex_r.offset_top = 5.0
			tex_r.offset_right = -5.0
			tex_r.offset_bottom = -5.0
			tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_r.texture = DataManager.get_equip_icon(it)
			tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(tex_r)

			# Huy hiệu so sánh Chiến Lực (▲ xanh lá) hoặc Khóa (🔒)
			var slot_id := str(it.get("slot", "weapon"))
			var pwr := EquipmentManager.get_item_power(it)
			var cur_eq: Dictionary = EquipmentManager.equipped.get(slot_id, {})
			var cur_pwr := EquipmentManager.get_item_power(cur_eq) if not cur_eq.is_empty() else 0
			var top_badge := Label.new()
			top_badge.position = Vector2(4.0, 2.0)
			top_badge.add_theme_font_size_override("font_size", 12)
			top_badge.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
			top_badge.add_theme_constant_override("outline_size", 3)
			top_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if bool(it.get("locked", false)):
				top_badge.text = "🔒"
			elif pwr > cur_pwr:
				top_badge.text = "▲"
				top_badge.add_theme_color_override("font_color", Color(0.38, 1.0, 0.62))
			slot_btn.add_child(top_badge)

			# Huy hiệu cấp Cường hóa (+1..+15) ở góc dưới phải
			var enh_val := int(it.get("enh", 0))
			var btm_badge := Label.new()
			btm_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			btm_badge.offset_left = -44.0
			btm_badge.offset_right = -4.0
			btm_badge.offset_top = -16.0
			btm_badge.offset_bottom = -2.0
			btm_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			btm_badge.add_theme_font_size_override("font_size", 12)
			btm_badge.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if enh_val > 0 else Color(0.82, 0.86, 0.92))
			btm_badge.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
			btm_badge.add_theme_constant_override("outline_size", 3)
			btm_badge.text = "+%d" % enh_val if enh_val > 0 else "Lv.%d" % int(it.get("req_lv", 1))
			btm_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(btm_badge)

			var idx_cap := real_idx
			slot_btn.mouse_entered.connect(func() -> void:
				if _selected_bag_idx != idx_cap:
					_selected_bag_idx = idx_cap
					_refresh_bag_comparison_panel()
			)
			slot_btn.pressed.connect(func() -> void:
				_selected_bag_idx = idx_cap
				_render_current_tab()
			)
			slot_btn.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed:
					var mb := ev as InputEventMouseButton
					if mb.button_index == MOUSE_BUTTON_RIGHT or mb.double_click:
						EquipmentManager.equip_from_bag(idx_cap)
			)
		else:
			var empty_slot := PanelContainer.new()
			empty_slot.custom_minimum_size = Vector2(68.0, 62.0)
			empty_slot.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.03, 0.04, 0.08, 0.72), Color(0.35, 0.38, 0.48, 0.22), 6, 1))
			bag_grid.add_child(empty_slot)

	# Bảng Đối Chiếu So Sánh Kép: [Đang Chọn Trong Túi] vs [Đang Mặc Cùng Vị Trí]
	_compare_hbox = HBoxContainer.new()
	_compare_hbox.add_theme_constant_override("separation", 10)
	right_vb.add_child(_compare_hbox)
	_refresh_bag_comparison_panel()

	# Lưới 2 cột cho Vật phẩm xếp chồng (Đan dược, Nguyên liệu, Ngọc, Cổ vật)
	var st_bag_card := PanelContainer.new()
	st_bag_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	right_vb.add_child(st_bag_card)
	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 6)
	st_bag_card.add_child(sb_vb)

	var sb_hdr := Label.new()
	sb_hdr.text = "🧪 ĐAN DƯỢC, NGUYÊN LIỆU, LINH NGỌC & CỔ VẬT XẾP CHỒNG"
	sb_hdr.add_theme_font_size_override("font_size", 14)
	sb_hdr.add_theme_color_override("font_color", Color(0.52, 1.0, 0.84))
	sb_vb.add_child(sb_hdr)

	var stack_grid := GridContainer.new()
	stack_grid.columns = 2
	stack_grid.add_theme_constant_override("h_separation", 10)
	stack_grid.add_theme_constant_override("v_separation", 6)
	sb_vb.add_child(stack_grid)

	for item_key in InventoryManager.stack_bag.keys():
		var cnt: int = InventoryManager.get_item_count(str(item_key))
		if cnt <= 0:
			continue
		var key_str: String = str(item_key)
		var scell := PanelContainer.new()
		scell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scell.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.07, 0.13, 0.92), Color(0.5, 0.55, 0.65, 0.35), 6, 1))
		stack_grid.add_child(scell)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		scell.add_child(row)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)

		if key_str.begins_with("gem_"):
			var gid_part: String = key_str.split(":")[0]
			var g_cfg: Dictionary = DataManager.equipment_cfg.get("gems", {}).get(gid_part, {})
			var g_col: Color = Color.from_string(str(g_cfg.get("color", "#c061ff")), Color(0.75, 0.86, 1.0))
			row.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon(key_str), 36.0, g_col, false))
			lbl.text = "%s × %d" % [InventoryManager.get_gem_display_name(key_str), cnt]
			lbl.add_theme_color_override("font_color", g_col.lightened(0.2))
			row.add_child(lbl)
			if cnt >= 3 and int(key_str.split(":")[1]) < 3:
				var fuse_btn := Button.new()
				fuse_btn.text = "✦3->1"
				fuse_btn.add_theme_font_size_override("font_size", 12)
				UIThemeHelper.style_gold_button(fuse_btn)
				fuse_btn.pressed.connect(func() -> void:
					if InventoryManager.fuse_gems(key_str):
						show_toast("Hợp thành ngọc bậc cao thành công!", Color(0.5, 1.0, 0.82))
				)
				row.add_child(fuse_btn)
		else:
			var idef: Dictionary = DataManager.get_item_def(key_str)
			var i_col: Color = Color.from_string(str(idef.get("color", "#9ef5c8")), Color(0.8, 0.85, 0.9))
			row.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon(key_str), 36.0, i_col, false))
			lbl.text = "%s × %d" % [str(idef.get("name", key_str)), cnt]
			scell.tooltip_text = str(idef.get("desc", ""))
			row.add_child(lbl)
			if key_str in ["hp_potion_s", "mp_potion_s"]:
				var ubtn := Button.new()
				ubtn.text = "Dùng"
				ubtn.add_theme_font_size_override("font_size", 12)
				UIThemeHelper.style_button(ubtn)
				var is_hp: bool = (key_str == "hp_potion_s")
				ubtn.pressed.connect(func() -> void: InventoryManager.use_potion(is_hp))
				row.add_child(ubtn)

func _refresh_bag_comparison_panel() -> void:
	if _compare_hbox == null or not is_instance_valid(_compare_hbox):
		return
	_clear_children(_compare_hbox)

	if InventoryManager.equipment_bag.is_empty() or _selected_bag_idx < 0 or _selected_bag_idx >= InventoryManager.equipment_bag.size():
		var tip_card := PanelContainer.new()
		tip_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.07, 0.08, 0.14, 0.94)))
		_compare_hbox.add_child(tip_card)
		var tip_lbl := Label.new()
		tip_lbl.text = "💡 Túi trang bị hiện đang trống — Hãy ra ngoài 4 cổng thôn săn yêu thú, mở Kỳ Ngộ Bảo Rương hoặc đánh Boss để thu thập Thần Khí!"
		tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_lbl.add_theme_font_size_override("font_size", 13)
		tip_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
		tip_card.add_child(tip_lbl)
		return

	var idx_sel: int = _selected_bag_idx
	var bag_it: Dictionary = InventoryManager.equipment_bag[idx_sel]
	var slot_id: String = str(bag_it.get("slot", "weapon"))
	var bag_rar_col: Color = _get_rarity_color(int(bag_it.get("rarity", 0)))
	var bag_pwr: int = EquipmentManager.get_item_power(bag_it)
	var eq_it: Dictionary = EquipmentManager.equipped.get(slot_id, {})
	var eq_pwr: int = EquipmentManager.get_item_power(eq_it) if not eq_it.is_empty() else 0
	var diff: int = bag_pwr - eq_pwr

	# 1. Thẻ Trái: Trang bị đang chọn trong túi
	var left_cmp := PanelContainer.new()
	left_cmp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_cmp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.10, 0.17, 0.97), bag_rar_col, 8, 2))
	_compare_hbox.add_child(left_cmp)

	var l_vb := VBoxContainer.new()
	l_vb.add_theme_constant_override("separation", 5)
	left_cmp.add_child(l_vb)

	var l_top := HBoxContainer.new()
	l_top.add_theme_constant_override("separation", 10)
	l_vb.add_child(l_top)
	l_top.add_child(UIThemeHelper.make_icon_box(DataManager.get_equip_icon(bag_it), 48.0, bag_rar_col, false))

	var l_title_vb := VBoxContainer.new()
	l_title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_top.add_child(l_title_vb)

	var tag_lbl := Label.new()
	var cmp_str := "▲ +%d Chiến lực" % diff if diff > 0 else ("▼ %d Chiến lực" % diff if diff < 0 else "= Ngang chiến lực")
	tag_lbl.text = "[ĐANG CHỌN TRONG TÚI] · %s" % cmp_str
	tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.72) if diff >= 0 else Color(1.0, 0.52, 0.48))
	l_title_vb.add_child(tag_lbl)

	var name_lbl := Label.new()
	var lk_str := "🔒 " if bool(bag_it.get("locked", false)) else ""
	name_lbl.text = "%s%s (Cấp %d · ⚜%d)" % [lk_str, _format_equip_title(bag_it), int(bag_it.get("req_lv", 1)), bag_pwr]
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", bag_rar_col)
	l_title_vb.add_child(name_lbl)

	var l_stats := Label.new()
	l_stats.text = _format_equip_details_inline(bag_it)
	l_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_stats.add_theme_font_size_override("font_size", 13)
	l_stats.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	l_vb.add_child(l_stats)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 6)
	l_vb.add_child(act_hb)

	var eq_btn := Button.new()
	eq_btn.text = "⚔ Mặc Ngay"
	eq_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_gold_button(eq_btn)
	eq_btn.pressed.connect(func() -> void: EquipmentManager.equip_from_bag(idx_sel))
	act_hb.add_child(eq_btn)

	var fg_btn := Button.new()
	fg_btn.text = "🔨 Rèn / Ngọc"
	fg_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(fg_btn)
	var uid_cap2: String = str(bag_it.get("uid", ""))
	fg_btn.pressed.connect(func() -> void:
		_forge_selected_uid = uid_cap2
		open_window("forge")
	)
	act_hb.add_child(fg_btn)

	var lk_btn := Button.new()
	lk_btn.text = "🔓 Mở Khóa" if bool(bag_it.get("locked", false)) else "🔒 Khóa"
	lk_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(lk_btn)
	lk_btn.pressed.connect(func() -> void: InventoryManager.toggle_lock_equipment(idx_sel))
	act_hb.add_child(lk_btn)

	var sl_btn := Button.new()
	sl_btn.text = "💰 Bán +%d" % EquipmentManager.get_sell_price(bag_it)
	sl_btn.add_theme_font_size_override("font_size", 13)
	UIThemeHelper.style_button(sl_btn, Color(0.28, 0.14, 0.12, 0.95))
	sl_btn.pressed.connect(func() -> void: InventoryManager.sell_equipment(idx_sel))
	act_hb.add_child(sl_btn)

	# 2. Thẻ Phải: Trang bị đang mặc cùng vị trí để đối chiếu dòng phụ trực tiếp
	var right_cmp := PanelContainer.new()
	right_cmp.custom_minimum_size = Vector2(275.0, 0.0)
	var eq_rar_col: Color = _get_rarity_color(int(eq_it.get("rarity", 0))) if not eq_it.is_empty() else Color(0.45, 0.48, 0.56, 0.5)
	right_cmp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.07, 0.13, 0.96), eq_rar_col, 8, 1))
	_compare_hbox.add_child(right_cmp)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 5)
	right_cmp.add_child(r_vb)

	var r_tag := Label.new()
	r_tag.text = "[ĐANG MẶC — Ô %s]" % str(bag_it.get("slot_name", slot_id)).to_upper()
	r_tag.add_theme_font_size_override("font_size", 13)
	r_tag.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	r_vb.add_child(r_tag)

	if eq_it.is_empty():
		var empty_eq_lbl := Label.new()
		empty_eq_lbl.text = "Chưa mặc trang bị ở vị trí này.\nNhấn [⚔ Mặc Ngay] hoặc Chuột Phải vào ô đồ để trang bị!"
		empty_eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_eq_lbl.add_theme_font_size_override("font_size", 13)
		empty_eq_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
		r_vb.add_child(empty_eq_lbl)
	else:
		var r_top := HBoxContainer.new()
		r_top.add_theme_constant_override("separation", 8)
		r_vb.add_child(r_top)
		r_top.add_child(UIThemeHelper.make_icon_box(DataManager.get_equip_icon(eq_it), 42.0, eq_rar_col, false))

		var r_name := Label.new()
		r_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_name.text = "%s\nCấp %d · ⚜%d" % [_format_equip_title(eq_it), int(eq_it.get("req_lv", 1)), eq_pwr]
		r_name.add_theme_font_size_override("font_size", 13)
		r_name.add_theme_color_override("font_color", eq_rar_col)
		r_top.add_child(r_name)

		var r_stats := Label.new()
		r_stats.text = _format_equip_details_inline(eq_it)
		r_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_stats.add_theme_font_size_override("font_size", 13)
		r_stats.add_theme_color_override("font_color", Color(0.80, 0.85, 0.92))
		r_vb.add_child(r_stats)

# --- TAB 2: CƯỜNG HÓA & KHẢM / GHÉP NGỌC ---
func _render_tab_forge() -> void:
	var all_items: Array = []
	for sid in EquipmentManager.equipped.keys():
		all_items.append({ "equipped": true, "item": EquipmentManager.equipped[sid] })
	for it in InventoryManager.equipment_bag:
		all_items.append({ "equipped": false, "item": it })

	if all_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Chưa có trang bị nào để cường hóa hoặc khảm ngọc."
		_modal_content_vbox.add_child(empty_lbl)
		return

	var target_item: Dictionary = {}
	for entry in all_items:
		var d: Dictionary = entry["item"]
		if str(d.get("uid", "")) == _forge_selected_uid:
			target_item = d
			break
	if target_item.is_empty():
		target_item = all_items[0]["item"]
		_forge_selected_uid = str(target_item.get("uid", ""))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_modal_content_vbox.add_child(cols)

	# Danh sách chọn trang bị bên trái
	var list_vb := VBoxContainer.new()
	list_vb.custom_minimum_size = Vector2(390.0, 0.0)
	list_vb.add_theme_constant_override("separation", 6)
	cols.add_child(list_vb)

	var l_hdr := Label.new()
	l_hdr.text = "1. CHỌN TRANG BỊ CẦN TÔI LUYỆN"
	l_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	list_vb.add_child(l_hdr)

	for entry in all_items:
		var it: Dictionary = entry["item"]
		var is_eq: bool = bool(entry["equipped"])
		var uid: String = str(it.get("uid", ""))
		var row_hb := HBoxContainer.new()
		row_hb.add_theme_constant_override("separation", 6)
		list_vb.add_child(row_hb)

		row_hb.add_child(UIThemeHelper.make_icon_box(DataManager.get_equip_icon(it), 36.0, _get_rarity_color(int(it.get("rarity", 0))), false))

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tag := "[Đang Mặc] " if is_eq else "[Trong Túi] "
		btn.text = "%s%s (⚜%d)" % [tag, _format_equip_title(it), EquipmentManager.get_item_power(it)]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		if uid == _forge_selected_uid:
			UIThemeHelper.style_gold_button(btn)
		else:
			UIThemeHelper.style_button(btn)
		btn.pressed.connect(func() -> void:
			_forge_selected_uid = uid
			_render_current_tab()
		)
		row_hb.add_child(btn)

	# Khu vực Cường hóa & Khảm ngọc bên phải
	var work_vb := VBoxContainer.new()
	work_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work_vb.add_theme_constant_override("separation", 12)
	cols.add_child(work_vb)

	var enh_card := PanelContainer.new()
	enh_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.96)))
	work_vb.add_child(enh_card)
	var enh_vb := VBoxContainer.new()
	enh_vb.add_theme_constant_override("separation", 8)
	enh_card.add_child(enh_vb)

	var target_rar_col: Color = _get_rarity_color(int(target_item.get("rarity", 0)))
	var preview_hb := HBoxContainer.new()
	preview_hb.add_theme_constant_override("separation", 12)
	enh_vb.add_child(preview_hb)

	preview_hb.add_child(UIThemeHelper.make_icon_box(DataManager.get_equip_icon(target_item), 70.0, target_rar_col, false))

	var preview_text_vb := VBoxContainer.new()
	preview_text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_text_vb.add_theme_constant_override("separation", 4)
	preview_hb.add_child(preview_text_vb)

	var item_title := Label.new()
	item_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_title.text = "%s (Cấp yêu cầu %d · Chiến lực ⚜%d)" % [
		_format_equip_title(target_item), int(target_item.get("req_lv", 1)), EquipmentManager.get_item_power(target_item)
	]
	item_title.add_theme_font_size_override("font_size", 16)
	item_title.add_theme_color_override("font_color", target_rar_col)
	preview_text_vb.add_child(item_title)

	var det_lbl := Label.new()
	det_lbl.text = _format_equip_details(target_item)
	det_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_lbl.add_theme_font_size_override("font_size", 13)
	preview_text_vb.add_child(det_lbl)

	var req := EquipmentManager.get_enhance_requirement(target_item)
	var stones_owned := InventoryManager.get_item_count("enh_stone")
	if bool(req.get("maxed", false)):
		var m_lbl := Label.new()
		m_lbl.text = "✦ Trang bị này đã đạt đỉnh phong Cường Hóa +15!"
		m_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.82))
		enh_vb.add_child(m_lbl)
	else:
		var req_lbl := Label.new()
		req_lbl.text = "Chi phí lên +%d: 💰 %d Vàng  |  🔷 %d Đá Cường Hóa (Hiện có: %d)  |  Tỷ lệ thành công: %d%%\n(Thất bại không bị tụt cấp cường hóa)" % [
			int(target_item.get("enh", 0)) + 1, int(req["gold"]), int(req["stones"]), stones_owned, int(round(float(req["chance"]) * 100.0))
		]
		req_lbl.add_theme_font_size_override("font_size", 13)
		req_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
		enh_vb.add_child(req_lbl)

		var enh_btn := Button.new()
		enh_btn.text = "🔨 TÔI LUYỆN CƯỜNG HÓA (+10% Chỉ Số Chính)"
		enh_btn.custom_minimum_size = Vector2(0.0, 38.0)
		UIThemeHelper.style_gold_button(enh_btn)
		enh_btn.pressed.connect(func() -> void:
			var res := EquipmentManager.enhance_item(target_item)
			var col := Color(0.45, 1.0, 0.78) if bool(res.get("success", false)) else Color(1.0, 0.6, 0.45)
			show_toast(str(res.get("msg", "")), col)
			_render_current_tab()
		)
		enh_vb.add_child(enh_btn)

	# Khảm Ngọc & Hợp Thành Ngọc
	var gem_card := PanelContainer.new()
	gem_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.96)))
	work_vb.add_child(gem_card)
	var gem_vb := VBoxContainer.new()
	gem_vb.add_theme_constant_override("separation", 8)
	gem_card.add_child(gem_vb)

	var g_hdr := Label.new()
	var cur_gem: Dictionary = target_item.get("gem", {})
	var cur_gem_txt := "Chưa khảm"
	if not cur_gem.is_empty():
		cur_gem_txt = InventoryManager.get_gem_display_name("%s:%d" % [str(cur_gem.get("id", "")), int(cur_gem.get("tier", 0))])
	g_hdr.text = "💎 KHẢM NGỌC LINH KHÍ (Đang khảm: %s)" % cur_gem_txt
	g_hdr.add_theme_font_size_override("font_size", 14)
	g_hdr.add_theme_color_override("font_color", Color(0.52, 0.98, 0.86))
	gem_vb.add_child(g_hdr)

	var found_gem := false
	for k in InventoryManager.stack_bag.keys():
		var gkey := str(k)
		if not gkey.begins_with("gem_"):
			continue
		var cnt := InventoryManager.get_item_count(gkey)
		if cnt <= 0:
			continue
		found_gem = true
		var grow := HBoxContainer.new()
		grow.add_theme_constant_override("separation", 8)
		gem_vb.add_child(grow)

		var fg_gid: String = gkey.split(":")[0]
		var fg_gcfg: Dictionary = DataManager.equipment_cfg.get("gems", {}).get(fg_gid, {})
		var fg_gcol: Color = Color.from_string(str(fg_gcfg.get("color", "#c061ff")), Color(0.6, 0.85, 1.0))
		grow.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon(gkey), 38.0, fg_gcol, false))

		var glbl := Label.new()
		glbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		glbl.text = "%s (Đang có: %d)" % [InventoryManager.get_gem_display_name(gkey), cnt]
		glbl.add_theme_font_size_override("font_size", 13)
		grow.add_child(glbl)

		var sock_btn := Button.new()
		sock_btn.text = "Khảm Vào Trang Bị"
		sock_btn.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(sock_btn)
		sock_btn.pressed.connect(func() -> void:
			if EquipmentManager.socket_gem_into_item(target_item, gkey):
				show_toast("Đã khảm %s!" % InventoryManager.get_gem_display_name(gkey), Color(0.5, 1.0, 0.85))
				_render_current_tab()
		)
		grow.add_child(sock_btn)

		var tier_val := int(gkey.split(":")[1])
		if cnt >= 3 and tier_val < 3:
			var fbtn := Button.new()
			fbtn.text = "✦ Ghép 3 Viên Lên Cấp %d" % (tier_val + 2)
			fbtn.add_theme_font_size_override("font_size", 13)
			UIThemeHelper.style_gold_button(fbtn)
			fbtn.pressed.connect(func() -> void:
				if InventoryManager.fuse_gems(gkey):
					show_toast("Ghép ngọc thành công!", Color(1.0, 0.88, 0.45))
					_render_current_tab()
			)
			grow.add_child(fbtn)

	if not found_gem:
		var ng_lbl := Label.new()
		ng_lbl.text = "Trong túi chưa có Ngọc. Có thể săn Quái/Boss hoặc mua Ngọc Cấp 1 tại Thương Hội (B)."
		ng_lbl.add_theme_font_size_override("font_size", 13)
		ng_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84))
		gem_vb.add_child(ng_lbl)

# --- TAB 3: BÍ KÍP KỸ NĂNG CUNG THỦ ---
func _render_tab_skills() -> void:
	var hdr := Label.new()
	hdr.text = "⚡ BÍ KÍP CUNG ĐẠO — Điểm Kỹ Năng hiện có: %d" % PlayerManager.skill_points
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))
	_modal_content_vbox.add_child(hdr)

	var max_lv := int(DataManager.skills_cfg.get("max_skill_level", 10))
	for sid in ["basic_arrow", "pierce_arrow", "multi_arrow", "heaven_arrow_rain", "shadow_dash"]:
		var sk := DataManager.get_skill_data(sid)
		if sk.is_empty():
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
		_modal_content_vbox.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var sk_col: Color = Color.from_string(str(sk.get("color", "#7dff9b")), Color(0.6, 1.0, 0.8))
		var sk_tex: Texture2D = DataManager.get_texture(str(sk.get("icon", "")))
		hb.add_child(UIThemeHelper.make_icon_box(sk_tex, 64.0, sk_col, false))

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var is_basic: bool = (str(sid) == "basic_arrow")
		var cur_lv := 1 if is_basic else int(PlayerManager.skill_levels.get(sid, 0))
		var req_lv := int(sk.get("unlock_level", 1))

		var t_lbl := Label.new()
		t_lbl.text = "%s [Phím: %s] — %s" % [
			str(sk.get("name", sid)), str(sk.get("hotkey", "")),
			"Đòn đánh cơ bản" if is_basic else ("Cấp %d / %d (Mở khóa Cấp %d)" % [cur_lv, max_lv, req_lv])
		]
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", sk_col)
		vb.add_child(t_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(sk.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 13)
		vb.add_child(desc_lbl)

		var eff_lv := maxi(1, cur_lv)
		var mult_pct := int(round(CombatManager.get_skill_damage_mult(sid, eff_lv) * 100.0))
		var cd_val := CombatManager.get_skill_cooldown(sid, eff_lv)
		var stat_lbl := Label.new()
		stat_lbl.text = "Uy lực: %d%% Công kích   |   Nội lực: %d MP   |   Hồi chiêu: %.1f giây" % [
			mult_pct, int(sk.get("mp_cost", 0)), 0.0 if is_basic else cd_val
		]
		stat_lbl.add_theme_font_size_override("font_size", 13)
		stat_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.70))
		vb.add_child(stat_lbl)

		if not is_basic:
			var ubtn := Button.new()
			if cur_lv >= max_lv:
				ubtn.text = "Đã Đạt Đỉnh Phong"
				ubtn.disabled = true
			elif PlayerManager.level < req_lv:
				ubtn.text = "Cần Cấp %d" % req_lv
				ubtn.disabled = true
			else:
				ubtn.text = ("⚡ Lĩnh Ngộ (1 Điểm)" if cur_lv == 0 else "⬆ Nâng Lên Cấp %d" % (cur_lv + 1))
				ubtn.disabled = PlayerManager.skill_points <= 0
			ubtn.custom_minimum_size = Vector2(175.0, 42.0)
			UIThemeHelper.style_gold_button(ubtn)
			var sid_cap: String = str(sid)
			ubtn.pressed.connect(func() -> void:
				if PlayerManager.upgrade_skill(sid_cap):
					show_toast("Đã nâng cấp kỹ năng [%s]!" % str(sk.get("name", "")), Color(0.48, 1.0, 0.82))
			)
			hb.add_child(ubtn)

# --- TAB 4: TU LUYỆN CẢNH GIỚI, KINH MẠCH & TÂM PHÁP ---
func _render_tab_cultivation() -> void:
	# 1. Cảnh Giới Tiên Hiệp
	var r_card := PanelContainer.new()
	r_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.07, 0.10, 0.16, 0.96), Color(0.40, 0.98, 0.84, 0.75), 10, 2))
	_modal_content_vbox.add_child(r_card)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	r_card.add_child(r_vb)

	var r_title := Label.new()
	r_title.text = "☯ CẢNH GIỚI HIỆN TẠI: %s" % PlayerManager.get_realm_display_name()
	r_title.add_theme_font_size_override("font_size", 18)
	r_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.86))
	r_vb.add_child(r_title)

	var binfo := PlayerManager.get_breakthrough_info()
	if bool(binfo.get("maxed", false)):
		var ml := Label.new()
		ml.text = "Đạo hữu đã đạt tới đỉnh phong Hóa Thần Đại Viên Mãn!"
		r_vb.add_child(ml)
	else:
		var step_type := "ĐỘT PHÁ ĐẠI CẢNH GIỚI" if bool(binfo.get("is_major", false)) else "Đột phá tiểu tầng kế tiếp"
		var b_lbl := Label.new()
		b_lbl.text = "%s  |  Yêu cầu: Cấp %d  |  Tiêu hao: 💎 %d Linh Thạch  |  Tỷ lệ thành công: %d%% (Chúc phúc tích lũy: +%d%%)" % [
			step_type, int(binfo["req_level"]), int(binfo["stone_cost"]),
			int(round(float(binfo["chance"]) * 100.0)), int(round(PlayerManager.realm_pity * 100.0))
		]
		b_lbl.add_theme_font_size_override("font_size", 14)
		r_vb.add_child(b_lbl)

		var b_btn := Button.new()
		b_btn.text = "⚡ VẬN CÔNG ĐỘT PHÁ CẢNH GIỚI"
		b_btn.custom_minimum_size = Vector2(0.0, 40.0)
		UIThemeHelper.style_gold_button(b_btn)
		b_btn.pressed.connect(func() -> void:
			var res := PlayerManager.attempt_breakthrough()
			var col := Color(0.45, 1.0, 0.85) if bool(res.get("success", false)) else Color(1.0, 0.65, 0.40)
			show_toast(str(res.get("msg", "")), col)
			_render_current_tab()
		)
		r_vb.add_child(b_btn)

	# 2. Hai cột Kinh Mạch & Tâm Pháp
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_modal_content_vbox.add_child(cols)

	var mer_card := PanelContainer.new()
	mer_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mer_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	cols.add_child(mer_card)
	var mer_vb := VBoxContainer.new()
	mer_vb.add_theme_constant_override("separation", 8)
	mer_card.add_child(mer_vb)

	var mer_hdr := Label.new()
	mer_hdr.text = "💠 KHAI THÔNG LỤC ĐẠI KINH MẠCH (Dùng Linh Thạch)"
	mer_hdr.add_theme_font_size_override("font_size", 14)
	mer_hdr.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	mer_vb.add_child(mer_hdr)

	for m_def in DataManager.realms_cfg.get("meridians", []):
		var mid := str(m_def.get("id", ""))
		var cur := int(PlayerManager.meridians.get(mid, 0))
		var max_m := int(m_def.get("max_level", 20))
		var cost := int(m_def.get("stone_cost_base", 10)) * (cur + 1)
		var per_lv := float(m_def.get("per_level", 1.0))

		var row := HBoxContainer.new()
		mer_vb.add_child(row)
		var mlbl := Label.new()
		mlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mlbl.text = "%s · Tầng %d/%d (+%.1f)" % [str(m_def.get("name", mid)), cur, max_m, per_lv * float(cur)]
		mlbl.add_theme_font_size_override("font_size", 13)
		row.add_child(mlbl)

		var mbtn := Button.new()
		mbtn.text = "Tối Đa" if cur >= max_m else "Khai Thông (💎%d)" % cost
		mbtn.disabled = cur >= max_m or PlayerManager.spirit_stones < cost
		mbtn.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(mbtn)
		var mid_cap := mid
		mbtn.pressed.connect(func() -> void: PlayerManager.upgrade_meridian(mid_cap))
		row.add_child(mbtn)

	var tp_card := PanelContainer.new()
	tp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tp_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	cols.add_child(tp_card)
	var tp_vb := VBoxContainer.new()
	tp_vb.add_theme_constant_override("separation", 8)
	tp_card.add_child(tp_vb)

	var tp_hdr := Label.new()
	tp_hdr.text = "📖 LĨNH NGỘ NGŨ ĐẠI TÂM PHÁP (Dùng Vàng)"
	tp_hdr.add_theme_font_size_override("font_size", 14)
	tp_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	tp_vb.add_child(tp_hdr)

	for tp_def in DataManager.realms_cfg.get("mental_arts", []):
		var tid := str(tp_def.get("id", ""))
		var cur := int(PlayerManager.mental_arts.get(tid, 0))
		var max_t := int(tp_def.get("max_level", 10))
		var cost := int(tp_def.get("gold_cost_base", 160)) * (cur + 1)

		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		tp_vb.add_child(box)

		var row := HBoxContainer.new()
		box.add_child(row)
		var tlbl := Label.new()
		tlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tlbl.text = "%s · Cấp %d/%d" % [str(tp_def.get("name", tid)), cur, max_t]
		tlbl.add_theme_font_size_override("font_size", 13)
		tlbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
		row.add_child(tlbl)

		var tbtn := Button.new()
		tbtn.text = "Tối Đa" if cur >= max_t else "Tu Luyện (💰%d)" % cost
		tbtn.disabled = cur >= max_t or PlayerManager.gold < cost
		tbtn.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(tbtn)
		var tid_cap := tid
		tbtn.pressed.connect(func() -> void: PlayerManager.upgrade_mental_art(tid_cap))
		row.add_child(tbtn)

		var dlbl := Label.new()
		dlbl.text = str(tp_def.get("desc", ""))
		dlbl.add_theme_font_size_override("font_size", 13)
		dlbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
		box.add_child(dlbl)

# --- TAB 5: NHIỆM VỤ CỐT TRUYỆN & HẰNG NGÀY ---
func _render_tab_quests() -> void:
	var act_hdr := Label.new()
	act_hdr.text = "📜 NHIỆM VỤ ĐANG THỰC HIỆN"
	act_hdr.add_theme_font_size_override("font_size", 15)
	act_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_modal_content_vbox.add_child(act_hdr)

	for qid in QuestManager.active_quests.keys():
		var st: Dictionary = QuestManager.active_quests[qid]
		var qdef: Dictionary = QuestManager.get_quest_def(str(qid))
		var goal := int(qdef.get("goal", 1))
		var prog := int(st.get("progress", 0))
		var done := bool(st.get("completed", false))

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95), Color(0.45, 1.0, 0.78, 0.8) if done else Color(0.85, 0.70, 0.35, 0.45)))
		_modal_content_vbox.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var t_lbl := Label.new()
		t_lbl.text = "[%s] %s — Tiến độ: %d / %d" % [str(qdef.get("type", "Nhiệm Vụ")), str(qdef.get("name", "")), prog, goal]
		t_lbl.add_theme_font_size_override("font_size", 14)
		t_lbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.80) if done else Color(1.0, 0.90, 0.55))
		vb.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(qdef.get("desc", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 13)
		vb.add_child(d_lbl)

		var rew: Dictionary = qdef.get("rewards", {})
		var r_lbl := Label.new()
		r_lbl.text = "Phần thưởng: +%d EXP  |  💰 +%d Vàng  |  💎 +%d Linh Thạch" % [
			int(rew.get("exp", 0)), int(rew.get("gold", 0)), int(rew.get("spirit_stones", 0))
		]
		r_lbl.add_theme_font_size_override("font_size", 13)
		r_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.60))
		vb.add_child(r_lbl)

		var cbtn := Button.new()
		cbtn.text = "🎁 Nhận Thưởng" if done else "Đang Làm (%d/%d)" % [prog, goal]
		cbtn.disabled = not done
		cbtn.custom_minimum_size = Vector2(150.0, 40.0)
		if done:
			UIThemeHelper.style_gold_button(cbtn)
		else:
			UIThemeHelper.style_button(cbtn)
		var qid_cap := str(qid)
		cbtn.pressed.connect(func() -> void: QuestManager.claim_quest_reward(qid_cap))
		hb.add_child(cbtn)

	if not QuestManager.finished_quests.is_empty():
		var fin_hdr := Label.new()
		fin_hdr.text = "✔ CÁC CHƯƠNG CỐT TRUYỆN ĐÃ HOÀN THÀNH (%d)" % QuestManager.finished_quests.size()
		fin_hdr.add_theme_font_size_override("font_size", 14)
		fin_hdr.add_theme_color_override("font_color", Color(0.55, 0.92, 0.78))
		_modal_content_vbox.add_child(fin_hdr)

		for fqid in QuestManager.finished_quests:
			var fq := QuestManager.get_quest_def(str(fqid))
			var fl := Label.new()
			fl.text = "✔ [%s] %s" % [str(fq.get("type", "")), str(fq.get("name", str(fqid)))]
			fl.add_theme_font_size_override("font_size", 13)
			fl.add_theme_color_override("font_color", Color(0.70, 0.80, 0.76))
			_modal_content_vbox.add_child(fl)

# --- TAB 6: THƯƠNG HỘI HUYỀN GIỚI ---
func _render_tab_shop() -> void:
	var hdr := Label.new()
	hdr.text = "🏪 THƯƠNG HỘI HUYỀN GIỚI — Cung cấp Đan Dược, Đá Cường Hóa, Ngọc Khảm & Bảo Rương"
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))
	_modal_content_vbox.add_child(hdr)

	# 1. Đan dược & Nguyên liệu
	for pid in ["hp_potion_s", "mp_potion_s", "enh_stone", "spirit_herb"]:
		var pid_str: String = str(pid)
		var idef: Dictionary = DataManager.get_item_def(pid_str)
		if idef.is_empty():
			continue
		var price := int(idef.get("buy_price", 25))
		var i_col: Color = Color.from_string(str(idef.get("color", "#9ef5c8")), Color(0.85, 0.72, 0.36))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
		_modal_content_vbox.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		hb.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon(pid_str), 46.0, i_col, false))

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (Đang có: %d) — %s" % [
			str(idef.get("name", pid_str)), InventoryManager.get_item_count(pid_str), str(idef.get("desc", ""))
		]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		hb.add_child(lbl)

		for qty in [1, 5]:
			var cost: int = price * int(qty)
			var bbtn := Button.new()
			bbtn.text = "Mua x%d (💰%d)" % [qty, cost]
			bbtn.disabled = PlayerManager.gold < cost
			bbtn.add_theme_font_size_override("font_size", 13)
			UIThemeHelper.style_button(bbtn)
			var pid_cap: String = str(pid)
			var q_cap: int = int(qty)
			var c_cap: int = cost
			bbtn.pressed.connect(func() -> void:
				if PlayerManager.gold >= c_cap:
					PlayerManager.add_currency(-c_cap, 0)
					InventoryManager.add_stack_item(pid_cap, q_cap)
					AudioManager.play_sfx("coin")
					show_toast("Đã mua %s x%d!" % [str(idef.get("name", "")), q_cap], Color(0.55, 1.0, 0.82))
			)
			hb.add_child(bbtn)

	# 1b. Đổi Vàng lấy Linh Thạch (Linh Thạch dùng để đột phá cảnh giới)
	var ss_card := PanelContainer.new()
	ss_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.12, 0.16, 0.95)))
	_modal_content_vbox.add_child(ss_card)
	var ss_hb := HBoxContainer.new()
	ss_hb.add_theme_constant_override("separation", 12)
	ss_card.add_child(ss_hb)
	var ss_lbl := Label.new()
	ss_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ss_lbl.text = "💠 Đổi Vàng lấy Linh Thạch (Đang có: %d) — Linh Thạch dùng để Đột Phá Cảnh Giới. Giá: %d Vàng / 1 viên" % [PlayerManager.spirit_stones, PlayerManager.SPIRIT_STONE_PRICE]
	ss_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ss_lbl.add_theme_font_size_override("font_size", 12)
	ss_lbl.add_theme_color_override("font_color", Color(0.37, 0.96, 0.88))
	ss_hb.add_child(ss_lbl)
	for ss_qty in [10, 50]:
		var ss_cost: int = PlayerManager.SPIRIT_STONE_PRICE * int(ss_qty)
		var ss_btn := Button.new()
		ss_btn.text = "Đổi x%d (💰%d)" % [ss_qty, ss_cost]
		ss_btn.disabled = PlayerManager.gold < ss_cost
		ss_btn.add_theme_font_size_override("font_size", 11)
		UIThemeHelper.style_button(ss_btn)
		var ss_q: int = int(ss_qty)
		ss_btn.pressed.connect(func() -> void:
			if PlayerManager.buy_spirit_stones(ss_q):
				AudioManager.play_sfx("coin")
				show_toast("Đã đổi được %d Linh Thạch!" % ss_q, Color(0.37, 0.96, 0.88))
				_render_current_tab()
		)
		ss_hb.add_child(ss_btn)

	# 2. Ngọc Khảm Cấp 1
	var g_hdr := Label.new()
	g_hdr.text = "💎 NGỌC LINH KHÍ CẤP 1 (Có thể ghép 3 viên lên bậc cao tại Lò Rèn)"
	g_hdr.add_theme_font_size_override("font_size", 14)
	g_hdr.add_theme_color_override("font_color", Color(0.52, 0.98, 0.86))
	_modal_content_vbox.add_child(g_hdr)

	var gems_dict: Dictionary = DataManager.equipment_cfg.get("gems", {})
	var gem_grid := GridContainer.new()
	gem_grid.columns = 2
	gem_grid.add_theme_constant_override("h_separation", 12)
	gem_grid.add_theme_constant_override("v_separation", 8)
	_modal_content_vbox.add_child(gem_grid)

	for gid in gems_dict.keys():
		var gid_str: String = str(gid)
		var gkey: String = "%s:0" % gid_str
		var g_cfg2: Dictionary = gems_dict.get(gid_str, {})
		var g_col2: Color = Color.from_string(str(g_cfg2.get("color", "#c061ff")), Color(0.7, 0.85, 1.0))
		var gcard := PanelContainer.new()
		gcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gcard.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
		gem_grid.add_child(gcard)

		var ghb := HBoxContainer.new()
		ghb.add_theme_constant_override("separation", 10)
		gcard.add_child(ghb)
		ghb.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon(gkey), 42.0, g_col2, false))
		var glbl := Label.new()
		glbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		glbl.text = "%s (Có: %d)" % [InventoryManager.get_gem_display_name(gkey), InventoryManager.get_item_count(gkey)]
		glbl.add_theme_font_size_override("font_size", 13)
		ghb.add_child(glbl)

		var gbtn := Button.new()
		gbtn.text = "Mua (💰120)"
		gbtn.disabled = PlayerManager.gold < 120
		gbtn.add_theme_font_size_override("font_size", 13)
		UIThemeHelper.style_button(gbtn)
		var gk_cap := gkey
		gbtn.pressed.connect(func() -> void:
			if PlayerManager.gold >= 120:
				PlayerManager.add_currency(-120, 0)
				InventoryManager.add_stack_item(gk_cap, 1)
				AudioManager.play_sfx("coin")
		)
		ghb.add_child(gbtn)

	# 3. Bảo Rương Trang Bị Ngẫu Nhiên Theo Cấp
	var chest_cost := 140 + PlayerManager.level * 35
	var chest_card := PanelContainer.new()
	chest_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.11, 0.09, 0.16, 0.96), Color(1.0, 0.84, 0.38, 0.85), 10, 2))
	_modal_content_vbox.add_child(chest_card)

	var ch_hb := HBoxContainer.new()
	ch_hb.add_theme_constant_override("separation", 14)
	chest_card.add_child(ch_hb)
	ch_hb.add_child(UIThemeHelper.make_icon_box(DataManager.get_item_icon("mystery_chest"), 60.0, Color(1.0, 0.85, 0.38), false))
	var ch_lbl := Label.new()
	ch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_lbl.text = "BẢO RƯƠNG THẦN KHÍ HUYỀN GIỚI (Cấp %d)\nMở ngay 1 trang bị ngẫu nhiên phẩm chất từ Tinh Xảo [Lục] đến Tiên Khí!" % PlayerManager.level
	ch_lbl.add_theme_font_size_override("font_size", 14)
	ch_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	ch_hb.add_child(ch_lbl)

	var ch_btn := Button.new()
	ch_btn.text = "🎁 Mở Bảo Rương (💰%d)" % chest_cost
	ch_btn.disabled = PlayerManager.gold < chest_cost
	ch_btn.custom_minimum_size = Vector2(210.0, 44.0)
	UIThemeHelper.style_gold_button(ch_btn)
	ch_btn.pressed.connect(func() -> void:
		if PlayerManager.gold < chest_cost:
			return
		if InventoryManager.equipment_bag.size() >= InventoryManager.max_bag_slots:
			show_toast("Túi trang bị đã đầy! Hãy bán bớt đồ trước khi mở Bảo Rương.", Color(1.0, 0.45, 0.45))
			return
		var rar := EquipmentManager.roll_rarity(1, 1.55)
		var item := EquipmentManager.generate_equipment(PlayerManager.level, rar)
		if InventoryManager.add_equipment(item):
			PlayerManager.add_currency(-chest_cost, 0)
			AudioManager.play_sfx("level_up")
			show_toast("🎁 Nhận được [%s]!" % _format_equip_title(item), _get_rarity_color(rar))
	)
	ch_hb.add_child(ch_btn)

# --- TAB 7: BẢN ĐỒ THẾ GIỚI & DỊCH CHUYỂN ---
func _render_tab_map() -> void:
	for m in DataManager.maps_cfg.get("maps", []):
		var mid := str(m.get("id", ""))
		var playable := bool(m.get("playable_mvp", false))
		var is_cur := (mid == GameManager.current_map_id)
		var req_lv := int(m.get("min_level", 1))

		var card := PanelContainer.new()
		var brd := Color(0.45, 1.0, 0.82, 0.9) if is_cur else Color(0.85, 0.70, 0.35, 0.45)
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95), brd, 9, 2 if is_cur else 1))
		_modal_content_vbox.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var t_lbl := Label.new()
		t_lbl.text = "🗺 %s — Cấp đề xuất: %s (Yêu cầu Cấp %d)" % [str(m.get("name", mid)), str(m.get("level_range", "1-10")), req_lv]
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", Color(0.50, 1.0, 0.84) if playable else Color(0.70, 0.72, 0.78))
		vb.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(m.get("desc", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 13)
		vb.add_child(d_lbl)

		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(180.0, 42.0)
		if is_cur:
			tbtn.text = "📍 Đang Ở Đây"
			tbtn.disabled = true
			UIThemeHelper.style_button(tbtn)
		elif not playable:
			tbtn.text = "🔒 Bản Mở Rộng"
			tbtn.disabled = true
			UIThemeHelper.style_button(tbtn)
		elif PlayerManager.level < req_lv:
			tbtn.text = "Cần Cấp %d" % req_lv
			tbtn.disabled = true
			UIThemeHelper.style_button(tbtn)
		else:
			tbtn.text = "⚡ Dịch Chuyển Ngay"
			UIThemeHelper.style_gold_button(tbtn)
			var mid_cap := mid
			tbtn.pressed.connect(func() -> void:
				if GameManager.travel_to_map(mid_cap):
					close_window()
			)
		hb.add_child(tbtn)

# --- TAB 8: HỆ THỐNG, LƯU GAME & HƯỚNG DẪN ĐIỀU KHIỂN ---
func _render_tab_system() -> void:
	var sys_card := PanelContainer.new()
	sys_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	_modal_content_vbox.add_child(sys_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	sys_card.add_child(vb)

	var info_lbl := Label.new()
	var mins := int(PlayerManager.play_time_sec / 60.0)
	info_lbl.text = "Ô Lưu đang dùng: Ô %d  |  Thời gian tu luyện: %d phút  |  Quái đã diệt: %d  |  Boss đã hạ: %d" % [
		SaveManager.current_slot + 1, mins, PlayerManager.total_kills, PlayerManager.boss_kills
	]
	info_lbl.add_theme_font_size_override("font_size", 14)
	info_lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 0.84))
	vb.add_child(info_lbl)

	var bgm_hb := HBoxContainer.new()
	bgm_hb.add_theme_constant_override("separation", 12)
	vb.add_child(bgm_hb)

	var bgm_lbl := Label.new()
	bgm_lbl.custom_minimum_size = Vector2(260.0, 0.0)
	bgm_lbl.text = "🎵 Nhạc nền Cổ trang (Đàn Tranh & Sáo):"
	bgm_hb.add_child(bgm_lbl)

	var bgm_slider := HSlider.new()
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 0.45
	bgm_slider.step = 0.01
	bgm_slider.value = AudioManager.bgm_volume
	bgm_slider.custom_minimum_size = Vector2(220.0, 24.0)
	bgm_slider.value_changed.connect(func(v: float) -> void: AudioManager.bgm_volume = v)
	bgm_hb.add_child(bgm_slider)

	var bgm_toggle := Button.new()
	bgm_toggle.text = "Đang Bật" if AudioManager.music_enabled else "Đang Tắt"
	UIThemeHelper.style_button(bgm_toggle)
	bgm_toggle.pressed.connect(func() -> void:
		var on := AudioManager.toggle_music()
		bgm_toggle.text = "Đang Bật" if on else "Đang Tắt"
	)
	bgm_hb.add_child(bgm_toggle)

	var vol_hb := HBoxContainer.new()
	vol_hb.add_theme_constant_override("separation", 12)
	vb.add_child(vol_hb)

	var vol_lbl := Label.new()
	vol_lbl.custom_minimum_size = Vector2(260.0, 0.0)
	vol_lbl.text = "🔊 Âm lượng Hiệu ứng Chiến đấu (SFX):"
	vol_hb.add_child(vol_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 0.8
	slider.step = 0.02
	slider.value = AudioManager.master_volume
	slider.custom_minimum_size = Vector2(220.0, 24.0)
	slider.value_changed.connect(func(v: float) -> void: AudioManager.master_volume = v)
	vol_hb.add_child(slider)

	var btns_hb := HBoxContainer.new()
	btns_hb.add_theme_constant_override("separation", 12)
	vb.add_child(btns_hb)

	var save_btn := Button.new()
	save_btn.text = "💾 Lưu Tiến Trình Ngay (Kèm Sao Lưu .BAK)"
	save_btn.custom_minimum_size = Vector2(280.0, 42.0)
	UIThemeHelper.style_gold_button(save_btn)
	save_btn.pressed.connect(func() -> void:
		if SaveManager.save_current_game():
			AudioManager.play_sfx("breakthrough")
			show_toast("💾 Đã lưu tiến trình an toàn vào Ô %d!" % (SaveManager.current_slot + 1), Color(0.48, 1.0, 0.82))
	)
	btns_hb.add_child(save_btn)

	var title_btn := Button.new()
	title_btn.text = "🏠 Lưu & Trở Về Màn Hình Chính"
	title_btn.custom_minimum_size = Vector2(260.0, 42.0)
	UIThemeHelper.style_button(title_btn, Color(0.28, 0.12, 0.14, 0.95), Color(1.0, 0.55, 0.55, 0.75))
	title_btn.pressed.connect(func() -> void:
		SaveManager.save_current_game()
		close_window()
		back_to_title_pressed.emit()
	)
	btns_hb.add_child(title_btn)

	var guide_card := PanelContainer.new()
	guide_card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.08, 0.09, 0.16, 0.95)))
	_modal_content_vbox.add_child(guide_card)

	var g_lbl := Label.new()
	g_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g_lbl.add_theme_font_size_override("font_size", 14)
	g_lbl.text = """📖 CẨM NANG ĐIỀU KHIỂN CLICK-TO-MOVE (HUYỀN GIỚI – TU TIÊN KÝ):
• Chuột Trái xuống đất (hoặc giữ Chuột Trái): Di chuyển nhân vật theo hướng chỉ định.
• Chuột Trái vào Quái / Boss: Khóa mục tiêu, tự động chạy vào tầm cung và liên tục bắn tên.
• Chuột Trái vào NPC / Trận Pháp / Bia Đá / Rương Kho Báu: Tự động chạy lại gần và mở tương tác.
• Chuột Phải hoặc Phím 1 / 2 / 3 / 4: Thi triển 4 tuyệt kỹ Cung Thủ (Xuyên Tâm Tiễn, Vạn Tiễn, Thiên Vũ Tiễn, Lướt Ảnh).
• Phím Q / E: Uống Hồi Huyết Đan (HP) / Tụ Khí Đan (MP).   |   Phím F: Tương tác nhanh vật thể gần nhất.
• Phím T: Bật / Tắt chế độ Tự Động Cày Cuốc (Auto tìm quái, tung kỹ năng, tự uống đan dược).
• Phím tắt cửa sổ: [I / C] Túi Đồ & Trang Bị · [G] Lò Rèn · [K] Kỹ Năng · [U] Tu Luyện · [J] Nhiệm Vụ · [B] Thương Hội · [M] Bản Đồ."""
	guide_card.add_child(g_lbl)

# ==============================================================================
# 5. HỘP THOẠI TƯƠNG TÁC NPC LÀNG KIẾM HIỆP
# ==============================================================================
func _build_npc_dialogue_window() -> void:
	_npc_backdrop = ColorRect.new()
	_npc_backdrop.visible = false
	_npc_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_npc_backdrop.color = Color(0.02, 0.02, 0.05, 0.55)
	add_child(_npc_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_npc_backdrop.add_child(center)

	_npc_panel = PanelContainer.new()
	_npc_panel.custom_minimum_size = Vector2(620.0, 250.0)
	_npc_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel(Color(0.06, 0.07, 0.13, 0.97), Color(0.92, 0.76, 0.38, 0.9), 12, 2))
	center.add_child(_npc_panel)

	_npc_content_vbox = VBoxContainer.new()
	_npc_content_vbox.add_theme_constant_override("separation", 12)
	_npc_panel.add_child(_npc_content_vbox)

func _on_npc_interacted(npc_data: Dictionary) -> void:
	_modal_backdrop.visible = false
	_clear_children(_npc_content_vbox)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
	_npc_content_vbox.add_child(top_hb)

	var tex := DataManager.get_texture(str(npc_data.get("texture", "")))
	if tex != null:
		var trect := TextureRect.new()
		trect.custom_minimum_size = Vector2(88.0, 102.0)
		trect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		trect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		trect.texture = tex
		top_hb.add_child(trect)

	var text_vb := VBoxContainer.new()
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.add_theme_constant_override("separation", 6)
	top_hb.add_child(text_vb)

	var title_lbl := Label.new()
	title_lbl.text = str(npc_data.get("title", "NPC"))
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color.from_string(str(npc_data.get("color", "#ffd76a")), Color(1.0, 0.86, 0.45)))
	text_vb.add_child(title_lbl)

	var greet_lbl := Label.new()
	greet_lbl.text = "“%s”" % str(npc_data.get("greeting", "Chào thiếu hiệp!"))
	greet_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	greet_lbl.add_theme_font_size_override("font_size", 14)
	text_vb.add_child(greet_lbl)

	# Nút trả nhiệm vụ nhanh nếu có nhiệm vụ đã hoàn thành
	var npc_id := str(npc_data.get("npc_id", ""))
	for qid in QuestManager.active_quests.keys():
		var st: Dictionary = QuestManager.active_quests[qid]
		var qdef: Dictionary = QuestManager.get_quest_def(str(qid))
		if bool(st.get("completed", false)) or str(qdef.get("giver_npc", "")) == npc_id:
			var done := bool(st.get("completed", false))
			var qbtn := Button.new()
			qbtn.text = ("🎁 Hoàn Thành Nhiệm Vụ: %s (Nhận Thưởng)" % str(qdef.get("name", ""))) if done else ("📜 Đang thực hiện: %s (%d/%d)" % [str(qdef.get("name", "")), int(st.get("progress", 0)), int(qdef.get("goal", 1))])
			qbtn.disabled = not done
			if done:
				UIThemeHelper.style_gold_button(qbtn)
			else:
				UIThemeHelper.style_button(qbtn)
			var qid_cap := str(qid)
			qbtn.pressed.connect(func() -> void:
				QuestManager.claim_quest_reward(qid_cap)
				_on_npc_interacted(npc_data)
			)
			_npc_content_vbox.add_child(qbtn)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 10)
	_npc_content_vbox.add_child(act_hb)

	var srv := str(npc_data.get("service", ""))
	var srv_lbl := str(npc_data.get("service_label", ""))
	if not srv.is_empty() and not srv_lbl.is_empty():
		var sbtn := Button.new()
		sbtn.text = srv_lbl
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0.0, 40.0)
		UIThemeHelper.style_gold_button(sbtn)
		sbtn.pressed.connect(func() -> void:
			_npc_backdrop.visible = false
			match srv:
				"open_map": open_window("map")
				"open_shop": open_window("shop")
				"open_forge": open_window("forge")
				"open_skills": open_window("skills")
				"open_quests": open_window("quests")
				"open_pets": open_window("pets")
				"heal_player":
					PlayerManager.heal_full()
					AudioManager.play_sfx("potion")
					show_toast("🌿 Y Nữ đã trị thương hồi phục 100% Sinh lực & Nội lực!", Color(0.48, 1.0, 0.80))
		)
		act_hb.add_child(sbtn)

	var cbtn := Button.new()
	cbtn.text = "Cáo Từ [ESC]"
	cbtn.custom_minimum_size = Vector2(140.0, 40.0)
	UIThemeHelper.style_button(cbtn)
	cbtn.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_npc_backdrop.visible = false
	)
	act_hb.add_child(cbtn)

	_npc_backdrop.visible = true

# ==============================================================================
# 6. HÀM TIỆN ÍCH HIỂN THỊ TRANG BỊ & DỌN NODE
# ==============================================================================
func _get_rarity_color(rarity_idx: int) -> Color:
	var rarities: Array = DataManager.equipment_cfg.get("rarities", [])
	if rarity_idx >= 0 and rarity_idx < rarities.size():
		var hex := str(rarities[rarity_idx].get("color", "#cfd4dc"))
		return Color.from_string(hex, Color.WHITE)
	return Color.WHITE

func _get_rarity_name(rarity_idx: int) -> String:
	var rarities: Array = DataManager.equipment_cfg.get("rarities", [])
	if rarity_idx >= 0 and rarity_idx < rarities.size():
		return str(rarities[rarity_idx].get("name", "Phổ Thông"))
	return "Phổ Thông"

func _format_equip_title(item: Dictionary) -> String:
	var enh := int(item.get("enh", 0))
	var enh_str := " +%d" % enh if enh > 0 else ""
	return "%s%s [%s]" % [str(item.get("name", "Trang Bị")), enh_str, _get_rarity_name(int(item.get("rarity", 0)))]

func _format_equip_details_inline(item: Dictionary) -> String:
	var parts: Array[String] = []
	var st := EquipmentManager.get_item_stats(item)
	for k in st.keys():
		var is_pct := str(k) in ["crit", "crit_dmg", "aspd_pct", "evasion", "accuracy"]
		var label_str := str(STAT_LABELS.get(str(k), str(k)))
		var val_str := "%.1f%%" % float(st[k]) if is_pct else "%d" % int(round(float(st[k])))
		parts.append("%s +%s" % [label_str, val_str])
	var gem_d: Dictionary = item.get("gem", {})
	if not gem_d.is_empty():
		parts.append("💎 " + InventoryManager.get_gem_display_name("%s:%d" % [str(gem_d.get("id", "")), int(gem_d.get("tier", 0))]))
	return "  ·  ".join(parts)

func _format_equip_details(item: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("%s  |  Vị trí: %s  |  Cấp yêu cầu: %d" % [_format_equip_title(item), str(item.get("slot_name", "")), int(item.get("req_lv", 1))])
	lines.append("Chỉ số tổng hợp: " + _format_equip_details_inline(item))
	var desc := str(item.get("desc", ""))
	if not desc.is_empty():
		lines.append(desc)
	return "\n".join(lines)

func _clear_children(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()
