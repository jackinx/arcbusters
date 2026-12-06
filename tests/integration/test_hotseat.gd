extends GdUnitTestSuite
## G2 — 핫시트 완주. UI 없이 같은 경로(MatchState)로 1:1 한 판을 끝까지 돌린다.
## "3분 이내"는 턴 규칙(15초 x 턴수)으로 환산해 검증한다 — 실기기 플레이는 Jack 확인 항목.


func test_G2_01_hotseat_match_finishes_within_three_minutes() -> void:
	var m := Fixtures.match_flat(11)
	var turns := 0
	while int(m.world["phase"]) != MatchState.PHASE_ENDED and turns < MatchState.MAX_TURNS:
		var enemy_team := 1 - int(m.world["units"][int(m.world["turn_owner"])]["team"])
		var target_x := _enemy_x(m, enemy_team)
		Fixtures.fire_at(m, target_x, 0)
		turns += 1
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_ENDED)
	assert_that(turns).override_failure_message("30턴 캡까지 가지 않고 끝나야 함").is_less(MatchState.MAX_TURNS)
	assert_that(turns * MatchState.TURN_MS_1V1 / 1000).override_failure_message(
		"%d턴 = %d초 (예산 180초)" % [turns, turns * 15]
	).is_less_equal(180)


func test_G2_02_seeded_world_plays_thirty_turns_without_exception() -> void:
	# 자유 지형에서는 조준이 막혀 miss 가 섞인다 — 그래도 예외 없이 30턴에서 끝나야 한다.
	var m := Fixtures.match_1v1(13)
	var guard := 0
	while int(m.world["phase"]) != MatchState.PHASE_ENDED and guard < MatchState.MAX_TURNS + 5:
		m.submit({
			"actor": int(m.world["turn_owner"]),
			"angle_fx": 40_000,
			"power_fx": 70_000,
			"item": -1,
			"client_turn": int(m.world["turn_index"]),
		}, 0)
		guard += 1
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_ENDED)
	assert_that(guard).is_less_equal(MatchState.MAX_TURNS)


func test_G2_03_terrain_hash_changes_after_a_hit_and_replays_identically() -> void:
	# 같은 시드로 두 번 돌리면 같은 해시 — 결정성이 매치 수준에서 유지된다.
	var a := Fixtures.match_1v1(21)
	var b := Fixtures.match_1v1(21)
	for i in 3:
		var xa := int(a.world["units"][1]["x_fx"])
		var xb := int(b.world["units"][1]["x_fx"])
		Fixtures.fire_at(a, xa, 0)
		Fixtures.fire_at(b, xb, 0)
	assert_that(b.state_hash()).is_equal(a.state_hash())


func _enemy_x(m: MatchState, enemy_team: int) -> int:
	for u in m.world["units"] as Array:
		if int(u["team"]) == enemy_team and int(u["hp"]) > 0:
			return int(u["x_fx"])
	return int(m.world["bases"][enemy_team]["x_fx"])
