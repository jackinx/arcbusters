#!/usr/bin/env bash
# ArcBusters Drive 릴레이 — 크론용. 새 파일이 없으면 아무것도 출력하지 않는다(무음).
# 새 파일이 있으면 "NEW docs/inbox/..." 를 출력 → 크론이 그대로 전달.
set -uo pipefail
REPO="/c/workspace/arcbusters"
# 로컬 venv 경로는 환경변수로 (공개 저장소에 사용자 경로를 남기지 않는다)
PY="${HERMES_PY:-python3}"

[ -d "$REPO" ] || { echo "ArcBusters 저장소 없음: $REPO"; exit 0; }
cd "$REPO" || exit 0

if [ ! -f ".drive_ids.json" ]; then
  echo "Drive 릴레이 미설정 (.drive_ids.json 없음)"
  exit 0
fi

out="$("$PY" tools/drive_relay.py pull --quiet 2>&1)"
rc=$?
if [ $rc -ne 0 ]; then
  echo "Drive pull 실패: $out"
  exit 0
fi

if [ -n "$out" ]; then
  echo "ArcBusters — Drive에 새 산출물 도착"
  echo "$out"
  echo
  echo "다음: docs/inbox/ 확인 → front-matter 검증 → docs/<role>/out/ 로 이동 → gate.sh → 커밋"
fi
