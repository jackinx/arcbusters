# docs/inbox — 웹 AI가 보내온 산출물

`tools/drive_relay.py pull` 이 Drive `ArcBusters/inbox/` 의 `.md` 를 이 폴더로 내려받는다.

## 처리 규칙
1. 파일을 열어 front-matter(`id/from/to/status`)를 확인한다.
2. `from` 역할과 내용이 맞는지 검증한다(다른 역할 파일을 여기 넣으면 안 됨).
3. 문제 없으면 해당 역할 폴더로 옮긴다: `git mv docs/inbox/X.md docs/<role>/out/X.md`
4. `tools/gate.sh` 로 검증 후 커밋한다.

## 주의
- 여기 있는 파일은 **아직 검증되지 않은 상태**다. 바로 신뢰하지 않는다.
- 수치가 들어 있으면 `data/units.json` 과 대조한다(수치 창작 금지).
