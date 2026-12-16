class_name MatchState
extends RefCounted
## 매치 상태 머신 — docs/02_PSEUDOCODE §7 + spec_terrain_v1 §6.
## 검증 → 시뮬레이션(복사본) → apply(한 곳) → 턴 이관 → 종료 판정.

const TURN_MS_1V1 := 15_000
const TURN_MS_TEAM := 12_000
## +3초 조준 유예는 폐기됐다 (REQ-003 #1.5, spec v1.3 §10.1). 턴은 엄격히 15초다.
const MAX_TURNS := 30
const AUTO_FIRE_POWER := 25_000

const PHASE_WAITING := 0
const PHASE_PICK := 1
const PHASE_AIM := 2
const PHASE_RESOLVE := 3
const PHASE_ENDED := 4
const WINNER_DRAW := 2

var world: Dictionary = {}
var units_cfg: Array = []
var world_cfg: Dictionary = {}
var turn_deadline_ms: int = 0
var current_angle_fx := 45_000
## 바라보는 방향: 1 = 오른쪽(기본), -1 = 왼쪽 (이슈 #2). 발사마다 자유롭게 지정한다.
var current_facing := 1
var replay: Array = []


static func create(seed_value: int, units_cfg_in: Array, world_cfg_in: Dictionary) -> MatchState:
	var m := MatchState.new()
	m.units_cfg = units_cfg_in
	m.world_cfg = world_cfg_in
	m._build_world(seed_value)
	m.begin_turn(0, 0)
	return m


func _build_world(seed_value: int) -> void:
	var tcfg: Dictionary = world_cfg["terrain"]
	var width_fx := int(tcfg["width_px"]) * 1000
	var terrain := HeightMap.generate(DetRng.new(seed_value), width_fx, tcfg)

	var def_index := int(world_cfg["units"]["unit_def"])
	var base_hp := int(units_cfg[def_index]["hp"])
	var xs: Array = world_cfg["units"]["x_px"]
	var units: Array = []
	for team in 2:
		var x_fx := int(xs[team]) * 1000
		units.append({
			"id": team,
			"team": team,
			"x_fx": x_fx,
			"y_fx": terrain.height_at(x_fx),
			"hp": base_hp,
			"max_hp": base_hp,
			"unit_def": def_index,
			"cooldown": 0,
		})

	var bases: Array = []
	var bx: Array = world_cfg["bases"]["x_px"]
	for team in 2:
		bases.append({
			"team": team,
			"x_fx": int(bx[team]) * 1000,
			"hp": int(world_cfg["bases"]["hp"]),
			"r_fx": int(world_cfg["bases"]["r_px"]) * 1000,
		})

	world = {
		"mode": int(world_cfg["mode"]),
		"width_fx": width_fx,
		"height_fx": int(tcfg["height_px"]) * 1000,
		"terrain": terrain,
		"units": units,
		"bases": bases,
		"wind_fx": int(world_cfg["wind_default"]) * 1000,
		"turn_index": 0,
		"turn_owner": 0,
		"phase": PHASE_AIM,
		"winner": -1,
		"effects": [],
		"crater_depth_fx": int(world_cfg["crater_depth_px"]) * 1000,
	}


## 발사 제출. 반환: {ok, code, result, state_hash}.
func submit(shot: Dictionary, now_ms: int) -> Dictionary:
	if int(world["phase"]) != PHASE_AIM:
		return _err("ERR_PHASE")
	if int(shot["actor"]) != int(world["turn_owner"]):
		return _err("ERR_NOT_YOUR_TURN")
	if int(shot.get("client_turn", int(world["turn_index"]))) != int(world["turn_index"]):
		return _err("ERR_STALE_TURN")
	var angle := int(shot["angle_fx"])
	var power := int(shot["power_fx"])
	if angle < 0 or angle > 90_000:
		return _err("ERR_ANGLE")
	if power < 0 or power > 100_000:
		return _err("ERR_POWER")
	var facing := int(shot.get("facing", current_facing))
	if facing != 1 and facing != -1:
		return _err("ERR_FACING")

	current_angle_fx = angle
	current_facing = facing
	var sim_shot := shot.duplicate()
	sim_shot["facing"] = facing
	world["phase"] = PHASE_RESOLVE
	var result := Ballistics.simulate(sim_shot, world, units_cfg)
	_apply(result)
	replay.append({
		"turn": int(world["turn_index"]),
		"actor": int(shot["actor"]),
		"angle_fx": angle,
		"power_fx": power,
		"facing": facing,
		"hit": bool(result["hit"]),
		"draw": false,
	})
	world["turn_index"] = int(world["turn_index"]) + 1
	_check_end(now_ms)
	if int(world["phase"]) != PHASE_ENDED:
		begin_turn(_next_actor(), now_ms)
	return {
		"ok": true,
		"code": "",
		"result": result,
		"state_hash": state_hash(),
	}


func begin_turn(actor: int, now_ms: int) -> void:
	world["phase"] = PHASE_AIM
	world["turn_owner"] = actor
	turn_deadline_ms = now_ms + _turn_ms()
	world["terrain"].tick_turn()
	_apply_lava()
	_check_end(now_ms)


