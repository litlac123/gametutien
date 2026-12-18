extends Node
## Hệ thống tính toán Chiến Đấu: Sát thương, Chính xác/Né tránh, Chí mạng & Chữ sát thương nổi (CombatManager).

const FloatingTextScript := preload("res://scripts/combat/FloatingText.gd")

func get_skill_damage_mult(skill_id: String, skill_lv: int) -> float:
	var sk := DataManager.get_skill_data(skill_id)
	var base := float(sk.get("damage_mult", 1.0))
	var growth := float(DataManager.skills_cfg.get("damage_growth_per_level", 0.16))
	return base * (1.0 + growth * float(maxi(0, skill_lv - 1)))

func get_skill_cooldown(skill_id: String, skill_lv: int) -> float:
	var sk := DataManager.get_skill_data(skill_id)
	var cd := float(sk.get("cooldown", 4.0))
	var red := float(DataManager.skills_cfg.get("cooldown_reduction_per_level", 0.025))
	return maxf(0.4, cd * (1.0 - red * float(maxi(0, skill_lv - 1))))

func deal_player_damage_to_enemy(enemy: Node2D, mult: float, force_crit: bool = false, knock_dir: Vector2 = Vector2.ZERO, knock_force: float = 0.0) -> float:
	if enemy == null or not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
		return 0.0
	var st := PlayerManager.stats
	var acc := float(st.get("accuracy", 95.0))
	var enemy_lv: int = int(enemy.get("enemy_level")) if enemy.get("enemy_level") != null else 1
	var hit_chance := clampf((acc - float(enemy_lv) * 0.4) / 100.0, 0.65, 1.0)
	if randf() > hit_chance:
		spawn_floating_text(enemy.global_position + Vector2(0, -54), "Trượt", Color(0.75, 0.78, 0.85), false)
		return 0.0

	var atk := float(st.get("atk", 18.0))
	var enemy_def: float = float(enemy.get("enemy_def")) if enemy.get("enemy_def") != null else 4.0
	var raw := atk * mult * randf_range(0.93, 1.07)
	var is_crit := force_crit or (randf() * 100.0 <= float(st.get("crit", 14.0)))
	if is_crit:
		raw *= float(st.get("crit_dmg", 165.0)) / 100.0
	var mitigation := enemy_def / (enemy_def + 90.0 + float(PlayerManager.level) * 8.0)
	# Đánh quái/boss cao cấp hơn mình: mỗi cấp chênh lệch giảm 12% sát thương (tối đa còn 40%)
	var gap := enemy_lv - PlayerManager.level
	if gap > 0:
		raw *= maxf(0.4, 1.0 - 0.12 * float(gap))
	var final_dmg := maxf(1.0, round(raw * (1.0 - mitigation)))

	enemy.call("take_damage", final_dmg, knock_dir * knock_force)
	AudioManager.play_sfx("crit" if is_crit else "hit")
	var col := Color(1.0, 0.84, 0.22) if is_crit else Color(1.0, 0.98, 0.94)
	var txt := "%d!" % int(final_dmg) if is_crit else "%d" % int(final_dmg)
	spawn_floating_text(enemy.global_position + Vector2(randf_range(-14.0, 14.0), -58.0), txt, col, is_crit)
	return final_dmg

func deal_enemy_damage_to_player(raw_atk: float, enemy_lv: int) -> void:
	if PlayerManager.hp <= 0.0 or GameManager.player_node == null:
		return
	if bool(GameManager.player_node.get("is_invulnerable")):
		spawn_floating_text(GameManager.player_node.global_position + Vector2(0, -68), "Lướt Né!", Color(0.55, 1.0, 0.9), false)
		return

	var eva := float(PlayerManager.stats.get("evasion", 10.0))
	if randf() * 100.0 <= eva:
		spawn_floating_text(GameManager.player_node.global_position + Vector2(0, -68), "Né Tránh!", Color(0.55, 1.0, 0.78), false)
		return

	var p_def := float(PlayerManager.stats.get("def", 6.0))
	var dr := clampf(p_def / (p_def + 55.0 + float(enemy_lv) * 7.0), 0.0, 0.75)
	# Quái/boss cao cấp hơn người chơi đánh đau hơn: +8% mỗi cấp chênh lệch (tối đa +60%)
	var lv_gap := enemy_lv - PlayerManager.level
	var gap_mult := 1.0 + clampf(0.08 * float(lv_gap), 0.0, 0.6)
	var dmg := maxf(1.0, round(raw_atk * gap_mult * (1.0 - dr) * randf_range(0.92, 1.08)))
	PlayerManager.hp = maxf(0.0, PlayerManager.hp - dmg)
	EventBus.player_vitals_changed.emit(PlayerManager.hp, float(PlayerManager.stats["max_hp"]), PlayerManager.mp, float(PlayerManager.stats["max_mp"]))
	spawn_floating_text(GameManager.player_node.global_position + Vector2(randf_range(-10.0, 10.0), -68.0), "-%d" % int(dmg), Color(1.0, 0.35, 0.38), false)
	if GameManager.player_node.has_method("on_hit_flash"):
		GameManager.player_node.call("on_hit_flash")
	if PlayerManager.hp <= 0.0 and GameManager.player_node.has_method("on_player_death"):
		GameManager.player_node.call("on_player_death")

func spawn_floating_text(world_pos: Vector2, text: String, color: Color, big: bool = false) -> void:
	if GameManager.world_node == null:
		return
	var ft := Node2D.new()
	ft.set_script(FloatingTextScript)
	ft.global_position = world_pos
	GameManager.world_node.add_child(ft)
	ft.call("setup", text, color, big)
