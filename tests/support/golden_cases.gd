class_name GoldenCases
extends RefCounted
## T1.13 골든 케이스 200개 — 생성기(tools/gen_golden_ballistics.gd)와 테스트가 **같은 함수**를 쓴다.
## 케이스 정의와 결과 해시 규칙이 이 파일 한 곳에만 있으므로 양쪽이 갈라질 수 없다.
##
## 해시 규칙 (골든 파일 헤더에도 기재):
##   fnv1a32(utf8) over  "trajectory_hash|impact_x,impact_y|terrain_hash|kind:id:amount,..."
##   피해 목록은 문자열로 만들어 **정렬**한 뒤 붙인다 (이벤트 순서 무관).

const COUNT := 200


## 200개 케이스 — RNG 없이 인덱스 산술로 결정적으로 만든다 (재현 인자 0).
static func all() -> Array:
	var out: Array = []
	for i in COUNT:
		var mode := i % 2                                  # 0=평지, 1=시드 지형
		var seed_value := 7 + (i % 5)
		var angle := 20_000 + (i * 977) % 55_000            # 20.0 ~ 75.0도
		var power := 20_000 + (i * 1783) % 80_000           # 20 ~ 100%
		var wind := ((i * 617) % 6_001) - 3_000             # -3.0 ~ +3.0
		var def0 := i % 12
		var def1 := (i * 5 + 3) % 12
		var x0 := 100_000 + (i * 131) % 60_000
		var x1 := 1_120_000 - (i * 271) % 60_000
		out.append({
			"id": i,
			"terrain_mode": mode,
			"seed": seed_value,
			"angle_fx": angle,
			"power_fx": power,
			"wind_fx": wind,
			"unit_defs": [def0, def1],
			"unit_x_fx": [x0, x1],
		})
	return out


## 케이스 하나를 실제 월드로 만든다. 테스트·생성기 동일 경로.
static func build(c: Dictionary) -> Dictionary:
	var w: Dictionary
	if int(c["terrain_mode"]) == 0:
		w = Fixtures.flat_world(int(c["wind_fx"]))
	else:
		w = Fixtures.seeded_world(int(c["seed"]))
		w["wind_fx"] = int(c["wind_fx"])
	var cfg := Fixtures.units()
	var map: HeightMap = w["terrain"]
	for k in 2:
		var u: Dictionary = w["units"][k]
		var def := int(c["unit_defs"][k])
		u["unit_def"] = def
		u["hp"] = int(cfg[def]["hp"])
		u["max_hp"] = int(cfg[def]["hp"])
		u["x_fx"] = int(c["unit_x_fx"][k])
		u["y_fx"] = map.height_at(int(u["x_fx"]))
	return w


static func shot_of(c: Dictionary) -> Dictionary:
	return {"actor": 0, "angle_fx": int(c["angle_fx"]), "power_fx": int(c["power_fx"]),
		"item": -1, "client_turn": 0}


## 결과 → 골든 해시. 궤적 해시 + 착탄 좌표 + 지형 해시 + 피해 목록(정렬).
static func result_hash(r: Dictionary) -> int:
	var parts := PackedStringArray()
	parts.append(str(int(r["trajectory_hash"])))
	var impact: Dictionary = r.get("impact", {})
	parts.append("%d,%d" % [int(impact.get("x_fx", -1)), int(impact.get("y_fx", -1))])
	parts.append(str(int(r["terrain_hash"])))
	var dmg := PackedStringArray()
	for d in r["damage"] as Array:
		dmg.append("%d:%d:%d" % [int(d["target_kind"]), int(d["target_id"]), int(d["amount"])])
	var sorted_dmg := Array(dmg)
	sorted_dmg.sort()
	parts.append(",".join(sorted_dmg))
	return Codec.fnv1a32("|".join(parts).to_utf8_buffer())
