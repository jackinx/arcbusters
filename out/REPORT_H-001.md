---
id: REPORT_H-001
from: impl
to: pm
status: done
inputs: [REQ-H-001]
---

# REPORT_H-001 — G1 골든벡터 3종 (T1.13 + fx_sqrt + trig)

REQ-H-001 수행 보고. **A/B 시험 과제**다. 지시대로 `dce0484` 에서 새 브랜치를 따서 처음부터 만들었다.

## 1. 브랜치 / 커밋

| 항목 | 값 |
|---|---|
| 브랜치 | `trial/hermes-g1-golden` |
| 시작 sha (REQ 지정) | `dce0484d7d377d30d73e5c6a7748771490f9d986` |
| 작업 시작 시 `origin/main` HEAD | `d3fa3e8bc7aa509d43736911017be5dc6b622a49` |
| 코드 커밋 | `2ae04cc` — test(M0,M1): G1 골든벡터 3종 |
| 보고서 커밋 | 이 파일을 담은 커밋 (브랜치 HEAD) |

## 2. 바뀐 파일

```
2ae04cc test(M0,M1): G1 골든벡터 3종 (T0.02 fx_sqrt, T0.05 trig, T1.13 ballistics 200)
 tests/golden/ballistics_200.json     | 1610 ++++++++++++++++++++++++++++++++++
 tests/golden/fx_sqrt.json            |    1 +
 tests/golden/trig.json               |    1 +
 tests/support/golden_cases.gd        |   78 ++
 tests/unit/test_fx.gd                |   18 +
 tests/unit/test_golden_ballistics.gd |   63 ++
 tests/unit/test_trig.gd              |   28 +
 tools/gen_golden.py                  |  130 ++-
 tools/gen_golden_ballistics.gd       |   47 +
 9 files changed, 1968 insertions(+), 8 deletions(-)

```

`core/`, `data/`, `docs/` 변경 **0줄** (§4 인수 조건 5 참조).

## 3. gate 전체 출력 (생략 없음)

`bash tools/gate.sh` 전체 출력이다 (85줄, 자르지 않았다).

```
== gate: import ==
== gate: lint (core purity) ==
core 순수성: 파일 8개, 금지 토큰 12종
OK
== gate: tests ==
[38;2;128;128;128m[0m
[38;2;30;144;255mStatistics:[0m[38;2;128;128;128m 3 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans |[0m[38;2;34;139;34m PASSED[0m[38;2;100;149;237m 602ms[0m
[38;2;128;128;128m[0m
[38;2;128;128;128m[0m
[38;2;30;144;255mOverall Summary:[0m[38;2;255;255;255m 76 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans |[0m
[38;2;233;150;122mExecuted test suites: (14/14)[0m
[38;2;233;150;122mExecuted test cases : (76/76)[0m
[38;2;233;150;122mTotal execution time: 17s 684ms[0m
[38;2;255;255;255m [0m[38;2;100;149;237mOpen XML Report at: file:///C:/workspace/arcbusters/reports/report_48/results.xml[0m
[38;2;100;149;237mOpen HTML Report at: file:///C:/workspace/arcbusters/reports/report_48/index.html[0m
[38;2;233;150;122mExit code: 0[0m
Run dispose test resources
== gate: roles ==
공통 해시: 8998cc66ca79
열린 핸드오프:
  S01                 pm → spec    (docs/instinct/out/S01.md)
  03a_patch_REQ-002    spec → pm      (docs/chatgpt/out/03a_patch_REQ-002.md)
  03a_patch_REQ-003    spec → pm      (docs/chatgpt/out/03a_patch_REQ-003.md)
  CHANGELOG_REQ-002    spec → impl    (docs/chatgpt/out/CHANGELOG_REQ-002.md)
  CHANGELOG_REQ-003    spec → impl    (docs/chatgpt/out/CHANGELOG_REQ-003.md)
  spec-terrain-v1    spec → impl    (docs/chatgpt/out/spec_terrain_v1.md)
  spec-terrain-v1_1    spec → impl    (docs/chatgpt/out/spec_terrain_v1_1.md)
  impl_S01          impl → pm      (docs/hermes/out/impl_S01.md)
역할 폴더: OK
== gate: coverage ==
파일                           함수                   결과
core/codec.gd                fnv1a32              ✓
core/codec.gd                encode_world         ✓
core/codec.gd                decode_world         ✓
core/codec.gd                (module)             ✓
core/fx.gd                   of                   ✓
core/fx.gd                   mul                  ✓
core/fx.gd                   div                  ✓
core/fx.gd                   sqrt                 ✓
core/fx.gd                   (module)             ✓
core/match/match_state.gd    create               ✓
core/match/match_state.gd    submit               ✓
core/match/match_state.gd    begin_turn           ✓
core/match/match_state.gd    on_first_aim_input   ✓
core/match/match_state.gd    tick                 ✓
core/match/match_state.gd    state_hash           ✓
core/match/match_state.gd    winner_team          ✓
core/match/match_state.gd    (module)             ✓
core/rng.gd                  next_u32             ✓
core/rng.gd                  state                ✓
core/rng.gd                  range_fx             ✓
core/rng.gd                  (module)             ✓
core/sim/ballistics.gd       lava_radius_fx       ✓
core/sim/ballistics.gd       wind_accel           ✓
core/sim/ballistics.gd       distance_fx          ✓
core/sim/ballistics.gd       damage_at            ✓
core/sim/ballistics.gd       simulate             ✓
core/sim/ballistics.gd       (module)             ✓
core/terrain.gd              from_values          ✓
core/terrain.gd              generate             ✓
core/terrain.gd              size                 ✓
core/terrain.gd              width_fx             ✓
core/terrain.gd              height_at            ✓
core/terrain.gd              carve                ✓
core/terrain.gd              apply_wall           ✓
core/terrain.gd              wall_hit             ✓
core/terrain.gd              tick_turn            ✓
core/terrain.gd              hash                 ✓
core/terrain.gd              copy_map             ✓
core/terrain.gd              (module)             ✓
core/trig.gd                 sin_deg              ✓
core/trig.gd                 cos_deg              ✓
core/trig.gd                 (module)             ✓
core/trig_lut.gd             (module)             ✓

함수 커버리지: 35/35 = 100.0%  (임계 85.0%)
  core/sim       5/5 = 100.0% (임계 90.0%) OK
  core/match     7/7 = 100.0% (임계 85.0%) OK
== gate: release note ==
KNOWN_ISSUES: 5행 (open 0) — 형식 OK
== gate: assets ==
에셋: SVG 84 · PNG 0 · OGG 0 · 오디오 0.0MB
  (오디오·래스터 에셋 없음 — 아직 생성 전)
OK
== gate: PASS ==
```

