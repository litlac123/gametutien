extends Node
## Hệ thống Âm Thanh & Nhạc Nền Cổ Trang Kiếm Hiệp Đa Kênh (AudioManager)
## Kênh 1 (BGM): Hoà âm Ngũ Cung Trung Hoa (Đàn Tranh Guzheng + Sáo Trúc Dizi + Trống Trận khi đánh Boss) truyền trực tiếp thời gian thực.
## Kênh 2 (SFX): Hiệu ứng tiếng dây cung bật, tên xé gió, va chạm kim khí, sấm sét Thiên Lôi Độ Kiếp.

var sound_enabled: bool = true
var music_enabled: bool = true
var master_volume: float = 0.30
var bgm_volume: float = 0.18

var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback
var _bgm_player: AudioStreamPlayer
var _bgm_playback: AudioStreamGeneratorPlayback

var _sample_rate: float = 22050.0
var _last_play_ms: Dictionary = {}

# --- Trạng thái Bộ Phối Khí Nhạc Nền Ngũ Cung (Cung - Thương - Giốc - Chủy - Vũ) ---
var _bgm_theme: String = "menu"
var _boss_music_hold_t: float = 0.0
var _bgm_clock: float = 0.0
var _next_pluck_t: float = 0.0
var _pluck_step: int = 0
var _voices: Array = [] # Mảng các nốt đàn tranh / sáo trúc / trống trận đang ngân
var _flute_freq: float = 293.66
var _flute_target_freq: float = 293.66
var _flute_phase: float = 0.0
var _drone_phase: float = 0.0

# Thang âm Ngũ Cung D-Major (D, E, F#, A, B) ấm áp cho Tân Thủ Thôn & A-Minor (A, C, D, E, G) huyền bí cho Rừng/Hang/Boss
const SCALE_VILLAGE: Array[float] = [293.66, 329.63, 369.99, 440.00, 493.88, 587.33, 659.25, 739.99]
const SCALE_FOREST: Array[float] = [220.00, 261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33]
const SCALE_BOSS: Array[float] = [146.83, 174.61, 196.00, 220.00, 261.63, 293.66, 349.23, 440.00]
const MELODY_PATTERN: Array[int] = [0, 2, 3, 4, 5, 4, 3, 1, 2, 4, 6, 5, 4, 2, 1, 0]

func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	var sfx_gen := AudioStreamGenerator.new()
	sfx_gen.mix_rate = _sample_rate
	sfx_gen.buffer_length = 0.45
	_sfx_player.stream = sfx_gen
	add_child(_sfx_player)
	_sfx_player.play()
	_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_bgm_player = AudioStreamPlayer.new()
	var bgm_gen := AudioStreamGenerator.new()
	bgm_gen.mix_rate = _sample_rate
	bgm_gen.buffer_length = 0.25
	_bgm_player.stream = bgm_gen
	add_child(_bgm_player)
	_bgm_player.play()
	_bgm_playback = _bgm_player.get_stream_playback() as AudioStreamGeneratorPlayback

	EventBus.map_changed.connect(_on_map_changed)
	EventBus.boss_hp_updated.connect(_on_boss_engaged)
	EventBus.boss_cleared.connect(_on_boss_cleared)

## Thoát game: dừng 2 kênh và nhả AudioStreamGeneratorPlayback, nếu không Godot báo
## "ObjectDB instances leaked at exit" (2 playback bị giữ tham chiếu trong biến của script).
func _exit_tree() -> void:
	_release_streams()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_release_streams()

## Gọi trước khi thoát: nhả âm thanh rồi chờ luồng âm thanh dọn xong (vài khung hình) để không rò rỉ.
func shutdown_for_quit() -> void:
	_release_streams()
	for _i in range(6):
		await get_tree().process_frame
	await get_tree().create_timer(0.15, true, false, true).timeout

func _release_streams() -> void:
	_sfx_playback = null
	_bgm_playback = null
	for pl in [_sfx_player, _bgm_player]:
		if pl != null and is_instance_valid(pl):
			pl.stop()
			pl.stream = null

func _on_map_changed(map_id: String, _mdata: Dictionary) -> void:
	_boss_music_hold_t = 0.0
	if map_id == "tan_thu_thon":
		_bgm_theme = "village"
	else:
		_bgm_theme = "adventure"

func _on_boss_engaged(_bname: String, _blv: int, hp_val: float, max_hp: float) -> void:
	if hp_val < max_hp * 0.995:
		_boss_music_hold_t = 8.0

func _on_boss_cleared() -> void:
	_boss_music_hold_t = 0.0

func toggle_sound() -> bool:
	sound_enabled = not sound_enabled
	music_enabled = sound_enabled
	return sound_enabled

func toggle_music() -> bool:
	music_enabled = not music_enabled
	return music_enabled

func _process(delta: float) -> void:
	if _boss_music_hold_t > 0.0:
		_boss_music_hold_t = maxf(0.0, _boss_music_hold_t - delta)
	_fill_bgm_buffer()

