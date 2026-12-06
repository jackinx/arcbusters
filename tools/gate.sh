#!/usr/bin/env bash
# 로컬 게이트: import → 테스트 → 요약. 실패 시 non-zero 로 끝난다.
set -uo pipefail
GODOT="${GODOT:-/c/Programs/godot/godot_console.exe}"
cd "$(dirname "$0")/.." || exit 1

echo "== gate: import =="
"$GODOT" --headless --path . --import >/tmp/godot_import.log 2>&1
if grep -q "SCRIPT ERROR" /tmp/godot_import.log; then
  echo "!! import 중 스크립트 에러"; grep -A2 "SCRIPT ERROR" /tmp/godot_import.log | head -20
fi

echo "== gate: lint (core purity) =="
python3 tools/lint_core.py || exit 1

echo "== gate: tests =="
"$GODOT" --headless --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests --ignoreHeadlessMode 2>&1 | tee /tmp/godot_tests.log | tail -12
status="${PIPESTATUS[0]}"

if [ "$status" -ne 0 ]; then
  echo "== FAILED (exit $status) =="
  grep -E "FAILED|ERROR" /tmp/godot_tests.log | head -20
  exit "$status"
fi

echo "== gate: roles =="
if ! python3 tools/check_roles.py; then
  echo "!! 역할 폴더 불일치 — tools/sync_role_folders.sh 실행 후 커밋"
  exit 1
fi

echo "== gate: coverage =="
python3 tools/check_coverage.py || exit 1

echo "== gate: release note =="
python3 tools/release_note.py --check || exit 1

echo "== gate: assets =="
if [ -f tools/check_assets.py ]; then python3 tools/check_assets.py || exit 1; fi

echo "== gate: PASS =="