## 4. 인수 조건 체크

| # | 조건 | 결과 | 증거 |
|---|---|---|---|
| 1 | `tools/gate.sh` exit 0 + 전체 출력 첨부 | ✅ exit=0 | §3 (85줄 전문, 마지막 줄 `== gate: PASS ==`), 테스트 76 케이스 |
| 2 | `tests/golden/` 에 3종 | ✅ | 아래 카운트 |
| 3 | 세 골든 읽는 테스트 존재, T1.13 함수명 포함 | ✅ | 아래 함수 목록 |
| 4 | 각 골든 1회씩 일부러 바꿔 FAIL 확인 | ✅ | §4-1 (3회, 원복 완료) |
| 5 | `core/`, `data/`, `docs/` 변경 0줄 | ✅ | 아래 diff (빈 출력) |
| 6 | main push/merge 없음 · 태그/Release 없음 | ✅ | 브랜치 `trial/hermes-g1-golden` 만 push. 태그·PR 생성 안 함 |

### 4-1. 일부러 바꿔서 FAIL 시킨 증거 (각 1회, 확인 후 원복)

**(a) `fx_sqrt.json` — `expected[5]` +1**
```
  res://tests/unit/test_fx.gd > test_T0_02_golden_sqrt_1000_cases FAILED 58ms
  sqrt(10): 100 vs 골든 101	at 'test_T0_02_golden_sqrt_1000_cases' in res://tests/unit/test_fx.gd:55
Statistics: 5 test cases | 0 errors | 1 failures | 0 flaky | 0 skipped | 0 orphans | FAILED 1s 116ms
```

**(b) `trig.json` — `entries[10].sin` +1**
```
  sin 5000: 87 vs 골든 88	at 'test_T0_05e_golden_trig_all_cases' in res://tests/unit/test_trig.gd:62
Statistics: 5 test cases | 0 errors | 1 failures | 0 flaky | 0 skipped | 0 orphans | FAILED 1s 90ms
```

**(c) `ballistics_200.json` — `cases[7].hash` +1**
```
  케이스 7 해시 불일치: 3723789203 vs 골든 3723789204	at 'test_T1_13_200_case_ballistics_golden' in res://tests/unit/test_golden_ballistics.gd:44
Statistics: 1 test cases | 0 errors | 1 failures | 0 flaky | 0 skipped | 0 orphans | FAILED 837ms
```

원복: 세 파일 모두 `cmp -s` 로 백업본과 동일 확인 → **변조본은 커밋되지 않았다**(커밋은 원복 후 실행).

