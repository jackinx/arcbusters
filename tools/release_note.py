#!/usr/bin/env python3
"""릴리즈 노트 생성 — 태그 릴리스 본문에 "기획 확인 대기" 항목을 그대로 싣는다.

왜 스크립트인가:
  구현이 값을 창작하지 않는다는 규칙은, 창작한 값이 조용히 배포되지 않을 때만 지켜진다.
  그래서 릴리스 노트 본문을 손으로 쓰지 않고 docs/KNOWN_ISSUES.md 의 open 행에서 만든다.
  태그를 올리는 사람이 잊어도, 노트에는 항상 "무엇이 미정인지" 가 찍힌다.

사용:
  python3 tools/release_note.py --check                    # 표 형식 검증 (gate 단계)
  python3 tools/release_note.py --out build/release_body.md --tag v0.1.0 [--apk build/arcbusters.apk]
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ISSUES = ROOT / "docs" / "KNOWN_ISSUES.md"
TESTS = ROOT / "tests"

COLUMNS = ["ID", "항목", "지금 동작값(잠정)", "왜 잠정인가", "질문", "정할 사람", "반영 위치", "상태"]
ID_RE = re.compile(r"^KI-\d{2}$")
VALID_STATUS = {"open", "resolved"}


def parse_rows() -> tuple[list[dict[str, str]], list[str]]:
    """KI 표를 절 단위로 읽는다.

    - `## 확인 대기` 절: 8열 (질문 표) — 상태는 open
    - `## 해결됨`   절: 6열 (확정 기록) — 상태는 resolved 로 채운다
    반환: (행들, 형식 오류들)
    """
    if not ISSUES.exists():
        return [], [f"{ISSUES.relative_to(ROOT)} 없음"]
    rows: list[dict[str, str]] = []
    errors: list[str] = []
    section = ""
    for line in ISSUES.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if s.startswith("## "):
            section = s[3:].strip()
            continue
        if not s.startswith("| KI-"):
            continue
        cells = [c.strip() for c in s.strip("|").split("|")]
        if section.startswith("해결됨"):
            if len(cells) != 6:
                errors.append(f"해결됨 표 열 개수 {len(cells)} != 6: {s[:60]}")
                continue
            row = dict(zip(["ID", "항목", "확정값", "정한 날", "근거", "반영 커밋"], cells))
            row["상태"] = "resolved"
            if not row["확정값"] or row["확정값"] in {"—", "-"}:
                errors.append(f"{row['ID']}: 확정값이 비었다")
        elif section.startswith("확인 대기"):
            if len(cells) != len(COLUMNS):
                errors.append(f"확인 대기 표 열 개수 {len(cells)} != {len(COLUMNS)}: {s[:60]}")
                continue
            row = dict(zip(COLUMNS, cells))
            if row["상태"] != "open":
                errors.append(f"{row['ID']}: 확인 대기 절의 상태는 open 이어야 함 ('{row['상태']}')")
            for required in ("항목", "질문", "정할 사람", "반영 위치"):
                if not row[required] or row[required] in {"—", "-"}:
                    errors.append(f"{row['ID']}: '{required}' 가 비었다")
        else:
            errors.append(f"{s[:40]}… — 확인 대기/해결됨 절 밖의 KI 행")
            continue
        if not ID_RE.match(row["ID"]):
            errors.append(f"ID 형식 오류: {row['ID']}")
        rows.append(row)
    if not rows:
        errors.append("KI 행이 하나도 없다 — 질문이 없으면 이 파일 자체가 필요 없다")
    return rows, errors


def count_tests() -> int:
    if not TESTS.exists():
        return 0
    n = 0
    for p in TESTS.rglob("*.gd"):
        n += len(re.findall(r"^func test_", p.read_text(encoding="utf-8", errors="replace"), re.M))
    return n


def build_body(tag: str, apk: Path | None) -> str:
    rows, _ = parse_rows()
    open_rows = [r for r in rows if r["상태"] == "open"]
    lines: list[str] = []
    lines.append(f"## ArcBusters {tag} — G2 (플레이 가능) 빌드")
    lines.append("")
    lines.append(f"- 테스트: **{count_tests()} 케이스** (tests/ 스캔) · `bash tools/gate.sh` green")
    if apk and apk.exists():
        lines.append(f"- APK: **{apk.stat().st_size / (1024 * 1024):.1f} MB** (debug, 테스트용 서명)")
    lines.append("- 범위: 1:1 핫시트, 볼케이노 1종, 오프라인 전용")
    lines.append("")
    lines.append("### 설치")
    lines.append("1. 아래 `arcbusters.apk` 다운로드")
    lines.append("2. \"출처를 알 수 없는 앱\" 허용 (1회)")
    lines.append("3. 설치 → 실행 → 각도/파워 버튼으로 조준 → 발사")
    lines.append("")
    if not open_rows:
        lines.append("### 기획 확인 대기 — 없음")
        lines.append("")
        lines.append("KI-01~KI-05 모두 확정되었습니다 (`docs/KNOWN_ISSUES.md` 해결됨 표 참조). "
                     "이 빌드의 수치는 기획 확정값입니다.")
        lines.append("")
    if open_rows:
        lines.append("### ⚠ 기획 확인 대기 — 이 빌드는 잠정 수치로 동작한다")
        lines.append("")
        lines.append("| ID | 항목 | 지금 동작값(잠정) | 질문 | 정할 사람 |")
        lines.append("|---|---|---|---|---|")
        for r in open_rows:
            lines.append(f"| {r['ID']} | {r['항목']} | {r['지금 동작값(잠정)']} | {r['질문']} | {r['정할 사람']} |")
        lines.append("")
        lines.append("회신이 오면 값을 `반영 위치` 에 넣고 `docs/KNOWN_ISSUES.md` 상태를 `resolved` 로 바꿉니다. "
                     "회신 전에는 이 빌드를 밸런스 판단의 근거로 쓰지 마세요.")
        lines.append("")
    lines.append("### 알려진 제약 (버그 아님)")
    lines.append("- 서버·봇·2:2 이상·수익화 없음 (S01 범위)")
    lines.append("- 유닛 12종 중 볼케이노만 동작 (나머지는 데이터만)")
    lines.append("- 자세한 목록: `docs/KNOWN_ISSUES.md`")
    return "\n".join(lines) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="표 형식만 검증하고 종료")
    ap.add_argument("--out", help="릴리스 본문을 쓸 경로")
    ap.add_argument("--tag", default="v0.0.0")
    ap.add_argument("--apk", default="")
    args = ap.parse_args()

    rows, errors = parse_rows()
    if errors:
        print("릴리스 노트 표 오류:")
        for e in errors:
            print(f"  ✗ {e}")
        return 1

    open_count = sum(1 for r in rows if r["상태"] == "open")
    if args.check:
        print(f"KNOWN_ISSUES: {len(rows)}행 (open {open_count}) — 형식 OK")
        return 0

    apk = Path(args.apk) if args.apk else None
    body = build_body(args.tag, apk)
    if args.out:
        out = Path(args.out)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(body, encoding="utf-8")
        print(f"wrote {out} ({open_count} open 항목 포함)")
    else:
        print(body)
    return 0


if __name__ == "__main__":
    sys.exit(main())
