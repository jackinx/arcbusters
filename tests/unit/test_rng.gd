extends GdUnitTestSuite
## T0.03 / T0.04 — 결정적 난수.
## docs/02_PSEUDOCODE §2 는 PCG32 를 제안했지만 64bit wrap 은 GDScript 의 계약이 아니다.
## 그래서 32bit xorshift 로 고정하고, 파이썬 생성기(tools/gen_golden.py)의 골든과 비교한다.

const GOLDEN := "res://tests/golden/rng_seed42.json"


func test_T0_03_same_seed_reproduces_golden_stream() -> void:
	var golden := _golden_values()
	assert_that(golden.size()).override_failure_message("골든 파일이 없거나 비었음").is_equal(1000)

	var rng := DetRng.new(42)
	for i in 1000:
		var want := int(golden[i])
		var got := rng.next_u32()
		if got != want:
			assert_that(got).override_failure_message(
				"T0.03: 시드 42, %d번째 값이 골든과 다름 (got %d, want %d)" % [i, got, want]
			).is_equal(want)


func test_T0_03b_state_exposes_current_state() -> void:
	var rng := DetRng.new(7)
	var a := rng.next_u32()
	assert_that(rng.state()).is_equal(a)


func test_T0_03c_same_seed_restarts_identically() -> void:
	var a := DetRng.new(1234)
	var b := DetRng.new(1234)
	for i in 32:
		assert_that(a.next_u32()).is_equal(b.next_u32())


func test_T0_04_different_seed_produces_different_stream() -> void:
	var a := DetRng.new(1)
	var b := DetRng.new(2)
	var same := 0
	for i in 16:
		if a.next_u32() == b.next_u32():
			same += 1
	assert_that(same).override_failure_message("시드가 다르면 첫 16개 중 최소 1개는 달라야 함").is_less(16)


func test_T0_04b_range_fx_is_half_open_and_bounded() -> void:
	var rng := DetRng.new(99)
	var lo := 5
	var hi := 5
	for i in 1000:
		var v := rng.range_fx(-5000, 5000)
		assert_that(v).is_between(-5000, 4999)
		lo = mini(lo, v)
		hi = maxi(hi, v)
	# 범위가 실제로 넓게 쓰이는지 (상수 반환 방지)
	assert_that(hi - lo).is_greater(8000)


func _golden_values() -> Array:
	var f := FileAccess.open(GOLDEN, FileAccess.READ)
	assert_that(f).override_failure_message("%s 없음" % GOLDEN).is_not_null()
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary) or not parsed.has("values"):
		return []
	return parsed["values"]
