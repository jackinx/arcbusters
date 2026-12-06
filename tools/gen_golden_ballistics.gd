extends SceneTree
## T1.13 200케이스 탄도 회귀 골든 생성기 (Godot headless 전용).
##
## [정직성 고지 — 독립 검증 아님]
## 탄도 시뮬레이션(Ballistics.simulate + HeightMap.carve)은 파이썬으로 독립 재현하지 않았으며,
## 이 생성기가 만드는 tests/golden/ballistics_200.json 은 "현재 GDScript 구현이 낸 값을 고정한
## 회귀 골든(regression golden)"이다. 기존 구현의 잠재적 버그를 독립 검증하지 않는다.
##
## 실행 명령:
##   /c/Programs/godot/godot_console.exe --headless --path . -s tools/gen_golden_ballistics.gd
##
## 묶은 결과 해시(result_hash) 구성:
##   정규 문자열 "traj=<trajectory_hash>|hit=<0|1>,<impact.x_fx|-1>,<impact.y_fx|-1>|dmg=<len>[<target_kind>:<target_id>:<amount>:<source_team>:<friendly01>,...]|terr=<terrain_hash>"
##   의 UTF-8 바이트열에 Codec.fnv1a32 (32-bit FNV-1a) 를 적용한 부호 없는 32비트 정수.

const OUT_PATH := "res://tests/golden/ballistics_200.json"
const CASE_SEED := 20260113
const CASE_COUNT := 200


func _initialize() -> void:
	var units_cfg := Fixtures.units()
	var specs := _build_specs()
	if specs.size() != CASE_COUNT:
		push_error("케이스 개수가 %d 이 아님: %d" % [CASE_COUNT, specs.size()])
		quit(1)
		return

	var cases: Array = []
	var hits := 0
	var misses := 0
	var dmg_cases := 0
	var carved_cases := 0

	for i in CASE_COUNT:
		var c: Dictionary = specs[i]
		var shot := {
			"actor": int(c["actor"]),
			"angle_fx": int(c["angle_fx"]),
			"power_fx": int(c["power_fx"]),
			"item": -1,
			"client_turn": 0,
		}
		var w1 := _build_world(c, units_cfg)
		var w2 := _build_world(c, units_cfg)
		var r1 := Ballistics.simulate(shot, w1, units_cfg)
		var r2 := Ballistics.simulate(shot, w2, units_cfg)
		var h1 := _hash_result(r1)
		var h2 := _hash_result(r2)
		if h1 != h2:
			push_error("비결정성 감지 case %d: %d != %d" % [i, h1, h2])
			quit(1)
			return

		if bool(r1["hit"]):
			hits += 1
		else:
			misses += 1
		if (r1["damage"] as Array).size() > 0:
			dmg_cases += 1
		if int(r1["terrain_delta"]) > 0:
			carved_cases += 1

		var row := c.duplicate()
		row["result_hash"] = h1
		cases.append(row)

	var payload := {
		"id": "T1.13",
		"kind": "regression_golden",
		"independent_verification": false,
		"honesty_note": "탄도 시뮬은 파이썬으로 독립 재현하지 않았으며 현재 GDScript 구현(Ballistics.simulate)이 산출한 값을 고정한 회귀 골든이다.",
		"generator": "tools/gen_golden_ballistics.gd",
		"command": "/c/Programs/godot/godot_console.exe --headless --path . -s tools/gen_golden_ballistics.gd",
		"seed": CASE_SEED,
		"hash_algorithm": "Codec.fnv1a32 over UTF-8 canonical string",
		"bundled_fields": "traj=<trajectory_hash>|hit=<0|1>,<impact.x_fx|-1>,<impact.y_fx|-1>|dmg=<len>[<target_kind>:<target_id>:<amount>:<source_team>:<friendly01>,...]|terr=<terrain_hash>",
		"count": CASE_COUNT,
		"summary": {
			"hits": hits,
			"misses": misses,
			"with_damage": dmg_cases,
			"with_terrain_carve": carved_cases,
		},
		"cases": cases,
	}

	var abs_out := ProjectSettings.globalize_path(OUT_PATH)
	var f := FileAccess.open(abs_out, FileAccess.WRITE)
	if f == null:
		push_error("출력 파일 열기 실패: %s" % abs_out)
		quit(1)
		return
	f.store_string(JSON.stringify(payload, "\t") + "\n")
	f.close()
	print("wrote tests/golden/ballistics_200.json (%d cases: hits=%d, misses=%d, dmg=%d, carved=%d)" % [
		cases.size(), hits, misses, dmg_cases, carved_cases
	])
	quit(0)


