extends GdUnitTestSuite
## T1.xx — 탄도·피해 (docs/02_PSEUDOCODE §5, spec_terrain_v1 §3~5).
## 모든 판정은 Fx 정수. 테스트만 float 을 써서 해석해와 비교한다.

const POWER := 60_000
const GOLDEN_BALLISTICS := "res://tests/golden/ballistics_200.json"


func test_T1_01_range_matches_analytic_solution_in_no_wind() -> void:
	# 해석해: R = (v cosθ/g)(v sinθ + sqrt(v²sin²θ + 2gh))
	# 포구는 지면 위 20px, 발사체는 반경+여유(6.5px)만큼 먼저 멈춘다 → 유효 높이 13.5px.
	# 허용 오차: 8ms 오일러 + 1px 세분화의 이산화 오차 (카탈로그의 ±1Fx 는 해석적분 없이는 불가능).
	var w := Fixtures.flat_world(0)
	var muzzle_y := 500.0 - 20.0
	var impact_y := 500.0 - 6.5
	var h_eff := impact_y - muzzle_y  # 착탄면이 포구보다 13.5px 아래 = 발사점이 그만큼 위
	for power in [40_000, 60_000, 80_000]:
		var r := _sim(w, _shot(0, 45_000, power))
		assert_that(bool(r["hit"])).override_failure_message("power %d: 지면 충돌 없음" % power).is_true()
		var range_sim := float(int(r["impact"]["x_fx"]) - int(w["units"][0]["x_fx"])) / 1000.0
		var v := float(power) / 100_000.0 * 1100.0
		var c := cos(deg_to_rad(45.0))
		var s := sin(deg_to_rad(45.0))
		var range_analytic := (v * c / 900.0) * (v * s + sqrt(v * v * s * s + 2.0 * 900.0 * h_eff))
		var err := absf(range_sim - range_analytic)
		assert_that(err / range_analytic).override_failure_message(
			"power %d: sim %.1fpx vs 해석해 %.1fpx" % [power, range_sim, range_analytic]
		).is_less_equal(0.015)
		assert_that(err).is_less_equal(4.0)


func test_T1_02_identical_input_produces_identical_trajectory() -> void:
	var w := Fixtures.flat_world(2500)
	var a := _sim(w, _shot(0, 37_500, 72_000))
	var b := _sim(w, _shot(0, 37_500, 72_000))
	assert_that(int(b["trajectory_hash"])).is_equal(int(a["trajectory_hash"]))
	assert_that(b["impact"]).is_equal(a["impact"])
	assert_that(int(b["terrain_hash"])).is_equal(int(a["terrain_hash"]))


func test_T1_02b_simulate_does_not_mutate_the_world() -> void:
	var w := Fixtures.flat_world(0)
	var terrain: HeightMap = w["terrain"]
	var before := terrain.hash()
	_sim(w, _shot(0, 45_000, 80_000))
	assert_that(terrain.hash()).is_equal(before)


func test_T1_03_splash_damage_falls_off_linearly() -> void:
	var splash := 90_000
	var base := 120
	assert_that(Ballistics.damage_at(0, splash, base)).is_equal(base)
	assert_that(Ballistics.damage_at(45_000, splash, base)).is_equal(60)
	assert_that(Ballistics.damage_at(89_000, splash, base)).is_equal(1)
	assert_that(Ballistics.damage_at(90_000, splash, base)).is_equal(0)
	assert_that(Ballistics.damage_at(200_000, splash, base)).is_equal(0)


func test_T1_03b_distance_is_euclidean_in_fx() -> void:
	assert_that(Ballistics.distance_fx(0, 0, 3_000, 4_000)).is_equal(5_000)
	assert_that(Ballistics.distance_fx(10_000, 10_000, 10_000, 10_000)).is_equal(0)
	assert_that(Ballistics.distance_fx(0, 0, -3_000, -4_000)).is_equal(5_000)


