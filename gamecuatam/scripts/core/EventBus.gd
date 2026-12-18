extends Node
## Trung tâm tín hiệu toàn cục (EventBus) giúp các hệ thống giao tiếp lỏng (decoupled).

signal player_stats_changed()
signal player_vitals_changed(hp: float, max_hp: float, mp: float, max_mp: float)
signal player_exp_changed(level: int, exp_val: int, exp_need: int)
signal player_leveled_up(new_level: int)
signal currency_changed(gold: int, spirit_stones: int)
signal inventory_changed()
signal equipment_changed()
signal skills_changed()
signal skill_casted(slot_index: int, cooldown: float)
signal cultivation_changed()
signal quests_changed()
signal map_changed(map_id: String, map_data: Dictionary)
signal auto_mode_toggled(enabled: bool)

signal monster_killed(monster_id: String, is_boss: bool, map_id: String)
signal monster_died_at(monster_id: String, world_pos: Vector2, level: int, is_elite: bool, exp_reward: int)
signal boss_spawned(boss_node: Node)
signal boss_hp_updated(boss_name: String, boss_lv: int, hp: float, max_hp: float)
signal boss_cleared()

signal toast_requested(message: String, color: Color)
signal banner_requested(title: String, subtitle: String, color: Color)
signal combat_log_added(bbcode_text: String)
signal window_requested(window_id: String)
signal npc_interacted(npc_data: Dictionary)
