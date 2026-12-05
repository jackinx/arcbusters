#!/usr/bin/env python3
"""역할 폴더 무결성 검사.

1) docs/<역할>/00_COMMON.md 의 common-hash 가 정본과 같은가 (드리프트 감지)
2) docs/<역할>/out/*.md 가 front-matter 규칙을 지키는가
3) 열린 핸드오프(다음 역할이 아직 산출물을 안 낸 것)를 보여준다

실패 시 exit 1 (gate.sh 가 커밋을 막는다).
"""
from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROLES = ["instinct", "chatgpt", "gemini", "muse", "hermes"]
ROLE_OWNER = {"instinct": "pm", "chatgpt": "spec", "gemini": "art", "muse": "qa", "hermes": "impl"}
REQUIRED = ["id", "from", "to", "status"]
VALID_STATUS = {"draft", "ready", "in_progress", "changes_requested", "approved", "blocked"}

errors: list[str] = []


def common_hash() -> str:
    p = ROOT / "docs" / "COMMON_CONTEXT.md"
    if not p.exists():
        errors.append("docs/COMMON_CONTEXT.md 없음")
        return ""
    return hashlib.sha256(p.read_bytes()).hexdigest()[:12]


def parse_front_matter(text: str) -> dict[str, object]:
    m = re.match(r"^---\n(.*?)\n---", text, re.S)
    if not m:
        return {}
    data: dict[str, object] = {}
    for line in m.group(1).splitlines():
        if ":" not in line:
            continue
        k, v = line.split(":", 1)
        k, v = k.strip(), v.strip()
        if v.startswith("[") and v.endswith("]"):
            data[k] = [x.strip() for x in v[1:-1].split(",") if x.strip()]
        else:
            data[k] = v
    return data


def main() -> int:
    want = common_hash()

    for role in ROLES:
        role_dir = ROOT / "docs" / role
        if not role_dir.exists():
            errors.append(f"docs/{role}/ 폴더 없음 — tools/sync_role_folders.sh 실행")
            continue

        common = role_dir / "00_COMMON.md"
        if not common.exists():
            errors.append(f"docs/{role}/00_COMMON.md 없음")
        else:
            m = re.search(r"common-hash:\s*([0-9a-f]+)", common.read_text(encoding="utf-8"))
            got = m.group(1) if m else "none"
            if got != want:
                errors.append(
                    f"docs/{role}/00_COMMON.md 드리프트 (hash {got} != {want}) "
                    "→ tools/sync_role_folders.sh"
                )

    handoffs: list[tuple[str, str, str, str]] = []
    for role in ROLES:
        out_dir = ROOT / "docs" / role / "out"
        if not out_dir.exists():
            continue
        for f in sorted(out_dir.glob("*.md")):
            text = f.read_text(encoding="utf-8")
            fm = parse_front_matter(text)
            rel = f.relative_to(ROOT).as_posix()
            missing = [k for k in REQUIRED if k not in fm]
            if missing:
                errors.append(f"{rel}: front-matter 누락 {missing}")
                continue
            if str(fm["from"]) != ROLE_OWNER[role]:
                errors.append(f"{rel}: from={fm['from']} 인데 소유자는 {ROLE_OWNER[role]}")
            if str(fm["status"]) not in VALID_STATUS:
                errors.append(f"{rel}: 알 수 없는 status={fm['status']}")
            if str(fm["status"]) in {"ready", "in_progress"}:
                handoffs.append((str(fm["id"]), str(fm["from"]), str(fm["to"]), rel))

    print(f"공통 해시: {want}")
    if handoffs:
        print("열린 핸드오프:")
        for hid, frm, to, rel in handoffs:
            print(f"  {hid:<14} {frm:>7} → {to:<7} ({rel})")
    else:
        print("열린 핸드오프: 없음")

    if errors:
        print("\n문제:")
        for e in errors:
            print(f"  ✗ {e}")
        return 1
    print("역할 폴더: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
