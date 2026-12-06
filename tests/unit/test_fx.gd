extends GdUnitTestSuite
## T0.01 / T0.02 — 고정소수점 기본 연산의 반올림·부호 규칙.
## 이 규칙이 흔들리면 서버·클라 물리가 갈라진다. 그래서 가장 먼저 잠근다.

const GOLDEN_SQRT := "res://tests/golden/fx_sqrt.json"


func test_T0_01_mul_rounds_half_away_from_zero() -> void:
	assert_that(Fx.mul(1500, 2000)).is_equal(3000)
	assert_that(Fx.mul(-1500, 2000)).is_equal(-3000)
	assert_that(Fx.mul(1, 500)).is_equal(1)      # 0.5 → 1 (0쪽 절단이면 0)
	assert_that(Fx.mul(-1, 500)).is_equal(-1)    # -0.5 → -1
	assert_that(Fx.mul(3, 500)).is_equal(2)      # 1.5 → 2
	assert_that(Fx.mul(7, -200)).is_equal(-1)    # -1.4 → -1
	assert_that(Fx.mul(0, 123456)).is_equal(0)


func test_T0_01_div_rounds_half_away_from_zero() -> void:
	# 두 인자 모두 Fx 스케일이다 (1000 == 1.0)
	assert_that(Fx.div(1000, 2000)).is_equal(500)     # 1.0 / 2.0 = 0.5
	assert_that(Fx.div(2000, 3000)).is_equal(667)     # 0.666...
	assert_that(Fx.div(-2000, 3000)).is_equal(-667)
	assert_that(Fx.div(1000, -3000)).is_equal(-333)
	assert_that(Fx.div(0, 7000)).is_equal(0)


func test_T0_01_of_scales_and_rounds() -> void:
	# 경계 변환: 실수 → Fx. core 밖에서만 쓰지만, 규칙은 여기서 고정한다.
	assert_that(Fx.of(0.0)).is_equal(0)
	assert_that(Fx.of(1.5)).is_equal(1500)
	assert_that(Fx.of(-0.25)).is_equal(-250)
	assert_that(Fx.of(2.0004)).is_equal(2000)


func test_T0_02_sqrt_is_integer_floor_in_fx_scale() -> void:
	assert_that(Fx.sqrt(0)).is_equal(0)
	assert_that(Fx.sqrt(1000)).is_equal(1000)          # sqrt(1.0) = 1.0
	assert_that(Fx.sqrt(4_000_000)).is_equal(63245)    # sqrt(4000) = 63.2455
	assert_that(Fx.sqrt(-5)).is_equal(0)               # 음수는 0


func test_T0_02b_sqrt_matches_golden_1000() -> void:
	var cases := _sqrt_golden_cases()
	assert_that(cases.size()).override_failure_message(
		"fx_sqrt 골든 파일이 없거나 개수가 1000이 아님 (size=%d)" % cases.size()
	).is_equal(1000)

	var seen := {}
	for i in 1000:
		var entry: Dictionary = cases[i]
		var a := int(entry["a"])
		var want := int(entry["sqrt"])
		assert_that(a).is_between(0, 1_000_000)
		seen[a] = true
		var got := Fx.sqrt(a)
		if got != want:
			assert_that(got).override_failure_message(
				"T0.02 golden[%d]: Fx.sqrt(%d) got %d, want %d" % [i, a, got, want]
			).is_equal(want)

	assert_that(seen.size()).override_failure_message("중복 입력이 있음").is_equal(1000)
	for req in [0, 1, 2, 1_000_000]:
		assert_that(seen.has(req)).override_failure_message("필수 입력 %d 누락" % req).is_true()


func _sqrt_golden_cases() -> Array:
	var f := FileAccess.open(GOLDEN_SQRT, FileAccess.READ)
	assert_that(f).override_failure_message("%s 없음" % GOLDEN_SQRT).is_not_null()
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("cases"):
		return []
	var cases = parsed["cases"]
	return cases if cases is Array else []