func test_T1_04_projectile_stops_at_the_surface() -> void:
	var w := Fixtures.flat_world(0)
	var r := _sim(w, _shot(0, 45_000, 90_000))
	assert_that(bool(r["hit"])).is_true()
	var impact_y := int(r["impact"]["y_fx"])
	var terrain: HeightMap = w["terrain"]
	var surface := terrain.height_at(int(r["impact"]["x_fx"]))
	assert_that(impact_y).is_less_equal(surface)
	assert_that(impact_y + Ballistics.PROJ_R + Ballistics.TERRAIN_EPS).is_greater_equal(surface)


func test_T1_05_leaving_the_map_is_a_miss_with_no_damage() -> void:
	var w := Fixtures.flat_world(0)
	var terrain: HeightMap = w["terrain"]
	var before := terrain.hash()
	var r := _sim(w, _shot(0, 85_000, 100_000))
	assert_that(bool(r["hit"])).override_failure_message("85도/100% 는 맵 위로 이탈해야 함").is_false()
	assert_that(r["damage"]).is_empty()
	assert_that(int(r["terrain_hash"])).is_equal(before)
	assert_that(int(r["terrain_delta"])).is_equal(0)


func test_T1_06_friendly_fire_is_halved() -> void:
	var w := Fixtures.flat_world(0)
	var terrain: HeightMap = w["terrain"]
	var impact: Dictionary = _sim(w, _shot(0, 45_000, 70_000))["impact"]
	var ix := int(impact["x_fx"])
	var ground := terrain.height_at(ix)
	# 착탄점 좌우 같은 거리에 아군(추가 유닛)과 적을 세운다 → 피해만 1/2 로 갈린다
	w["units"].append({"id": 2, "team": 0, "x_fx": ix - 30_000, "y_fx": ground,
		"hp": 320, "max_hp": 320, "unit_def": 0, "cooldown": 0})
	w["units"][1]["x_fx"] = ix + 30_000
	w["units"][1]["y_fx"] = ground
	var r := _sim(w, _shot(0, 45_000, 70_000))
	var ally := -1
	var enemy := -1
	for d in r["damage"] as Array:
		if int(d["target_kind"]) != 0:
			continue
		if int(d["target_id"]) == 2:
			ally = int(d["amount"])
		elif int(d["target_id"]) == 1:
			enemy = int(d["amount"])
	assert_that(ally).override_failure_message("아군 피해 이벤트 없음").is_greater(0)
	assert_that(enemy).is_greater(0)
	assert_that(ally).override_failure_message("아군은 내림 50%%: %d vs %d" % [ally, enemy]).is_equal(enemy / 2)


func test_T1_07_self_damage_is_halved() -> void:
	var w := Fixtures.flat_world(0)
	# 90도 파워 1% → 제자리로 떨어져 자기 자신을 때린다
	var r := _sim(w, _shot(0, 90_000, 1_000))
	assert_that(bool(r["hit"])).is_true()
	var self_dmg := -1
	var friendly := false
	for d in r["damage"] as Array:
		if int(d["target_kind"]) == 0 and int(d["target_id"]) == 0:
			self_dmg = int(d["amount"])
			friendly = bool(d["friendly"])
	assert_that(self_dmg).override_failure_message("자기 피해 이벤트 없음").is_greater(0)
	assert_that(friendly).is_true()
	assert_that(self_dmg).is_less_equal(120 / 2)


func test_T1_08_base_hit_reduces_base_hp_only() -> void:
	var w := Fixtures.flat_world(0)
	var impact: Dictionary = _sim(w, _shot(0, 45_000, 70_000))["impact"]
	w["bases"][1]["x_fx"] = int(impact["x_fx"])
	var before_hp := int(w["bases"][1]["hp"])
	var before_units := int(w["units"][1]["hp"])
	var r := _sim(w, _shot(0, 45_000, 70_000))
	var base_dmg := 0
	for d in r["damage"] as Array:
		if int(d["target_kind"]) == 1 and int(d["target_id"]) == 1:
			base_dmg = int(d["amount"])
	assert_that(base_dmg).override_failure_message("기반 피해 이벤트 없음").is_greater(0)
	assert_that(before_hp).is_equal(int(w["bases"][1]["hp"]))  # 시뮬은 월드를 안 바꾼다
	assert_that(before_units).is_equal(int(w["units"][1]["hp"]))


