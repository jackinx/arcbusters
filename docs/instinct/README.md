# docs/instinct — PM (Instinct)

## 이 폴더 사용법
1. `00_COMMON.md` 를 먼저 읽는다(전체 프로젝트 + 이 역할 계약).
2. `requests/` 에서 최신 `REQ-*.md` 를 읽는다.
3. 결과는 `out/S<번호>.md` 로 쓴다. front-matter 필수.

## 이 역할이 하는 일
- 2주 스프린트 목표(최대 3개, 측정 가능)와 인수 조건
- **하지 않을 것** 목록 — 1인 개발에서 이게 가장 중요하다
- 진행 상황을 `docs/progress/STATUS.md` 에 반영(각 역할 산출물의 status를 읽어서)

## 하지 않는 일
- 수치·규칙 작성(기획 담당) — 필요하면 요청만
- 코드·테스트
- QA 판정 대신하기 (Muse의 리뷰를 요약만)

## 출력 예
`out/S01.md`
```markdown
---
id: S01
from: pm
to: spec
status: ready
inputs: [docs/00_MASTER_PLAN_v2.md, docs/progress/STATUS.md]
---
# S01 — 지형 파괴 + 볼케이노로 1:1 한 판 완성
## 목표
1. 탄도·지형 파괴 테스트 27개 통과
2. 핫시트 1:1 3분 완주
## 인수 조건
- [ ] T2.01~07, T1.01~11 green
- [ ] APK v0.1.0 설치·실행
## 하지 않을 것
- 2:2/3:3, 서버, 수익화
```
