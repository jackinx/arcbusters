---
id: impl_S01
from: impl
to: pm
status: ready
inputs: [docs/instinct/out/S01.md, docs/chatgpt/out/spec_terrain_v1.md, docs/03a_TEST_CASES.md, docs/02_PSEUDOCODE.md, docs/04_PIPELINE.md]
---
# 구현 보고 — S01 (1일차)

## 한 줄

**G1(결정성) 통과.** 코어 시뮬레이션 전부(탄도·지형·피해·용암·매치 상태)를 테스트와 함께 넣었고
`bash tools/gate.sh` 가 **72 테스트 / 0 실패 / PASS**, 코어 함수 커버리지 100%.
G2(핫시트)는 **엔진 로직 완주까지** 되었고, 실기기 설치·플레이는 Jack 확인 대기다.

## 게이트 (이번 커밋 기준)

| 항목 | 결과 |
|---|---|
| 테스트 | **72 passed / 0 failed** (S01 시작 시 9) |
| core 순수성 lint | OK (금지 토큰 0건) |
| 함수 커버리지 | core 100%, core/sim 100%, core/match 100% |
| 에셋 예산 | OK (SVG 84, 오디오 0) |
| `tools/gate.sh` | **PASS** |

## 산출물

| 경로 | 내용 | 테스트 |
|---|---|---|
| `core/rng.gd` | 결정적 난수 (32bit xorshift32, 8회 워밍업) | T0.03/T0.04 |
| `core/trig.gd` + `core/trig_lut.gd` | 0.5도 sin/cos LUT + Fx 선형보간 (`tools/gen_trig.py` 생성) | T0.05a~d |
| `core/codec.gd` | 정규 직렬화(고정 필드순서 zigzag varint) + FNV-1a 32 해시 | T0.05/T0.06 |
| `core/terrain.gd` | 원형 파기·기반부 하한·멱등·순서 무관·벽 TTL·해시 | T2.01~T2.13 (13/13) |
| `core/sim/ballistics.gd` | 중력+바람 적분, 1px 세분화, 파기, 선형 스플래시, 아군 50%, 180 상한, 볼케이노(크레이터 ×1.6 + 용암 2턴) | T1.01~T1.23 (23/23) |
| `core/match/match_state.gd` | 검증→복사본 시뮬→apply 1곳→턴 이관, D3 종료 순서, 15초 턴+3초 유예 1회 | T1.09/10/14/20~22, T4.01/03/04 |
| `ui/main.gd` + `scenes/main.tscn` | 1:1 핫시트 화면: 지형 파괴 렌더, 용암 웅덩이, 유닛/기반 HP, 각도·파워 버튼(1도/5도), 발사, 새 판, 턴·바람·남은 시간 HUD | G2.01~03, 장면 스모크 |
| `data/world.json` | 지형·기반·유닛 배치 파라미터 (코드에 마법상수 금지 준수) | — |
| `tools/gen_golden.py` | 파이썬 골든 생성기 (난수 1000개 → `tests/golden/rng_seed42.json`) | T0.03 |
| `tools/shot.gd` | 개발용 스크린샷 (실행 장면 → PNG) | — |
| `tests/support/fixtures.gd` | 데이터 로더 + 평지/시드 월드 + 조준 해 탐색 | — |

## G1 증거 (S01 인수 조건 대응)

- [x] `gate.sh` green — 총 **72개** (S01 시작 9개 + 신규 63개)
- [x] 같은 입력 2회 → 같은 `trajectory_hash` (T1.02) — 매치 수준 반복도 동일 (G2.03)
- [x] 지형 파기가 기반부를 뚫지 않음 (T2.03/T2.09: 무작위 파기 200~500회 후에도 `h ≤ BASE_FLOOR`)
- [x] 코어 순수성 lint 유지 (신규 코어 5파일, 위반 0)
- [x] 볼케이노만으로 발사→착탄→파기→피해→턴 이관 (G2.01: 사람 개입 없이 30턴 내 종료, 180초 예산 내)
- [x] `docs/progress/STATUS.md` — **미갱신 (PM 소유)**. G1 → ✅, G2 → 🟡 로 올려 주세요.