func test_T1_11_wind_acceleration_is_horizontal_and_proportional() -> void:
	var a1 := Ballistics.wind_accel(1_000, 1_000)
	var a5 := Ballistics.wind_accel(5_000, 1_000)
	assert_that(a5).is_equal(a1 * 5)
	assert_that(Ballistics.wind_accel(5_000, 1_500)).is_equal(a5 * 3 / 2)
	assert_that(Ballistics.wind_accel(-5_000, 1_000)).is_equal(-a5)
	assert_that(Ballistics.wind_accel(0, 1_000)).is_equal(0)


func test_T1_11b_wind_drifts_the_shot_horizontally() -> void:
	var calm := Fixtures.flat_world(0)
	var windy := Fixtures.flat_world(10_000)
	var x0 := int(_sim(calm, _shot(0, 70_000, 80_000))["impact"]["x_fx"])
	var x1 := int(_sim(windy, _shot(0, 70_000, 80_000))["impact"]["x_fx"])
	assert_that(x1 - x0).override_failure_message("순풍이면 더 멀리 가야 함").is_greater(20_000)


func test_T1_12_terrain_change_alters_impact_but_stays_deterministic() -> void:
	var w := Fixtures.flat_world(0)
	var terrain: HeightMap = w["terrain"]
	var flat_x := int(_sim(w, _shot(0, 45_000, 70_000))["impact"]["x_fx"])
	terrain.carve(flat_x, 200_000, 100_000)  # 착탄 지점 근처를 크게 파둔다
	var a := _sim(w, _shot(0, 45_000, 70_000))
	var b := _sim(w, _shot(0, 45_000, 70_000))
	assert_that(int(a["impact"]["x_fx"])).is_not_equal(flat_x)
	assert_that(int(a["trajectory_hash"])).is_equal(int(b["trajectory_hash"]))


func test_T1_15_volcano_direct_hit_caps_at_180() -> void:
	var m := Fixtures.match_flat(2)
	var res := Fixtures.fire_at(m, int(m.world["units"][1]["x_fx"]), 0)
	var direct := 0
	for d in res["result"]["damage"] as Array:
		assert_that(int(d["amount"])).is_less_equal(Ballistics.MAX_TARGET_DAMAGE)
		if int(d["target_kind"]) == 0 and int(d["target_id"]) == 1:
			direct = int(d["amount"])
	assert_that(direct).override_failure_message("직격 피해 이벤트 없음").is_greater(80)
	assert_that(direct).is_less_equal(120)  # units.json base_damage 정본


func test_T1_16_splash_boundary_is_exclusive_and_monotonic() -> void:
	assert_that(Ballistics.damage_at(90_000, 90_000, 120)).is_equal(0)
	assert_that(Ballistics.damage_at(200_000, 90_000, 120)).is_equal(0)
	assert_that(Ballistics.damage_at(80_000, 90_000, 120)).is_greater(0)
	# 반경 안에서는 거리가 늘수록 피해가 단조 감소한다
	var prev := 1000
	for d in range(0, 90_000, 5_000):
		var dmg := Ballistics.damage_at(d, 90_000, 120)
		assert_that(dmg).is_less_equal(prev)
		prev = dmg


func test_T1_19_miss_keeps_terrain_and_hp_untouched() -> void:
	var m := Fixtures.match_1v1(3)
	var before_hash := m.state_hash()
	var res := m.submit(_shot(0, 85_000, 100_000), 0)
	assert_that(bool(res["ok"])).is_true()
	assert_that(bool(res["result"]["hit"])).is_false()
	assert_that(int(m.world["units"][1]["hp"])).is_equal(int(m.world["units"][1]["max_hp"]))
	assert_that(int(m.world["bases"][1]["hp"])).is_equal(int(m.world_cfg["bases"]["hp"]))
	assert_that(m.state_hash()).is_not_equal(before_hash)  # 턴 인덱스는 진행된다


