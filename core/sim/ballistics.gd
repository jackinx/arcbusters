class_name Ballistics
extends RefCounted
## 탄도·피해 시뮬레이션 — docs/02_PSEUDOCODE §5 + spec_terrain_v1 §3~5 계약.
## 순수 함수: world 를 복사해서 계산하고 결과만 돌려준다. 상태 변경은 MatchState.apply 한 곳.
## 모든 수치는 Fx(실수 x 1000) 정수. float 은 경계(JSON → Fx)에서만 등장한다.

const GRAVITY := 900_000            # px/s^2 (Fx)
const POWER_MAX_SPEED := 1_100_000  # 100% 파워의 발사 속도 (px/s, Fx)
const DT_MS := 8                    # 물리 간격
const MAX_FLIGHT_MS := 12_000       # 최대 비행 시간
const PROJ_R := 6_000               # 발사체 반경
const TERRAIN_EPS := 500            # 충돌 여유
const WIND_K := 6_000               # 바람 1단위당 가속 (px/s^2, Fx)
const SUBSTEP_FX := 1_000           # 세분화 목표 이동량 (1px)
const MUZZLE_FX := 20_000           # 포구 높이 (지표면 위 20px)
const MAX_TARGET_DAMAGE := 180      # 단일 턴 대상별 피해 상한
const DEFAULT_CRATER_DEPTH_FX := 60_000
const CRATER_VOLCANO_MUL_FX := 1_600  # 볼케이노 크레이터 x1.6
const LAVA_TTL_TURNS := 2
const LAVA_DPS := 25
const KIND_LAVA := 1


## 용암 영역 반경 = 크레이터 반경 x1.6 (KI-04 확정: 스플래시 90px 와 별개).
static func lava_radius_fx(crater_r_fx: int) -> int:
	return Fx.mul(crater_r_fx, CRATER_VOLCANO_MUL_FX)


## 바람 가속 (수평 성분만). T1.11: k*wind 비례.
static func wind_accel(wind_fx: int, coeff_fx: int) -> int:
	return Fx.mul(Fx.mul(wind_fx, WIND_K), coeff_fx)


static func distance_fx(ax_fx: int, ay_fx: int, bx_fx: int, by_fx: int) -> int:
	var dx := ax_fx - bx_fx
	var dy := ay_fx - by_fx
	return Fx.sqrt(Fx.mul(dx, dx) + Fx.mul(dy, dy))


## 선형 감쇠 피해. d >= splash → 0. 대상별 상한 180.
static func damage_at(dist_fx: int, splash_r_fx: int, base_damage: int) -> int:
	if splash_r_fx <= 0 or dist_fx >= splash_r_fx:
		return 0
	var dmg := Fx.mul(base_damage, Fx.SCALE - Fx.div(dist_fx, splash_r_fx))
	return clampi(dmg, 0, MAX_TARGET_DAMAGE)


