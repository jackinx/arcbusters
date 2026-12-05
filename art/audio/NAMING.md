# ArcBusters 오디오 파일명 · 임포트 규칙

- 엔진: Godot 4.7 (Mobile)
- 포맷: OGG Vorbis only
- 이 문서는 **파일명, 폴더, Godot 임포트 파라미터, 버스 배정**을 고정한다.
- 코드는 파일 경로를 하드코딩하지 않고 `AudioCatalog` 상수 또는 매니페스트에서 읽는다.

---

## 1. 폴더 구조

### 1.1 제작 저장소 (`art/audio/`)

```text
art/audio/
├─ SPEC.md
├─ SFX_LIST.md
├─ SUNO_PROMPTS.md
├─ NAMING.md
├─ LICENSE_MANIFEST.csv      # 자산별 라이선스 증빙 (별도 작성)
├─ SUNO_LOG.md               # 프롬프트/시드/테이크 기록 (별도 작성)
├─ src/                      # 원본 WAV 48k/24bit, 테이크
│  ├─ music/
│  │  ├─ battle/
│  │  ├─ menu/
│  │  └─ unit/
│  └─ sfx/
│     ├─ fire/ imp/ trn/ prj/ fol/ ui/ res/ veh/ sys/
│     ├─ amb/
│     └─ vox/
└─ build/                    # 임시 인코딩 결과 (gitignore)
```

### 1.2 게임 리소스 (`res://audio/`)

```text
res://audio/
├─ music/
│  ├─ battle/
│  │  ├─ mus_btl_calm.ogg
│  │  ├─ mus_btl_clash.ogg
│  │  └─ mus_btl_crisis.ogg
│  ├─ menu/
│  │  ├─ mus_lobby.ogg
│  │  ├─ mus_victory.ogg
│  │  └─ mus_defeat.ogg
│  └─ unit/
│     ├─ mus_unit_rusty.ogg
│     ├─ mus_unit_ironhide.ogg
│     ├─ mus_unit_brassburst.ogg
│     ├─ mus_unit_steamroller.ogg
│     ├─ mus_unit_magneto.ogg
│     └─ mus_unit_arccoil.ogg
├─ sfx/
│  ├─ fire/   sfx_fire_*.ogg
│  ├─ imp/    sfx_imp_*.ogg
│  ├─ trn/    sfx_trn_*.ogg
│  ├─ prj/    sfx_prj_*.ogg
│  ├─ fol/    sfx_fol_*.ogg
│  ├─ ui/     sfx_ui_*.ogg
│  ├─ res/    sfx_res_*.ogg
│  ├─ veh/    sfx_veh_*.ogg
│  └─ sys/    sfx_sys_*.ogg
├─ amb/
│  ├─ sfx_amb_wind_loop.ogg
│  └─ sfx_amb_crowd_loop.ogg
└─ vox/
   └─ vox_emo_*.ogg
```

- `res://audio/`의 파일명은 티어가 바뀌어도 **동일**하다.
- T0/T1/T2 차이는 빌드 단계에서 같은 경로에 다른 인코딩을 넣어 해결한다. 파일명에 `_t0`, `_96k` 같은 접미사를 붙이지 않는다.

---

## 2. 파일명 규칙

### 2.1 정규식

```regex
^(mus|sfx|vox)_[a-z0-9]+(_[a-z0-9]+)*\.ogg$
```

- 소문자 ASCII, 숫자, 언더스코어만. 공백·하이픈·한글·대문자 금지.
- 확장자는 반드시 `.ogg`.
- 길이 40자 이하.
- 접두사는 3개만: `mus`, `sfx`, `vox`.

### 2.2 접두사

| 접두사 | 의미 | 버스 |
|---|---|---|
| `mus_` | 음악 (루프/원샷) | `Music_Battle`, `Music_Menu`, `Music_Stinger` |
| `sfx_` | 효과음 (환경음 포함, `sfx_amb_`) | `SFX_World`, `SFX_Amb`, `UI`, 예외 `Music_Stinger` |
| `vox_` | 비언어 보이스 | `Voice` |

### 2.3 씬/카테고리 코드

| 코드 | 의미 |
|---|---|
| `btl` | 전투 |
| `menu` | 로비/메뉴 |
| `unit` | 유닛 테마 |
| `fire` | 발사 |
| `imp` | 착탄/충돌 |
| `trn` | 지형 |
| `prj` | 발사체/조준 |
| `fol` | 유닛 구동 |
| `ui` | UI |
| `res` | 승패/보상 |
| `veh` | 차량 모드 |
| `sys` | 시스템 |
| `amb` | 환경 |
| `emo` | 감정 보이스 |
| `ric` | 도탄 |
| `crit` | 크리티컬 |
| `block` | 방어 |

