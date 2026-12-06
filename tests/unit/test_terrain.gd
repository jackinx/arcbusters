extends GdUnitTestSuite
## T2.xx — 높이맵 파괴 계약 (docs/chatgpt/out/spec_terrain_v1.md §2).
## 파기는 단조(깊어지기만) + 기반부 하한 + 멱등 + 순서 무관.


func test_T2_01_carved_height_stays_within_bounds() -> void:
	var m := Fixtures.flat_map(400)
	var rng := DetRng.new(11)
	var bad := 0
	for i in 200:
		m.carve(rng.range_fx(0, 1_280_000), rng.range_fx(10_000, 120_000), rng.range_fx(1_000, 90_000))
		for k in m.size():
			if m.h[k] < m.min_h or m.h[k] > m.base_floor:
				bad += 1
	assert_that(bad).override_failure_message("높이가 [min_h, base_floor] 를 벗어난 샘플 %d개" % bad).is_equal(0)


func test_T2_02_reapplying_same_crater_is_idempotent() -> void:
	var m := Fixtures.flat_map(400)
	var before := m.hash()
	m.carve(400_000, 80_000, 50_000)
	var once := m.hash()
	var changed := m.carve(400_000, 80_000, 50_000)
	assert_that(once).is_not_equal(before)
	assert_that(changed).override_failure_message("같은 크레이터 재적용은 변경량 0이어야 함").is_equal(0)
	assert_that(m.hash()).is_equal(once)


func test_T2_03_base_floor_is_never_eroded() -> void:
	var m := Fixtures.flat_map(400)
	var rng := DetRng.new(20)
	for i in 200:
		m.carve(rng.range_fx(0, 1_280_000), 110_000, 200_000)
	var over := 0
	for k in m.size():
		if m.h[k] > m.base_floor:
			over += 1
	assert_that(over).is_equal(0)
	# 기반부에 도달한 샘플은 더 파이지 않는다
	var at_floor := 0
	for k in m.size():
		if m.h[k] == m.base_floor:
			at_floor += 1
	assert_that(at_floor).is_greater(0)


func test_T2_04_carve_order_does_not_change_final_hash() -> void:
	var a := Fixtures.flat_map(400)
	var b := Fixtures.flat_map(400)
	a.carve(300_000, 60_000, 40_000)
	a.carve(340_000, 90_000, 70_000)
	b.carve(340_000, 90_000, 70_000)
	b.carve(300_000, 60_000, 40_000)
	assert_that(a.hash()).is_equal(b.hash())


func test_T2_05_wall_blocks_then_expires() -> void:
	var m := Fixtures.flat_map(500)
	assert_that(m.wall_hit(600_000, 400_000)).is_false()
	m.apply_wall(600_000, 8_000, 180_000, 3)
	assert_that(m.wall_hit(604_000, 400_000)).override_failure_message("벽 안쪽은 충돌해야 함").is_true()
	assert_that(m.wall_hit(604_000, 200_000)).override_failure_message("벽 위쪽은 통과").is_false()
	assert_that(m.wall_hit(700_000, 400_000)).override_failure_message("벽 x 범위 밖은 통과").is_false()
	for i in 3:
		m.tick_turn()
	assert_that(m.walls.is_empty()).override_failure_message("TTL 3턴 후 벽이 사라져야 함").is_true()
	assert_that(m.wall_hit(604_000, 400_000)).is_false()


func test_T2_07_hash_collisions_do_not_happen() -> void:
	var base := Fixtures.flat_map(400)
	var rng := DetRng.new(77)
	var seen := {}
	var dup := 0
	for i in 1000:
		var m := base.copy_map()
		m.carve(rng.range_fx(0, 1_280_000), rng.range_fx(20_000, 60_000), rng.range_fx(1_000, 20_000))
		var hv := m.hash()
		if seen.has(hv):
			dup += 1
		seen[hv] = true
	assert_that(dup).override_failure_message("1000개 변형 중 해시 중복 %d개" % dup).is_equal(0)


func test_T2_08_crater_profile_is_circular_and_fx_reproducible() -> void:
	var m := Fixtures.flat_map(400)
	var step := m.step_fx
	var cx := 50 * step
	var depth := 60_000
	var r := 80_000
	m.carve(cx, r, depth)
	assert_that(m.h[50] - 400_000).override_failure_message("중심은 최대 깊이").is_equal(depth)
	var edge_idx := 50 + int(r / step)
	assert_that(m.h[edge_idx]).override_failure_message("반경 경계 샘플은 불변").is_equal(400_000)
	assert_that(m.h[49] - 400_000).is_greater(m.h[48] - 400_000)
	# 같은 입력을 다른 인스턴스에 적용하면 같은 해시 (Fx 재현성)
	var m2 := Fixtures.flat_map(400)
	m2.carve(cx, r, depth)
	assert_that(m2.hash()).is_equal(m.hash())


func test_T2_09_random_carving_never_passes_base_floor() -> void:
	var m := Fixtures.flat_map(400)
	var rng := DetRng.new(5)
	for i in 500:
		m.carve(rng.range_fx(0, 1_280_000), rng.range_fx(5_000, 120_000), rng.range_fx(5_000, 400_000))
	var deepest := 0
	for k in m.size():
		deepest = maxi(deepest, m.h[k])
	assert_that(deepest).is_less_equal(m.base_floor)


func test_T2_10_carving_at_map_edge_only_touches_valid_samples() -> void:
	var m := Fixtures.flat_map(400)
	m.carve(1_000, 60_000, 50_000)
	assert_that(m.h[0]).is_greater(400_000)  # 파기 = y 증가(아래로)
	var m2 := Fixtures.flat_map(400)
	m2.carve(m.width_fx() - 1_000, 60_000, 50_000)
	assert_that(m2.h[m2.size() - 1]).is_greater(400_000)
	# 맵 밖 인덱스로 확장되지 않는다 (배열 크기 불변)
	assert_that(m2.size()).is_equal(m.size())


func test_T2_11b_invalid_depth_is_rejected_explicitly() -> void:
	var m := Fixtures.flat_map(400)
	var before := m.hash()
	assert_that(m.carve(400_000, 50_000, 0)).is_equal(-1)
	assert_that(m.carve(400_000, 50_000, -5_000)).is_equal(-1)
	assert_that(m.carve(400_000, 0, 5_000)).is_equal(-1)
	assert_that(m.hash()).is_equal(before)


func test_T2_13_overlapping_carve_order_swap_matches() -> void:
	var a := Fixtures.flat_map(400)
	var b := Fixtures.flat_map(400)
	a.carve(400_000, 100_000, 60_000)
	a.carve(450_000, 100_000, 60_000)
	b.carve(450_000, 100_000, 60_000)
	b.carve(400_000, 100_000, 60_000)
	assert_that(a.hash()).is_equal(b.hash())

func test_T2_12_repeated_identical_carves_keep_hash_stable() -> void:
	# 스펙: 동일 크레이터 반복 적용 후에도 해시가 그대로다 (멱등이 상태 수준에서 성립).
	var m := Fixtures.flat_map(400)
	m.carve(300_000, 60_000, 40_000)
	var once := m.hash()
	for i in 3:
		m.carve(300_000, 60_000, 40_000)
		assert_that(m.hash()).override_failure_message("%d회째 재적용에서 해시 변동" % (i + 1)).is_equal(once)
