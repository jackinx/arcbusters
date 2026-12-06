class_name HeightMap
extends RefCounted
## 높이맵 — docs/chatgpt/out/spec_terrain_v1.md §2 계약.
## y 가 클수록 아래. 파기는 단조(깊어지기만), 기반부(BASE_FLOOR)는 불변.
## 필드 순서·직렬화는 core/codec.gd 가 담당한다 (여기서는 상태만).

var step_fx: int = 8_000      # 샘플 간격 (px x 1000)
var base_floor: int = 620_000 # 이보다 깊게 못 파임
var min_h: int = 120_000      # 지형 최상단 한계
var h: PackedInt32Array = PackedInt32Array()
var walls: Array = []         # [{x_fx, w_fx, top_fx, ttl_turns}]

var _applied: Dictionary = {} # 멱등성: 같은 (cx,r,depth) 재적용 방지 (해시 대상 아님)


func _init(p_step_fx: int = 8_000, p_base_floor: int = 620_000, p_min_h: int = 120_000) -> void:
	step_fx = p_step_fx
	base_floor = p_base_floor
	min_h = p_min_h


static func from_values(values: PackedInt32Array, p_step_fx: int, p_base_floor: int, p_min_h: int) -> HeightMap:
	var m := HeightMap.new(p_step_fx, p_base_floor, p_min_h)
	m.h = values.duplicate()
	return m


## 시드로 1회 생성. 같은 시드 → 같은 지형 (결정성).
static func generate(rng: DetRng, width_fx: int, cfg: Dictionary) -> HeightMap:
	var step := int(cfg["step_px"]) * 1000
	var m := HeightMap.new(step, int(cfg["base_floor_px"]) * 1000, int(cfg["min_h_px"]) * 1000)
	var n := int(width_fx / step) + 1
	var vals := PackedInt32Array()
	vals.resize(n)
	var v := int(cfg["gen_start_px"]) * 1000
	var delta := int(cfg["gen_delta_px"]) * 1000
	var top := int(cfg["gen_top_px"]) * 1000
	var bottom := int(cfg["gen_bottom_px"]) * 1000
	for i in n:
		v = clampi(v + rng.range_fx(-delta, delta + 1), top, bottom)
		vals[i] = v
	for pass_i in int(cfg["smooth_passes"]):
		var tmp := vals.duplicate()
		for i in range(1, n - 1):
			vals[i] = int((tmp[i - 1] + tmp[i] * 2 + tmp[i + 1]) / 4)
	m.h = vals
	return m


func size() -> int:
	return h.size()


func width_fx() -> int:
	return size() * step_fx


## x 위치의 지표면 y (Fx). 보간 없음 — 결정성 우선 (spec §3.1).
func height_at(x_fx: int) -> int:
	var i := clampi(x_fx / step_fx, 0, size() - 1)
	return h[i]


## 원형 프로파일 파기. 변경된 높이 합을 반환. 잘못된 인자/멱등 재적용은 0 또는 -1.
func carve(cx_fx: int, r_fx: int, depth_fx: int) -> int:
	if r_fx <= 0 or depth_fx <= 0:
		push_warning("HeightMap.carve: 유효하지 않은 파기 인자 (r=%d, depth=%d)" % [r_fx, depth_fx])
		return -1
	var key := "%d:%d:%d" % [cx_fx, r_fx, depth_fx]
	if _applied.has(key):
		return 0
	_applied[key] = true

	var changed := 0
	var i0 := _floor_div(cx_fx - r_fx, step_fx)
	var i1 := _ceil_div(cx_fx + r_fx, step_fx)
	for i in range(maxi(0, i0), mini(size() - 1, i1) + 1):
		var dx := absi(i * step_fx - cx_fx)
		if dx >= r_fx:
			continue
		var t := Fx.div(dx, r_fx)
		var d := Fx.mul(depth_fx, Fx.SCALE - Fx.mul(t, t))
		var nh := mini(h[i] + d, base_floor)
		changed += nh - h[i]
		h[i] = nh
	return changed


## 에너지 벽 생성 (바스티온). height_fx 만큼 지표면 위로 솟는다.
func apply_wall(x_fx: int, w_fx: int, height_fx: int, ttl: int) -> void:
	walls.append({
		"x_fx": x_fx,
		"w_fx": w_fx,
		"top_fx": height_at(x_fx) - height_fx,
		"ttl_turns": ttl,
	})


func wall_hit(x_fx: int, y_fx: int) -> bool:
	for wall in walls:
		var wx := int(wall["x_fx"])
		if x_fx >= wx and x_fx <= wx + int(wall["w_fx"]) and y_fx >= int(wall["top_fx"]):
			return true
	return false


## 턴 경과: 벽 TTL 감소, 만료 제거.
func tick_turn() -> void:
	var alive: Array = []
	for wall in walls:
		var t := int(wall["ttl_turns"]) - 1
		if t > 0:
			wall["ttl_turns"] = t
			alive.append(wall)
	walls = alive


## 지형 해시 — 벽은 포함하지 않는다 (T3.11: 벽 소멸 후 해시 원복).
func hash() -> int:
	return Codec.fnv1a32(h.to_byte_array())


func copy_map() -> HeightMap:
	var m := HeightMap.new(step_fx, base_floor, min_h)
	m.h = h.duplicate()
	m.walls = walls.duplicate(true)
	m._applied = _applied.duplicate()
	return m


static func _floor_div(a: int, b: int) -> int:
	if a >= 0:
		return a / b
	return -((-a + b - 1) / b)


static func _ceil_div(a: int, b: int) -> int:
	if a >= 0:
		return (a + b - 1) / b
	return -((-a) / b)
