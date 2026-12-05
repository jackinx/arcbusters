# ArcBusters (가칭) — 턴제 포격 게임

Godot 4.7.2 · GDScript · Android · 서버 권위(헤드리스 Godot) · 결정적 고정소수점 물리

## 이 저장소의 규칙

1. **테스트 없는 코드는 머지하지 않는다.** 모든 기능은 실패 테스트 → 최소 구현 → 리팩터.
2. `core/` 는 엔진을 모른다. `Node`·`Vector2`·`float`·`randf` 금지(린트로 강제).
3. 밸런스 수치는 `data/*.json` 에만. 코드에 마법 상수 금지.
4. 게이트를 통과할 때만 태그를 찍고, 태그가 APK를 만든다.

## 문서

| 문서 | 내용 |
|---|---|
| [docs/01_ARCHITECTURE.md](docs/01_ARCHITECTURE.md) | 레이어·의존 규칙·서버 모델(A안) |
| [docs/02_PSEUDOCODE.md](docs/02_PSEUDOCODE.md) | 모듈별 구현 슈도코드 (구현 전 계약) |
| [docs/03_TEST_PLAN.md](docs/03_TEST_PLAN.md) | 101 테스트 케이스 · 커버리지 게이트 |
| [docs/04_PIPELINE.md](docs/04_PIPELINE.md) | TDD 루프 · 게이트 · 태그→APK 릴리스 |
| [docs/05_GRAPHICS_LOD.md](docs/05_GRAPHICS_LOD.md) | Pleos/저사양 ↔ 하이엔드 3티어 |
| `art/` | 캐릭터·VFX·오디오 설계 산출물 |

## 로컬 실행

```bash
# 테스트 (헤드리스)
/c/Programs/godot/godot_console.exe --headless --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests --ignoreHeadlessMode

# 에디터
/c/Programs/godot/godot.exe --path .
```

## APK

태그(`v0.1.0` 등)를 푸시하면 GitHub Actions가 APK를 빌드해 Release에 첨부한다.
폰에서 Release 링크를 열어 바로 설치.
