# AGENTS.md — ArcBusters

> 이 파일은 **저장소 루트**에 있으며 Antigravity·Codex·기타 코딩 에이전트가 자동으로 읽는다.
> 역할별 폴더(`docs/<role>/`)는 이 파일을 자동 상속하지 않으므로, 요청 시 해당 역할의 `00_COMMON.md`를 함께 전달한다.

## 프로젝트
턴제 2D 포격 게임. Godot 4.7.2 / GDScript / Android. 3분 매치, 12유닛, P2W 없음.
정본: `docs/00_MASTER_PLAN_v2.md` · 공통 컨텍스트: `docs/COMMON_CONTEXT.md` · 구조: `docs/09_MULTI_AI_OPS.md`
**세션 시작 시 `docs/REQ_PROTOCOL.md`(상시 지시 PROTO-REQ)도 읽는다** — 요청 대기열·응답 규칙(`status: blocked` 포함).

## 빌드·검증 (이 명령만 신뢰한다)
```bash
bash tools/gate.sh          # import → gdunit → 역할폴더 → 에셋. green이 아니면 머지 금지
git tag v0.x.y && git push origin v0.x.y   # APK 자동 릴리스
```

## 절대 규칙
1. **테스트 먼저.** 실패를 확인하지 않은 구현은 인정하지 않는다.
2. `core/` 는 엔진을 모른다: `Node`·`Vector2`·`float`·`randf` 금지 (`tests/lint`가 강제).
3. 밸런스 수치는 `data/*.json` 에만. 코드에 마법 상수 금지.
4. `docs/<role>/` 는 **그 역할만 쓰기**. 읽기는 자유.
5. 단일 턴 피해 ≤180, 레벨 능력치 증가 0, 아이템 판매 금지.
6. 금칙어: 포트리스 · Supercell · 미확정 후보 타이틀. 실존 아티스트 스타일 모사 금지.
7. 비밀키·토큰을 코드/프롬프트에 넣지 않는다(외부 모델로 전송된다).

## 작업 단위
파일이 겹치지 않게 나눈다. 예: 물리(`core/sim/ballistics.gd`) / 지형(`core/sim/terrain.gd`) / UI(`ui/`).
한 브랜치 = 한 모듈. 커밋 메시지에 테스트 ID를 넣는다: `feat(M1): 탄도 적분 (T1.01)`.
