extends GdUnitTestSuite
## T1.13 — 200케이스 탄도 골든.
##
## 이 골든은 **회귀 골든**이다: 파이썬 독립 재현이 아니라 현재 구현이 낸 값을 고정한 것이다
## (생성기 tools/gen_golden_ballistics.gd). 따라서 "물리가 맞다"를 증명하지 않고,
## "동작이 조용히 바뀌지 않았다"만 보장한다. 해시 규칙은 tests/support/golden_cases.gd 참조.

const GOLDEN := "res://tests/golden/ballistics_200.json"


func _load_doc() -> Dictionary:
	assert_that(FileAccess.file_exists(GOLDEN)).override_failure_message(
		"골든 파일 없음: " + GOLDEN
	).is_true()
	if not FileAccess.file_exists(GOLDEN):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(GOLDEN))


func test_T1_13_200_case_ballistics_golden() -> void:
	var doc := _load_doc()
	if doc.is_empty():
		return
	var golden: Array = doc["cases"]
	assert_that(golden.size()).override_failure_message(
		"골든 케이스 수가 200 이 아님: %d" % golden.size()
	).is_equal(200)

	var by_id := {}
	for g in golden:
		by_id[int(g["id"])] = int(g["hash"])
	assert_that(by_id.size()).override_failure_message("케이스 id 중복").is_equal(200)

	var cases := GoldenCases.all()
	assert_that(cases.size()).override_failure_message("케이스 정의가 200개가 아님").is_equal(200)

	var units_cfg := Fixtures.units()
	for c in cases:
		var id := int(c["id"])
		assert_that(by_id.has(id)).override_failure_message("골든에 id %d 없음" % id).is_true()
		var w := GoldenCases.build(c)
		var r: Dictionary = Ballistics.simulate(GoldenCases.shot_of(c), w, units_cfg)
		var got := GoldenCases.result_hash(r)
		assert_that(got).override_failure_message(
			"케이스 %d 해시 불일치: %d vs 골든 %d" % [id, got, int(by_id[id])]
		).is_equal(int(by_id[id]))


func test_T1_13_golden_is_deterministic_on_repeat() -> void:
	# 같은 입력 200개를 두 번 돌려 해시가 같은지 (결정성). 골든 파일과 무관하게 성립해야 한다.
	var cases := GoldenCases.all()
	var units_cfg := Fixtures.units()
	var first: Array = []
	for c in cases:
		var r: Dictionary = Ballistics.simulate(GoldenCases.shot_of(c), GoldenCases.build(c), units_cfg)
		first.append(GoldenCases.result_hash(r))
	for i in cases.size():
		var c: Dictionary = cases[i]
		var r: Dictionary = Ballistics.simulate(GoldenCases.shot_of(c), GoldenCases.build(c), units_cfg)
		var got := GoldenCases.result_hash(r)
		assert_that(got).override_failure_message(
			"케이스 %d 재실행에서 해시 변동: %d -> %d" % [int(c["id"]), int(first[i]), got]
		).is_equal(int(first[i]))