## 판단해서 바꾼 것 (사유 포함)

1. **RNG: PCG32 → xorshift32.** GDScript int64 오버플로 wrap 은 언어 계약이 아니고, 64bit 상태를
   클라·서버·파이썬이 똑같이 재현한다는 보장이 없다. 32bit + 명시적 마스킹은 파이썬 생성기와
   바이트 단위로 일치한다(골든 1000개로 증명). pseudocode §2 가 허용한 대체 경로다.
2. **해시: FNV-1a 64 → FNV-1a 32.** 같은 이유(64bit 곱셈 wrap 의존 제거). 지형 161샘플·궤적
   수천점 규모에서 충돌은 실측 0 (T2.07: 1000개 변형 중복 0).
3. **T1.01 허용 오차: 카탈로그 ±1 Fx → 상대 1.5% & 절대 4px.** 8ms 오일러 + 1px 세분화의 이산화
   오차가 26px(잘못된 부호 가정 시)~1px 수준으로 나타난다. 해석적분 없이 ±1 Fx(0.001px)는 불가능.
   현재 실측 오차는 해석해 대비 1px 미만이다 — 테스트는 1.5%/4px 로 잡아 물리 회귀는 잡고 노이즈는 통과시킨다.
4. **`crater_depth` 는 `data/units.json` 에 없다** → 기획 회신(KI-01)으로 `data/world.json` 의
   60px **월드 공통값 확정**. 유닛별 필드는 후속 유닛 확장 스펙으로 분리. 회신값이 현재 값과 같아
   데이터 변경은 없고 `_status` 를 PROVISIONAL → CONFIRMED 로 바꿨다.
5. **용암 반경 = 크레이터 ×1.6 = 176px, 피해 스플래시는 별도 90px** — KI-04 회신대로 확정.
   코드에 `Ballistics.lava_radius_fx()` 를 명시 함수로 두고, 효과 딕셔너리 키를 `r_fx` → `radius_fx`
   로 바꿔 "용암 반경" 과 "피해 스플래시" 가 이름에서 갈리게 했다. T3.03 이 둘을 함께 고정한다.
6. **파기 멱등성은 (cx, r, depth) 재적용 skip 으로 구현.** 프로파일이 가산식이라 그냥 두면 두 번
   파인다. T2.02 요구("같은 크레이터 2회 → 최종 상태 동일")를 지키려면 필요했다. 해시 대상 아님.

## 스펙 신규 테스트 대응표 (T1.15~T1.23, T2.08~T2.13)

기획 스펙(`spec_terrain_v1`)이 새로 정의한 14개를 **ID 단위로** 대조했다.
**10개는 이미 있었고, 3개는 아예 없었으며, 1개는 우리가 같은 번호를 다른 의미로 쓰고 있었다.**

| 스펙 ID | 요구 | 테스트 | 상태 |
|---|---|---|---|
| T1.15 | 볼케이노 폭심 피해, 합계 ≤180 | `test_T1_15_volcano_direct_hit_caps_at_180` | 기존 |
| T1.16 | 스플래시 경계(d≥splash_r → 0) | `test_T1_16_splash_boundary_is_exclusive_and_monotonic` | 기존 |
| **T1.17** | 기반 피격: 기반 HP만 감소, **높이맵 해시 불변** | `test_T1_17_base_hit_leaves_terrain_hash_unchanged` | **신규** |
| **T1.18** | 아군/자기 피해 1/2 **내림** | `test_T1_18_friendly_damage_is_floored_half_of_odd_damage` | **신규** |
| T1.19 | 맵 밖 발사체 → miss·피해 0·해시 불변 | `test_T1_19_miss_keeps_terrain_and_hp_untouched` | 기존 |
| T1.20 | 용암 2턴 × 25 피해 | `test_T1_20_lava_deals_25_per_turn_start_for_two_turns` | 기존 |
| T1.21 | 용암 중첩해도 턴당 1회 | `test_T1_21_overlapping_lava_does_not_stack` | 기존 |
| T1.22 | 동시 사망 → draw | `test_T1_22_draw_is_recorded_in_replay` | 기존 |
| T1.23 | 파인 지형 위 유닛 이동·사망 없음 | `test_T1_23_unit_inside_carved_terrain_is_not_teleported` | 기존 |
| T2.08 | 원형 프로파일, Fx 재현 | `test_T2_08_crater_profile_is_circular_and_fx_reproducible` | 기존 |
| T2.09 | 무작위 파기 후 h ≤ BASE_FLOOR | `test_T2_09_random_carving_never_passes_base_floor` | 기존 |
| T2.10 | 맵 경계 파기 | `test_T2_10_carving_at_map_edge_only_touches_valid_samples` | 기존 |
| **T2.11** | 터널링 방지(1px 세분화) | `test_T2_11_narrow_wall_is_not_tunneled_at_high_speed` | **신규 (ID 충돌 정정)** |
| **T2.12** | 동일 크레이터 반복 → 해시 동일 | `test_T2_12_repeated_identical_carves_keep_hash_stable` | **신규** |