### 2.4 테이크/버전

- 작업 중 테이크는 `src/`에서만: `mus_btl_calm_t03.wav`, `sfx_fire_rusty_t02.wav`.
- `_tNN`은 **납품 파일에 붙이지 않는다**.
- 재시작이 필요한 경우 `_v02`를 붙이지 말고 기존 파일을 덮어쓴다. 버전 관리는 git이 한다.
- 한 이벤트에 변형이 여러 개 필요한 경우에만 `_01`, `_02` 접미사를 쓴다. 예: `sfx_ui_tick_01.ogg`. 현재 목록은 변형 없음.

### 2.5 금지 예

```text
Cannon_Fire.ogg          # 대문자
sfx fire rusty.ogg       # 공백
mus_btl_calm_t0.ogg      # 티어 접미사
sfx_imp_heavy_final.ogg  # final 금지
새폴더/발사.ogg           # 한글 경로
sfx_imp_heavy.mp3        # MP3 금지
```

---

## 3. Godot 임포트 설정

### 3.1 음악 — 루프

`.import` 파일의 `[params]`를 아래 값으로 고정한다. 에디터에서 파일 선택 → Import 탭에서도 같은 값을 넣을 수 있다. `uid`/`path`/`dest_files`는 Godot이 생성한 값을 그대로 유지한다(아래는 형식 예시).

```ini
[remap]
importer="oggvorbisstr"
type="AudioStreamOggVorbis"
uid="uid://barcbustersm01"
path="res://.godot/imported/mus_btl_calm.ogg-3f2a1c.oggvorbisstr"

[deps]
source_file="res://audio/music/battle/mus_btl_calm.ogg"
dest_files=["res://.godot/imported/mus_btl_calm.ogg-3f2a1c.oggvorbisstr"]

[params]
loop=true
loop_offset=7.5
bar_beats=4
beat_count=384
bpm=128.0
```

| 파라미터 | 의미 | 전투 값 |
|---|---|---|
| `loop` | OGG 네이티브 루프 | `true` |
| `loop_offset` | 루프 시작(초). 인트로 건너뛰기 | `7.5` |
| `bar_beats` | 한 마디의 박 수 | `4` |
| `beat_count` | 전체 박 수 (96마디 × 4) | `384` |
| `bpm` | 템포 | `128.0` |

> `beat_count`는 **박 수**다. 마디 수(96)를 넣으면 안 된다. 96마디 × 4박 = **384**.
> `loop=true`이고 `beat_count`가 0보다 크면 Godot은 **파일 끝이 아니라 `beat_count`가 가리키는 마지막 박에서 루프**한다. 따라서 `beat_count`는 파일 길이와 정확히 일치해야 한다(128 BPM × 384박 = 180.000초). 파일을 잘못 자르면 루프가 일찍 끊긴다.
> `bar_beats`/`beat_count`/`bpm`은 Godot 4.3+ 임포터에 노출된다. 버전에 따라 필드가 없으면 `loop`/`loop_offset`만 설정하고, BPM 정보는 `AudioCatalog` 메타데이터로 관리한다.

### 3.2 트랙별 루프 값

| 파일 | loop | loop_offset | bar_beats | beat_count | bpm |
|---|---|---:|---:|---:|---:|
| `mus_btl_calm.ogg` | true | 7.500 | 4 | 384 | 128.0 |
| `mus_btl_clash.ogg` | true | 7.500 | 4 | 384 | 128.0 |
| `mus_btl_crisis.ogg` | true | 7.500 | 4 | 384 | 128.0 |
| `mus_lobby.ogg` | true | 8.000 | 4 | 288 | 120.0 |
| `mus_victory.ogg` | false | 0.0 | 4 | 96 | 128.0 |
| `mus_defeat.ogg` | false | 0.0 | 4 | 72 | 90.0 |
| `mus_unit_rusty.ogg` | true | 4.000 | 4 | 144 | 120.0 |
| `mus_unit_ironhide.ogg` | true | 5.3333 | 4 | 108 | 90.0 |
| `mus_unit_brassburst.ogg` | true | 3.6364 | 4 | 176 | 132.0 |
| `mus_unit_steamroller.ogg` | true | 3.3333 | 4 | 192 | 144.0 |
| `mus_unit_magneto.ogg` | true | 4.800 | 4 | 120 | 100.0 |
| `mus_unit_arccoil.ogg` | true | 3.200 | 4 | 180 | 150.0 |