static func _build_specs() -> Array:
	var out: Array = []
	# 0..19: 경계·특수 상황 고정 케이스 (12종 유닛 전원 등장, 자폭·이탈·기반 흡수·순풍/역풍·평지/언덕 포함)
	var curated := [
		# [terrain_seed, wind_fx, actor, angle_fx, power_fx, u0_x_fx, u0_def, u1_x_fx, u1_def]
		[0, 0, 0, 45_000, 70_000, 120_000, 0, 760_000, 1],
		[0, 0, 0, 90_000, 1_000, 120_000, 0, 1_160_000, 2],
		[0, 0, 0, 85_000, 100_000, 120_000, 1, 1_160_000, 3],
		[0, 10_000, 0, 60_000, 75_000, 140_000, 1, 900_000, 4],
		[0, -10_000, 0, 60_000, 75_000, 200_000, 2, 700_000, 5],
		[0, 0, 0, 45_000, 70_000, 513_000, 0, 1_200_000, 6],
		[0, 0, 0, 30_000, 55_000, 80_000, 3, 410_000, 7],
		[0, -5_000, 0, 88_000, 35_000, 85_000, 4, 500_000, 8],
		[0, 4_500, 1, 42_500, 65_000, 820_000, 5, 220_000, 9],
		[0, -3_250, 1, 50_250, 80_000, 980_000, 6, 300_000, 10],
		[3, 0, 0, 48_000, 72_000, 120_000, 7, 780_000, 11],
		[5, 6_000, 0, 55_500, 68_000, 160_000, 8, 720_000, 0],
		[7, -7_500, 0, 35_750, 85_000, 180_000, 9, 860_000, 1],
		[11, 2_000, 0, 62_125, 60_000, 240_000, 10, 680_000, 2],
		[13, -4_000, 0, 40_333, 77_000, 200_000, 11, 790_000, 3],
		[17, 8_500, 1, 47_250, 58_000, 660_000, 4, 180_000, 0],
		[19, 0, 0, 0, 50_000, 120_000, 2, 300_000, 5],
		[23, -9_500, 0, 75_000, 95_000, 400_000, 0, 620_000, 6],
		[29, 3_750, 1, 25_500, 45_000, 430_000, 7, 150_000, 8],
		[31, -1_250, 0, 52_750, 64_000, 310_000, 9, 730_000, 11],
	]
	for i in curated.size():
		var row: Array = curated[i]
		out.append({
			"id": i,
			"terrain_seed": int(row[0]),
			"wind_fx": int(row[1]),
			"actor": int(row[2]),
			"angle_fx": int(row[3]),
			"power_fx": int(row[4]),
			"u0_x_fx": int(row[5]),
			"u0_def": int(row[6]),
			"u1_x_fx": int(row[7]),
			"u1_def": int(row[8]),
		})

	# 20..199: 고정 시드 DetRng(20260113) 기반 180케이스
	var rng := DetRng.new(CASE_SEED)
	for idx in range(curated.size(), CASE_COUNT):
		var tseed := 0 if (idx % 3 == 0) else (1 + int(rng.next_u32() % 50))
		var wind_fx := rng.range_fx(-10_000, 10_001)
		var actor := int(rng.next_u32() % 2)
		var angle_fx := rng.range_fx(0, 90_001)
		var power_fx := rng.range_fx(1_000, 100_001)
		var u0_def := (idx + int(rng.next_u32() % 12)) % 12
		var u1_def := (idx * 5 + int(rng.next_u32() % 12)) % 12
		var shooter_x := rng.range_fx(80_000, 960_001)
		var other_x := 0
		if idx % 2 == 0:
			other_x = clampi(shooter_x + rng.range_fx(-50_000, 650_001), 60_000, 1_220_000)
		else:
			other_x = rng.range_fx(60_000, 1_220_001)
		var u0_x := shooter_x if actor == 0 else other_x
		var u1_x := other_x if actor == 0 else shooter_x
		out.append({
			"id": idx,
			"terrain_seed": tseed,
			"wind_fx": wind_fx,
			"actor": actor,
			"angle_fx": angle_fx,
			"power_fx": power_fx,
			"u0_x_fx": u0_x,
			"u0_def": u0_def,
			"u1_x_fx": u1_x,
			"u1_def": u1_def,
		})
	return out


static func _build_world(c: Dictionary, units_cfg: Array) -> Dictionary:
	var tseed := int(c["terrain_seed"])
	var w: Dictionary = Fixtures.flat_world(int(c["wind_fx"])) if tseed == 0 else Fixtures.seeded_world(tseed)
	w["wind_fx"] = int(c["wind_fx"])
	var map: HeightMap = w["terrain"]
	var defs := [int(c["u0_def"]), int(c["u1_def"])]
	var xs := [int(c["u0_x_fx"]), int(c["u1_x_fx"])]
	for i in 2:
		var u: Dictionary = w["units"][i]
		var ud: Dictionary = units_cfg[defs[i]]
		u["unit_def"] = defs[i]
		u["x_fx"] = xs[i]
		u["y_fx"] = map.height_at(xs[i])
		u["hp"] = int(ud["hp"])
		u["max_hp"] = int(ud["hp"])
	return w


static func _canonical_result(r: Dictionary) -> String:
	var hit_flag := 1 if bool(r["hit"]) else 0
	var imp: Dictionary = r["impact"]
	var ix := int(imp["x_fx"]) if hit_flag == 1 else -1
	var iy := int(imp["y_fx"]) if hit_flag == 1 else -1
	var dmg_parts := PackedStringArray()
	for d in r["damage"] as Array:
		dmg_parts.append("%d:%d:%d:%d:%d" % [
			int(d["target_kind"]),
			int(d["target_id"]),
			int(d["amount"]),
			int(d["source_team"]),
			1 if bool(d["friendly"]) else 0,
		])
	return "traj=%d|hit=%d,%d,%d|dmg=%d[%s]|terr=%d" % [
		int(r["trajectory_hash"]),
		hit_flag, ix, iy,
		dmg_parts.size(), ",".join(dmg_parts),
		int(r["terrain_hash"]),
	]


static func _hash_result(r: Dictionary) -> int:
	return Codec.fnv1a32(_canonical_result(r).to_utf8_buffer())
