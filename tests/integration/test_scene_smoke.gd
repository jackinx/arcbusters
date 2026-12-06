extends GdUnitTestSuite
## 장면 스모크 — UI 스크립트가 깨지면 게이트에서 잡는다 (헤드리스에서 _ready 까지 실행).


func test_scene_loads_and_starts_a_match() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	assert_that(packed).override_failure_message("scenes/main.tscn 로드 실패").is_not_null()
	var node: Node = packed.instantiate()
	add_child(node)
	assert_that(node.get("m")).override_failure_message("MatchState 생성 실패").is_not_null()
	var m: MatchState = node.get("m")
	assert_that(m.world["terrain"].size()).is_greater(0)
	assert_that(int(m.world["phase"])).is_equal(MatchState.PHASE_AIM)
	# 버튼 조작이 예외 없이 동작하는지 (1도 조준 + 발사)
	node.call("_aim", 1_000)
	assert_that(int(node.get("aim_angle"))).is_equal(46_000)
	node.call("_fire")
	assert_that(int(m.world["turn_index"])).is_equal(1)
	node.queue_free()