- `mus_victory`/`mus_defeat`는 `beat_count`를 채워도 재생에는 영향이 없다. 원샷 표시용.
- 루프 아웃은 `beat_count`가 가리키는 지점이며, 파일 끝과 정확히 일치시킨다. Godot OGG에는 별도 `loop_end` 마커가 없다.

### 3.3 SFX — 원샷

```ini
[params]
loop=false
loop_offset=0.0
bar_beats=4
beat_count=0
bpm=0.0
```

### 3.4 SFX — 루프

`sfx_prj_whistle`, `sfx_prj_charge`, `sfx_fol_*`, `sfx_amb_*`만 루프.

```ini
[params]
loop=true
loop_offset=0.0
bar_beats=4
beat_count=0
bpm=0.0
```

- 루프 SFX는 파일 끝과 시작의 파형이 이어져야 한다. 5 ms 이하 크로스페이드만 허용.
- `sfx_prj_charge`는 런타임 피치 변조를 하므로 루프 길이가 짧아도 티가 나지 않는다.

### 3.5 일괄 적용 스크립트

`.import`를 손으로 고치지 말고 아래 스크립트로 파라미터를 덮어쓴다. 재임포트 후 적용된다.

```python
# tools/audio_set_import.py
from pathlib import Path
import re

PARAMS = {
    "mus_btl_calm":      dict(loop="true", loop_offset="7.5",  beat_count="384", bpm="128.0"),
    "mus_btl_clash":     dict(loop="true", loop_offset="7.5",  beat_count="384", bpm="128.0"),
    "mus_btl_crisis":    dict(loop="true", loop_offset="7.5",  beat_count="384", bpm="128.0"),
    "mus_lobby":         dict(loop="true", loop_offset="8.0",  beat_count="288", bpm="120.0"),
    "mus_victory":       dict(loop="false", loop_offset="0.0", beat_count="96",  bpm="128.0"),
    "mus_defeat":        dict(loop="false", loop_offset="0.0", beat_count="72",  bpm="90.0"),
    "mus_unit_rusty":    dict(loop="true", loop_offset="4.0",  beat_count="144", bpm="120.0"),
    "mus_unit_ironhide": dict(loop="true", loop_offset="5.3333", beat_count="108", bpm="90.0"),
    "mus_unit_brassburst": dict(loop="true", loop_offset="3.6364", beat_count="176", bpm="132.0"),
    "mus_unit_steamroller": dict(loop="true", loop_offset="3.3333", beat_count="192", bpm="144.0"),
    "mus_unit_magneto":  dict(loop="true", loop_offset="4.8",  beat_count="120", bpm="100.0"),
    "mus_unit_arccoil":  dict(loop="true", loop_offset="3.2",  beat_count="180", bpm="150.0"),
}

for stem, vals in PARAMS.items():
    vals.setdefault("bar_beats", "4")
    for imp in Path("audio").rglob(f"{stem}.ogg.import"):
        text = imp.read_text(encoding="utf-8")
        for k, v in vals.items():
            if re.search(rf"^{k}=", text, re.M):
                text = re.sub(rf"^{k}=.*$", f"{k}={v}", text, flags=re.M)
            else:
                text = text.replace("[params]", f"[params]\n{k}={v}", 1)
        imp.write_text(text, encoding="utf-8")
```

- 프로젝트 루트(`project.godot`가 있는 곳)에서 실행한다.
- 실행 후 Godot 에디터에서 **Reimport**.
- CI에서는 `godot --headless --import`로 임포트를 강제한다.

---

## 4. 버스 배정

임포트 설정에는 버스가 없다. **재생 노드의 `bus` 프로퍼티**로 지정한다.

| 폴더/파일 | 버스 |
|---|---|
| `music/battle/*` | `Music_Battle` |
| `music/menu/mus_lobby.ogg` | `Music_Menu` |
| `music/unit/*` | `Music_Menu` |
| `music/menu/mus_victory.ogg`, `mus_defeat.ogg` | `Music_Stinger` |
| `sfx/fire`, `imp`, `trn`, `prj`, `fol` | `SFX_World` |
| `sfx/ui`, `sys`, `veh` | `UI` |
| `sfx/res/*` | `Music_Stinger` |
| `amb/*` | `SFX_Amb` |
| `vox/*` | `Voice` |

씬 예:

