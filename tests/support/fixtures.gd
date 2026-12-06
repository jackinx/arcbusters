class_name Fixtures
extends RefCounted
## 테스트 공용 픽스처. data/*.json 을 읽어 결정적 월드를 만든다.
## 테스트 코드만 이 파일을 쓴다 (core/ 는 못 씀 — 리소스 로딩은 엔진 계층).

const UNITS_PATH := "res://data/units.json"
const WORLD_PATH := "res://data/world.json"


static func units() -> Array:
	var v = _json(UNITS_PATH)
	return v if v is Array else []


static func world_cfg() -> Dictionary:
	var v = _json(WORLD_PATH)
	return v if v is Dictionary else {}


## 평평한 지형 — 탄도 테스트의 기준면. y 가 클수록 아래.
static func flat_map(y_px: int = 500) -> HeightMap:
	var cfg: Dictionary = world_cfg()["terrain"]
	var step_fx := int(cfg["step_px"]) * 1000
	var n := int(int(cfg["width_px"]) * 1000 / step_fx) + 1
	var h := PackedInt32Array()
	h.resize(n)
	h.fill(y_px * 1000)
	return HeightMap.from_values(h, step_fx, int(cfg["base_floor_px"]) * 1000, int(cfg["min_h_px"]) * 1000)


## 지형만 있는 최소 월드 (탄도 단위 테스트용): 1:1, 유닛 2기, 기반 2기.
static func flat_world(wind_fx: int = 0, y_px: int = 500) -> Dictionary:
	var w := _skeleton()
	var map := flat_map(y_px)
	w["terrain"] = map
	for u in w["units"]:
		u["y_fx"] = map.height_at(int(u["x_fx"]))
	w["wind_fx"] = wind_fx
	return w


## 지형을 시드로 생성한 1:1 월드 (매치 테스트용).
static func seeded_world(seed_value: int = 7) -> Dictionary:
	var cfg: Dictionary = world_cfg()
	var w := _skeleton()
	w["terrain"] = HeightMap.generate(DetRng.new(seed_value), int(cfg["terrain"]["width_px"]) * 1000, cfg["terrain"])
	return w


static func match_1v1(seed_value: int = 7) -> MatchState:
	return MatchState.create(seed_value, units(), world_cfg())


## 평지 매치 — 조준이 필요한 테스트용 (자유 지형에서는 언덕에 막혀 조준해가 없다).
static func match_flat(seed_value: int = 7) -> MatchState:
	var m := match_1v1(seed_value)
	var map := flat_map(500)
	m.world["terrain"] = map
	for u in m.world["units"]:
		u["y_fx"] = map.height_at(int(u["x_fx"]))
	return m


static func _skeleton() -> Dictionary:
	var cfg: Dictionary = world_cfg()
	var tcfg: Dictionary = cfg["terrain"]
	var width_fx := int(tcfg["width_px"]) * 1000
	var units_cfg := units()
	var units_out: Array = []
	var xs: Array = cfg["units"]["x_px"]
	for team in 2:
		units_out.append({
			"id": team,
			"team": team,
			"x_fx": int(xs[team]) * 1000,
			"y_fx": 0,
			"hp": int(units_cfg[int(cfg["units"]["unit_def"])]["hp"]),
			"max_hp": int(units_cfg[int(cfg["units"]["unit_def"])]["hp"]),
			"unit_def": int(cfg["units"]["unit_def"]),
			"cooldown": 0,
		})
	var bases: Array = []
	var bx: Array = cfg["bases"]["x_px"]
	for team in 2:
		bases.append({
			"team": team,
			"x_fx": int(bx[team]) * 1000,
			"hp": int(cfg["bases"]["hp"]),
			"r_fx": int(cfg["bases"]["r_px"]) * 1000,
		})
	return {
		"mode": 0,
		"width_fx": width_fx,
		"height_fx": int(tcfg["height_px"]) * 1000,
		"terrain": null,
		"units": units_out,
		"bases": bases,
		"wind_fx": 0,
		"turn_index": 0,
		"turn_owner": 0,
		"phase": 1,
		"winner": -1,
		"effects": [],
	}


## 조준 해 탐색 (테스트 전용): 파워 고정, 각도를 훑어 목표 x 에 가장 가까운 착탄을 고른다.
static func find_shot(state: MatchState, target_x_fx: int, power_fx: int = 100_000) -> Dictionary:
	var best := {"angle_fx": 45_000, "power_fx": power_fx, "err": 1 << 60}
	var deg := 5
	while deg <= 85:
		var err := _aim_error(state, deg * 1000, power_fx, target_x_fx)
		if err < int(best["err"]):
			best = {"angle_fx": deg * 1000, "power_fx": power_fx, "err": err}
		deg += 1
	# 0.1도 정밀 탐색 (1도 격자의 양옆)
	var coarse: int = int(best["angle_fx"])
	for d in range(coarse - 1000, coarse + 1001, 100):
		var err2 := _aim_error(state, d, power_fx, target_x_fx)
		if err2 < int(best["err"]):
			best = {"angle_fx": d, "power_fx": power_fx, "err": err2}
	return best


## 현재 턴 주인으로 목표 x 를 조준해 발사한다.
static func fire_at(state: MatchState, target_x_fx: int, now_ms: int = 0, power_fx: int = 100_000) -> Dictionary:
	var aim := find_shot(state, target_x_fx, power_fx)
	return state.submit({
		"actor": int(state.world["turn_owner"]),
		"angle_fx": int(aim["angle_fx"]),
		"power_fx": int(aim["power_fx"]),
		"item": -1,
		"client_turn": int(state.world["turn_index"]),
	}, now_ms)


static func _aim_error(state: MatchState, angle_fx: int, power_fx: int, target_x_fx: int) -> int:
	var r := Ballistics.simulate({
		"actor": int(state.world["turn_owner"]),
		"angle_fx": angle_fx,
		"power_fx": power_fx,
		"item": -1,
		"client_turn": int(state.world["turn_index"]),
	}, state.world, state.units_cfg)
	if not bool(r["hit"]):
		return 1 << 60
	return absi(int(r["impact"]["x_fx"]) - target_x_fx)


static func _json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("%s 를 읽지 못함" % path)
		return null
	return JSON.parse_string(f.get_as_text())
