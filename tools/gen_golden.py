#!/usr/bin/env python3
"""골든벡터 생성 — Godot 없이 파이썬으로 값을 만들어 tests/golden/ 에 커밋한다.

이 스크립트가 정본이다. GDScript 테스트는 여기서 나온 파일과 바이트 비교만 한다.
  python3 tools/gen_golden.py

생성물:
  tests/golden/rng_seed42.json  — 결정적 난수 1000개 (T0.03)
"""
from __future__ import annotations

import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "tests" / "golden"
MASK32 = 0xFFFFFFFF
WARMUP = 8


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


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    rng_path = OUT / "rng_seed42.json"
    payload = {"seed": 42, "algorithm": "xorshift32", "warmup": WARMUP,
               "values": xorshift32_stream(42, 1000)}
    rng_path.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")
    print(f"wrote {rng_path.relative_to(ROOT)} ({len(payload['values'])} values)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
