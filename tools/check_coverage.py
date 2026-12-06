#!/usr/bin/env python3
"""커버리지 게이트 — core/ 공개 함수가 테스트에서 실제로 호출되는가.

왜 '함수 커버리지'인가:
  GdUnit4 7.0에는 GDScript 런타임 라인 커버리지가 없다(측정 불가).
  없는 수치를 85%라고 부르면 그건 게이트가 아니라 장식이다.
  그래서 **정적으로 측정 가능한 것**을 잰다:
    1) 함수 커버리지 — core/ 의 공개 함수 이름이 tests/ 에 등장하는가
    2) 모듈 커버리지 — core/ 의 각 파일이 어떤 테스트에서든 참조되는가

한계(정직하게): 함수를 한 번 부르는지만 본다. 분기·예외 경로는 못 잰다.
  → 분기 커버리지는 테스트 케이스 카탈로그(101건)가 담당한다.

exit 1 = 임계값 미달.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE = ROOT / "core"
TESTS = ROOT / "tests"

# 디렉터리별 임계값 (docs/03_TEST_PLAN.md §4)
THRESHOLDS = {
    "core": 85.0,
    "core/sim": 90.0,
    "core/ledger": 85.0,
    "core/match": 85.0,
}

FUNC_RE = re.compile(r"^\s*(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", re.M)
CLASS_RE = re.compile(r"^\s*class_name\s+([A-Za-z_]\w*)", re.M)
SKIP_PREFIX = ("_",)  # _init, _ready, _process 등 가상/내부 함수


def is_called(name: str, src: str) -> bool:
    """테스트에서 '함수처럼' 호출됐는가: name( 또는 .name(
    단어 경계만 보면 'of' 같은 짧은 이름이 문장 속에서 오탐되므로 괄호를 요구한다."""
    return re.search(rf"\b{re.escape(name)}\s*\(", src) is not None


def test_sources() -> str:
    if not TESTS.exists():
        return ""
    return "\n".join(p.read_text(encoding="utf-8", errors="replace")
                     for p in TESTS.rglob("*.gd"))


def core_files() -> list[Path]:
    return sorted(CORE.rglob("*.gd")) if CORE.exists() else []


def funcs_in(path: Path) -> list[str]:
    names = FUNC_RE.findall(path.read_text(encoding="utf-8", errors="replace"))
    return [n for n in names if not n.startswith(SKIP_PREFIX)]


def main() -> int:
    files = core_files()
    if not files:
        print("core/ 없음 — 검사 생략")
        return 0

    src = test_sources()
    rows: list[tuple[str, str, bool]] = []
    total = covered = 0

    for f in files:
        rel = f.relative_to(ROOT).as_posix()
        text = f.read_text(encoding="utf-8", errors="replace")
        m = CLASS_RE.search(text)
        module_seen = (m.group(1) in src) if m else (f.stem in src)
        for fn in funcs_in(f):
            hit = is_called(fn, src)
            rows.append((rel, fn, hit))
            total += 1
            covered += 1 if hit else 0
        rows.append((rel, "(module)", module_seen))

    print(f"{'파일':<28} {'함수':<20} 결과")
    for rel, fn, hit in rows:
        mark = "✓" if hit else "✗"
        print(f"{rel:<28} {fn:<20} {mark}")

    pct = (covered / total * 100) if total else 100.0
    print(f"\n함수 커버리지: {covered}/{total} = {pct:.1f}%  (임계 {THRESHOLDS['core']}%)")

    failed = pct < THRESHOLDS["core"]
    if failed:
        print("  ✗ core 전체 임계 미달")

    # 디렉터리별
    for d, limit in THRESHOLDS.items():
        if d == "core":
            continue
        din = ROOT / d
        if not din.exists():
            continue
        dfiles = sorted(din.rglob("*.gd"))
        dt = sum(len(funcs_in(f)) for f in dfiles)
        dc = sum(1 for f in dfiles for fn in funcs_in(f) if is_called(fn, src))
        dp = (dc / dt * 100) if dt else 100.0
        ok = dp >= limit
        print(f"  {d:<14} {dc}/{dt} = {dp:.1f}% (임계 {limit}%) {'OK' if ok else '✗'}")
        failed = failed or not ok

    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