func _fill_bgm_buffer() -> void:
	if _bgm_playback == null:
		return
	var avail := _bgm_playback.get_frames_available()
	if avail <= 0:
		return
	var frames_to_fill := mini(avail, 1024)
	if not music_enabled or bgm_volume <= 0.001:
		for _i in range(frames_to_fill):
			_bgm_playback.push_frame(Vector2.ZERO)
		return

	var active_theme: String = "boss" if _boss_music_hold_t > 0.0 else (_bgm_theme if GameManager.is_in_game else "village")
	var step_dur: float = 0.22 if active_theme == "boss" else (0.42 if active_theme == "village" else 0.48)
	var dt: float = 1.0 / _sample_rate

	for _i in range(frames_to_fill):
		_bgm_clock += dt
		if _bgm_clock >= _next_pluck_t:
			_trigger_next_bgm_note(active_theme, step_dur)
			_next_pluck_t = _bgm_clock + step_dur

		var sample_l: float = 0.0
		var sample_r: float = 0.0

		# 1. Nền sáo trúc Dizi (cho Làng & Rừng) hoặc Âm trầm Trống/Drone (cho Boss)
		_flute_freq = lerpf(_flute_freq, _flute_target_freq, 0.0025)
		var vib: float = 1.0 + sin(_bgm_clock * 5.4 * TAU) * 0.004
		_flute_phase = fmod(_flute_phase + (_flute_freq * vib) * dt, 1.0)
		var drone_f: float = 73.42 if active_theme == "boss" else (146.83 if active_theme == "village" else 110.0)
		_drone_phase = fmod(_drone_phase + drone_f * dt, 1.0)

		if active_theme != "boss":
			var breath_env: float = 0.55 + 0.45 * sin(_bgm_clock * 0.45 * TAU)
			var flute_sig: float = (sin(_flute_phase * TAU) * 0.75 + sin(_flute_phase * 2.0 * TAU) * 0.20) * 0.14 * breath_env
			sample_l += flute_sig * 0.9
			sample_r += flute_sig * 1.1
		var drone_sig: float = sin(_drone_phase * TAU) * (0.18 if active_theme == "boss" else 0.09)
		sample_l += drone_sig
		sample_r += drone_sig

		# 2. Tổng hợp các dây Đàn Tranh (Guzheng) & Trống Trận đang ngân
		var idx := _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			var age: float = float(v["age"]) + dt
			var dur: float = float(v["dur"])
			if age >= dur:
				_voices.remove_at(idx)
				idx -= 1
				continue
			v["age"] = age
			var kind: String = str(v["kind"])
			if kind == "guzheng":
				var freq: float = float(v["freq"])
				var ph: float = fmod(float(v["phase"]) + freq * dt, 1.0)
				v["phase"] = ph
				var attack: float = minf(1.0, age / 0.006)
				var decay: float = exp(-age * 3.2)
				# Âm sắc đàn tranh giàu họa âm bậc 2 & bậc 3 lúc mới gẩy, sau đó êm dần
				var harm: float = sin(ph * TAU) + 0.48 * sin(ph * 2.0 * TAU) * exp(-age * 5.5) + 0.22 * sin(ph * 3.0 * TAU) * exp(-age * 9.0)
				var sig: float = harm * attack * decay * float(v["amp"])
				var pan: float = float(v["pan"])
				sample_l += sig * (1.0 - pan * 0.35)
				sample_r += sig * (0.65 + pan * 0.35)
			elif kind == "drum":
				var df: float = lerpf(135.0, 46.0, minf(1.0, age / 0.12))
				var ph2: float = fmod(float(v["phase"]) + df * dt, 1.0)
				v["phase"] = ph2
				var dsig: float = sin(ph2 * TAU) * exp(-age * 16.0) * 0.55
				sample_l += dsig
				sample_r += dsig
			idx -= 1

		var out_l := clampf(sample_l * bgm_volume, -0.85, 0.85)
		var out_r := clampf(sample_r * bgm_volume, -0.85, 0.85)
		_bgm_playback.push_frame(Vector2(out_l, out_r))

