extends GdUnitTestSuite
## T1.xx — 탄도·피해 (docs/02_PSEUDOCODE §5, spec_terrain_v1 §3~5).
## 모든 판정은 Fx 정수. 테스트만 float 을 써서 해석해와 비교한다.

const POWER := 60_000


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


## T3.08 — 테슬라 2연쇄 55% → 25% (spec v1.3 §10.2, 합계 180).
## 스플래시(70px) 밖·연쇄 사거리(140px) 안에 적 2기를 두어 연쇄만 분리해 본다.
func test_T3_08_tesla_chains_two_hops_with_fixed_ratios() -> void:
	var w := Fixtures.flat_world(0)
	var cfg := Fixtures.units()
	var tesla_def := 3                       # data/units.json index: volcano, zephyr, moldy, tesla
	w["units"][0]["unit_def"] = tesla_def
	w["units"][0]["hp"] = int(cfg[tesla_def]["hp"])
	w["units"][0]["max_hp"] = int(cfg[tesla_def]["hp"])
	var map: HeightMap = w["terrain"]
	var r0: Dictionary = Ballistics.simulate(_shot(0, 45_000, 70_000), w, cfg)
	var ix := int(r0["impact"]["x_fx"])

	w["units"][1]["x_fx"] = ix + 80_000      # 80px: 스플래시 70 밖, 연쇄 140 안
	w["units"][1]["y_fx"] = map.height_at(ix + 80_000)
	w["units"].append({"id": 2, "team": 1, "x_fx": ix + 150_000, "y_fx": map.height_at(ix + 150_000),
		"hp": 300, "max_hp": 300, "unit_def": 0, "cooldown": 0})

	var r: Dictionary = Ballistics.simulate(_shot(0, 45_000, 70_000), w, cfg)
	var hop1 := -1
	var hop2 := -1
	var splash_dmg := 0
	for d in r["damage"] as Array:
		if int(d["target_kind"]) != 0:
			continue
		var hop := int(d.get("chain_hop", 0))
		if hop == 1:
			hop1 = int(d["amount"])
		elif hop == 2:
			hop2 = int(d["amount"])
		elif int(d["target_id"]) == 1:
			splash_dmg = int(d["amount"])
	assert_that(splash_dmg).override_failure_message("80px 거리는 스플래시 피해가 없어야 한다").is_equal(0)
	assert_that(hop1).override_failure_message("1차 연쇄(55%%) 없음").is_equal(55)
	assert_that(hop2).override_failure_message("2차 연쇄(25%%) 없음").is_equal(25)
	assert_that(hop1 + hop2).override_failure_message("연쇄 합계가 180 캡 안이어야 한다").is_less_equal(Ballistics.MAX_TARGET_DAMAGE)


## T3.09 — 연쇄 사거리 밖이면 홉이 생략된다.
func test_T3_09_tesla_chain_range_is_140px() -> void:
	var w := Fixtures.flat_world(0)
	var cfg := Fixtures.units()
	w["units"][0]["unit_def"] = 3
	w["units"][0]["hp"] = int(cfg[3]["hp"])
	w["units"][0]["max_hp"] = int(cfg[3]["hp"])
	var map: HeightMap = w["terrain"]
	var r0: Dictionary = Ballistics.simulate(_shot(0, 45_000, 70_000), w, cfg)
	var ix := int(r0["impact"]["x_fx"])
	w["units"][1]["x_fx"] = ix + 200_000     # 200px: 사거리 밖
	w["units"][1]["y_fx"] = map.height_at(ix + 200_000)
	var r: Dictionary = Ballistics.simulate(_shot(0, 45_000, 70_000), w, cfg)
	for d in r["damage"] as Array:
		assert_that(int(d.get("chain_hop", 0))).override_failure_message(
			"140px 밖인데 연쇄가 발생했다"
		).is_equal(0)


## T3.20 (제안) — 좌우 방향(이슈 #2): facing=-1 이면 궤적이 수평 거울상.
## 각도 0~90° 는 바라보는 방향 기준이고, 바람은 월드 좌표라 뒤집히지 않는다.
func test_T3_20_flip_left_mirrors_trajectory() -> void:
	# 월드 유닛: 팀0 x=120px(왼쪽), 팀1 x=1160px(오른쪽), 맵 1280px 평평 → 중앙 대칭.
	var w := Fixtures.flat_world(0)
	var sx0 := int(w["units"][0]["x_fx"])
	var sx1 := int(w["units"][1]["x_fx"])
	var right: Dictionary = _sim(w, _shot(0, 45_000, 70_000))
	var ls := _shot(1, 45_000, 70_000)
	ls["facing"] = -1
	var left: Dictionary = _sim(w, ls)
	assert_that(bool(right["hit"])).override_failure_message("오른쪽 발사가 안 맞았다").is_true()
	assert_that(bool(left["hit"])).override_failure_message("왼쪽 발사가 안 맞았다").is_true()
	var dr := int(right["impact"]["x_fx"]) - sx0
	var dl := sx1 - int(left["impact"]["x_fx"])
	assert_that(dl).override_failure_message(
		"좌우 거울상 거리 불일치: 오른쪽 %d vs 왼쪽 %d" % [dr, dl]
	).is_equal(dr)

	# 바람 +5 (오른쪽으로 부는 바람) → 왼쪽 발사는 월드 기준 +x 로 밀려 사거리가 줄어든다
	var ww := Fixtures.flat_world(5_000)
	var lsw := _shot(1, 45_000, 70_000)
	lsw["facing"] = -1
	var lw: Dictionary = _sim(ww, lsw)
	var dl_wind := sx1 - int(lw["impact"]["x_fx"])
	assert_that(dl_wind).override_failure_message(
		"바람이 뒤집혔다: 무풍 %d vs 바람 %d (작아야 정상)" % [dl, dl_wind]
	).is_less(dl)