## 시간 초과 시 자동 발사 (T4.03/T4.10). 현재 각도 + 파워 25%.
func tick(now_ms: int) -> Dictionary:
	if int(world["phase"]) != PHASE_AIM:
		return {"ok": false, "code": "ERR_PHASE"}
	if now_ms < turn_deadline_ms:
		return {"ok": false, "code": "ERR_NOT_DUE"}
	var shot := {
		"actor": int(world["turn_owner"]),
		"angle_fx": current_angle_fx,
		"power_fx": AUTO_FIRE_POWER,
		"facing": current_facing,
		"item": -1,
		"client_turn": int(world["turn_index"]),
	}
	return submit(shot, now_ms)


func state_hash() -> int:
	return Codec.fnv1a32(Codec.encode_world(world))


func winner_team() -> int:
	return int(world["winner"])


## 다음 발사자. 살아있는 유닛만 (1:1 은 단순 교대).
func _next_actor() -> int:
	var units: Array = world["units"]
	var n := units.size()
	var start := int(world["turn_owner"])
	for step in range(1, n + 1):
		var cand := (start + step) % n
		if int(units[cand]["hp"]) > 0:
			return cand
	return (start + 1) % n


func _turn_ms() -> int:
	return TURN_MS_1V1 if int(world["mode"]) == 0 else TURN_MS_TEAM


## 시뮬레이션 결과를 실제 월드에 반영하는 단 하나의 지점.
func _apply(result: Dictionary) -> void:
	world["terrain"] = result["terrain"]
	for d in result["damage"]:
		var amount := int(d["amount"])
		if amount <= 0:
			continue
		if int(d["target_kind"]) == 0:
			var u: Dictionary = world["units"][int(d["target_id"])]
			u["hp"] = maxi(0, int(u["hp"]) - amount)
		else:
			var b: Dictionary = world["bases"][int(d["target_id"])]
			b["hp"] = maxi(0, int(b["hp"]) - amount)
	for e in result["effects_added"]:
		world["effects"].append(e)


## 턴 시작 용암 틱 — 유닛당 1회 (T1.20/T1.21).
func _apply_lava() -> void:
	var effects: Array = world["effects"]
	var hit_units := {}
	for e in effects:
		if int(e["kind"]) != Ballistics.KIND_LAVA:
			continue
		for u in world["units"]:
			if int(u["hp"]) <= 0 or hit_units.has(int(u["id"])):
				continue
			var d := Ballistics.distance_fx(int(u["x_fx"]), int(u["y_fx"]), int(e["x_fx"]), int(e["y_fx"]))
			if d >= int(e["radius_fx"]):
				continue
			hit_units[int(u["id"])] = true
			u["hp"] = maxi(0, int(u["hp"]) - Ballistics.LAVA_DPS)

	var alive: Array = []
	for e in effects:
		if int(e["kind"]) != Ballistics.KIND_LAVA:
			alive.append(e)
			continue
		var t := int(e["ttl_turns"]) - 1
		if t > 0:
			e["ttl_turns"] = t
			alive.append(e)
	world["effects"] = alive


## 종료 판정: 기반 HP 0 → 유닛 전멸 → 30턴 캡 (D3 순서, 동시 조건은 무승부 우선).
func _check_end(now_ms: int) -> void:
	if int(world["phase"]) == PHASE_ENDED:
		return
	var b0 := _base_hp(0)
	var b1 := _base_hp(1)
	if b0 <= 0 and b1 <= 0:
		_end(WINNER_DRAW, now_ms)
		return
	if b0 <= 0:
		_end(1, now_ms)
		return
	if b1 <= 0:
		_end(0, now_ms)
		return
	var a0 := _alive_units(0)
	var a1 := _alive_units(1)
	if a0 == 0 and a1 == 0:
		_end(WINNER_DRAW, now_ms)
		return
	if a0 == 0:
		_end(1, now_ms)
		return
	if a1 == 0:
		_end(0, now_ms)
		return
	if int(world["turn_index"]) >= MAX_TURNS:
		var p0 := b0 * 1000 / maxi(1, int(world_cfg["bases"]["hp"]))
		var p1 := b1 * 1000 / maxi(1, int(world_cfg["bases"]["hp"]))
		if p0 != p1:
			_end(0 if p0 > p1 else 1, now_ms)
		elif a0 != a1:
			_end(0 if a0 > a1 else 1, now_ms)
		else:
			_end(WINNER_DRAW, now_ms)


func _end(winner: int, _now_ms: int) -> void:
	world["phase"] = PHASE_ENDED
	world["winner"] = winner
	if winner == WINNER_DRAW and not replay.is_empty():
		replay[replay.size() - 1]["draw"] = true


func _base_hp(team: int) -> int:
	for b in world["bases"]:
		if int(b["team"]) == team:
			return int(b["hp"])
	return 0


func _alive_units(team: int) -> int:
	var n := 0
	for u in world["units"]:
		if int(u["team"]) == team and int(u["hp"]) > 0:
			n += 1
	return n


func _err(code: String) -> Dictionary:
	return {"ok": false, "code": code, "result": {}, "state_hash": state_hash()}
