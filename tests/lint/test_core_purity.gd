extends GdUnitTestSuite
## T0.07 — core/ 는 엔진을 모른다.
## 금지 목록은 tools/core_forbidden.txt 한 곳에만 있다(tools/lint_core.py 와 공유).

const TOKENS_FILE := "res://tools/core_forbidden.txt"


func test_T0_07_core_is_engine_free() -> void:
	var forbidden := _tokens()
	assert_that(forbidden).override_failure_message(
		"tools/core_forbidden.txt 를 읽지 못함"
	).is_not_empty()

	var bad: Array[String] = []
	for path in _gd_files("res://core"):
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var code := lines[i].split("#")[0]
			for token in forbidden:
				if code.contains(token):
					bad.append("%s:%d → %s" % [path, i + 1, token])
	assert_that(bad).override_failure_message(
		"core/ 순수성 위반:\n" + "\n".join(bad)
	).is_empty()


func _tokens() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open(TOKENS_FILE, FileAccess.READ)
	if f == null:
		return out
	for line in f.get_as_text().split("\n"):
		var s := line.strip_edges()
		if s != "" and not s.begins_with("#"):
			out.append(s)
	return out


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