func test_T1_23_unit_inside_carved_terrain_is_not_teleported() -> void:
	var m := Fixtures.match_1v1(5)
	var y_before := int(m.world["units"][0]["y_fx"])
	var x_before := int(m.world["units"][0]["x_fx"])
	# 자기 발밑에 90도로 쏘아 지형을 파도 좌표를 보정하지 않는다 (spec §7-15)
	m.submit(_shot(0, 90_000, 1_000), 0)
	assert_that(int(m.world["units"][0]["y_fx"])).is_equal(y_before)
	assert_that(int(m.world["units"][0]["x_fx"])).is_equal(x_before)


func test_T3_03_volcano_lava_radius_is_1_6x_crater_and_splash_stays_90() -> void:
	# KI-04 확정: 용암 반경 = 크레이터 x1.6 (176px), 피해 스플래시는 별도 90px.
	assert_that(Ballistics.lava_radius_fx(110_000)).is_equal(176_000)
	assert_that(Ballistics.damage_at(100_000, 90_000, 120)).override_failure_message(
		"스플래시 90px 밖은 피해 0"
	).is_equal(0)

	var w := Fixtures.flat_world(0)
	var r := _sim(w, _shot(0, 45_000, 70_000))
	var effects: Array = r["effects_added"]
	assert_that(effects.size()).override_failure_message("볼케이노 착탄에 용암 효과가 없다").is_equal(1)
	assert_that(int(effects[0]["kind"])).is_equal(Ballistics.KIND_LAVA)
	assert_that(int(effects[0]["radius_fx"])).override_failure_message(
		"용암 반경은 크레이터(110px) x1.6 = 176px"
	).is_equal(176_000)
	assert_that(int(effects[0]["ttl_turns"])).is_equal(Ballistics.LAVA_TTL_TURNS)
	# 매치 경로에서도 같은 효과가 붙는다 (턴 시작에 1회 소모되어 ttl 은 하나 줄어든다)
	var m := Fixtures.match_flat(2)
	var res := Fixtures.fire_at(m, int(m.world["units"][1]["x_fx"]), 0)
	var applied: Array = res["result"]["effects_added"]
	assert_that(applied.size()).is_equal(1)
	assert_that(int(applied[0]["radius_fx"])).is_equal(176_000)


func _shot(actor: int, angle_fx: int, power_fx: int, turn: int = 0) -> Dictionary:
	return {"actor": actor, "angle_fx": angle_fx, "power_fx": power_fx, "item": -1, "client_turn": turn}


func _sim(world: Dictionary, shot: Dictionary) -> Dictionary:
	return Ballistics.simulate(shot, world, Fixtures.units())

func test_T1_17_base_hit_leaves_terrain_hash_unchanged() -> void:
	# 스펙 spec_terrain_v1: 기반 피격은 기반 HP만 줄이고 높이맵은 그대로다 (구조물이 흡수).
	var w := Fixtures.flat_world(0)
	var r0: Dictionary = _sim(w, _shot(0, 45_000, 70_000))
	var impact: Dictionary = r0["impact"]
	w["bases"][1]["x_fx"] = int(impact["x_fx"])
	var map: HeightMap = w["terrain"]
	var before_hash := map.hash()
	var r: Dictionary = _sim(w, _shot(0, 45_000, 70_000))
	var base_dmg := 0
	for d in r["damage"] as Array:
		if int(d["target_kind"]) == 1 and int(d["target_id"]) == 1:
			base_dmg = int(d["amount"])
	assert_that(base_dmg).override_failure_message("기반 피해 이벤트 없음").is_greater(0)
	assert_that(int(r["terrain_delta"])).override_failure_message("기반 피격인데 지형이 파였다").is_equal(0)
	assert_that(int(r["terrain_hash"])).override_failure_message("기반 피격인데 높이맵 해시가 변했다").is_equal(before_hash)


