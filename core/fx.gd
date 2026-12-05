class_name Fx
extends RefCounted
## 고정소수점: 실수 × 1000 을 int 로 표현한다.
## 규칙은 이 파일에만 존재한다. 두 번째 구현이 생기면 이 규칙만 맞추면 된다.

const SCALE := 1000
const HALF := 500


## 경계(입력/출력)에서만 호출한다. core 내부에서는 쓰지 않는다.
static func of(v: float) -> int:
	return int(round(v * SCALE))


## a * b, 스케일 유지. round-half-away-from-zero.
static func mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	var p := a * b
	var magnitude := (absi(p) + HALF) / SCALE
	return -magnitude if p < 0 else magnitude


## a / b, 스케일 유지. round-half-away-from-zero.
static func div(a: int, b: int) -> int:
	assert(b != 0, "Fx.div: division by zero")
	if a == 0:
		return 0
	var magnitude := (absi(a) * SCALE + absi(b) / 2) / absi(b)
	return -magnitude if (a < 0) != (b < 0) else magnitude


## 제곱근: sqrt(a/SCALE) * SCALE. 음수는 0.
## 정수 뉴턴법(내림). 골든벡터로 고정한다.
static func sqrt(a: int) -> int:
	if a <= 0:
		return 0
	var n := a * SCALE
	var x := n
	var y := (x + 1) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x
