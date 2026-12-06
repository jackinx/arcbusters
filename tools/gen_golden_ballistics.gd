extends SceneTree
## T1.13 골든 생성기 — 현재 구현이 낸 값을 고정한다 (**회귀 골든**, 독립 검증 아님).
##
##   godot --headless --path . -s tools/gen_golden_ballistics.gd
##
## 파이썬으로 탄도 시뮬을 재현하지 않는 이유: 코어는 GDScript 정수 연산·LUT·이산화에
## 의존하므로 독립 재현이 곧 두 번째 구현이 되어 drift 만 늘린다. 대신 이 파일은
## "지금 동작"을 고정해 이후 변경이 값을 바꾸면 즉시 드러나게 한다.

const OUT_PATH := "res://tests/golden/ballistics_200.json"


func _init() -> void:
	var cases := GoldenCases.all()
	var units_cfg := Fixtures.units()
	var rows: Array = []
	for c in cases:
		var w := GoldenCases.build(c)
		var r: Dictionary = Ballistics.simulate(GoldenCases.shot_of(c), w, units_cfg)
		var impact: Dictionary = r["impact"]
		rows.append({
			"id": int(c["id"]),
			"hash": GoldenCases.result_hash(r),
			"hit": bool(r["hit"]),
			"impact_x": int(impact.get("x_fx", -1)),
			"impact_y": int(impact.get("y_fx", -1)),
			"damage_count": (r["damage"] as Array).size(),
		})

	var doc := {
		"generator": "tools/gen_golden_ballistics.gd (Godot headless, SceneTree)",
		"command": "godot --headless --path . -s tools/gen_golden_ballistics.gd",
		"cases_source": "tests/support/golden_cases.gd :: GoldenCases.all() (RNG 미사용, 인덱스 산술)",
		"hash_definition": "fnv1a32(utf8) over \"trajectory_hash|impact_x,impact_y|terrain_hash|kind:id:amount,...(정렬)\"",
		"note": "회귀 골든이다. 파이썬 독립 재현이 아니라 현재 구현이 낸 값을 고정한 것이며, 독립 검증이 아니다.",
		"count": rows.size(),
		"cases": rows,
	}
	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if f == null:
		printerr("골든 파일을 쓸 수 없음: ", OUT_PATH)
		quit(1)
		return
	f.store_string(JSON.stringify(doc, "  "))
	f.close()
	print("wrote %s (%d cases)" % [OUT_PATH, rows.size()])
	quit()
