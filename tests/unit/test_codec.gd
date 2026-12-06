extends GdUnitTestSuite
## T0.05 / T0.06 — 정규 직렬화와 해시.
## 결정성의 마지막 고리: 같은 상태는 삽입 순서와 무관하게 같은 바이트·같은 해시여야 한다.


func test_T0_05_encoding_is_independent_of_dict_insertion_order() -> void:
	var a := Fixtures.flat_world(1500)
	var b := Fixtures.flat_world(1500)
	var c := {}
	# 역순으로 다시 쌓아도 바이트가 같아야 한다
	var keys := b.keys()
	keys.reverse()
	for k in keys:
		c[k] = b[k]
	assert_that(Codec.encode_world(a)).is_equal(Codec.encode_world(c))


func test_T0_06_world_round_trip_preserves_state() -> void:
	var w := Fixtures.flat_world(2500)
	w["units"][1]["hp"] = 77
	var bytes := Codec.encode_world(w)
	var back := Codec.decode_world(bytes)

	assert_that(back["width_fx"]).is_equal(w["width_fx"])
	assert_that(back["height_fx"]).is_equal(w["height_fx"])
	assert_that(back["wind_fx"]).is_equal(2500)
	assert_that(back["units"][1]["hp"]).is_equal(77)
	assert_that(back["bases"][0]["hp"]).is_equal(w["bases"][0]["hp"])
	assert_that(back["terrain"].hash()).is_equal(w["terrain"].hash())
	assert_that(Codec.encode_world(back)).is_equal(bytes)


func test_T0_06b_hash_changes_when_state_changes() -> void:
	var w := Fixtures.flat_world(0)
	var h0 := Codec.fnv1a32(Codec.encode_world(w))
	w["wind_fx"] = 1
	var h1 := Codec.fnv1a32(Codec.encode_world(w))
	assert_that(h1).is_not_equal(h0)


func test_T0_06c_terrain_hash_is_stable_for_equal_maps() -> void:
	var a := Fixtures.flat_map(400)
	var b := Fixtures.flat_map(400)
	assert_that(a.hash()).is_equal(b.hash())
	b.carve(400_000, 60_000, 30_000)
	assert_that(b.hash()).is_not_equal(a.hash())
