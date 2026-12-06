extends GdUnitTestSuite
## T1.09/T1.10/T1.14/T1.20~T1.22 + T4.01/T4.03/T4.04 — 매치 상태 머신.
## 턴 규칙·종료 판정·용암 틱은 core/match/match_state.gd 가 유일한 구현이다.

const MISS_ANGLE := 85_000   # 위로 이탈 → 피해 0
const MISS_POWER := 100_000


func test_T4_01_turn_deadline_is_15s_plus_one_grace() -> void:
	var m := Fixtures.match_1v1()
	assert_that(m.turn_deadline_ms).is_equal(MatchState.TURN_MS_1V1)
	m.on_first_aim_input(1_000)
	assert_that(m.turn_deadline_ms).is_equal(MatchState.TURN_MS_1V1 + MatchState.GRACE_MS)
	m.on_first_aim_input(2_000)  # 유예는 턴당 1회
	assert_that(m.turn_deadline_ms).is_equal(MatchState.TURN_MS_1V1 + MatchState.GRACE_MS)


func test_T4_03_timeout_triggers_auto_fire_at_25_percent() -> void:
	var m := Fixtures.match_1v1()
	var early := m.tick(m.turn_deadline_ms - 1)
	assert_that(bool(early["ok"])).is_false()
	var res := m.tick(m.turn_deadline_ms)
	assert_that(bool(res["ok"])).is_true()
	var last: Dictionary = m.replay[m.replay.size() - 1]
	assert_that(int(last["power_fx"])).is_equal(MatchState.AUTO_FIRE_POWER)
	assert_that(int(m.world["turn_index"])).is_equal(1)


func test_T4_04_out_of_turn_submit_is_rejected_without_state_change() -> void:
	var m := Fixtures.match_1v1()
	var before := m.state_hash()
	var res := m.submit({"actor": 1, "angle_fx": 45_000, "power_fx": 50_000, "item": -1, "client_turn": 0}, 0)
	assert_that(bool(res["ok"])).is_false()
	assert_that(str(res["code"])).is_equal("ERR_NOT_YOUR_TURN")
	assert_that(m.state_hash()).is_equal(before)


func test_T4_04b_stale_turn_and_bad_angle_are_rejected() -> void:
	var m := Fixtures.match_1v1()
	assert_that(str(m.submit({"actor": 0, "angle_fx": 45_000, "power_fx": 50_000,
		"item": -1, "client_turn": 5}, 0)["code"])).is_equal("ERR_STALE_TURN")
	assert_that(str(m.submit({"actor": 0, "angle_fx": 95_000, "power_fx": 50_000,
		"item": -1, "client_turn": 0}, 0)["code"])).is_equal("ERR_ANGLE")
	assert_that(str(m.submit({"actor": 0, "angle_fx": 45_000, "power_fx": 120_000,
		"item": -1, "client_turn": 0}, 0)["code"])).is_equal("ERR_POWER")


func test_T1_09_base_at_zero_ends_match_with_winner() -> void:
	var m := Fixtures.match_flat(3)
	m.world["bases"][1]["hp"] = 1
	Fixtures.fire_at(m, int(m.world["units"][1]["x_fx"]), 0)
	assert_that(int(m.world["bases"][1]["hp"])).is_equal(0)
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_ENDED)
	assert_that(m.winner_team()).is_equal(0)
	assert_that(m.turn_deadline_ms).is_greater(0)


func test_T1_10_simultaneous_base_kill_is_a_draw() -> void:
	var m := Fixtures.match_flat(3)
	var target := int(m.world["units"][1]["x_fx"])
	m.world["bases"][0]["x_fx"] = target
	m.world["bases"][1]["x_fx"] = target
	m.world["bases"][0]["hp"] = 1
	m.world["bases"][1]["hp"] = 1
	Fixtures.fire_at(m, target, 0)
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_ENDED)
	assert_that(m.winner_team()).override_failure_message("양측 기반 동시 0 → 무승부").is_equal(MatchState.WINNER_DRAW)
	assert_that(bool(m.replay[m.replay.size() - 1]["draw"])).is_true()