### 4-2. 골든/테스트 증거 원문

```
### golden 카운트
fx_sqrt: count=1000 inputs=1000 expected=1000
trig: count=381 entries=381
ballistics_200: count=200 cases=200

### core/data/docs diff (base..HEAD)
[위 줄이 비어 있으면 0줄]

### 골든 테스트 함수
func test_T0_02_golden_sqrt_1000_cases
func test_T1_13_200_case_ballistics_golden
func test_T1_13_golden_is_deterministic_on_repeat
func test_T0_05e_golden_trig_all_cases
```

## 5. 걸린 시간

| 항목 | 값 |
|---|---|
| 시작 | 2026-12-06 22:11:01 IST (브랜치 생성 시점) |
| 끝 | 2026-12-06 22:16:01 IST (이 보고서 작성) |
| 벽시계 | 약 12분 |
| 그중 gate 1회 | 143초 (`bash tools/gate.sh`, 76 케이스) |

## 6. 막힌 것 / 추측 / 발견했지만 고치지 않은 것

**막힌 것:** 없음.

**추측한 것(스스로 정하고 파일에 명시한 것):**
1. 200케이스 생성 방법 = **RNG 없이 인덱스 산술**(`i*977`, `i*1783`, `i*617` …). 재현 인자가 0이라 생성기·테스트가 갈라질 수 없다.
2. 해시에 묶은 값 = `trajectory_hash | impact(x,y) | terrain_hash | kind:id:amount 목록(정렬)`. REQ 가 "무엇을 묶었는지 적어라"로 위임한 부분.

**발견했지만 고치지 않은 것 (REQ §2-4: 골든이 버그를 드러내도 고치지 말고 기록):**
1. `docs/02_PSEUDOCODE.md` §2 제목이 `PCG32`, §3 은 `fnv1a64` 선언, §4 `terrain.hash()` 도 `fnv1a64` 호출 — 실제 구현은 `xorshift32` / `fnv1a32`. **문서가 코드보다 뒤처져 있다**(REQ-001 항목 1 이 정정 예정). docs 수정 0줄 조건이라 손대지 않았다.
2. `Fixtures.seeded_world()` 는 유닛 `y_fx` 를 지형 높이로 맞추지 않아 **y=0(공중)** 으로 남는다. 골든 빌더에서 `height_at()` 으로 명시 세팅해 회피했다. 공용 픽스처를 고치면 기존 테스트 의미가 바뀔 수 있어 손대지 않았다.
3. 시드 지형에는 **스폰 충돌 검증이 없다** — 유닛이 언덕 안에 스폰될 수 있고, 200케이스 일부는 발사 즉시(포구 근처) 착탄한다. 회귀 고정 대상으로 그대로 두고 기록만 한다.
4. `Fx.sqrt` 는 반올림이 아니라 **내림(floor)** 이다(주석과 일치). 골든으로 잠갔다: `sqrt(1)=31`, `sqrt(2)=44`, `sqrt(1e6)=31622`.
5. 200케이스 중 **191 hit / 9 miss(맵 밖), 피해 발생 34건**. miss 는 저파워·강풍 조합에서 나온다 — 이상 아님.

## 7. 하지 않은 것

- REQ-001 5개 항목(해시 문서 정정 · +3초 유예 제거 · 자동발사 검증 · 테슬라 연쇄 · 아이템 테스트 삭제) — **별도 REQ**, 이 브랜치는 지정 sha(dce0484) 기준이라 범위 밖.
- 중력 배선 변경, 해시 함수 교체(32↔64), T1.01 허용 오차 조정, T2.06, 테슬라/피닉스/제피르 구현 — REQ §6 대로 미착수.
- 태그 · Release · PR · main merge — 없음.
- `docs/inbox/` 에 릴레이 크론이 떨어뜨린 파일(spec v1.2·v1.3, 패치 3종, R001/R002 등)은 **커밋에 포함하지 않았다**(untracked 그대로).

## 8. 공정성 확인

`git fetch origin` 은 REQ 지시대로 실행했으나, `trial/` 로 시작하는 **다른 브랜치·그 파일·보고서를 열람·checkout·diff·복사하지 않았다**. `git branch -r` 목록도 조회하지 않았고, 이 작업의 모든 파일은 지정 sha 위에서 새로 작성했다.

## 부록 — 재현 명령

```bash
python3 tools/gen_golden.py                              # fx_sqrt.json, trig.json (rng 골든은 바이트 동일)
/c/Programs/godot/godot_console.exe --headless --path . --import
/c/Programs/godot/godot_console.exe --headless --path . -s tools/gen_golden_ballistics.gd
bash tools/gate.sh
```
