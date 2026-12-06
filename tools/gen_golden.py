#!/usr/bin/env python3
"""골든벡터 생성 — Godot 없이 파이썬으로 값을 만들어 tests/golden/ 에 커밋한다.

이 스크립트가 정본이다. GDScript 테스트는 여기서 나온 파일과 비교만 한다.
  python3 tools/gen_golden.py

생성물:
  tests/golden/rng_seed42.json — 결정적 난수 1000개 (T0.03)
  tests/golden/fx_sqrt.json    — Fx.sqrt 입력 0~1e6 1000개 (T0.02)
  tests/golden/trig.json       — Trig.sin_deg / cos_deg 보간 골든 541개
"""
from __future__ import annotations

import json
import math
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "tests" / "golden"
TRIG_LUT_PATH = ROOT / "core" / "trig_lut.gd"

MASK32 = 0xFFFFFFFF
WARMUP = 8
FX_SCALE = 1000
FX_HALF = 500
TRIG_STEPS = 181
DEG_PER_STEP_FX = 500


def xorshift32_stream(seed: int, count: int) -> list[int]:
    """core/rng.gd 와 같은 알고리즘 (32bit xorshift, 8회 워밍업)."""
    state = seed & MASK32
    if state == 0:
        state = 0x9E3779B9

    def nxt() -> int:
        nonlocal state
        x = state
        x = (x ^ ((x << 13) & MASK32)) & MASK32
        x = (x ^ (x >> 17)) & MASK32
        x = (x ^ ((x << 5) & MASK32)) & MASK32
        state = x
        return x

    for _ in range(WARMUP):
        nxt()
    return [nxt() for _ in range(count)]


def fx_mul(a: int, b: int) -> int:
    """core/fx.gd Fx.mul 과 동일 (round-half-away-from-zero)."""
    if a == 0 or b == 0:
        return 0
    p = a * b
    magnitude = (abs(p) + FX_HALF) // FX_SCALE
    return -magnitude if p < 0 else magnitude


