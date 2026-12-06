class_name Trig
extends RefCounted
## 삼각함수 — 0.5도 LUT(core/trig_lut.gd) + Fx 선형 보간.
## core/ 는 float 를 쓸 수 없으므로 런타임 계산 대신 커밋된 표를 쓴다.
## 표는 tools/gen_trig.py 가 만들고, tests/unit/test_trig.gd 가 파이썬 math 와 대조한다.

## deg_fx: 도 x 1000 (0 ~ 90_000). 범위 밖은 클램프.
static func sin_deg(deg_fx: int) -> int:
	return _interp(TrigLut.SIN_FX, deg_fx)


static func cos_deg(deg_fx: int) -> int:
	return _interp(TrigLut.COS_FX, deg_fx)


static func _interp(lut: PackedInt32Array, deg_fx: int) -> int:
	var d := clampi(deg_fx, 0, 90_000)
	var i := mini(d / TrigLut.DEG_PER_STEP_FX, TrigLut.STEPS - 2)
	var frac := d - i * TrigLut.DEG_PER_STEP_FX
	var a := lut[i]
	var b := lut[i + 1]
	# frac / 0.5도 = 2*frac / 1000 → Fx.mul 이 그대로 처리한다 (half-away 반올림).
	return a + Fx.mul(b - a, frac * 2)
