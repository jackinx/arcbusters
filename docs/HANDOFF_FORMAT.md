# 핸드오프 형식 (모든 역할 공통)

모든 아티팩트는 아래 front-matter로 시작한다. 오케스트레이터가 이걸 읽어 다음 역할로 넘긴다.

```yaml
---
id: <고유 ID>            # S08 / spec-terrain-v2 / R08 / bg-volcano
from: <pm|spec|art|impl|qa>
to: <pm|spec|art|impl|qa>
status: <draft|ready|in_progress|changes_requested|approved|blocked>
inputs: [<이 문서를 만들 때 읽은 파일>]
---
```

## 규칙
- `status: ready` 는 **다음 역할이 바로 시작할 수 있다**는 뜻이다. 미완이면 `draft`.
- `to` 는 한 명만. 분기하면 파일을 나눈다.
- 같은 파일을 두 역할이 쓰지 않는다(소유권, `docs/09` §2).

## 템플릿

### PM — `docs/instinct/out/S##.md`
```markdown
---
id: S08
from: pm
to: spec
status: ready
inputs: [docs/00_MASTER_PLAN_v2.md, docs/reviews/R07.md]
---
# S08 — <목표 한 줄>
## 목표 (≤3, 측정 가능)
## 인수 조건 (체크리스트)
## 하지 않을 것
## 리스크
## 결정 요청 (≤3)
```

### 기획 — `docs/chatgpt/out/spec_<주제>.md`
```markdown
---
id: spec-terrain-v2
from: spec
to: impl
status: ready
inputs: [docs/sprints/S08.md, data/units.json]
---
# <주제>
## 수치 표 (값·범위·이유)
## 규칙 우선순위
## 엣지 케이스 (≥8)
## 금지 사항
## 테스트 항목 (T-번호 제안)
```

### 디자인 — `docs/gemini/out/brief_<주제>.md`
```markdown
---
id: bg-volcano
from: art
to: impl
status: ready
inputs: [docs/05_GRAPHICS_LOD.md, art/PALETTE.md]
---
# <주제>
## 컨셉 3문장
## 팔레트 (hex·역할)
## 레이어 구성
## 티어별 예산
## 생성 프롬프트 (영문, 실명 금지)
```

### QA — `docs/muse/out/R##.md`
```markdown
---
id: R08
from: qa
to: impl
status: changes_requested
severity: high
inputs: [docs/specs/terrain_v2.md, 커밋 abc123]
---
# R08
## 반박
## 재현 절차 (3단계)
## 기대 / 실제
## 누락된 테스트
## 판정
```