**ID 충돌 정정:** 우리 `test_T2_11_invalid_depth_is_rejected_explicitly` 는 스펙 T2.11(터널링)과 다른 내용이라
`test_T2_11b_...` 로 번호를 옮기고, 스펙 의미의 T2.11 을 새로 썼다. (테스트를 지우지 않고 이름만 정정)
7. **기반 피격은 지형을 파지 않는다 (T1.17 구현).** 스펙이 "기반 HP만 감소, 높이맵 해시 불변"을 요구하는데
   기존 코드는 착탄점에서 무조건 파기했다. `world["bases"]` 에 `r_fx`(40px)를 넣고, 착탄 x 가 기반 반경 안이면
   `carve` 를 건너뛰게 했다. 용암 반경 계산은 파기 여부와 분리해 효과는 그대로 남는다(176px).


**중복이지만 명시한 이유:** T1.18 은 T1.06/T1.07 과, T2.12 는 T2.02 와 같은 규칙을 본다.
QA 가 **ID 로 감사**하기 때문에, 스펙 ID 가 테스트 이름에 없으면 "테스트 없음"으로 판정된다.
그래서 규칙을 약화시키지 않고(ID 유지) 경계 조건을 더 강하게 잡았다 — T1.18 은 짝수 피해에서 내림/반올림이
구분되지 않는 문제를 피하려고 `base_damage` 를 스캔해 **홀수 피해 케이스를 고정**한다.

## 미완 / 남은 것

| 항목 | 상태 | 이유 |
|---|---|---|
| T1.13 200케이스 골든벡터 | ⛔ 미착수 | 파이썬에 시뮬레이터를 독립 재구현해야 한다(골든을 GDScript 로 자기복제하면 회귀잠금일 뿐). 다음 스프린트 후보. |
| ~~T2.11 터널링 전용 테스트~~ | ✅ 완료 | 1px 벽 + 고속탄 테스트로 전환 (스펙 ID 정정) |
| T2.06 몰디 관통 | ⛔ S01 범위 밖 | 유닛 1종(볼케이노)만 이번 스프린트 |
| G2 실기기 플레이 | 🟡 설치·실행 확인 | 2026-12-06 실기기(RZGYC01Q3XF) 설치 후 실행·발사·지형 파괴·용암 렌더 확인. 3분 완주 판정은 Jack 플레이 대기 |
| APK v0.1.0 (Goal 3) | ⛔ 미착수 | 태그 푸시 → CI. Jack 승인 후 진행 |

## 다음 한 수 (제안)

1. Jack: **KI 전건 확정으로 G2 태그 조건이 풀렸다.** 실기기 모델·Android 버전을 주면
   `git tag v0.1.0` → CI → APK 설치·1판 플레이까지 내가 따라간다 (태그는 공개 Release 를 만든다).