def fx_sqrt(a: int) -> int:
    """core/fx.gd Fx.sqrt 와 동일 (정수 뉴턴법, 내림: floor(sqrt(a * 1000)))."""
    if a <= 0:
        return 0
    n = a * FX_SCALE
    x = n
    y = (x + 1) // 2
    while y < x:
        x = y
        y = (x + n // x) // 2
    assert x == math.isqrt(n)
    return x


def build_fx_sqrt_inputs() -> list[int]:
    """0~1_000_000 범위에서 필수값(0, 1, 2, 1_000_000) 포함 결정적 1000개 선택."""
    chosen: set[int] = set(range(100))
    chosen.update({
        500, 999, 1000, 1001, 2000, 10_000, 100_000,
        250_000, 500_000, 750_000, 999_999, 1_000_000,
    })
    for i in range(800):
        chosen.add((i * 1_000_000) // 799)
    for raw in xorshift32_stream(2026, 500):
        if len(chosen) >= 1000:
            break
        chosen.add(raw % 1_000_001)
    assert len(chosen) == 1000
    out = sorted(chosen)
    assert out[0] == 0 and out[-1] == 1_000_000
    for req in (0, 1, 2, 1_000_000):
        assert req in chosen
    return out


def load_trig_lut() -> tuple[list[int], list[int]]:
    """core/trig_lut.gd 에 커밋된 SIN_FX / COS_FX 상수 배열을 그대로 읽는다."""
    text = TRIG_LUT_PATH.read_text(encoding="utf-8")
    m_sin = re.search(r"SIN_FX\s*:=\s*PackedInt32Array\(\[([^\]]+)\]\)", text)
    m_cos = re.search(r"COS_FX\s*:=\s*PackedInt32Array\(\[([^\]]+)\]\)", text)
    if not m_sin or not m_cos:
        raise RuntimeError(f"SIN_FX/COS_FX 파싱 실패: {TRIG_LUT_PATH}")
    sin_lut = [int(x.strip()) for x in m_sin.group(1).split(",") if x.strip()]
    cos_lut = [int(x.strip()) for x in m_cos.group(1).split(",") if x.strip()]
    assert len(sin_lut) == TRIG_STEPS and len(cos_lut) == TRIG_STEPS
    return sin_lut, cos_lut


def trig_interp(lut: list[int], deg_fx: int) -> int:
    """core/trig.gd Trig._interp 와 동일 (0~90_000 클램프 + Fx.mul 선형 보간)."""
    d = max(0, min(90_000, deg_fx))
    i = min(d // DEG_PER_STEP_FX, TRIG_STEPS - 2)
    frac = d - i * DEG_PER_STEP_FX
    a = lut[i]
    b = lut[i + 1]
    return a + fx_mul(b - a, frac * 2)


def build_trig_inputs() -> list[int]:
    """0.5도 격자점 181개 전부 + 180개 구간마다 내부점 2개씩(총 360개) = 541개."""
    chosen: set[int] = {i * DEG_PER_STEP_FX for i in range(TRIG_STEPS)}
    offsets = (1, 125, 333, 375, 499)
    for i in range(TRIG_STEPS - 1):
        base = i * DEG_PER_STEP_FX
        chosen.add(base + 250)
        chosen.add(base + offsets[i % len(offsets)])
    out = sorted(chosen)
    assert sum(1 for d in out if d % DEG_PER_STEP_FX == 0) == TRIG_STEPS
    assert sum(1 for d in out if d % DEG_PER_STEP_FX != 0) == 360
    return out


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)

    # 1) rng_seed42.json (기존 포맷 바이트 호환 유지)
    rng_path = OUT / "rng_seed42.json"
    rng_payload = {
        "seed": 42,
        "algorithm": "xorshift32",
        "warmup": WARMUP,
        "values": xorshift32_stream(42, 1000),
    }
    rng_path.write_text(
        json.dumps(rng_payload, separators=(",", ":")),
        encoding="utf-8",
        newline="\n",
    )
    print(f"wrote {rng_path.relative_to(ROOT)} ({len(rng_payload['values'])} values)")

    # 2) fx_sqrt.json (0~1e6 결정적 1000개)
    sqrt_inputs = build_fx_sqrt_inputs()
    sqrt_cases = [{"a": a, "sqrt": fx_sqrt(a)} for a in sqrt_inputs]
    sqrt_path = OUT / "fx_sqrt.json"
    sqrt_payload = {
        "function": "Fx.sqrt",
        "scale": FX_SCALE,
        "rounding": "floor_newton_int",
        "range": [0, 1_000_000],
        "count": len(sqrt_cases),
        "cases": sqrt_cases,
    }
    sqrt_path.write_text(
        json.dumps(sqrt_payload, separators=(",", ":")) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"wrote {sqrt_path.relative_to(ROOT)} ({len(sqrt_cases)} cases)")

    # 3) trig.json (격자점 181개 + 구간 내부 360개 = 541개)
    sin_lut, cos_lut = load_trig_lut()
    trig_inputs = build_trig_inputs()
    trig_cases = [
        {
            "deg_fx": d,
            "sin_fx": trig_interp(sin_lut, d),
            "cos_fx": trig_interp(cos_lut, d),
        }
        for d in trig_inputs
    ]
    trig_path = OUT / "trig.json"
    trig_payload = {
        "source": "core/trig_lut.gd + Trig._interp (Fx.mul half-away)",
        "deg_per_step_fx": DEG_PER_STEP_FX,
        "steps": TRIG_STEPS,
        "grid_count": TRIG_STEPS,
        "interior_count": len(trig_cases) - TRIG_STEPS,
        "count": len(trig_cases),
        "cases": trig_cases,
    }
    trig_path.write_text(
        json.dumps(trig_payload, separators=(",", ":")) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"wrote {trig_path.relative_to(ROOT)} ({len(trig_cases)} cases)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