func test_T1_18_friendly_damage_is_floored_half_of_odd_damage() -> void:
	# 홀수 피해에서 1/2 는 반올림이 아니라 내림이어야 한다 (81 -> 40, 41 아님).
	var w := Fixtures.flat_world(0)
	var map: HeightMap = w["terrain"]
	var r0: Dictionary = _sim(w, _shot(0, 45_000, 70_000))
	var impact: Dictionary = r0["impact"]
	var ix := int(impact["x_fx"])
	var ground := map.height_at(ix)
	w["units"].append({"id": 2, "team": 0, "x_fx": ix - 30_000, "y_fx": ground,
		"hp": 320, "max_hp": 320, "unit_def": 0, "cooldown": 0})
	w["units"][1]["x_fx"] = ix + 30_000
	w["units"][1]["y_fx"] = ground

	# 내림과 반올림을 구분하려면 피해가 홀수여야 한다 -> base_damage 를 스캔해 홀수 케이스를 고정한다.
	var cfg: Array = Fixtures.units().duplicate(true)
	var ally := -1
	var enemy := -1
	for bd in range(100, 131):
		cfg[0]["base_damage"] = bd
		var probe: Dictionary = Ballistics.simulate(_shot(0, 45_000, 70_000), w, cfg)
		var a := -1
		var e := -1
		for d in probe["damage"] as Array:
			if int(d["target_kind"]) != 0:
				continue
			if int(d["target_id"]) == 2:
				a = int(d["amount"])
			elif int(d["target_id"]) == 1:
				e = int(d["amount"])
		if e % 2 == 1:
			ally = a
			enemy = e
			break

	assert_that(enemy).override_failure_message("홀수 피해 케이스를 못 만들었다 (100~130 스캔)").is_greater(0)
	assert_that(enemy % 2).override_failure_message("피해가 짝수면 내림 검증이 무의미: %d" % enemy).is_equal(1)
	assert_that(ally).override_failure_message("아군 내림 실패: ally %d vs enemy %d" % [ally, enemy]).is_equal(enemy / 2)
	assert_that(ally * 2).override_failure_message("반올림이 일어났다: ally %d, enemy %d" % [ally, enemy]).is_equal(enemy - 1)


func test_T2_11_narrow_wall_is_not_tunneled_at_high_speed() -> void:
	# 폭 1px 벽: 8ms 스텝(≈5px)으로는 통과해 버린다. 1px 세분화면 반드시 걸린다.
	var w := Fixtures.flat_world(0)
	var map: HeightMap = w["terrain"]
	map.apply_wall(640_000, 1_000, 300_000, 1)
	var r: Dictionary = _sim(w, _shot(0, 45_000, 70_000))
	assert_that(bool(r["hit"])).is_true()
	var ix := int(r["impact"]["x_fx"])
	assert_that(ix).override_failure_message("1px 벽을 통과했다 (터널링): impact x=%d" % ix).is_between(640_000, 642_000)


