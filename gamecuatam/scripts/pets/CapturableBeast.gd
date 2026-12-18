extends "res://scripts/maps/InteractableProp.gd"
## Linh thú (trưởng thành hoặc con) vừa xuất hiện sau khi hạ linh thú hoang: bấm vào để thu phục.
## Tự biến mất sau `lifetime` giây.

var _life_left: float = 45.0

func setup(data: Dictionary) -> void:
	super.setup(data)
	_life_left = float(data.get("lifetime", 45.0))
	add_to_group("capturables")

func _process(delta: float) -> void:
	super._process(delta)
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()
	elif _life_left < 6.0:
		modulate.a = 0.45 + 0.55 * absf(sin(_life_left * 6.0))

func interact() -> void:
	if is_queued_for_deletion():
		return
	AudioManager.play_sfx("click")
	var res := PetManager.try_capture(str(prop_data.get("species", "")), str(prop_data.get("stage", "adult")))
	if res == "full":
		return
	CombatVFX.spawn_hit_sparks(global_position + Vector2(0.0, -30.0), Color(1.0, 0.9, 0.45) if res == "ok" else Color(0.8, 0.8, 0.85), res == "ok")
	queue_free()
