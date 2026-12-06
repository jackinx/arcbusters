---
id: KNOWN_ISSUES
from: impl
to: pm
status: ready
gate: G2
---
# 알려진 이슈 · 기획 확인 대기

> 이 파일의 **`상태 = open` 행이 릴리스 노트 본문에 그대로 실린다** (`tools/release_note.py`).
> 구현은 값을 창작하지 않는다. 값이 없으면 여기에 질문으로 올리고, 정해질 때까지
> `data/*.json` 의 해당 값을 **잠정(PROVISIONAL)** 으로 표기한 채 빌드만 돌린다.
>
> 회신이 오면: 값을 `반영 위치` 에 넣고 → `지금 동작값(잠정)` 열을 확정값으로 바꾸고 →
> `상태` 를 `resolved` 로 바꾼다. `data/world.json` 의 `_issues` 에서도 지운다
> (`tests/unit/test_data_provisional.gd` 가 이 연결을 강제한다).

## 확인 대기 (open)

| ID | 항목 | 지금 동작값(잠정) | 왜 잠정인가 | 질문 | 정할 사람 | 반영 위치 | 상태 |
|---|---|---|---|---|---|---|---|
| KI-01 | 크레이터 파기 깊이 | 60px | `data/units.json` 에 `crater_depth` 필드가 없다. 스펙 §1 은 "호출자가 넘긴 깊이만 쓴다" 고만 정했다 | 유닛별 값(권장)인가, 월드 상수인가? 권장값은? | spec | `data/units.json` (유닛별) 또는 `data/world.json` | open |
| KI-02 | 기반 HP | 1000 | 기획 수치 미정. 1:1 3분 목표와 직결된다 | 기반 HP 는? (현재 값으로는 직격 9발에 파괴) | spec | `data/world.json` → `bases.hp` | open |
| KI-03 | 지형 생성 파라미터 | 시작 430px · 진폭 22px · 상단 250px · 하단 560px · 평활 3회 | 기획 미정. 밸런스(사거리·엄폐)에 직결 | 1:1 맵 높이 분포 기준(최고/최저/평균 기복)은? | spec | `data/world.json` → `terrain` | open |
| KI-04 | 용암 반경 | 크레이터 반경 ×1.6 = 176px | 스펙 §5 "착탄 중심과 동일한 영향 영역" 이 크레이터인지 스플래시인지 모호 | 크레이터(176px) vs 스플래시(90px)? | spec | `core/sim/ballistics.gd` → `CRATER_VOLCANO_MUL_FX` / 반경 산정 1줄 | open |
| KI-05 | "3분 완주" 판정 기준 | 턴수 × 15초 ≤ 180초 | 실기기 체감 시간은 미검증. 판정 기준이 문서에 없다 | 이 환산으로 확정해도 되는가? | pm | `docs/progress/STATUS.md` · S01 인수 조건 | open |

## 잠정값이 굳지 않게 하는 장치

1. `data/world.json` 상단의 `_status` / `_issues` 가 "이 값은 잠정" 과 담당 KI 번호를 들고 있다.
2. `tests/unit/test_data_provisional.gd` — `_issues` 에 적힌 KI 가 위 표에 **open** 으로 없으면 gate 실패.
3. `tools/release_note.py` — 태그 릴리스 본문에 open 행을 자동으로 싣는다 (사람이 잊어도 노트에 남는다).
4. `tools/release_note.py --check` 가 gate 에 들어 있어, 표가 깨지거나 담당·질문이 비면 커밋이 막힌다.

## 해결됨 (resolved)

| ID | 항목 | 확정값 | 정한 날 | 반영 커밋 |
|---|---|---|---|---|
| — | (아직 없음) | — | — | — |

## 알려진 제약 (버그 아님 · 이번 스프린트 범위 밖)

- 서버·봇·2:2 이상·수익화 없음 (S01 하드 제약)
- 유닛은 볼케이노 1종만 동작 (나머지 11종은 데이터만 존재)
- G2 서명(릴리스 태그)은 **KI-01~KI-04 회신 후** — 잠정 수치로 배포하면 밸런스가 굳는다