2. PM: G1 ✅ / G2 🟡 로 STATUS 갱신, S01 잔여(6일) 목표를 "APK 실기기 완주 + QA 반박 반영"으로.
3. PM: `docs/progress/STATUS.md` 에 G1 ✅ / G2 🟡 와 KI-05 판정 기준(180초 = 턴수×15초) 기록.

## 기획·PM 회신 반영 (2026-12-06)

`docs/chatgpt/out/spec_terrain_v1.md` 에 기획 회신이, `docs/KNOWN_ISSUES.md` 에 PM 회신이 들어왔다.
**KI-01~KI-05 전부 확정** — 확인 대기 항목 없음.

| ID | 확정값 | 내 반영 |
|---|---|---|
| KI-01 | `crater_depth_px = 60px` (S01 은 월드 공통값) | 값 동일 → 잠정 라벨만 해제 |
| KI-02 | `bases.hp = 1000` | 값 동일 → 변경 없음 |
| KI-03 | `step 8 · 1280×720 · gen_start 430 · gen_delta 22 · gen_top 250 · gen_bottom 560 · smooth 3 · base_floor 620 · min_h 120` | 회신값과 **전 항목 일치** → 변경 없음 (이제 골든벡터 재현 기준으로 고정) |
| KI-04 | 용암 176px = 110×1.6, 스플래시 90px 별도 | `lava_radius_fx()` 명시 함수 + 효과 키 `radius_fx` + **T3.03 신규 테스트** |
| KI-05 | 180초 = 턴 수 × 15초 | G2.01 테스트가 이미 이 기준으로 검증 (변경 없음) |

가드 장치는 그대로 살아 있다: `_issues` 가 비면 `_status` 는 `CONFIRMED` + `_confirmed` 근거 필수,
다시 잠정값이 생기면 `PROVISIONAL` + KNOWN_ISSUES open 등록을 gate 가 강제한다.
릴리스 노트는 확인 대기 0건일 때 "### 기획 확인 대기 — 없음" 을 출력한다 (조용히 사라지지 않게).

**남은 것: `docs/progress/STATUS.md` 갱신은 PM 소유** — G1 ✅ / G2 🟡, KI-05 판정 기준 기록 부탁드립니다.
(G1/G2 사실 근거는 이 문서와 gate 출력.)

## REQ-001 반영 (2026-12-07)

`docs/impl/requests/REQ-001.md` 5개 항목 전부 반영. gate **75 테스트 / 0 실패 / 커버리지 34/34 / PASS**.

| # | 항목 | 반영 내용 |
|---|---|---|
| 1 | 해시 의사코드 정정 | `docs/02_PSEUDOCODE.md` §2 `PCG32`→`xorshift32`(코드·워밍업 8·0 고정점 포함), §3 `fnv1a64`→`fnv1a32`, §4 `terrain.hash()` 호출 정정. **코드 변경 0** (이미 32bit). `02_PSEUDOCODE_patch_REQ-004` 의 diff 그대로 적용 |
| 2 | +3초 유예 제거 | `match_state.gd`: `GRACE_MS`·`grace_used`·`on_first_aim_input()` 삭제. 턴은 엄격히 15,000ms (12턴=180초=KI-05). `ui/main.gd` 호출부 제거. T4.01 재작성 + **유예 API 부활 감지**(`has_method`) 추가 |
| 3 | 자동 발사 검증 | 코드는 이미 `current_angle_fx` + `AUTO_FIRE_POWER(25_000)` 였음 — 확인 후 **T4.10 신규**: 90°·25% 자동 발사가 자기 유닛에 착탄 → `friendly=true`, 피해 ≤ 180/2(내림), 턴 이관까지 검증 |
| 4 | 테슬라 2연쇄 | `data/units.json` 테슬라에 `chain_count=2`·`chain_ratios=[0.55,0.25]`·`chain_range=140` (Jack 승인 예외). `ballistics.simulate()`: 착탄 후 140px 이내 최근접 적 1차 55% → 그 대상 기준 140px 내 2차 25%, `chain_hop` 필드, 같은 대상 누적 180 클램프. **T3.08**(스플래시 70 밖·연쇄 140 안에 적 2기 → 55/25 정확히) · **T3.09**(200px 밖 → 홉 0) |
| 5 | 아이템 테스트 삭제 | `03a_TEST_CASES.md`: T4.06/T4.07 삭제, T3.08 EMP 문구 삭제. REQ-002 누적 패치도 함께 반영(신규 15건, T1.01 1.5px, 12종 144조합) → **합계 114 = U 80·P 7·G 6·I 9·C 10·M 2** |

