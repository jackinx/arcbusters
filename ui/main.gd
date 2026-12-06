extends Node2D
## G2 핫시트 1:1 — 볼케이노 1종으로 한 판 완주.
## 규칙 계산은 전부 core/ (MatchState·Ballistics). 이 파일은 그리기와 버튼만 한다.
## 턴 시간은 MatchState 가 관리한다 (1:1 = 15초 + 첫 입력 3초 유예 1회).

const SCREEN := Vector2(1280, 720)
const ANGLE_STEP := 1_000   # 1도 (deg_fx)
const POWER_STEP := 5_000   # 5%
const MUZZLE_FX := 20_000

var m: MatchState = null
var units_cfg: Array = []
var world_cfg: Dictionary = {}
var aim_angle := 45_000
var aim_power := 65_000
var notice := ""

var _label_turn: Label
var _label_sub: Label
var _label_angle: Label
var _label_power: Label
var _label_wind: Label
var _label_notice: Label
var _button_fire: Button
var _time_left_ms := 0


func _ready() -> void:
	units_cfg = _load_json("res://data/units.json")
	world_cfg = _load_json("res://data/world.json")
	_start_match()
	_build_ui()


func _process(delta: float) -> void:
	if m == null:
		return
	if int(m.world["phase"]) == MatchState.PHASE_AIM:
		_time_left_ms = maxi(0, m.turn_deadline_ms - _now_ms())
		if _time_left_ms <= 0:
			_fire(true)
		_update_labels()


# ---------------------------------------------------------------- 매치 제어

func _start_match() -> void:
	var seed_value := 7
	m = MatchState.create(seed_value, units_cfg, world_cfg)
	aim_angle = 45_000
	aim_power = 65_000
	notice = ""
	_time_left_ms = MatchState.TURN_MS_1V1


func _fire(is_auto := false) -> void:
	if m == null or int(m.world["phase"]) != MatchState.PHASE_AIM:
		return
	var shot := {
		"actor": int(m.world["turn_owner"]),
		"angle_fx": aim_angle,
		"power_fx": MatchState.AUTO_FIRE_POWER if is_auto else aim_power,
		"item": -1,
		"client_turn": int(m.world["turn_index"]),
	}
	var res := m.submit(shot, _now_ms())
	if not bool(res["ok"]):
		notice = "거절: %s" % str(res["code"])
		_update_labels()
		return
	notice = ""
	if int(m.world["phase"]) == MatchState.PHASE_ENDED:
		notice = _result_text()
	_update_labels()
	queue_redraw()


func _result_text() -> String:
	var w := m.winner_team()
	if w == MatchState.WINNER_DRAW:
		return "무승부 — 기반 HP 동률"
	return "팀 %d 승리!" % w


func _aim(delta_fx: int) -> void:
	aim_angle = clampi(aim_angle + delta_fx, 0, 90_000)
	m.on_first_aim_input(_now_ms())
	_update_labels()
	queue_redraw()


func _aim_power(delta_fx: int) -> void:
	aim_power = clampi(aim_power + delta_fx, 0, 100_000)
	queue_redraw()


# ---------------------------------------------------------------- 그리기

