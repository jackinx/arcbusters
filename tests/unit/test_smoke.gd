extends GdUnitTestSuite
## G0 엔진 게이트: 헤드리스에서 Godot·GdUnit4 가 도는지만 확인한다.


func test_T0_00_engine_runs_headless() -> void:
	var v: Dictionary = Engine.get_version_info()
	assert_that(str(v["string"])).starts_with("4.7")
	assert_that(Engine.is_editor_hint()).is_false()
