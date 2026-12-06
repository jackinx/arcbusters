extends GdUnitTestSuite
## T0.01 / T0.02 — 고정소수점 기본 연산의 반올림·부호 규칙.
## 이 규칙이 흔들리면 서버·클라 물리가 갈라진다. 그래서 가장 먼저 잠근다.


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


## T0.02 골든 — tools/gen_golden.py 가 만든 tests/golden/fx_sqrt.json (0~1e6, 1000개).
## 개수가 1000 이 아니면 실패한다 (일부만 비교하지 않는다).
func test_T0_02_golden_sqrt_1000_cases() -> void:
	const PATH := "res://tests/golden/fx_sqrt.json"
	assert_that(FileAccess.file_exists(PATH)).override_failure_message("골든 파일 없음: " + PATH).is_true()
	if not FileAccess.file_exists(PATH):
		return
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var inputs: Array = doc["inputs"]
	var expected: Array = doc["expected"]
	assert_that(inputs.size()).override_failure_message("골든 입력이 1000개가 아님: %d" % inputs.size()).is_equal(1000)
	assert_that(expected.size()).override_failure_message("골든 기대값이 1000개가 아님: %d" % expected.size()).is_equal(1000)
	for i in inputs.size():
		var v := int(inputs[i])
		var got := Fx.sqrt(v)
		assert_that(got).override_failure_message("sqrt(%d): %d vs 골든 %d" % [v, got, int(expected[i])]).is_equal(int(expected[i]))
