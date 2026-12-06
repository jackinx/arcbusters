extends GdUnitTestSuite
## T1.11 곁들임 / M0 trig — 0.5도 LUT + 선형 보간.
## core/ 는 float 를 못 쓰므로 sin/cos 은 커밋된 표에서 온다. 표는 tools/gen_trig.py 정본.

const TOL := 1  # Fx(1e-3) 반올림 여유
const GOLDEN_TRIG := "res://tests/golden/trig.json"


func test_T0_05a_lut_matches_python_mathlib() -> void:
	for i in TrigLut.STEPS:
		var deg := i * 0.5
		var want_sin := int(round(sin(deg_to_rad(deg)) * 1000.0))
		var want_cos := int(round(cos(deg_to_rad(deg)) * 1000.0))
		assert_that(absi(TrigLut.SIN_FX[i] - want_sin)).override_failure_message(
			"sin LUT %d번째(%.1f도): %d vs %.4f" % [i, deg, TrigLut.SIN_FX[i], want_sin]
		).is_less_equal(TOL)
		assert_that(absi(TrigLut.COS_FX[i] - want_cos)).override_failure_message(
			"cos LUT %d번째(%.1f도): %d vs %.4f" % [i, deg, TrigLut.COS_FX[i], want_cos]
		).is_less_equal(TOL)


func test_T0_05b_lut_endpoints_are_exact() -> void:
	assert_that(Trig.sin_deg(0)).is_equal(0)
	assert_that(Trig.cos_deg(0)).is_equal(1000)
	assert_that(Trig.sin_deg(90_000)).is_equal(1000)
	assert_that(Trig.cos_deg(90_000)).is_equal(0)


func test_T0_05c_interpolates_between_grid_points() -> void:
	assert_that(Trig.sin_deg(30_000)).is_equal(500)     # sin30 = 0.5
	assert_that(Trig.cos_deg(60_000)).is_equal(500)     # cos60 = 0.5
	assert_that(absi(Trig.sin_deg(45_000) - 707)).is_less_equal(1)
	assert_that(absi(Trig.cos_deg(45_000) - 707)).is_less_equal(1)
	# 격자 사이(0.25도)도 단조 증가해야 한다. sin(0.25도)=0.00436 → 보간값 4~5
	assert_that(Trig.sin_deg(250)).is_between(4, 5)
	assert_that(Trig.sin_deg(7_250)).is_greater(Trig.sin_deg(7_000))


func test_T0_05d_clamps_out_of_range_angles() -> void:
	assert_that(Trig.sin_deg(-5_000)).is_equal(0)
	assert_that(Trig.sin_deg(200_000)).is_equal(Trig.sin_deg(90_000))


func test_T0_05e_sin_and_cos_match_golden() -> void:
	var cases := _trig_golden_cases()
	assert_that(cases.size()).override_failure_message(
		"trig 골든 파일이 없거나 케이스 부족 (size=%d)" % cases.size()
	).is_greater_equal(381)

	var grid_count := 0
	var interior_count := 0
	for i in cases.size():
		var entry: Dictionary = cases[i]
		var deg_fx := int(entry["deg_fx"])
		var want_sin := int(entry["sin_fx"])
		var want_cos := int(entry["cos_fx"])
		assert_that(deg_fx).is_between(0, 90_000)
		if deg_fx % TrigLut.DEG_PER_STEP_FX == 0:
			grid_count += 1
		else:
			interior_count += 1

		var got_sin := Trig.sin_deg(deg_fx)
		if got_sin != want_sin:
			assert_that(got_sin).override_failure_message(
				"trig golden[%d]: Trig.sin_deg(%d) got %d, want %d" % [i, deg_fx, got_sin, want_sin]
			).is_equal(want_sin)

		var got_cos := Trig.cos_deg(deg_fx)
		if got_cos != want_cos:
			assert_that(got_cos).override_failure_message(
				"trig golden[%d]: Trig.cos_deg(%d) got %d, want %d" % [i, deg_fx, got_cos, want_cos]
			).is_equal(want_cos)

	assert_that(grid_count).override_failure_message("0.5도 격자점 181개 전부 필요").is_equal(TrigLut.STEPS)
	assert_that(interior_count).override_failure_message("격자 사이 값 최소 200개 필요").is_greater_equal(200)


func _trig_golden_cases() -> Array:
	var f := FileAccess.open(GOLDEN_TRIG, FileAccess.READ)
	assert_that(f).override_failure_message("%s 없음" % GOLDEN_TRIG).is_not_null()
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("cases"):
		return []
	var cases = parsed["cases"]
	return cases if cases is Array else []
