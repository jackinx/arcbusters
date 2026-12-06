#!/usr/bin/env python3
"""골든벡터 생성 — Godot 없이 파이썬으로 값을 만들어 tests/golden/ 에 커밋한다.

이 스크립트가 정본이다. GDScript 테스트는 여기서 나온 파일과 값 비교만 한다.
  python3 tools/gen_golden.py            # 3종 전부 생성
  python3 tools/gen_golden.py --only fx_sqrt

생성물:
  tests/golden/rng_seed42.json  — 결정적 난수 1000개 (T0.03)
  tests/golden/fx_sqrt.json     — Fx.sqrt 입력 1000개 + 기대값 (T0.02)
  tests/golden/trig.json        — sin/cos LUT+보간 골든 (T0.05)

탄도 200케이스(T1.13)는 파이썬으로 재현할 수 없어 별도 Godot 생성기를 쓴다:
  tools/gen_golden_ballistics.gd  (회귀 골든 — 독립 검증 아님)
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "tests" / "golden"
MASK32 = 0xFFFFFFFF
WARMUP = 8
FX_SCALE = 1000
FX_HALF = 500
DEG_MAX_FX = 90_000
DEG_STEP_FX = 500
TRIG_STEPS = 181


# ---------------------------------------------------------------- rng (T0.03)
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


# ------------------------------------------------------------- fx.sqrt (T0.02)
def fx_sqrt(a: int) -> int:
    """core/fx.gd Fx.sqrt 재현 — 정수 뉴턴법, 내림(floor).

    GDScript 는 int/int 를 0쪽 절단하지만 여기서는 모든 값이 양수라 // 와 같다.
    """
    if a <= 0:
        return 0
    n = a * FX_SCALE
    x = n
    y = (x + 1) // 2
    while y < x:
        x = y
        y = (x + n // x) // 2
    return x


def sqrt_inputs() -> list[int]:
    """0~1e6 에서 1000개. 0, 1, 2, 1e6 을 반드시 포함한다 (요구사항)."""
    vals = [(i * 1_000_003) % 1_000_001 for i in range(1000)]
    vals[0], vals[1], vals[2], vals[3] = 0, 1, 2, 1_000_000
    return vals


# ----------------------------------------------------------------- trig (T0.05)
def read_lut(name: str) -> list[int]:
    """core/trig_lut.gd 의 표를 그대로 읽는다 (표가 정본)."""
    src = (ROOT / "core" / "trig_lut.gd").read_text(encoding="utf-8")
    m = re.search(rf"{name} := PackedInt32Array\(\[(.*?)\]\)", src, re.S)
    if not m:
        raise SystemExit(f"trig_lut.gd 에서 {name} 를 찾지 못함")
    return [int(v) for v in m.group(1).replace("\n", " ").split(",") if v.strip()]


def fx_mul(a: int, b: int) -> int:
    """Fx.mul — round-half-away-from-zero."""
    if a == 0 or b == 0:
        return 0
    p = a * b
    mag = (abs(p) + FX_HALF) // FX_SCALE
    return -mag if p < 0 else mag


def trig_interp(lut: list[int], deg_fx: int) -> int:
    """Trig._interp 재현 — 0.5도 격자 선형 보간."""
    d = max(0, min(deg_fx, DEG_MAX_FX))
    i = min(d // DEG_STEP_FX, TRIG_STEPS - 2)
    frac = d - i * DEG_STEP_FX
    return lut[i] + fx_mul(lut[i + 1] - lut[i], frac * 2)


def trig_inputs() -> list[int]:
    """0.5도 격자 전부(181) + 격자 사이 값 200개."""
    grid = [i * DEG_STEP_FX for i in range(TRIG_STEPS)]
    between: list[int] = []
    i = 0
    while len(between) < 200:
        d = (i * 4483 + 137) % DEG_MAX_FX
        if d % DEG_STEP_FX != 0:
            between.append(d)
        i += 1
    return grid + between


# ----------------------------------------------------------------------- main
def write(name: str, payload: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    path.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", choices=["rng", "fx_sqrt", "trig"])
    args = ap.parse_args()

    if args.only in (None, "rng"):
        write("rng_seed42.json", {"seed": 42, "algorithm": "xorshift32",
                                  "warmup": WARMUP, "values": xorshift32_stream(42, 1000)})

    if args.only in (None, "fx_sqrt"):
        inputs = sqrt_inputs()
        write("fx_sqrt.json", {
            "source": "core/fx.gd Fx.sqrt",
            "rule": "정수 뉴턴법, 내림(floor). x = a*1000 의 정수 제곱근 이하 최대값",
            "units": "입력·출력 모두 Fx (실수 x 1000)",
            "count": len(inputs),
            "inputs": inputs,
            "expected": [fx_sqrt(v) for v in inputs],
        })

    if args.only in (None, "trig"):
        sin_lut = read_lut("SIN_FX")
        cos_lut = read_lut("COS_FX")
        if len(sin_lut) != TRIG_STEPS or len(cos_lut) != TRIG_STEPS:
            raise SystemExit("LUT 길이가 181 이 아님")
        degs = trig_inputs()
        write("trig.json", {
            "source": "core/trig_lut.gd + core/trig.gd _interp",
            "rule": "0.5도 격자 선형 보간, Fx.mul(half-away) 사용, 0~90000 클램프",
            "count": len(degs),
            "entries": [{"deg_fx": d,
                         "sin": trig_interp(sin_lut, d),
                         "cos": trig_interp(cos_lut, d)} for d in degs],
        })

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