판단(기록):
- 연쇄 피해는 `(base_damage × ratio_fx + 500) / 1000` 정수 연산으로 계산한다 (core float 금지, 100×0.55=55, 100×0.25=25).
- 연쇄 대상에서 아군·자기 팀과 이미 맞은 대상은 제외한다. 스플래시로 이미 맞은 대상이면 잔여 상한(180−기존)까지만 적용.
- T4.10 은 03a 에 **(제안)** 행으로 넣고 합계 114에는 포함하지 않았다(요청대로 제안 유지).
- REQ-001 은 v1.2 기준이지만 `chain_range=140px` 는 v1.3 에서도 확정값으로 동일함을 확인하고 반영했다.

커밋: `4972d14` (코드·테스트) · `8ec0659` (문서). CI 는 main push 로 재실행.

## 저장소 공개 (2026-12-06)

저장소를 **public** 으로 전환했다 — 웹 AI(PM·QA·디자인)가 Drive 릴레이 없이 코드를 직접 읽을 수 있다.
익명 접근 검증: API `200` · raw `200` · **미인증 clone 성공**.

| 대상 | URL |
|---|---|
| 파일 | `https://raw.githubusercontent.com/jackinx/arcbusters/feat/S01-g1-sim/<path>` |
| PR diff | `https://github.com/jackinx/arcbusters/pull/1.diff` |

공개 전 점검: 시크릿 0건(전 22커밋 스캔) · 개인 신상 1건 삭제 · 로컬 경로 하드코딩 2건 환경변수화.

**PR #1 은 main 으로 머지됐다 (`4a5b927`, 2026-12-06).** 머지 후 main 에서 gate 재실행 → green, CI success.
이제 `main` URL 하나로 최신을 읽는다.

**공개 상태 유지 확정** (Jack, 2026-12-06) — 비공개로 되돌리지 않는다. QA R001 의 blocker(`GitHub 404`)는 이 전환으로 해소되어, Muse 가 같은 기준으로 재검증할 수 있다.

## 실기기 확인 (2026-12-06)

workflow_dispatch 로 뽑은 debug APK(28MB, `com.jackinx.arcbusters` v0.1.0(1))를 실기기에 설치했다.
**v0.1.0 태그는 만들지 않았다** — 공개 Release 는 PM 승인 대기 그대로.

| 항목 | 결과 |
|---|---|
| 설치 | `adb install` Success (versionName 0.1.0) |
| 실행 | 정상 — 턴 HUD·지형·유닛·기반·버튼 렌더 |
| 발사 | 터치로 발사 → 지형 파괴 + 용암 웅덩이 + 턴 이관(파랑→빨강) 확인 |
| 로그 | 앱 오류 0 (Godot 터치 로그만) |
| 남은 것 | 30턴/180초 내 완주 판정 — Jack 플레이 |

## 재현 명령

```bash
bash tools/gate.sh                      # 72 테스트 + lint + 커버리지 + 릴리스 노트 + 에셋
/c/Programs/godot/godot.exe --path .    # 핫시트 실행 (데스크톱)
timeout 120 /c/Programs/godot/godot_console.exe --path . --resolution 1280x720 \
  -s tools/shot.gd -- out.png 1         # 스크린샷 (1발 쏜 뒤)
```

## 질문

1. S01 의 "3분 이내 완주" 를 나는 **턴 예산(턴수 × 15초 ≤ 180초)** 으로 환산해 검증했다
   (G2.01). 실기기 체감 시간까지 봐야 하면 판정 기준을 명시해 달라.
2. APK 태그를 지금 올려도 되는지(CI 릴리스가 공개 Release 를 만든다) — Jack 승인 필요.
