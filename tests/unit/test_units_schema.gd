extends GdUnitTestSuite
## T3.01 — 유닛 데이터 스키마 + 밸런스 가드레일.
## 새 유닛은 코드가 아니라 data/units.json 으로 추가된다. 이 테스트가 그 입구를 지킨다.

const PATH := "res://data/units.json"
const REQUIRED := [
	"id", "key", "name_ko", "name_en", "role",
	"hp", "gravity", "wind_coeff", "crater_r",
	"base_damage", "splash_r", "projectiles", "cooldown", "ability_key",
]
const MAX_TURN_DAMAGE := 180.0


func test_T3_01_units_schema_is_valid() -> void:
	var units := _units()
	assert_that(units.size()).is_equal(12)

	var ids := {}
	var keys := {}
	for u in units:
		for field in REQUIRED:
			assert_that(u.has(field)).override_failure_message(
				"%s: 필드 누락 %s" % [str(u.get("key", "?")), field]
			).is_true()
		var key: String = str(u["key"])
		assert_that(ids.has(int(u["id"]))).override_failure_message("id 중복: %s" % key).is_false()
		assert_that(keys.has(key)).override_failure_message("key 중복: %s" % key).is_false()
		ids[int(u["id"])] = true
		keys[key] = true

		assert_that(float(u["hp"])).is_between(250.0, 450.0)
		assert_that(float(u["gravity"])).is_between(0.8, 1.3)
		assert_that(float(u["wind_coeff"])).is_between(0.3, 1.6)
		assert_that(int(u["cooldown"])).is_between(2, 5)
		assert_that(int(u["projectiles"])).is_between(1, 3)


func test_T3_01b_no_unit_exceeds_single_turn_damage_cap() -> void:
	for u in _units():
		var burst := float(u["base_damage"]) * int(u["projectiles"])
		# 테슬라: 직격 + 연쇄 2회(55% + 25%)
		if str(u["key"]) == "tesla":
			burst += float(u["base_damage"]) * 0.55 + float(u["base_damage"]) * 0.25
		assert_that(burst).override_failure_message(
			"%s 단일 턴 피해 %.0f > 상한 %.0f" % [str(u["key"]), burst, MAX_TURN_DAMAGE]
		).is_less_equal(MAX_TURN_DAMAGE)


func test_T3_01c_no_pay_to_power_fields() -> void:
	for u in _units():
		assert_that(u.has("level")).is_false()
		assert_that(u.has("level_bonus")).is_false()
		assert_that(u.has("shop_price")).is_false()


func _units() -> Array:
	var f := FileAccess.open(PATH, FileAccess.READ)
	assert_that(f).override_failure_message("data/units.json 없음").is_not_null()
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	assert_that(parsed is Array).override_failure_message("units.json 은 배열이어야 함").is_true()
	return parsed if parsed is Array else []
