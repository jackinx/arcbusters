#!/usr/bin/env python3
"""core/ 순수성 린트 — 엔진 타입/비결정 API가 섞이면 실패.

tests/lint/test_core_purity.gd 와 같은 금지 목록(tools/core_forbidden.txt)을 쓴다.
GdUnit 없이 0.1초에 도는 fail-fast 단계라, 테스트 러너가 깨져도 이 규칙은 지켜진다.

exit 1 = 위반 있음.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS_FILE = ROOT / "tools" / "core_forbidden.txt"
CORE = ROOT / "core"


def tokens() -> list[str]:
    out = []
    for line in TOKENS_FILE.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if s and not s.startswith("#"):
            out.append(s)
    return out


def main() -> int:
    if not CORE.exists():
        print("core/ 없음 — 검사 생략")
        return 0

    forbidden = tokens()
    violations: list[str] = []
    files = sorted(CORE.rglob("*.gd"))
    for f in files:
        text = f.read_text(encoding="utf-8", errors="replace")
        for i, line in enumerate(text.splitlines(), 1):
            code = line.split("#", 1)[0]  # 주석은 예외
            for t in forbidden:
                if t in code:
                    rel = f.relative_to(ROOT).as_posix()
                    violations.append(f"{rel}:{i}  '{t}'  →  {line.strip()[:80]}")

    print(f"core 순수성: 파일 {len(files)}개, 금지 토큰 {len(forbidden)}종")
    if violations:
        print(f"\n위반 {len(violations)}건:")
        for v in violations:
            print(f"  ✗ {v}")
        print("\ncore/ 는 RefCounted + int(고정소수점)만 쓴다. 엔진 타입이 필요하면 ui/ 로 옮겨라.")
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
