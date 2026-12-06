class_name DetRng
extends RefCounted
## 결정적 난수 — 32bit xorshift32.
##
## docs/02_PSEUDOCODE §2 는 PCG32(64bit) 를 제안했지만, GDScript 의 int overflow wrap 은
## 언어 계약이 아니다. 32bit 로 전부 명시적 마스킹하면 클라·서버·파이썬 생성기가 같은 값을 낸다.
## (pseudocode 가 허용한 대체 경로: "실패하면 정수 난수를 직접 구현한다")
##
## 골든: tests/golden/rng_seed42.json ← tools/gen_golden.py (T0.03)

const MASK32 := 0xFFFFFFFF
const WARMUP := 8

var _state: int = 0


func _init(seed_value: int = 1) -> void:
	_state = seed_value & MASK32
	if _state == 0:
		_state = 0x9E3779B9  # 0 은 고정점이므로 대체 시드
	for i in WARMUP:
		next_u32()


## 다음 32bit 값 (0 ~ 2^32-1).
func next_u32() -> int:
	var x := _state
	x = (x ^ ((x << 13) & MASK32)) & MASK32
	x = (x ^ (x >> 17)) & MASK32
	x = (x ^ ((x << 5) & MASK32)) & MASK32
	_state = x
	return x


## 현재 내부 상태. 상태 해시·리플레이 비교에 쓴다.
func state() -> int:
	return _state


## [lo, hi) 범위의 Fx 값.
func range_fx(lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	return lo + int((next_u32() * (hi - lo)) / 4294967296)