func _draw() -> void:
	if m == null:
		return
	var terrain: HeightMap = m.world["terrain"]
	var step := float(terrain.step_fx) / 1000.0

	var poly := PackedVector2Array()
	for i in terrain.size():
		poly.append(Vector2(i * step, float(terrain.h[i]) / 1000.0))
	poly.append(Vector2(SCREEN.x, SCREEN.y))
	poly.append(Vector2(0, SCREEN.y))
	draw_colored_polygon(poly, Color(0.22, 0.18, 0.15))

	var line := PackedVector2Array()
	for i in terrain.size():
		line.append(Vector2(i * step, float(terrain.h[i]) / 1000.0))
	draw_polyline(line, Color(0.45, 0.36, 0.24), 2.0)

	# 용암 지대 — 지표면을 따라 26px 두께의 웅덩이로 그린다
	for e in m.world["effects"] as Array:
		if int(e["kind"]) != Ballistics.KIND_LAVA:
			continue
		var cx := int(e["x_fx"])
		var r := int(e["radius_fx"])
		var idx: Array[int] = []
		for i in terrain.size():
			if absi(i * terrain.step_fx - cx) <= r:
				idx.append(i)
		if idx.size() < 2:
			continue
		var pool := PackedVector2Array()
		for i in idx:
			pool.append(Vector2(i * step, float(terrain.h[i]) / 1000.0))
		for k in range(idx.size() - 1, -1, -1):
			var j: int = idx[k]
			pool.append(Vector2(j * step, float(terrain.h[j]) / 1000.0 + 26.0))
		draw_colored_polygon(pool, Color(1.0, 0.35, 0.05, 0.6))

	# 기반
	for b in m.world["bases"] as Array:
		var bx := float(int(b["x_fx"])) / 1000.0
		var by := float(terrain.height_at(int(b["x_fx"]))) / 1000.0
		var col := Color(0.25, 0.45, 0.95) if int(b["team"]) == 0 else Color(0.95, 0.3, 0.3)
		draw_rect(Rect2(bx - 23.0, by - 30.0, 46.0, 30.0), col)
		var hp_frac := float(int(b["hp"])) / float(maxi(1, int(world_cfg["bases"]["hp"])))
		draw_rect(Rect2(bx - 23.0, by - 38.0, 46.0, 5.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bx - 23.0, by - 38.0, 46.0 * hp_frac, 5.0), Color(0.4, 1.0, 0.4))

	# 유닛
	for u in m.world["units"] as Array:
		var ux := float(int(u["x_fx"])) / 1000.0
		var uy := float(int(u["y_fx"])) / 1000.0
		var team_col := Color(0.35, 0.6, 1.0) if int(u["team"]) == 0 else Color(1.0, 0.45, 0.45)
		if int(u["hp"]) <= 0:
			draw_line(Vector2(ux - 12, uy - 18), Vector2(ux + 12, uy - 6), Color(0.5, 0.5, 0.5), 3.0)
			continue
		draw_circle(Vector2(ux, uy - 14.0), 14.0, team_col)
		var hp_frac := float(int(u["hp"])) / float(maxi(1, int(u["max_hp"])))
		draw_rect(Rect2(ux - 20.0, uy - 40.0, 40.0, 5.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(ux - 20.0, uy - 40.0, 40.0 * hp_frac, 5.0), Color(0.4, 1.0, 0.4))

	# 조준 표시 (현재 턴 주인)
	if int(m.world["phase"]) == MatchState.PHASE_AIM:
		var owner_id := int(m.world["turn_owner"])
		var owner: Dictionary = m.world["units"][owner_id]
		var ox := float(int(owner["x_fx"])) / 1000.0
		var oy := float(int(owner["y_fx"])) / 1000.0 - float(MUZZLE_FX) / 1000.0
		var rad := deg_to_rad(float(aim_angle) / 1000.0)
		var dir := Vector2(cos(rad), -sin(rad))
		draw_line(Vector2(ox, oy), Vector2(ox, oy) + dir * 90.0, Color(1, 1, 1, 0.85), 3.0)
		draw_circle(Vector2(ox, oy), 4.0, Color(1, 1, 1, 0.9))


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)

	_label_turn = _make_label(hud, Vector2(24, 14), 26)
	_label_sub = _make_label(hud, Vector2(24, 50), 18)
	_label_wind = _make_label(hud, Vector2(24, 76), 18)
	_label_notice = _make_label(hud, Vector2(24, 104), 22)
	_label_angle = _make_label(hud, Vector2(24, 596), 20)
	_label_power = _make_label(hud, Vector2(360, 596), 20)

	var row := HBoxContainer.new()
	row.position = Vector2(24, 640)
	row.add_theme_constant_override("separation", 12)
	hud.add_child(row)
	_button(row, "각도 -5", func() -> void: _aim(-5 * ANGLE_STEP))
	_button(row, "각도 -1", func() -> void: _aim(-ANGLE_STEP))
	_button(row, "각도 +1", func() -> void: _aim(ANGLE_STEP))
	_button(row, "각도 +5", func() -> void: _aim(5 * ANGLE_STEP))
	_button(row, "파워 -5", func() -> void: _aim_power(-POWER_STEP))
	_button(row, "파워 +5", func() -> void: _aim_power(POWER_STEP))
	_button_fire = _button(row, "발사!", func() -> void: _fire())
	_button(row, "새 판", func() -> void: _restart())
	_update_labels()


func _restart() -> void:
	_start_match()
	_update_labels()
	queue_redraw()


func _make_label(parent: Control, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, 56)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _update_labels() -> void:
	if m == null:
		return
	var phase := int(m.world["phase"])
	if phase == MatchState.PHASE_ENDED:
		_label_turn.text = _result_text()
		_label_notice.text = "새 판을 눌러 다시 시작"
	else:
		_label_turn.text = "팀 %d 차례 — %s" % [int(m.world["units"][int(m.world["turn_owner"])]["team"]),
			"파랑" if int(m.world["turn_owner"]) == 0 else "빨강"]
		_label_notice.text = notice
	var wind := int(m.world["wind_fx"]) / 1000
	_label_sub.text = "턴 %d/%d   남은 시간 %.1f초" % [int(m.world["turn_index"]) + 1,
		MatchState.MAX_TURNS, float(_time_left_ms) / 1000.0]
	_label_wind.text = "바람 0" if wind == 0 else "바람 %s%d" % ["→" if wind > 0 else "←", absi(wind)]
	_label_angle.text = "각도 %d°" % (aim_angle / 1000)
	_label_power.text = "파워 %d%%" % (aim_power / 1000)
	var active := phase == MatchState.PHASE_AIM
	_button_fire.disabled = not active


func _now_ms() -> int:
	return int(Time.get_ticks_msec())


func _load_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("%s 없음" % path)
		return []
	return JSON.parse_string(f.get_as_text())
