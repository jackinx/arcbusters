extends GdUnitTestSuite
## 잠정값 가드 — "구현은 값을 창작하지 않는다" 를 구조로 강제한다.
## data/world.json 의 `_issues` 에 적힌 KI 는 docs/KNOWN_ISSUES.md 에 **open** 으로 있어야 한다.
## 확정값이 되면 _issues 에서 빼고 KNOWN_ISSUES 상태를 resolved 로 바꾼다 — 둘이 갈라지면 실패.

const ISSUES := "res://docs/KNOWN_ISSUES.md"


func test_world_data_declares_provisional_values() -> void:
	var w: Dictionary = Fixtures.world_cfg()
	assert_that(w.has("_status")).override_failure_message("world.json 에 _status 없음").is_true()
	assert_that(str(w["_status"])).override_failure_message("_status 는 PROVISIONAL 이어야 함").contains("PROVISIONAL")
	assert_that(w.has("_issues")).is_true()

	var issues: Dictionary = w["_issues"]
	assert_that(issues.is_empty()).override_failure_message("잠정값이 있는데 _issues 가 비었다").is_false()

	var doc := FileAccess.get_file_as_string(ISSUES)
	assert_that(doc).override_failure_message("%s 없음" % ISSUES).is_not_empty()

	for key in issues:
		var id := str(issues[key])
		assert_that(doc.contains("| %s |" % id)).override_failure_message(
			"%s 가 docs/KNOWN_ISSUES.md 표에 없다 — 질문을 먼저 등록하라" % id
		).is_true()
		assert_that(_status_of(doc, id)).override_failure_message(
			"%s 는 open 이어야 한다 (회신이 왔다면 data/world.json 의 _issues 에서도 빼라)" % id
		).is_equal("open")
		assert_that(_resolve(w, str(key))).override_failure_message(
			"_issues 키 '%s' 가 world.json 에 실제로 없다" % key
		).is_not_null()


func test_release_note_lists_open_questions() -> void:
	# 릴리스 노트 생성기 입력이 비면, 배포 노트에서 질문이 사라진다.
	var doc := FileAccess.get_file_as_string(ISSUES)
	var open_rows := 0
	for line in doc.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("| KI-") and s.ends_with("| open |"):
			open_rows += 1
	assert_that(open_rows).override_failure_message("open 상태 KI 행이 없다").is_greater(0)


func _status_of(doc: String, id: String) -> String:
	for line in doc.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("| %s |" % id):
			var cells := s.trim_prefix("|").trim_suffix("|").split("|")
			return cells[cells.size() - 1].strip_edges()
	return ""


func _resolve(w: Dictionary, path: String):
	var cur = w
	for part in path.split("."):
		if not (cur is Dictionary) or not cur.has(part):
			return null
		cur = cur[part]
	return cur
