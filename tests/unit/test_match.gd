extends GdUnitTestSuite
## T1.09/T1.10/T1.14/T1.20~T1.22 + T4.01/T4.03/T4.04 — 매치 상태 머신.
## 턴 규칙·종료 판정·용암 틱은 core/match/match_state.gd 가 유일한 구현이다.

const MISS_ANGLE := 85_000   # 위로 이탈 → 피해 0
const MISS_POWER := 100_000


func test_T4_01_turn_deadline_is_strictly_15s() -> void:
	# REQ-003 #1.5 / spec v1.3 §10.1: +3초 유예 폐기. 12턴 × 15초 = 180초(KI-05).
	var m := Fixtures.match_1v1()
	assert_that(m.turn_deadline_ms).override_failure_message(
		"유예 없이 정확히 15,000ms 여야 한다"
	).is_equal(MatchState.TURN_MS_1V1)
	m.begin_turn(0, 5_000)
	assert_that(m.turn_deadline_ms).is_equal(5_000 + MatchState.TURN_MS_1V1)
	# 유예 API 자체가 없어야 한다 (되살아나면 이 줄이 잡는다)
	assert_that(m.has_method("on_first_aim_input")).override_failure_message(
		"+3초 유예 API 가 되살아났다"
	).is_false()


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


## T4.10 (제안) — 시간 초과 자동 발사가 자기 진영에 착탄하는 경우.
## 일반 피해 규칙(아군·자기 50% 내림, 대상별 180 상한)과 턴 이관이 그대로 적용돼야 한다.
func test_T4_10_auto_fire_on_own_team_uses_normal_damage_rules() -> void:
	var m := Fixtures.match_flat(3)
	m.current_angle_fx = 90_000          # 제자리로 떨어지는 각
	m.begin_turn(0, 0)
	var res := m.tick(m.turn_deadline_ms)
	assert_that(bool(res["ok"])).override_failure_message("자동 발사가 거부됐다").is_true()
	var result: Dictionary = res["result"]
	var self_dmg := -1
	var friendly := false
	for d in result["damage"] as Array:
		if int(d["target_kind"]) == 0 and int(d["target_id"]) == 0:
			self_dmg = int(d["amount"])
			friendly = bool(d["friendly"])
	assert_that(self_dmg).override_failure_message("자기 진영 착탄 피해 이벤트가 없다").is_greater(0)
	assert_that(friendly).override_failure_message("자기 피해인데 friendly=false").is_true()
	assert_that(self_dmg).override_failure_message(
		"자기 피해가 50%% 내림을 초과: %d" % self_dmg
	).is_less_equal(Ballistics.MAX_TARGET_DAMAGE / 2)
	assert_that(int(m.world["turn_owner"])).override_failure_message("턴 이관 안 됨").is_equal(1)


## T4.11 (제안) — 좌우 방향(이슈 #2): 방향은 발사마다 자유롭게 지정, 리플레이에 기록, 잘못된 값은 거절.
func test_T4_11_facing_left_is_free_per_shot_and_recorded() -> void:
	var m := Fixtures.match_flat(0)
	m.begin_turn(1, 0)                      # 팀1(오른쪽, x=1160px) 차례로
	var shot := {"actor": 1, "angle_fx": 45_000, "power_fx": 70_000, "facing": -1,
		"item": -1, "client_turn": 0}
	var res := m.submit(shot, 0)
	assert_that(bool(res["ok"])).override_failure_message("좌향 발사가 거절됐다").is_true()
	assert_that(int(res["result"]["impact"]["x_fx"])).override_failure_message(
		"왼쪽을 봤는데 오른쪽으로 날아갔다"
	).is_less(int(m.world["units"][1]["x_fx"]))
	assert_that(int(m.replay[0]["facing"])).override_failure_message("리플레이에 방향이 없다").is_equal(-1)

	var m2 := Fixtures.match_flat(0)
	var bad := {"actor": 0, "angle_fx": 45_000, "power_fx": 70_000, "facing": 0,
		"item": -1, "client_turn": 0}
	var r2 := m2.submit(bad, 0)
	assert_that(bool(r2["ok"])).override_failure_message("facing=0 이 통과했다").is_false()
	assert_that(str(r2["code"])).is_equal("ERR_FACING")
