# 01. 아키텍처

## 1. 레이어

```
┌──────────────────────────────────────────────┐
│ ui/  scenes/        (Godot 씬, 연출, 입력)     │  ← 여기만 엔진을 안다
├──────────────────────────────────────────────┤
│ net/  server/       (프로토콜, 매치 러너)      │
├──────────────────────────────────────────────┤
│ core/match   (MatchState: 턴·타이머·승패)      │
│ core/sim     (ballistics, terrain, abilities) │
│ core/meta    (rating, matchmaking)            │
│ core/ledger  (offline 원장)                    │
├──────────────────────────────────────────────┤
│ core/        (fx, rng, codec, config)  ← 순수  │
└──────────────────────────────────────────────┘
```

의존 방향은 **항상 아래로**. `core/` 는 위 레이어를 import 하지 않는다.

## 2. 왜 코어가 순수해야 하는가

같은 코드를 **네 곳**에서 돌리기 때문이다.

| 실행 위치 | 용도 |
|---|---|
| 폰 클라 | 예측·프리뷰·연출 |
| 헤드리스 Godot (서버) | 권위 판정 |
| 봇 러너 | 봇이 쏘는 결과 계산 |
| 테스트/CI | 골든벡터 회귀 |

한 곳이라도 엔진 타입(float, Vector2, Node 시그널)에 의존하면 네 곳이 갈라진다.
그래서 `core/` 는 `RefCounted` + `int`(1/1000 스케일)만 쓴다.

**강제:** `tests/lint/test_core_purity.gd` 가 `core/**.gd` 에서 금지 토큰을 스캔해 실패시킨다.

## 3. 서버 모델 (결정 D1 = A안)

- **Nakama**: 계정·친구·매치메이킹·영수증 검증·리더보드 (소셜/상거래 계층).
- **Match Runner**: Godot 4.7.2 headless 프로세스. 매치 상태 머신과 물리를 **클라와 동일한 `core/`** 로 실행. WebSocket으로 클라와 통신하고, 판정 결과만 신뢰.
- 클라는 **예측**만 한다. 서버 `state_hash` 와 다르면 스냅샷을 받아 되감는다.

### 한 매치의 흐름

```
클라                      러너(권위)                 Nakama
 │ join(token) ────────────→ │                        │
 │                          │ verify(token) ───────→ │
 │                          │ ←── uid, mmr            │
 │ ←── match_start(seed, state_hash)
 │ aim(angle,power,item) ──→ │ submit() 검증
 │                          │ core.simulate() 실행
 │                          │ state 변경 + state_hash
 │ ←── turn_result(events, state_hash, next_actor)
 │  불일치 시 → resync 요청
```

**규칙:** 서버는 클라가 보낸 결과를 절대 믿지 않는다. 클라는 `ShotInput` 만 보낸다.

## 4. 결정성 규칙 (위반 시 디싱크)

| 항목 | 규칙 |
|---|---|
| 수치 | `int`, 스케일 1000 (`Fx.SCALE`) |
| 나눗셈 | `Fx.div()` 한 곳. round-half-away-from-zero |
| 삼각함수 | `Fx.sin/cos` 0.5° 간격 LUT (181개, 정수 테이블) |
| 난수 | `DetRng`(PCG32). `randf()` 금지 |
| 반복 순서 | 배열만. Dictionary 순회 금지(직렬화 시 정렬) |
| 시간 | 판정에 실제 시각 사용 금지. `turn_ms` 는 카운터 |
| 부동소수 | 경계(`Fx.of`)에서만, 한 번 |

## 5. APK/성능 예산

| 항목 | 목표 |
|---|---|
| 초기 다운로드 | ≤ 150MB (Pleos 티어는 ≤ 60MB) |
| 배틀 씬 | 720p 기준 60fps, 저사양 30fps |
| 동시 스프라이트 | 60 (저사양 30) |
| 파티클 | 100 (저사양 40) |
| 턴 시뮬 비용 | ≤ 5ms (폰), ≤ 2ms (서버) |
| 봇 1수 계산 | ≤ 20ms |

## 6. 저장소 구조

```
core/            순수 도메인 (fx, rng, codec, sim, match, meta, ledger)
data/            밸런스·유닛 정의 (json)
ui/ scenes/      Godot 표현 계층
net/ server/     프로토콜, 러너
tests/unit|golden|lint|integration
art/             캐릭터·VFX·오디오 설계
tools/           gate.sh, apk 빌드 보조
.github/workflows/ci.yml
```