func test_T1_14_thirty_turn_cap_ends_the_match() -> void:
	var m := Fixtures.match_1v1()
	var guard := 0
	while int(m.world["phase"]) != MatchState.PHASE_ENDED and guard < 40:
		m.submit({"actor": int(m.world["turn_owner"]), "angle_fx": MISS_ANGLE,
			"power_fx": MISS_POWER, "item": -1, "client_turn": int(m.world["turn_index"])}, 0)
		guard += 1
	assert_that(guard).override_failure_message("30턴 캡에서 끝나야 함").is_equal(MatchState.MAX_TURNS)
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_ENDED)
	# HP% 동률 → 생존 수 동률 → 무승부
	assert_that(m.winner_team()).is_equal(MatchState.WINNER_DRAW)


func test_T1_20_lava_deals_25_per_turn_start_for_two_turns() -> void:
	var m := Fixtures.match_flat(4)
	var target := int(m.world["units"][1]["x_fx"])
	var hp0 := int(m.world["units"][1]["hp"])
	var res := Fixtures.fire_at(m, target, 0)
	var direct := 0
	for d in res["result"]["damage"]:
		if int(d["target_kind"]) == 0 and int(d["target_id"]) == 1:
			direct = int(d["amount"])
	var hp1 := int(m.world["units"][1]["hp"])
	assert_that(direct).is_greater(0)
	assert_that(hp1).override_failure_message("착탄 직후 턴 시작 용암 25").is_equal(hp0 - direct - 25)
	# 2번째 턴 시작에서 한 번 더
	m.submit({"actor": int(m.world["turn_owner"]), "angle_fx": MISS_ANGLE, "power_fx": MISS_POWER,
		"item": -1, "client_turn": int(m.world["turn_index"])}, 0)
	var hp2 := int(m.world["units"][1]["hp"])
	assert_that(hp2).is_equal(hp1 - 25)
	# 3번째 턴 시작에는 용암이 없다
	m.submit({"actor": int(m.world["turn_owner"]), "angle_fx": MISS_ANGLE, "power_fx": MISS_POWER,
		"item": -1, "client_turn": int(m.world["turn_index"])}, 0)
	assert_that(int(m.world["units"][1]["hp"])).is_equal(hp2)


func test_T1_21_overlapping_lava_does_not_stack() -> void:
	var m := Fixtures.match_flat(4)
	var u: Dictionary = m.world["units"][1]
	var hp0 := int(u["hp"])
	for i in 2:
		m.world["effects"].append({
			"kind": Ballistics.KIND_LAVA,
			"x_fx": int(u["x_fx"]), "y_fx": int(u["y_fx"]),
			"radius_fx": 176_000, "ttl_turns": 2, "owner_team": 0,
			"payload": {"dps": 25}, "movement_blocked": true, "burrow_blocked": true,
		})
	m.begin_turn(1, 0)
	assert_that(int(m.world["units"][1]["hp"])).override_failure_message("겹친 용암도 턴당 25").is_equal(hp0 - 25)


func test_T1_22_draw_is_recorded_in_replay() -> void:
	var m := Fixtures.match_flat(3)
	var target := int(m.world["units"][1]["x_fx"])
	m.world["bases"][0]["x_fx"] = target
	m.world["bases"][1]["x_fx"] = target
	m.world["bases"][0]["hp"] = 1
	m.world["bases"][1]["hp"] = 1
	Fixtures.fire_at(m, target, 0)
	assert_that(m.replay.is_empty()).is_false()
	var last: Dictionary = m.replay[m.replay.size() - 1]
	assert_that(bool(last["draw"])).is_true()
	assert_that(bool(last["hit"])).is_true()


func test_turn_owner_alternates_between_the_two_units() -> void:
	var m := Fixtures.match_1v1()
	assert_that(int(m.world["turn_owner"])).is_equal(0)
	Fixtures.fire_at(m, int(m.world["units"][1]["x_fx"]), 0)
	assert_that(int(m.world["turn_owner"])).is_equal(1)
	Fixtures.fire_at(m, int(m.world["units"][0]["x_fx"]), 0)
	assert_that(int(m.world["turn_owner"])).is_equal(0)