## 한 발 시뮬레이션. world 는 변경하지 않는다 (지형은 복사본에 파인다).
static func simulate(shot: Dictionary, world: Dictionary, units_cfg: Array) -> Dictionary:
	var actor := int(shot["actor"])
	var unit: Dictionary = world["units"][actor]
	var ud: Dictionary = units_cfg[int(unit["unit_def"])]
	var terrain: HeightMap = world["terrain"].copy_map()

	var angle := clampi(int(shot["angle_fx"]), 0, 90_000)
	var power := clampi(int(shot["power_fx"]), 0, 100_000)
	# 좌우 방향(이슈 #2): facing=-1 이면 바라보는 방향이 왼쪽 → 발사 방향이 수평 거울상.
	# 각도 0~90° 는 "바라보는 방향 기준"이며, 바람(ax)은 월드 좌표라 뒤집지 않는다.
	var facing := int(shot.get("facing", 1))
	if facing != -1:
		facing = 1
	var v := Fx.div(Fx.mul(power, POWER_MAX_SPEED), 100_000)
	var vx := Fx.mul(v, Trig.cos_deg(angle)) * facing
	var vy := -Fx.mul(v, Trig.sin_deg(angle))
	var ax := wind_accel(int(world["wind_fx"]), Fx.of(ud["wind_coeff"]))
	var shooter_team := int(unit["team"])

	var pos_x := int(unit["x_fx"])
	var pos_y := int(unit["y_fx"]) - MUZZLE_FX
	var trail := PackedInt32Array([pos_x, pos_y])
	var elapsed := 0
	var hit := false

	while elapsed < MAX_FLIGHT_MS:
		var speed := maxi(absi(vx), absi(vy))
		var steps := maxi(1, int(Fx.mul(speed, DT_MS) / SUBSTEP_FX))
		for s in steps:
			vx += _div_round(Fx.mul(ax, DT_MS), steps)
			vy += _div_round(Fx.mul(GRAVITY, DT_MS), steps)
			var nx := pos_x + _div_round(Fx.mul(vx, DT_MS), steps)
			var ny := pos_y + _div_round(Fx.mul(vy, DT_MS), steps)
			if nx < 0 or nx >= int(world["width_fx"]) or ny < 0 or ny >= int(world["height_fx"]):
				return _miss(trail, terrain, elapsed)
			if ny + PROJ_R + TERRAIN_EPS >= terrain.height_at(nx) or terrain.wall_hit(nx, ny):
				hit = true
				pos_x = nx
				pos_y = ny
				trail.append(nx)
				trail.append(ny)
				break
			pos_x = nx
			pos_y = ny
			trail.append(nx)
			trail.append(ny)
		elapsed += DT_MS
		if hit:
			break

	if not hit:
		return _miss(trail, terrain, MAX_FLIGHT_MS)

	var crater_r := Fx.of(ud["crater_r"])
	var depth := int(world.get("crater_depth_fx", DEFAULT_CRATER_DEPTH_FX))
	var effects: Array = []
	var damage: Array = []

	# 기반(구조물)에 닿은 탄은 구조물이 흡수한다 — 지형을 파지 않는다 (스펙 T1.17).
	var absorbed_by_base := false
	for b in world["bases"]:
		if absi(pos_x - int(b["x_fx"])) <= int(b.get("r_fx", 0)):
			absorbed_by_base = true
			break

	if crater_r > 0 and str(ud.get("ability_key", "")) == "lava_zone":
		crater_r = lava_radius_fx(crater_r)

	var carved := 0
	if crater_r > 0 and not absorbed_by_base:
		carved = terrain.carve(pos_x, crater_r, depth)

	var splash_r := Fx.of(ud["splash_r"])
	var base_damage := int(ud["base_damage"])
	for u in world["units"]:
		if int(u["hp"]) <= 0:
			continue
		var d := distance_fx(pos_x, pos_y, int(u["x_fx"]), int(u["y_fx"]))
		var dmg := damage_at(d, splash_r, base_damage)
		if dmg <= 0:
			continue
		var friendly := int(u["team"]) == shooter_team
		if friendly:
			dmg = dmg / 2  # 아군 오사 50%, 내림
		damage.append({
			"target_kind": 0,
			"target_id": int(u["id"]),
			"amount": dmg,
			"source_team": shooter_team,
			"friendly": friendly,
		})
	for b in world["bases"]:
		if int(b["hp"]) <= 0:
			continue
		var bx := int(b["x_fx"])
		var d := distance_fx(pos_x, pos_y, bx, terrain.height_at(bx))
		var dmg := damage_at(d, splash_r, base_damage)
		if dmg <= 0:
			continue
		if int(b["team"]) == shooter_team:
			dmg = dmg / 2
		damage.append({
			"target_kind": 1,
			"target_id": int(b["team"]),
			"amount": dmg,
			"source_team": shooter_team,
			"friendly": int(b["team"]) == shooter_team,
		})

	# 테슬라 연쇄 (spec v1.3 §10.2): 기본 피해 후 140px 이내 최근접 적에게 55% → 25%.
	# 홉 합계 100+55+25 = 180 = 단일 턴 상한과 일치한다. 대상별 누적은 180 으로 클램프.
	var chain_count := int(ud.get("chain_count", 0))
	if chain_count > 0:
		var ratios: Array = ud.get("chain_ratios", [])
		var chain_range_fx := Fx.of(ud.get("chain_range", 0))
		var from_x := pos_x
		var from_y := pos_y
		var already := {}
		for hop in mini(chain_count, ratios.size()):
			var best_id := -1
			var best_x := 0
			var best_y := 0
			var best_d := 0x7FFFFFFF
			for u in world["units"]:
				if int(u["hp"]) <= 0 or int(u["team"]) == shooter_team:
					continue
				if already.has(int(u["id"])):
					continue
				var d := distance_fx(from_x, from_y, int(u["x_fx"]), int(u["y_fx"]))
				if d <= chain_range_fx and d < best_d:
					best_d = d
					best_id = int(u["id"])
					best_x = int(u["x_fx"])
					best_y = int(u["y_fx"])
			if best_id < 0:
				break
			already[best_id] = true
			var ratio_fx := Fx.of(ratios[hop])
			var amt := (base_damage * ratio_fx + Fx.HALF) / Fx.SCALE
			if amt <= 0:
				continue
			# 같은 대상이 이미 스플래시로 맞았다면 합계를 180 이하로 유지한다.
			var prior := 0
			for d2 in damage as Array:
				if int(d2["target_kind"]) == 0 and int(d2["target_id"]) == best_id:
					prior += int(d2["amount"])
			amt = clampi(amt, 0, maxi(0, MAX_TARGET_DAMAGE - prior))
			if amt <= 0:
				break
			damage.append({
				"target_kind": 0,
				"target_id": best_id,
				"amount": amt,
				"source_team": shooter_team,
				"friendly": false,
				"chain_hop": hop + 1,
			})
			from_x = best_x
			from_y = best_y

	if str(ud.get("ability_key", "")) == "lava_zone":
		effects.append({
			"kind": KIND_LAVA,
			"x_fx": pos_x,
			"y_fx": terrain.height_at(pos_x),
			"radius_fx": crater_r,
			"ttl_turns": LAVA_TTL_TURNS,
			"owner_team": shooter_team,
			"payload": {"dps": LAVA_DPS},
			"movement_blocked": true,
			"burrow_blocked": true,
		})

	return {
		"shot": shot,
		"hit": true,
		"impact": {"x_fx": pos_x, "y_fx": pos_y},
		"trajectory_hash": Codec.fnv1a32(trail.to_byte_array()),
		"terrain_delta": carved,
		"terrain_hash": terrain.hash(),
		"terrain": terrain,
		"damage": damage,
		"effects_added": effects,
		"flight_ms": elapsed,
	}


static func _miss(trail: PackedInt32Array, terrain: HeightMap, elapsed: int) -> Dictionary:
	return {
		"shot": {},
		"hit": false,
		"impact": {},
		"trajectory_hash": Codec.fnv1a32(trail.to_byte_array()),
		"terrain_delta": 0,
		"terrain_hash": terrain.hash(),
		"terrain": terrain,
		"damage": [],
		"effects_added": [],
		"flight_ms": elapsed,
	}


## int 나눗셈 + half-away 반올림 (음수 포함).
static func _div_round(a: int, b: int) -> int:
	if b == 0:
		return 0
	if a >= 0:
		return (a + b / 2) / b
	return -((-a + b / 2) / b)
