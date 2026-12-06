#!/usr/bin/env python3
"""Google Drive 릴레이 v2 — 방향을 구분한다.

- push: 로컬 산출물을 올리고 매니페스트에 기록한다.
- pull: 내가 올린 파일은 건너뛰고, 남이 올린 것만 docs/inbox 로 가져온다.
- 기본 감시 대상: inbox 전체 + out/instinct, out/muse (원격에서 작업하는 역할만)

사용:
  python3 tools/drive_relay.py init
  python3 tools/drive_relay.py push [role ...]
  python3 tools/drive_relay.py pull [--quiet]   # --quiet: 새 파일 없으면 침묵(크론용)
  python3 tools/drive_relay.py status

인증: Hermes google-workspace 토큰을 그대로 쓴다(별도 로그인 없음).
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IDS_FILE = ROOT / ".drive_ids.json"
STATE_FILE = ROOT / ".drive_state.json"
# 기본 경로는 로컬 환경변수에서 만든다 — 저장소에 사용자 홈 경로를 하드코딩하지 않는다.
_DEFAULT_GAPI = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local"))     / "hermes" / "skills" / "productivity" / "google-workspace" / "scripts" / "google_api.py"
GAPI = Path(os.environ.get("GAPI_SCRIPT", _DEFAULT_GAPI))
PY = os.environ.get("GAPI_PYTHON") or sys.executable
ROLES = ["instinct", "chatgpt", "gemini", "muse", "hermes"]
WATCH_ROLES = [r.strip() for r in os.environ.get("RELAY_WATCH_ROLES", "instinct,muse").split(",") if r.strip()]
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


def md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def load(path: Path, default: dict) -> dict:
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else default


def save(path: Path, data: dict) -> None:
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")


def folders() -> dict:
    d = load(IDS_FILE, {})
    if not d:
        raise RuntimeError("먼저 init 을 실행하라")
    return d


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


def upload(parent: str, path: Path, name: str | None = None) -> str:
    """같은 이름은 휴지통으로 보내고 새로 올린다(Drive에 덮어쓰기 없음). 매니페스트 기록."""
    name = name or path.name
    q = f"name = '{name}' and '{parent}' in parents and trashed = false"
    old = gapi("drive", "search", q, "--raw-query", "--max", "1")
    if old:
        gapi("drive", "delete", old[0]["id"])
    fid = gapi("drive", "upload", str(path), "--name", name, "--parent", parent)["id"]
    st = load(STATE_FILE, {"pushed": {}})
    st["pushed"][name] = {"md5": md5(path), "drive_id": fid}
    save(STATE_FILE, st)
    return fid


def cmd_init() -> None:
    d = load(IDS_FILE, {})
    root = ensure_folder("ArcBusters", None)
    d["root"] = root
    for sub in ("inbox", "out", "context"):
        d[sub] = ensure_folder(sub, root)
    for r in ROLES:
        d[f"out_{r}"] = ensure_folder(r, d["out"])
        d[f"context_{r}"] = ensure_folder(r, d["context"])
    save(IDS_FILE, d)

    for r in ROLES:
        sources = [
            ROOT / "docs" / r / "00_COMMON.md",
            *sorted((ROOT / "docs" / r / "requests").glob("*.md")),
            *sorted((ROOT / "docs" / r).glob("HANDOFF*.md")),
        ]
        for src in sources:
            if src.exists():
                upload(d[f"context_{r}"], src)
                print(f"  ↑ context/{r}/{src.name}")
    print(f"완료. 폴더 ID는 {IDS_FILE.name} 에 저장(깃 제외).")


def cmd_push(roles: list[str]) -> None:
    d = folders()
    for r in roles or ROLES:
        out = ROOT / "docs" / r / "out"
        files = sorted(out.glob("*.md"))
        if not files:
            print(f"  - {r}: 보낼 파일 없음")
            continue
        for f in files:
            upload(d["out_" + r], f)
            print(f"  ↑ out/{r}/{f.name}")


def cmd_pull(quiet: bool = False) -> int:
    d = folders()
    st = load(STATE_FILE, {"pushed": {}})
    pushed = st.get("pushed", {})
    inbox = ROOT / "docs" / "inbox"
    inbox.mkdir(parents=True, exist_ok=True)
    tmp = ROOT / ".drive_tmp"
    tmp.mkdir(exist_ok=True)

    sources = [("inbox", d["inbox"])] + [(r, d[f"out_{r}"]) for r in WATCH_ROLES]
    new_files: list[str] = []

    for label, fid in sources:
        for f in gapi("drive", "search", f"'{fid}' in parents and trashed = false",
                      "--raw-query", "--max", "50"):
            name = f["name"]
            if not name.endswith(".md"):
                continue
            entry = pushed.get(name) or {}
            if entry.get("drive_id") == f["id"]:
                continue  # 내가 올린 그 파일
            local_tmp = tmp / name
            gapi("drive", "download", f["id"], "--output", str(local_tmp))
            if not local_tmp.exists():
                continue
            if entry.get("md5") == md5(local_tmp):
                local_tmp.unlink(missing_ok=True)
                continue  # 이름·내용이 내 업로드와 동일
            target = inbox / (f"{label}__{name}" if label != "inbox" else name)
            if target.exists() and md5(target) == md5(local_tmp):
                local_tmp.unlink(missing_ok=True)
                continue
            local_tmp.replace(target)
            new_files.append(str(target.relative_to(ROOT)))

    if new_files:
        print("\n".join(f"NEW {p}" for p in new_files))
    elif not quiet:
        print("새 파일 없음")
    return 0


def cmd_status() -> None:
    try:
        who = gapi("drive", "search", "name = 'ArcBusters' and trashed = false", "--raw-query", "--max", "1")
    except RuntimeError as e:
        print(f"인증 실패: {e}")
        return
    d = load(IDS_FILE, {})
    st = load(STATE_FILE, {"pushed": {}})
    print(f"Drive: OK ({'ArcBusters 있음' if who else '없음'}) | 감시: {', '.join(WATCH_ROLES)} "
          f"| 업로드 기록: {len(st.get('pushed', {}))}개")
    for r in ROLES:
        n = len(list((ROOT / "docs" / r / "out").glob("*.md")))
        print(f"  {r:<9} out/ {n}개{'  (pull 감시)' if r in WATCH_ROLES else ''}")


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    cmd = args[0] if args else "status"
    try:
        if cmd == "init":
            cmd_init()
        elif cmd == "push":
            cmd_push(args[1:])
        elif cmd == "pull":
            return cmd_pull(quiet="--quiet" in flags)
        elif cmd == "status":
            cmd_status()
        else:
            print(__doc__)
            return 2
    except RuntimeError as e:
        print(f"오류: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