func test_T1_13_ballistics_200_golden_vectors() -> void:
	# 회귀 골든 200케이스 대조 + 동일 입력 2회 실행 결정성 검증.
	var cases := _ballistics_golden_cases()
	assert_that(cases.size()).override_failure_message(
		"ballistics_200 골든 파일이 없거나 개수가 200이 아님 (size=%d)" % cases.size()
	).is_equal(200)

	var units_cfg := Fixtures.units()
	var angles := {}
	var powers := {}
	var winds := {}
	var unit_defs := {}
	var unit_xs := {}

	for i in 200:
		var c: Dictionary = cases[i]
		assert_that(int(c["id"])).is_equal(i)
		angles[int(c["angle_fx"])] = true
		powers[int(c["power_fx"])] = true
		winds[int(c["wind_fx"])] = true
		unit_defs[int(c["u0_def"])] = true
		unit_defs[int(c["u1_def"])] = true
		unit_xs[int(c["u0_x_fx"])] = true
		unit_xs[int(c["u1_x_fx"])] = true

		var shot := _shot(int(c["actor"]), int(c["angle_fx"]), int(c["power_fx"]), 0)
		var w1 := _t1_13_world(c, units_cfg)
		var w2 := _t1_13_world(c, units_cfg)
		var r1 := Ballistics.simulate(shot, w1, units_cfg)
		var r2 := Ballistics.simulate(shot, w2, units_cfg)
		var h1 := _t1_13_hash_result(r1)
		var h2 := _t1_13_hash_result(r2)
		assert_that(h2).override_failure_message(
			"T1.13[%d]: 동일 입력 재실행 해시 불일치 (%d != %d)" % [i, h2, h1]
		).is_equal(h1)

		var want := int(c["result_hash"])
		if h1 != want:
			assert_that(h1).override_failure_message(
				"T1.13[%d]: 골든 해시 불일치 (got %d, want %d)" % [i, h1, want]
			).is_equal(want)

	assert_that(unit_defs.size()).override_failure_message("12종 유닛이 고르게 섞여야 함").is_equal(units_cfg.size())
	assert_that(angles.size()).is_greater_equal(20)
	assert_that(powers.size()).is_greater_equal(20)
	assert_that(winds.size()).is_greater_equal(20)
	assert_that(unit_xs.size()).is_greater_equal(20)


func _ballistics_golden_cases() -> Array:
	var f := FileAccess.open(GOLDEN_BALLISTICS, FileAccess.READ)
	assert_that(f).override_failure_message("%s 없음" % GOLDEN_BALLISTICS).is_not_null()
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("cases"):
		return []
	var cases = parsed["cases"]
	return cases if cases is Array else []


func _t1_13_world(c: Dictionary, units_cfg: Array) -> Dictionary:
	var tseed := int(c["terrain_seed"])
	var w: Dictionary = Fixtures.flat_world(int(c["wind_fx"])) if tseed == 0 else Fixtures.seeded_world(tseed)
	w["wind_fx"] = int(c["wind_fx"])
	var map: HeightMap = w["terrain"]
	var defs := [int(c["u0_def"]), int(c["u1_def"])]
	var xs := [int(c["u0_x_fx"]), int(c["u1_x_fx"])]
	for i in 2:
		var u: Dictionary = w["units"][i]
		var ud: Dictionary = units_cfg[defs[i]]
		u["unit_def"] = defs[i]
		u["x_fx"] = xs[i]
		u["y_fx"] = map.height_at(xs[i])
		u["hp"] = int(ud["hp"])
		u["max_hp"] = int(ud["hp"])
	return w


func _t1_13_canonical_result(r: Dictionary) -> String:
	var hit_flag := 1 if bool(r["hit"]) else 0
	var imp: Dictionary = r["impact"]
	var ix := int(imp["x_fx"]) if hit_flag == 1 else -1
	var iy := int(imp["y_fx"]) if hit_flag == 1 else -1
	var dmg_parts := PackedStringArray()
	for d in r["damage"] as Array:
		dmg_parts.append("%d:%d:%d:%d:%d" % [
			int(d["target_kind"]),
			int(d["target_id"]),
			int(d["amount"]),
			int(d["source_team"]),
			1 if bool(d["friendly"]) else 0,
		])
	return "traj=%d|hit=%d,%d,%d|dmg=%d[%s]|terr=%d" % [
		int(r["trajectory_hash"]),
		hit_flag, ix, iy,
		dmg_parts.size(), ",".join(dmg_parts),
		int(r["terrain_hash"]),
	]


func _t1_13_hash_result(r: Dictionary) -> int:
	return Codec.fnv1a32(_t1_13_canonical_result(r).to_utf8_buffer())