```gdscript
@onready var calm: AudioStreamPlayer = $Music/Calm
@onready var clash: AudioStreamPlayer = $Music/Clash
@onready var crisis: AudioStreamPlayer = $Music/Crisis

func _ready() -> void:
    calm.bus = &"Music_Battle"
    clash.bus = &"Music_Battle"
    crisis.bus = &"Music_Battle"

    for p in [calm, clash, crisis]:
        p.stream.loop = true
        p.stream.loop_offset = 7.5

    calm.volume_db = 0.0
    clash.volume_db = -80.0
    crisis.volume_db = -80.0
```

- `stream.loop`을 런타임에 바꾸면 같은 리소스를 쓰는 다른 노드에도 영향을 준다. 가능하면 `.import`에서 설정하고, 런타임 변경은 씬별로 `stream.duplicate()` 후 한다.
- `loop_offset`은 초 단위 `float`이다. `7.5`를 `7500`으로 넣지 말 것.

---

## 5. 버스 레이아웃

`default_bus_layout.tres`:

```ini
[gd_resource type="AudioBusLayout" format=3]

[resource]
bus/0/name = &"Master"
bus/0/solo = false
bus/0/mute = false
bus/0/bypass_fx = false
bus/0/volume_db = 0.0
bus/0/send = &""
bus/1/name = &"Music"
bus/1/solo = false
bus/1/mute = false
bus/1/bypass_fx = false
bus/1/volume_db = 0.0
bus/1/send = &"Master"
bus/2/name = &"Music_Battle"
bus/2/solo = false
bus/2/mute = false
bus/2/bypass_fx = false
bus/2/volume_db = 0.0
bus/2/send = &"Music"
bus/3/name = &"Music_Menu"
bus/3/solo = false
bus/3/mute = false
bus/3/bypass_fx = false
bus/3/volume_db = 0.0
bus/3/send = &"Music"
bus/4/name = &"Music_Stinger"
bus/4/solo = false
bus/4/mute = false
bus/4/bypass_fx = false
bus/4/volume_db = 0.0
bus/4/send = &"Music"
bus/5/name = &"SFX"
bus/5/solo = false
bus/5/mute = false
bus/5/bypass_fx = false
bus/5/volume_db = -2.0
bus/5/send = &"Master"
bus/6/name = &"SFX_World"
bus/6/solo = false
bus/6/mute = false
bus/6/bypass_fx = false
bus/6/volume_db = 0.0
bus/6/send = &"SFX"
bus/7/name = &"SFX_Amb"
bus/7/solo = false
bus/7/mute = false
bus/7/bypass_fx = false
bus/7/volume_db = -6.0
bus/7/send = &"SFX"
bus/8/name = &"UI"
bus/8/solo = false
bus/8/mute = false
bus/8/bypass_fx = false
bus/8/volume_db = -2.0
bus/8/send = &"Master"
bus/9/name = &"Voice"
bus/9/solo = false
bus/9/mute = false
bus/9/bypass_fx = false
bus/9/volume_db = 0.0
bus/9/send = &"Master"
```

- 인덱스는 에디터가 재정렬할 수 있다. 코드에서는 반드시 `AudioServer.get_bus_index("Music")`를 쓴다.
- Master에 Limiter 1개. Music에 EQ/Comp. SFX에 Comp. 나머지는 비움.

---

## 6. 씬 노드 규격

### 6.1 전투 음악

```text
Music (Node)
├─ Calm   (AudioStreamPlayer)  bus=Music_Battle, autoplay=false
├─ Clash  (AudioStreamPlayer)  bus=Music_Battle, autoplay=false
└─ Crisis (AudioStreamPlayer)  bus=Music_Battle, autoplay=false
```

- 세 노드는 같은 프레임에 `play(0)`. 시작 시 CALM만 0 dB, CLASH/CRISIS는 -80 dB.
- 상태별 메이크업(CALM +2.0 / CALM+CLASH +1.0 / 3레이어 0.0 dB)은 `AudioDirector`가 `Music_Battle` 버스 gain으로 적용한다.
- `max_polyphony`는 1(기본). 레이어당 하나만.

### 6.2 SFX 풀

```text
SfxPool (Node)
├─ Ui      (AudioStreamPlayer) bus=UI
├─ World   (AudioStreamPlayer) bus=SFX_World
├─ Amb     (AudioStreamPlayer) bus=SFX_Amb
└─ Voice   (AudioStreamPlayer) bus=Voice
```

- 동시 재생이 필요하므로 `AudioStreamPlayer`를 4~8개 가진 풀을 만들거나 `AudioStreamPolyphonic`을 쓴다.
- 3D 위치가 필요한 착탄은 `AudioStreamPlayer2D`/`3D`로 `SFX_World`에 라우팅.
- UI는 절대 3D로 만들지 않는다.

---

## 7. 1.5초 크로스페이드 (equal-power)

