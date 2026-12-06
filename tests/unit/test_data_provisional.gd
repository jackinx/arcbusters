extends GdUnitTestSuite
## 잠정값 가드 — "구현은 값을 창작하지 않는다" 를 구조로 강제한다.
##
## 규칙(양방향):
##   data/world.json 에 _issues 가 남아 있으면  → _status 는 PROVISIONAL, 그 KI 는 KNOWN_ISSUES 에 open
##   _issues 가 비어 있으면(확정)                → _status 는 CONFIRMED (잠정 표기를 안 지운 상태도 실패)

const ISSUES := "res://docs/KNOWN_ISSUES.md"


func test_world_data_is_consistent_with_known_issues() -> void:
	var w: Dictionary = Fixtures.world_cfg()
	assert_that(w.has("_status")).override_failure_message("world.json 에 _status 없음").is_true()
	var status := str(w["_status"])
	var issues: Dictionary = w.get("_issues", {})
	var doc := FileAccess.get_file_as_string(ISSUES)
	assert_that(doc).override_failure_message("%s 없음" % ISSUES).is_not_empty()

	if issues.is_empty():
		assert_that(status).override_failure_message(
			"잠정값이 없으면 _status 는 CONFIRMED 여야 한다 (지금: %s)" % status
		).contains("CONFIRMED")
		assert_that(str(w.get("_confirmed", ""))).override_failure_message(
			"확정 근거(_confirmed)가 없다 — 어떤 스펙으로 확정했는지 남겨라"
		).contains("spec_terrain")
		return

	assert_that(status).override_failure_message("_issues 가 있는데 _status 가 PROVISIONAL 이 아니다").contains("PROVISIONAL")
	for key in issues:
		var id := str(issues[key])
		assert_that(doc.contains("| %s |" % id)).override_failure_message(
			"%s 가 docs/KNOWN_ISSUES.md 에 없다 — 질문을 먼저 등록하라" % id
		).is_true()
		assert_that(_status_of(doc, id)).override_failure_message(
			"%s 는 open 이어야 한다 (회신이 왔다면 data/world.json 의 _issues 에서도 빼라)" % id
		).is_equal("open")
		assert_that(_resolve(w, str(key))).override_failure_message(
			"_issues 키 '%s' 가 world.json 에 실제로 없다" % key
		).is_not_null()


func test_known_issues_tables_are_well_formed() -> void:
	# KI 행은 반드시 "확인 대기"(open) 또는 "해결됨"(resolved) 중 한 표에 있어야 한다.
	var doc := FileAccess.get_file_as_string(ISSUES)
	var open_rows := 0
	var resolved_rows := 0
	for line in doc.split(String.chr(10)):
		var s := line.strip_edges()
		if not s.begins_with("| KI-"):
			continue
		if s.ends_with("| open |"):
			open_rows += 1
		else:
			resolved_rows += 1
	assert_that(open_rows + resolved_rows).override_failure_message("KI 행이 하나도 없다").is_greater_equal(5)
	assert_that(resolved_rows).override_failure_message(
		"확정 기록이 없다 — 회신이 와도 해결됨 표에 남겨야 이력이 남는다"
	).is_greater_equal(1)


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
