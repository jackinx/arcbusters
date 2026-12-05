#!/usr/bin/env bash
# 역할별 컨텍스트 팩 생성 — 웹 AI(ChatGPT/Gemini/Muse/Instinct)에 그대로 붙여넣는다.
# usage: tools/pack_context.sh {pm|spec|art|qa|impl}
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

ROLE="${1:-spec}"
OUT="build/context_${ROLE}.md"
mkdir -p build

sha="$(git rev-parse --short HEAD 2>/dev/null || echo nogit)"
branch="$(git branch --show-current 2>/dev/null || echo -)"
last_test="$(ls -1t reports/*/results.xml 2>/dev/null | head -1)"
if [ -n "$last_test" ]; then
  stats="$(head -3 "$last_test" | grep -o 'tests="[0-9]*" failures="[0-9]*"' | head -1)"
  last_test="$(echo "$stats" | sed 's/tests="\([0-9]*\)" failures="\([0-9]*\)"/\1 tests, \2 failures/') (${last_test})"
fi
[ -z "$last_test" ] && last_test="(테스트 로그 없음 — tools/gate.sh 실행 필요)"

{
  echo "# ArcBusters — 컨텍스트 팩"
  echo
  echo "- 역할: **$ROLE**"
  echo "- 커밋: \`$sha\` (branch $branch)"
  echo "- 생성: $(date '+%Y-%m-%d %H:%M')"
  echo "- 테스트: ${last_test}"
  echo
  echo "> 규칙: 아래 문서를 근거로만 답한다. 없는 수치는 '가설'로 표시한다."
  echo "> 출력은 반드시 지정된 경로/형식(역할 지시 §출력)을 따른다."
  echo
  echo "---"
  echo
  echo "## 역할 지시"
  echo
  cat ".ai/roles/${ROLE}.md" 2>/dev/null || echo "(역할 파일 없음: .ai/roles/${ROLE}.md)"
  echo
  echo "---"
  echo
  echo "## 정본 문서"
  echo
  sed -n '1,400p' docs/00_MASTER_PLAN_v2.md 2>/dev/null
  echo

  case "$ROLE" in
    pm)
      echo "## 최근 QA 리뷰"
      for f in $(ls -1t docs/muse/out/*.md 2>/dev/null | head -2); do echo "### $f"; sed -n '1,80p' "$f"; echo; done
      ;;
    spec)
      echo "## 최신 스프린트"
      sed -n '1,120p' "$(ls -1t docs/instinct/out/*.md 2>/dev/null | head -1)" 2>/dev/null
      echo
      echo "## 유닛 수치 (data/units.json)"
      echo '```json'; cat data/units.json 2>/dev/null; echo '```'
      echo
      echo "## 로스터·상성 (docs/06)"
      sed -n '1,140p' docs/06_UNIT_ROSTER.md 2>/dev/null
      ;;
    art)
      echo "## 렌더 티어 (docs/05)"
      sed -n '1,90p' docs/05_GRAPHICS_LOD.md 2>/dev/null
      echo
      echo "## 로스터 요약 (docs/06 §2~3)"
      sed -n '15,60p' docs/06_UNIT_ROSTER.md 2>/dev/null
      echo
      echo "## 기존 아트 규격"
      sed -n '1,60p' art/characters/DESIGN_BIBLE.md 2>/dev/null
      echo
      echo "## 팔레트"
      sed -n '1,60p' art/PALETTE.md 2>/dev/null
      ;;
    qa)
      echo "## 테스트 카탈로그"
      sed -n '1,220p' docs/03a_TEST_CASES.md 2>/dev/null
      echo
      echo "## 테스트 전략·게이트"
      sed -n '1,90p' docs/03_TEST_PLAN.md 2>/dev/null
      echo
      echo "## 최근 커밋"
      git log --oneline -10 2>/dev/null
      ;;
    impl)
      echo "## 슈도코드 (docs/02)"
      sed -n '1,260p' docs/02_PSEUDOCODE.md 2>/dev/null
      echo
      echo "## 최근 커밋"
      git log --oneline -10 2>/dev/null
      ;;
    *)
      echo "!! 알 수 없는 역할: $ROLE (pm|spec|art|qa|impl)"
      ;;
  esac

  echo
  echo "---"
  echo
  echo "## 이번 요청"
  echo
  if [ -n "${2:-}" ]; then echo "$2"; else echo "(여기에 요청을 적는다: 예 — S08 스프린트 목표와 인수 조건을 써라)"; fi
} > "$OUT"

bytes=$(wc -c < "$OUT")
lines=$(wc -l < "$OUT")
echo "생성: $OUT (${lines}줄, ${bytes} bytes)"
if [ "$bytes" -gt 60000 ]; then
  echo "!! 경고: 60KB 초과 — 붙여넣기 전에 문서를 쪼개라 (docs/09 §7)"
fi
