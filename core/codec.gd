class_name Codec
extends RefCounted
## 정규 직렬화 + 해시.
## 규칙: 필드 순서 고정, zigzag varint, Dictionary 삽입 순서 무관.
## 해시는 32bit FNV-1a — GDScript int64 wrap 에 의존하지 않는다 (파이썬과 동일 값).

const FNV_OFFSET := 2166136261
const FNV_PRIME := 16777619
const MASK32 := 0xFFFFFFFF
const VERSION := 1


static func fnv1a32(bytes: PackedByteArray) -> int:
	var h := FNV_OFFSET
	for b in bytes:
		h = ((h ^ b) * FNV_PRIME) & MASK32
	return h


## 월드 → 정규 바이트. 같은 상태면 삽입 순서와 무관하게 같은 바이트.
static func encode_world(w: Dictionary) -> PackedByteArray:
	var buf := PackedByteArray()
	_put(buf, VERSION)
	_put(buf, int(w["mode"]))
	_put(buf, int(w["width_fx"]))
	_put(buf, int(w["height_fx"]))
	_put(buf, int(w["wind_fx"]))
	_put(buf, int(w["turn_index"]))
	_put(buf, int(w["turn_owner"]))
	_put(buf, int(w["phase"]))
	_put(buf, int(w["winner"]))

	var t: HeightMap = w["terrain"]
	_put(buf, t.step_fx)
	_put(buf, t.base_floor)
	_put(buf, t.min_h)
	_put(buf, t.size())
	for v in t.h:
		_put(buf, v)

	var units: Array = w["units"]
	_put(buf, units.size())
	for u in units:
		_put(buf, int(u["id"]))
		_put(buf, int(u["team"]))
		_put(buf, int(u["x_fx"]))
		_put(buf, int(u["y_fx"]))
		_put(buf, int(u["hp"]))
		_put(buf, int(u["unit_def"]))
		_put(buf, int(u["cooldown"]))

	var bases: Array = w["bases"]
	_put(buf, bases.size())
	for b in bases:
		_put(buf, int(b["team"]))
		_put(buf, int(b["x_fx"]))
		_put(buf, int(b["hp"]))

	var fx: Array = w["effects"]
	_put(buf, fx.size())
	for e in fx:
		_put(buf, int(e["kind"]))
		_put(buf, int(e["x_fx"]))
		_put(buf, int(e["y_fx"]))
		_put(buf, int(e["radius_fx"]))
		_put(buf, int(e["ttl_turns"]))
		_put(buf, int(e["owner_team"]))
	return buf


static func decode_world(bytes: PackedByteArray) -> Dictionary:
	var i := 0
	var r := _read_varint(bytes, i)
	var ver: int = r[0]
	i = r[1]
	assert(ver == VERSION, "Codec: 지원하지 않는 월드 버전 %d" % ver)

	r = _read_varint(bytes, i)
	var mode: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var width_fx: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var height_fx: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var wind_fx: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var turn_index: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var turn_owner: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var phase: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var winner: int = r[0]
	i = r[1]

	r = _read_varint(bytes, i)
	var step_fx: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var base_floor: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var min_h: int = r[0]
	i = r[1]
	r = _read_varint(bytes, i)
	var n: int = r[0]
	i = r[1]
	var h := PackedInt32Array()
	h.resize(n)
	for k in n:
		r = _read_varint(bytes, i)
		h[k] = r[0]
		i = r[1]
	var terrain := HeightMap.from_values(h, step_fx, base_floor, min_h)

	r = _read_varint(bytes, i)
	var unit_count: int = r[0]
	i = r[1]
	var units: Array = []
	for k in unit_count:
		var u := {}
		for field in ["id", "team", "x_fx", "y_fx", "hp", "unit_def", "cooldown"]:
			r = _read_varint(bytes, i)
			u[field] = r[0]
			i = r[1]
		u["max_hp"] = int(u["hp"])
		units.append(u)

	r = _read_varint(bytes, i)
	var base_count: int = r[0]
	i = r[1]
	var bases: Array = []
	for k in base_count:
		var b := {}
		for field in ["team", "x_fx", "hp"]:
			r = _read_varint(bytes, i)
			b[field] = r[0]
			i = r[1]
		bases.append(b)

	r = _read_varint(bytes, i)
	var effect_count: int = r[0]
	i = r[1]
	var effects: Array = []
	for k in effect_count:
		var e := {}
		for field in ["kind", "x_fx", "y_fx", "radius_fx", "ttl_turns", "owner_team"]:
			r = _read_varint(bytes, i)
			e[field] = r[0]
			i = r[1]
		effects.append(e)

	return {
		"mode": mode,
		"width_fx": width_fx,
		"height_fx": height_fx,
		"terrain": terrain,
		"units": units,
		"bases": bases,
		"wind_fx": wind_fx,
		"turn_index": turn_index,
		"turn_owner": turn_owner,
		"phase": phase,
		"winner": winner,
		"effects": effects,
	}


## zigzag varint. 음수도 1바이트부터.
static func _put(buf: PackedByteArray, value: int) -> void:
	var v := (value << 1) if value >= 0 else ((-value) << 1) - 1
	while v >= 0x80:
		buf.append((v & 0x7F) | 0x80)
		v = v >> 7
	buf.append(v)


## 반환: [값, 다음 인덱스].
static func _read_varint(bytes: PackedByteArray, start: int) -> Array:
	var shift := 0
	var acc := 0
	var i := start
	while i < bytes.size():
		var b := bytes[i]
		i += 1
		acc |= (b & 0x7F) << shift
		if b < 0x80:
			break
		shift += 7
	var value := (acc >> 1) if (acc & 1) == 0 else -((acc + 1) >> 1)
	return [value, i]