```gdscript
const LAYERS := {"calm": 1.0, "clash": 0.0, "crisis": 0.0}

func apply_weights(target: Dictionary, dur: float = 1.5) -> void:
    var norm := sqrt(
        target["calm"] * target["calm"] +
        target["clash"] * target["clash"] +
        target["crisis"] * target["crisis"]
    )
    if norm <= 0.0:
        norm = 1.0
    for key in target:
        var p: AudioStreamPlayer = layers[key]
        var gain: float = target[key] / norm
        var db := linear_to_db(maxf(gain, 0.0001))
        var tw := create_tween()
        tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        tw.tween_property(p, "volume_db", db, dur)
```

- 선형 dB 램프는 중간에서 -6 dB가 되어 체감 볼륨이 꺼진다. 반드시 linear gain → dB 변환.
- 크로스페이드 시작은 다음 마디. 128 BPM이면 1.875초 그리드.

---

## 8. 차량 ducking

```gdscript
const MUSIC_DUCK_DB := -12.0

var _music_base_db := 0.0

func _ready() -> void:
    _music_base_db = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))

func duck_for_guidance(active: bool) -> void:
    var idx := AudioServer.get_bus_index("Music")
    var target := _music_base_db + (MUSIC_DUCK_DB if active else 0.0)
    var tw := create_tween()
    tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tw.tween_method(
        func(v: float) -> void: AudioServer.set_bus_volume_db(idx, v),
        AudioServer.get_bus_volume_db(idx),
        target,
        0.30 if active else 0.50
    )
```

- 기준값 `_music_base_db`는 **사용자 볼륨 설정이 바뀔 때만** 갱신한다. duck 중에 현재 값을 기준으로 잡으면 -24 dB까지 내려간다.
- 안내 종료 후 0.50초에 복귀. 최소 유지 1.0초.

---

## 9. 검증

### 9.1 파일명

```bash
find audio -name '*.ogg' | grep -vE '/(mus|sfx|vox)_[a-z0-9]+(_[a-z0-9]+)*\.ogg$' && echo "NAMING FAIL"
find audio -iname '*.mp3' -o -iname '*.wav' | grep . && echo "FORMAT FAIL"
```

### 9.2 포맷/비트레이트

```bash
for f in $(find audio -name '*.ogg'); do
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=codec_name,sample_rate,channels,bit_rate \
    -of csv=p=0 "$f" | awk -F, -v n="$f" '{
      if ($1!="vorbis") print "CODEC FAIL", n;
      if ($2!="44100") print "SR FAIL", n;
      if ($4<118000 || $4>138000) print "BITRATE FAIL", n;
    }'
done
```

### 9.3 루프

```bash
# 루프 10회 렌더 후 앞/뒤 파형 비교 (클릭 탐지)
ffmpeg -stream_loop 9 -i mus_btl_calm.ogg -t 30 -af astats=metadata=1 -f null -
```

- 청취 테스트가 최종 판정. 30회 루프에서 클릭 0건.
- 3스템 동시 재생에서 위상 드리프트 < 50 ms.

### 9.4 임포트 파라미터

```bash
grep -H -E '^(loop|loop_offset|bar_beats|beat_count|bpm)=' audio/music/battle/*.import
```

- 전투 3종의 `loop_offset`이 모두 `7.5`인지 확인.
- `beat_count=384` (96마디 × 4박). 96이 아니다.

---

## 10. 자주 하는 실수

| 증상 | 원인 | 해결 |
|---|---|---|
| 루프 시작에서 인트로가 다시 들림 | `loop_offset=0` | 7.5로 설정 |
| 루프 클릭 | 파일 끝을 페이드아웃 | 하드 컷 + 5 ms 이하 페이드 |
| 3레이어 위상 어긋남 | 길이/마디 수 불일치 | 180.000초/96마디 통일 |
| 차량에서 저역만 웅웅 | 40 Hz 이하 정보 | HPF 45 Hz, 120 Hz 모노 |
| 내비 안내 후 음악이 안 돌아옴 | 현재 볼륨 기준으로 duck | 저장된 base 값 사용 |
| UI가 너무 큼 | UI 버스가 Master 직결 | `UI` 버스 -2 dB 확인 |
| 승리 음악과 스팅어 겹침 | M05 + `sfx_res_victory` 동시 | M05 0.3초 페이드아웃 후 스팅어 |
| 임포트 후 소리 안 남 | `loop=true`인데 `play()` 안 함 | `autoplay=false`면 명시적 재생 |
| 파일명 대소문자로 로드 실패 | Android는 대소문자 구분 | 전부 소문자 |
