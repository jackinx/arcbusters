extends GdUnitTestSuite
## T0.07 — core/ 는 엔진을 모른다.
## 금지 토큰이 하나라도 있으면 실패. 새 금지어는 여기 추가한다.

const FORBIDDEN := [
	"float(", "Vector2", "Vector3", "randf(", "randi(", "Node2D", "Sprite2D",
	"_process(", "get_tree(",
]


func test_T0_07_core_is_engine_free() -> void:
	var bad: Array[String] = []
	for path in _gd_files("res://core"):
		var text := FileAccess.get_file_as_string(path)
		for token in FORBIDDEN:
			if text.contains(token):
				bad.append("%s → %s" % [path, token])
	assert_that(bad).override_failure_message(
		"core/ 순수성 위반:\n" + "\n".join(bad)
	).is_empty()


func _gd_files(root: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return out  # 아직 core/ 가 없으면 통과 (구현 전)
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := root.path_join(name)
		if dir.current_is_dir():
			out.append_array(_gd_files(full))
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
	return out
