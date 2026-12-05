#!/usr/bin/env python3
"""Google Drive 릴레이 — git이 닿지 않는 웹 AI와 문서를 주고받는다.

구조 (Drive):
  ArcBusters/context/<role>/00_COMMON.md   ← 각 역할이 읽는 공통 컨텍스트 (읽기 전용)
  ArcBusters/out/<role>/                   ← 그 역할의 산출물 (웹 AI가 여기에 저장)
  ArcBusters/inbox/                        ← 웹 AI → 우리 쪽으로 오는 파일

사용:
  python3 tools/drive_relay.py init      # 폴더 생성 + 컨텍스트 업로드 + .drive_ids 기록
  python3 tools/drive_relay.py push [role ...]   # docs/<role>/out → Drive
  python3 tools/drive_relay.py pull      # Drive inbox → docs/inbox/
  python3 tools/drive_relay.py status     # 설정/인증 상태 확인

인증: Hermes google-workspace 토큰을 그대로 쓴다(별도 로그인 없음).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IDS_FILE = ROOT / ".drive_ids.json"
GAPI = Path(os.environ.get(
    "GAPI_SCRIPT",
    r"C:/Users/jacki/AppData/Local/hermes/skills/productivity/google-workspace/scripts/google_api.py",
))
PY = os.environ.get("GAPI_PYTHON") or sys.executable
ROLES = ["instinct", "chatgpt", "gemini", "muse", "hermes"]
FOLDER_MIME = "application/vnd.google-apps.folder"


def gapi(*args: str) -> dict | list:
    """google_api.py 호출 후 JSON 파싱. 실패는 예외로."""
    cmd = [PY, str(GAPI), *args]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    out = (p.stdout or "").strip()
    if p.returncode != 0 or not out:
        raise RuntimeError(
            f"google_api 실패: {' '.join(args[:2])}\n{(p.stderr or out)[:800]}\n"
            "→ 토큰 만료 가능. reauth_stdlib.py 로 재승인 후 다시 실행."
        )
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        raise RuntimeError(f"JSON 아님: {out[:400]}")


def ids() -> dict:
    return json.loads(IDS_FILE.read_text(encoding="utf-8")) if IDS_FILE.exists() else {}


def save_ids(d: dict) -> None:
    IDS_FILE.write_text(json.dumps(d, indent=2), encoding="utf-8")


def find_folder(name: str, parent: str | None) -> str | None:
    q = f"name = '{name}' and mimeType = '{FOLDER_MIME}' and trashed = false"
    if parent:
        q += f" and '{parent}' in parents"
    res = gapi("drive", "search", q, "--raw-query", "--max", "5")
    return res[0]["id"] if res else None


def ensure_folder(name: str, parent: str | None) -> str:
    fid = find_folder(name, parent)
    if fid:
        return fid
    args = ["drive", "create-folder", name] + (["--parent", parent] if parent else [])
    fid = gapi(*args)["id"]
    print(f"  + 폴더 {name} ({fid})")
    return fid


def upload(parent: str, path: Path, name: str | None = None) -> None:
    """같은 이름이 있으면 휴지통으로 보내고 새로 올린다(Drive는 덮어쓰기가 없다)."""
    name = name or path.name
    q = f"name = '{name}' and '{parent}' in parents and trashed = false"
    old = gapi("drive", "search", q, "--raw-query", "--max", "1")
    if old:
        gapi("drive", "delete", old[0]["id"])
    gapi("drive", "upload", str(path), "--name", name, "--parent", parent)


def cmd_init() -> None:
    d = ids()
    root = ensure_folder("ArcBusters", None)
    d["root"] = root
    for sub in ("inbox", "out", "context"):
        d[sub] = ensure_folder(sub, root)
    for r in ROLES:
        d[f"out_{r}"] = ensure_folder(r, d["out"])
        d[f"context_{r}"] = ensure_folder(r, d["context"])
    save_ids(d)

    for r in ROLES:
        src = ROOT / "docs" / r / "00_COMMON.md"
        if src.exists():
            upload(d["context_" + r], src)
            print(f"  ↑ context/{r}/00_COMMON.md")
        # 이번 스프린트에서 그 역할이 할 일도 같이 올린다
        for req in sorted((ROOT / "docs" / r / "requests").glob("*.md")):
            upload(d["context_" + r], req)
            print(f"  ↑ context/{r}/{req.name}")
    print(f"완료. 폴더 ID는 {IDS_FILE.name} 에 저장(깃 제외).")


def cmd_push(roles: list[str]) -> None:
    d = ids()
    if not d:
        raise RuntimeError("먼저 init 을 실행하라")
    for r in roles or ROLES:
        out = ROOT / "docs" / r / "out"
        files = sorted(out.glob("*.md"))
        if not files:
            print(f"  - {r}: 보낼 파일 없음")
            continue
        for f in files:
            upload(d["out_" + r], f)
            print(f"  ↑ out/{r}/{f.name}")


def cmd_pull() -> None:
    d = ids()
    inbox = ROOT / "docs" / "inbox"
    inbox.mkdir(parents=True, exist_ok=True)
    res = gapi("drive", "search", f"'{d['inbox']}' in parents and trashed = false", "--raw-query", "--max", "50")
    if not res:
        print("  - inbox 비어 있음")
        return
    for f in res:
        name = f["name"]
        if not name.endswith(".md"):
            print(f"  ? {name} (md 아님, 건너뜀)")
            continue
        target = inbox / name
        gapi("drive", "download", f["id"], "--output", str(target))
        print(f"  ↓ inbox/{name} → docs/inbox/{name}")


def cmd_status() -> None:
    try:
        who = gapi("drive", "search", "name = 'ArcBusters' and trashed = false", "--raw-query", "--max", "1")
    except RuntimeError as e:
        print(f"인증 실패: {e}")
        return
    d = ids()
    print(f"Drive 접근: OK (ArcBusters {'있음' if who else '없음'})")
    print(f"폴더 ID 파일: {'있음' if d else '없음 → init 필요'}")
    for r in ROLES:
        n = len(list((ROOT / 'docs' / r / 'out').glob('*.md')))
        print(f"  {r:<9} out/ {n}개")


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    try:
        if cmd == "init":
            cmd_init()
        elif cmd == "push":
            cmd_push(sys.argv[2:])
        elif cmd == "pull":
            cmd_pull()
        elif cmd == "status":
            cmd_status()
        else:
            print(__doc__)
            return 2
    except RuntimeError as e:
        print(f"오류: {e}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
