#!/usr/bin/env python3
"""spec_terrain_v1_2 감시기 (REQ-001 게이트).

PM 이 spec v1.2 를 Drive 에 올리면 자동으로:
  1) docs/chatgpt/out/spec_terrain_v1_2.md 로 인입
  2) docs/impl/requests/REQ-001.md 의 status: draft -> ready 전환
  3) 커밋·푸시 후 요약 1건 출력 (아무 일 없으면 **출력 없음** = 알림 없음)

cron no_agent 모드 전제: stdout 이 비면 발송되지 않는다.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
STATE = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local")) / "hermes" / "state" / "spec_v12.json"
TARGET_NAME = "spec_terrain_v1_2"


def _hermes_roots():
    base = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local")) / "hermes"
    return base


def _find_gapi_python():
    """hermes venv python (googleapiclient 가 설치된 쪽) 을 찾는다."""
    base = _hermes_roots() / "installs"
    for cand in base.glob("*/environments/*/venv/Scripts/python.exe"):
        return str(cand)
    return None


def _gapi_script():
    base = _hermes_roots() / "skills" / "productivity" / "google-workspace" / "scripts" / "google_api.py"
    return str(base)


def drive_search(term):
    py = _find_gapi_python()
    script = _gapi_script()
    if not py or not Path(script).exists():
        return []
    out = subprocess.run([py, script, "drive", "search", term, "--max", "10"],
                         capture_output=True, text=True, timeout=180)
    try:
        data = json.loads(out.stdout)
    except Exception:
        return []
    return data if isinstance(data, list) else []


def drive_download(file_id, dest: Path):
    py = _find_gapi_python()
    subprocess.run([py, _gapi_script(), "drive", "download", file_id,
                    "--export-mime", "text/plain", "--output", str(dest)],
                   check=True, capture_output=True, text=True, timeout=300)


def main():
    hits = [f for f in drive_search(TARGET_NAME)
            if str(f.get("name", "")).startswith(TARGET_NAME) and not f.get("trashed")]
    if not hits:
        return 0  # v1.2 없음 — 조용히 종료

    hits.sort(key=lambda f: f.get("modifiedTime", ""), reverse=True)
    target = hits[0]
    fid, mtime = target["id"], target.get("modifiedTime", "")

    STATE.parent.mkdir(parents=True, exist_ok=True)
    try:
        seen = json.loads(STATE.read_text(encoding="utf-8"))
    except Exception:
        seen = {}
    if seen.get("id") == fid:
        return 0  # 이미 처리한 파일 — 조용히 종료

    spec_dest = REPO / "docs" / "chatgpt" / "out" / f"{TARGET_NAME}.md"
    spec_dest.parent.mkdir(parents=True, exist_ok=True)
    drive_download(fid, spec_dest)

    req = REPO / "docs" / "impl" / "requests" / "REQ-001.md"
    flipped = False
    if req.exists():
        text = req.read_text(encoding="utf-8")
        new = re.sub(r"^status:\s*draft\s*$", "status: ready", text, count=1, flags=re.M)
        if new != text:
            req.write_text(new, encoding="utf-8")
            flipped = True

    changed = [str(spec_dest.relative_to(REPO))]
    if flipped:
        changed.append(str(req.relative_to(REPO)))
    subprocess.run(["git", "-C", str(REPO), "add", *changed], check=True)
    subprocess.run(["git", "-C", str(REPO), "-c", "user.name=Hermes", "-c", "user.email=hermes@local",
                    "commit", "-q", "-m",
                    "docs(relay): spec_terrain_v1_2 인입 + REQ-001 draft->ready"], check=True)
    subprocess.run(["git", "-C", str(REPO), "push", "-q", "origin", "HEAD:main"], check=True)

    STATE.write_text(json.dumps({"id": fid, "mtime": mtime, "spec": str(spec_dest)}), encoding="utf-8")

    chain = re.findall(r"chain_range[^\n]{0,80}", spec_dest.read_text(encoding="utf-8", errors="ignore"))
    print("📥 spec_terrain_v1_2 도착 — 인입 완료")
    print(f"- 파일: docs/chatgpt/out/{TARGET_NAME}.md (Drive mtime {mtime})")
    print(f"- REQ-001 상태: {'draft → ready 전환 완료' if flipped else '이미 ready'}")
    if chain:
        print(f"- chain_range 언급: {chain[0].strip()[:80]}")
    print("- 다음: 착수 가능. 5개 항목(해시 문서·유예 제거·자동발사 검증·테슬라 연쇄·아이템 테스트 삭제)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:  # 조용히 실패하지 않도록 한 줄만 남긴다
        print(f"⚠ spec v1.2 감시기 오류: {exc}")
        sys.exit(1)
