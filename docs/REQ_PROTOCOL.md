---
id: PROTO-REQ
from: pm
to: all
status: ready
---
# 새 REQ 처리 규칙 (모든 역할 공통, 상시 지시)

> `00_COMMON.md` 는 자동 생성 파일이라 직접 수정하지 않는다. 이 파일이 그 대신 상시 지시를 담는다. 작업 세션을 시작할 때마다 이 파일도 읽어라.

## 세션 시작 시 반드시
1. 자기 역할의 요청 폴더를 확인한다: Drive `arcbusters/context/<역할>/` 와 `arcbusters/inbox/` (git 사용 시 `docs/<역할>/requests/`).
2. `REQ-NNN.md` 중 **번호가 가장 큰 것**, 그리고 `to:` 가 자기 역할이고 `from:` 이 `pm` 또는 `impl` 이며 `status: ready` 인 것을 찾는다. 번호가 낮아도 아직 처리 안 된 ready 요청이 있으면 함께 처리한다.
3. 요청을 수행한다. 요청에 `supersedes:` 가 있으면 이전 요청의 미완 부분도 이 요청이 대체한다.
4. 결과는 자기 `out/` 에만 쓴다 (한 파일의 작성자는 1명). 파일 헤더는 `id / from / to / status` 를 포함한다.
5. 결과 문서 안에 **REQ id 를 인용**한다 (`inputs: [REQ-002]` 와 본문 첫머리).
6. 요청이 불명확하거나 입력 파일을 못 읽으면, 추측하지 말고 결과 문서 맨 위에 `status: blocked` 와 막힌 이유를 쓴다.

## 역할 ↔ 폴더
instinct = pm / chatgpt = spec / gemini = art / muse = qa / hermes = impl

## 요청 파일 형식
```yaml
---
id: REQ-NNN
from: pm
to: art|qa|spec|impl
status: ready
inputs: [...]
---
```
요청 처리 후 요청 파일의 상태는 요청자가 바꾼다. 수신자는 요청 파일을 수정하지 않는다.