func _trigger_next_bgm_note(theme: String, _step_dur: float) -> void:
	var scale_arr: Array[float] = SCALE_VILLAGE
	if theme == "adventure":
		scale_arr = SCALE_FOREST
	elif theme == "boss":
		scale_arr = SCALE_BOSS

	var note_idx: int = MELODY_PATTERN[_pluck_step % MELODY_PATTERN.size()]
	if (_pluck_step % 5) == 3:
		note_idx = (note_idx + 1) % scale_arr.size()
	var freq: float = scale_arr[note_idx]

	_voices.append({
		"kind": "guzheng",
		"freq": freq,
		"phase": 0.0,
		"age": 0.0,
		"dur": 1.35 if theme != "boss" else 0.65,
		"amp": 0.30,
		"pan": float(_pluck_step % 4) / 3.0
	})

	# Bè trầm hoà âm ở phách mạnh
	if (_pluck_step % 4) == 0:
		_voices.append({
			"kind": "guzheng",
			"freq": scale_arr[0] * 0.5,
			"phase": 0.0,
			"age": 0.0,
			"dur": 1.8,
			"amp": 0.22,
			"pan": 0.5
		})
		_flute_target_freq = scale_arr[(note_idx + 2) % 5]

	# Nhịp Trống Trận hào hùng khi giao chiến Boss
	if theme == "boss" and (_pluck_step % 2) == 0:
		_voices.append({
			"kind": "drum",
			"freq": 90.0,
			"phase": 0.0,
			"age": 0.0,
			"dur": 0.26,
			"amp": 0.5,
			"pan": 0.5
		})

	if _voices.size() > 14:
		_voices.pop_front()
	_pluck_step += 1

# ==============================================================================
# KÊNH 2: HIỆU ỨNG ÂM THANH CHIẾN ĐẤU ĐA LỚP (SFX)
# ==============================================================================
func play_sfx(sfx_name: String) -> void:
	if not sound_enabled or _sfx_playback == null:
		return
	var now := Time.get_ticks_msec()
	var last: int = int(_last_play_ms.get(sfx_name, 0))
	if now - last < 42:
		return
	_last_play_ms[sfx_name] = now

	match sfx_name:
		"bow":
			# Tiếng dây cung bật sắc gọn + tên xé gió
			_push_bow_shot(0.11, 0.55)
		"skill":
			_push_chord([392.0, 587.33, 880.0], 0.18)
		"hit":
			_push_impact(195.0, 68.0, 0.07, 0.42, 0.55)
		"crit":
			_push_impact(980.0, 420.0, 0.13, 0.55, 0.25)
		"thunder":
			# Sấm sét Thiên Lôi Độ Kiếp rền vang
			_push_impact(115.0, 36.0, 0.34, 0.72, 0.78)
		"coin":
			_push_chord([1174.66, 1567.98], 0.08)
		"potion":
			_push_chord([440.0, 659.25, 880.0], 0.15)
		"level_up":
			_push_chord([587.33, 739.99, 880.0, 1174.66], 0.26)
		"breakthrough":
			_push_chord([440.0, 587.33, 659.25, 880.0], 0.28)
		"boss":
			_push_impact(130.0, 48.0, 0.30, 0.65, 0.65)
		"click":
			_push_impact(760.0, 580.0, 0.035, 0.22, 0.05)

func _push_bow_shot(dur: float, amp: float) -> void:
	var frames := mini(int(_sample_rate * dur), _sfx_playback.get_frames_available())
	if frames <= 0:
		return
	var ph_string := 0.0
	var wind_prev := 0.0
	for i in range(frames):
		var t := float(i) / float(frames)
		var f_str := lerpf(310.0, 145.0, t)
		ph_string += f_str / _sample_rate
		var twang := (sin(ph_string * TAU) + 0.5 * sin(ph_string * 2.0 * TAU)) * exp(-t * 7.5)
		var raw_noise := randf_range(-1.0, 1.0)
		wind_prev = lerpf(wind_prev, raw_noise, 0.32)
		var whoosh := (raw_noise - wind_prev) * sin(t * PI) * 0.85
		var s := (twang * 0.65 + whoosh * 0.55) * amp * master_volume
		_sfx_playback.push_frame(Vector2(s, s))

func _push_impact(f_start: float, f_end: float, dur: float, amp: float, noise_mix: float) -> void:
	var frames := mini(int(_sample_rate * dur), _sfx_playback.get_frames_available())
	if frames <= 0:
		return
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / float(frames)
		var freq := lerpf(f_start, f_end, pow(t, 0.65))
		phase += freq / _sample_rate
		var env := exp(-t * 4.2) * amp * master_volume
		var tone := sin(phase * TAU) + 0.3 * sin(phase * 2.4 * TAU)
		var s := lerpf(tone, randf_range(-1.0, 1.0), noise_mix) * env
		_sfx_playback.push_frame(Vector2(s, s))

func _push_chord(freqs: Array, dur: float) -> void:
	var frames := mini(int(_sample_rate * dur), _sfx_playback.get_frames_available())
	if frames <= 0:
		return
	var sub := maxi(1, int(frames / maxi(1, freqs.size())))
	var phase := 0.0
	for i in range(frames):
		var idx := mini(freqs.size() - 1, int(i / sub))
		var freq := float(freqs[idx])
		phase += freq / _sample_rate
		var local_t := float(i % sub) / float(sub)
		var env := exp(-local_t * 2.6) * (1.0 - float(i) / float(frames) * 0.35) * 0.42 * master_volume
		var s := (sin(phase * TAU) + 0.35 * sin(phase * 2.0 * TAU)) * env
		_sfx_playback.push_frame(Vector2(s, s))
