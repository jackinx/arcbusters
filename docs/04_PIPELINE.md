# 04. 파이프라인 — 게이트 · 푸시 · APK

## 1. 한 사이클

```
[테스트 작성] → RED 확인 → [최소 구현] → GREEN → 전체 회귀 → 커밋 → (게이트 통과 시) 푸시
      ↑                                                              │
      └──────────────── 실패하면 여기로 (최대 3회) ──────────────────┘
```

- 커밋 메시지: `feat(M0): fx.mul half-away rounding` / `test(M1): T1_03 splash falloff`
- 브랜치: `main` 보호, 작업은 `feat/M<번호>-<slug>`
- 푸시 조건: **`tools/gate.sh` green** (pre-push 훅으로 강제)

## 2. 게이트 정의

| 게이트 | 이름 | 통과 조건 | 산출물 |
|---|---|---|---|
| **G0** | Engine Gate (1주) | Godot 4.7.2 headless + GdUnit4 + CI 초록, 실기기 APK 1개 | 태그 `v0.0.1` |
| **G1** | Determinism Gate | T0/T1/T2 전부 green, 골든 3종 일치 | `core` 신뢰 |
| **G2** | Playable Gate | 1:1 핫시트 3분 완주, 크래시 0, 테스트 27+ | **APK `v0.1.0` — 폰에서 플레이** |
| **G3** | Bot Gate | 봇 3난이도 명중률 밴드, 1000판 무예외 | `v0.2.0` |
| **G4** | Online Gate | 지연 200ms/손실 2% 디싱크 0 | `v0.3.0` |
| **G5** | Commerce Gate | 법률 자문 + 영수증/확률/동의 | `v1.0.0` |

G0~G2 는 **서버 없이** 돌아간다. 그래서 7주 안에 손에 쥘 수 있다.

## 3. APK가 나오는 경로

```
git tag v0.1.0 && git push origin v0.1.0
        ↓
GitHub Actions (ubuntu)
  ├ godot 4.7.2 headless + export templates 캐시
  ├ Android SDK (러너 내장) + JDK 17
  ├ godot --headless --export-debug "Android" build/arcbusters.apk
  └ gh release create v0.1.0 build/arcbusters.apk
        ↓
폰에서 Release 링크 → APK 설치 → 바로 플레이
```

**왜 로컬 빌드가 아니라 CI인가:** 이 PC는 arm64라 Android build-tools(x86_64)를 에뮬레이션으로 돌려야 하고, SDK+NDK만 6GB다. CI는 이미 다 깔려 있고 캐시도 된다. 로컬은 **테스트와 에디터**만 담당.

### 서명
- 테스트용: debug keystore (CI 자동 생성) → 설치만 되면 됨
- 배포용: `ANDROID_KEYSTORE_BASE64` + 비밀번호를 GitHub Secrets 에. **G5 전까지 만들지 않는다**

### 폰 설치
1. Release 페이지에서 `.apk` 다운로드
2. "출처를 알 수 없는 앱" 허용 (1회)
3. 설치 → 실행

## 4. CI 요구 파일

| 파일 | 역할 |
|---|---|
| `.github/workflows/ci.yml` | test / export / release |
| `export_presets.cfg` | Android 프리셋 (package id `com.jackinx.arcbusters`) |
| `tools/gate.sh` | 로컬 전체 검사 (테스트+린트+예산) |
| `tools/gen_golden.py` | 골든벡터 생성 (파이썬, Godot과 독립) |

## 5. 실패 시 사람이 보는 것

| 증상 | 첫 확인 |
|---|---|
| CI test 실패 | `gate.sh` 로컬 재현 → 첫 실패 1건 |
| APK 빌드 실패 | export_presets 의 SDK 경로/키, 템플릿 버전(4.7.2 일치) |
| 설치 실패 | minSdk / targetSdk, ABI(arm64-v8a 포함 여부) |
| 실행 즉시 종료 | `adb logcat` 또는 Release에 `debug` 빌드 여부 |

## 6. 릴리스 노트 자동화

태그 푸시 시 Release 본문에 자동으로 넣는다:
- 게이트 이름(G2 Playable 등)
- 테스트 수 (`101 passed`)
- APK 크기
- 알려진 이슈 (`docs/KNOWN_ISSUES.md`)
