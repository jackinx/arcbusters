# ArcBusters VFX SHADERS

> 대상: Godot 4.7.2 `canvas_item` 셰이더 (Mobile/GLES3, Forward+)
> 이 문서는 **슈도코드**다. 그대로 복사해 컴파일하는 최종 코드가 아니라, 구현자가 Godot 문법으로 옮길 때의 계약(유니폼 이름, 수식, LOD 분기)을 고정한다.
> 공통: `shader_type canvas_item;` · `render_mode unshaded;` · 색 유니폼은 `source_color` · 텍스처는 아틀라스가 아닌 단일 채널 마스크/노이즈 사용.

## 0. 공통 규약

| 항목 | 규칙 | 이유 |
|---|---|---|
| 블렌드 | 발광 = `blend_add`, 표면/먼지 = `blend_mix`, 그림자 = `blend_mul` | 볼드 카툰의 평면 색면 유지 |
| 좌표 | 셰이더는 **쿼드 로컬 UV(0..1)** 기준. 월드 좌표를 직접 받지 않는다 | 머티리얼 재사용/배칭 |
| 시간 | `TIME` 직접 사용. 단, T0는 `floor(TIME * 15.0) / 15.0`로 15Hz 양자화 | 30fps에서 미세 진동/플리커 방지 |
| AA | T1/T2는 `fwidth`, T0는 고정 1.5px | GLES3 저사양 비용 절감 |
| 화면 텍스처 | T0 사용 금지. T2만 `hint_screen_texture` 왜곡 패스 | 차량 GPU/대역폭 |
| 해상도 | 쿼드는 실제 화면 크기에 맞춰 타이트하게. 풀스크린 쿼드 금지 | 오버드로 |
| 정밀도 | 모바일은 `mediump` 감각으로 작성. 큰 월드 좌표를 UV로 정규화 | 정밀도 아티팩트 방지 |
| 색 공간 | `source_color` 유니폼은 sRGB→linear 자동 변환. 셰이더 내부에서 감마 조작 금지 | Godot 파이프라인 일관성 |

**티어 LOD 파라미터:**

| 파라미터 | T0 | T1 | T2 |
|---|---:|---:|---:|
| `octaves` (용암 fbm) | 2 | 3 | 4 |
| `warp_amount` | 0.0 | 0.15 | 0.30 |
| `use_derivatives` (fwidth) | 0 | 1 | 1 |
| `chroma` (EMP 색수차) | 0.0 | 0.01 | 0.02 |
| `screen_distort` | 0 | 0 | 1 |
| `aa_px` | 1.5 | 1.0 | 0.75 |

---

## 1. 시그니처 #1 — EMP 링 펄스 (`emp_ring.gdshader`)

**용도:** T-02 EMP 링, 필요 시 테슬라 2차 아크의 충격 링.
**실루엣:** 이중 링(외곽 충격파 + 내부 잔류 링) + 노이즈로 거친 가장자리. 단일 펄스, 스트로브 없음.
**블렌드:** `blend_add`. **T0:** `chroma=0`, `fwidth` 대신 고정 AA, 노이즈 1회 샘플.

### 1.1 유니폼 계약

| 이름 | 타입 | 기본값 | 설명 |
|---|---|---|---|
| `quad_size` | `vec2` | `(512,512)` | 쿼드 px 크기. `UV`를 중심 기준 px로 변환 |
| `progress` | `float` | 0 | 0→1. `EffectManager`가 수명에 맞춰 구동 |
| `radius_start` | `float` | 8 | 시작 반경 px |
| `radius_end` | `float` | 240 | 최대 반경 px (EMP 실제 반경과 일치) |
| `thickness` | `float` | 10 | 링 두께 px |
| `core_color` | `vec4(source_color)` | `#E8FBFF` | 링 중심 |
| `edge_color` | `vec4(source_color)` | `#4DD8FF` | 링 외곽 |
| `noise_tex` | `sampler2D` | white | 64×64 R-noise, repeat |
| `noise_strength` | `float` | 0.35 | 가장자리 거칠기 |
| `chroma` | `float` | 0.02 | T2 색수차. T0=0 |
| `inner_ring` | `float` | 0.72 | 내부 링 반경 비율 |
| `fade_power` | `float` | 1.6 | 끝 페이드 곡선 |

### 1.2 슈도코드

```glsl
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2  quad_size       = vec2(512.0, 512.0);
uniform float progress        : hint_range(0.0, 1.0) = 0.0;
uniform float radius_start    = 8.0;
uniform float radius_end      = 240.0;
uniform float thickness       = 10.0;
uniform vec4  core_color      : source_color = vec4(0.91, 0.98, 1.00, 1.0);
uniform vec4  edge_color      : source_color = vec4(0.30, 0.85, 1.00, 1.0);
uniform sampler2D noise_tex   : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_strength  = 0.35;
uniform float chroma          = 0.02;
uniform float inner_ring      = 0.72;
uniform float fade_power      = 1.6;
uniform float aa_px           = 1.0;   // T0: 1.5

float ease_out_cubic(float x) {
    return 1.0 - pow(1.0 - x, 3.0);
}

// 링 하나를 그리는 헬퍼: 반경 r, 두께 t, 강도 gain
float ring_mask(float r, float radius, float t, float aa) {
    return 1.0 - smoothstep(t * 0.5, t * 0.5 + aa, abs(r - radius));
}

void fragment() {
    vec2  p    = (UV - 0.5) * quad_size;      // 중심 기준 px
    float r    = length(p);
    float t    = ease_out_cubic(progress);
    float radius = mix(radius_start, radius_end, t);

    // 1) 외곽 충격파
    float aa   = max(1.0, aa_px);
    float band = ring_mask(r, radius, thickness, aa);

    // 2) 각도 기반 노이즈로 가장자리를 거칠게 (불꽃/전기 느낌)
    float ang  = atan(p.y, p.x);
    vec2  nuv  = vec2(ang / 6.2831853 + 0.5, r / max(radius_end, 1.0));
    float n    = texture(noise_tex, nuv * vec2(3.0, 1.0) + vec2(TIME * 0.15, 0.0)).r;
    float ragged = mix(1.0, smoothstep(0.15, 0.85, n), noise_strength);
    band *= ragged;

    // 3) 색: 중심은 밝게, 외곽은 시안
    vec3 col = mix(edge_color.rgb, core_color.rgb, pow(band, 1.5));
    float a  = band;

    // 4) T2 색수차: R/B 채널을 반경 방향으로 살짝 분리 (T0/T1은 chroma=0)
    float band_r = ring_mask(r, radius * (1.0 + chroma), thickness, aa);
    float band_b = ring_mask(r, radius * (1.0 - chroma), thickness, aa);
    col.r += band_r * 0.25;
    col.b += band_b * 0.25;
    a     += (band_r + band_b) * 0.10;

    // 5) 내부 잔류 링 (빠르게 사라짐)
    float r2    = radius * inner_ring;
    float band2 = ring_mask(r, r2, thickness * 0.6, aa) * 0.35 * (1.0 - t);
    col += edge_color.rgb * band2;
    a   += band2 * 0.5;

    // 6) 끝 페이드 + 알파 클램프
    a *= pow(1.0 - t, fade_power);
    COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
```

### 1.3 구현 노트

- `radius_end`는 **코어 EMP 반경과 일치**시킨다. 연출 링이 실제 판정 반경보다 크면 오해를 준다.
- 단일 펄스: `progress`는 0→1 한 번만. 반복 루프 금지(3Hz 규칙).
- T0는 `noise_strength=0.2`, `chroma=0`, `aa_px=1.5`. 노이즈 텍스처가 없으면 `1.0` 상수로 대체.
- 링이 화면 밖으로 나가도 쿼드는 `radius_end`에 맞춰 타이트하게. 풀스크린 쿼드 금지.
- `COLOR`는 가산 블렌드이므로 알파보다 RGB 강도가 중요. 과도한 흰색(1,1,1)은 블룸에서 번짐 → `core_color`를 `#E8FBFF`로 제한.

---

## 2. 시그니처 #2 — 에너지 방벽 육각 (`hex_barrier.gdshader`)

**용도:** B-02 바스티온 에너지 방벽. 흙벽 위에 덧씌우는 육각 격자 + 채움.
**실루엣:** 육각 셀 외곽선 + 상단/하단 페이드 + 충격 지점 리플. T0에서도 격자 1겹은 유지.
**블렌드:** 기본 채움은 `blend_mix`, 라인 오버레이는 `blend_add`(T1/T2). T0는 단일 `blend_mix`에 밝은 라인.

### 2.1 유니폼 계약

| 이름 | 타입 | 기본값 | 설명 |
|---|---|---|---|
| `quad_size` | `vec2` | `(256,512)` | 벽 쿼드 px |
| `hex_radius` | `float` | 28 | 육각 셀 반경 px |
| `line_width` | `float` | 2.0 | 라인 두께 px (T0 3.0) |
| `line_color` | `vec4(source_color)` | `#A7E8FF` | 육각 라인 |
| `fill_color` | `vec4(source_color)` | `#4DA3FF` | 내부 채움 |
| `fill_alpha` | `float` | 0.12 | 채움 알파 |
| `pulse_speed` | `float` | 0.6 | 스캔 펄스 Hz (≤1Hz) |
| `pulse_width` | `float` | 0.08 | 펄스 폭 |
| `hit_pos` | `vec2` | `(0.5,0.5)` | 충격 UV |
| `hit_time` | `float` | 0 | 0→1, 충격 후 감쇠 |
| `wall_uv` | `vec4` | `(0,0,1,1)` | 벽이 차지하는 UV 영역(높이 트윈) |
| `damage` | `float` | 0 | 0..1, 피해에 따라 라인 색 이동 |
| `aa_px` | `float` | 1.0 | T0 1.5 |

### 2.2 슈도코드

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2  quad_size    = vec2(256.0, 512.0);
uniform float hex_radius   = 28.0;
uniform float line_width   = 2.0;
uniform vec4  line_color   : source_color = vec4(0.65, 0.91, 1.00, 1.0);
uniform vec4  fill_color   : source_color = vec4(0.30, 0.64, 1.00, 1.0);
uniform float fill_alpha   = 0.12;
uniform float pulse_speed  = 0.6;
uniform float pulse_width  = 0.08;
uniform vec2  hit_pos      = vec2(0.5, 0.5);
uniform float hit_time     = 0.0;
uniform vec4  wall_uv      = vec4(0.0, 0.0, 1.0, 1.0);
uniform float damage       = 0.0;
uniform float aa_px        = 1.0;

// 평면 상단(flat-top) 육각 타일링의 셀 로컬 좌표.
// p: 픽셀 좌표, r: 셀 반경. 반환: 셀 중심 기준 로컬 좌표.
vec2 hex_cell(vec2 p, float r) {
    vec2 s = vec2(1.7320508, 3.0) * r;          // 두 열 간격
    vec2 a = mod(p, s) - s * 0.5;
    vec2 b = mod(p - vec2(s.x * 0.5, 0.0), s) - s * 0.5;
    return dot(a, a) < dot(b, b) ? a : b;
}

// 육각 경계까지의 근사 거리(apothem 기준). 셀 로컬 좌표.
float hex_dist(vec2 p) {
    p = abs(p);
    return max(dot(p, vec2(0.8660254, 0.5)), p.y);
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void fragment() {
    // 1) 벽 영역 마스크: 벽이 솟아오르는 동안 아래에서 위로 클립
    float wall_top    = wall_uv.y;
    float wall_bottom = wall_uv.w;
    float in_wall     = step(wall_top, UV.y) * step(UV.y, wall_bottom);
    vec2  local_uv    = vec2(UV.x, (UV.y - wall_top) / max(wall_bottom - wall_top, 0.001));

    // 2) 육각 셀
    vec2  p    = (local_uv - 0.5) * quad_size;
    vec2  cell = hex_cell(p, hex_radius);
    float d    = hex_dist(cell);
    float aa   = max(0.75, aa_px);

    // 3) 라인: 셀 경계 근처 (d가 경계에 가까울수록 1)
    float line = smoothstep(hex_radius - line_width - aa,
                            hex_radius - line_width + aa, d)
               * (1.0 - smoothstep(hex_radius - aa, hex_radius + aa, d));

    // 4) 채움: 셀 내부, 낮은 알파. 셀마다 미세한 밝기 변화
    float cell_id   = hash21(floor(p / hex_radius));
    float fill      = (1.0 - smoothstep(hex_radius - line_width, hex_radius, d));
    float fill_mod  = 0.85 + 0.15 * cell_id;
    vec3  fill_rgb  = fill_color.rgb * fill_mod;

    // 5) 스캔 펄스: 위→아래 1Hz 이하
    float scan      = fract(TIME * pulse_speed);
    float pulse     = 1.0 - smoothstep(0.0, pulse_width, abs(local_uv.y - scan));
    pulse          *= 0.35;

    // 6) 충격 리플: 맞은 지점에서 퍼지는 링
    float hit_r     = length((UV - hit_pos) * vec2(quad_size.x / quad_size.y, 1.0));
    float ripple    = (1.0 - smoothstep(0.02, 0.06, abs(hit_r - hit_time * 0.55)))
                    * (1.0 - hit_time) * 0.9;

    // 7) 피해도에 따라 라인을 주황→백색으로
    vec3 line_rgb   = mix(line_color.rgb, vec3(1.0, 0.55, 0.25), damage * 0.6);

    // 8) 합성
    vec3  col = mix(fill_rgb, line_rgb, line);
    col      += line_rgb * pulse * line;
    col      += vec3(1.0) * ripple;
    float a   = in_wall * (fill * fill_alpha * fill_mod + line * 0.9 + ripple);

    // 9) 상하단 소프트 페이드 (벽 실루엣 유지)
    float vfade = smoothstep(0.0, 0.04, local_uv.y) * (1.0 - smoothstep(0.96, 1.0, local_uv.y));
    a *= vfade;

    COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
```

### 2.3 구현 노트

- **T0:** `line_width=3.0`, `aa_px=1.5`, `pulse_speed=0.5`, 채움 없이 라인만(가독성). `fwidth` 사용 금지.
- **T1/T2:** 라인 패스를 별도 `ShaderMaterial`(`blend_add`)로 분리하면 채움과 발광을 동시에 얻는다. T2는 `pulse`에 약한 색수차 추가 가능.
- 육각 스캔은 **1Hz 이하**. `pulse_speed`를 1.0 초과로 올리지 않는다(광과민).
- `wall_uv`는 벽 높이 트윈에 맞춰 매 프레임 갱신. 셰이더가 벽을 직접 키우지 않는다.
- `hit_pos`/`hit_time`은 피격 이벤트에서만 갱신. 피격이 없으면 `hit_time=1`.
- 셀 크기는 화면 해상도와 무관하게 **px 고정**. T0에서 28px, T1 32px, T2 36px 권장(가독성).
- `line` 계산이 이중 smoothstep으로 복잡하다. 구현 시 `abs(d - (hex_radius - line_width*0.5))` 기반 한 줄로 단순화해도 된다. 핵심은 **경계 2~3px 라인**과 **셀 내부 낮은 알파 채움**.
- `hex_cell`/`hex_dist`는 셀 반경 스케일 보정이 필요할 수 있다. 28px 셀 기준으로 시각 검수하며 상수를 맞춘다(수식 자체보다 "육각 1겹 + 2~3px 라인"이 계약).

---

## 3. 시그니처 #3 — 용암 흐름 (`lava_flow.gdshader`)

**용도:** V-01 용암 지대의 표면. 지형 높이맵을 따라가는 메시 스트립에 적용.
**실루엣:** 검붉은 크러스트 + 밝은 균열 + 느린 거품. 지속 루프, 3Hz 이상 점멸 없음.
**블렌드:** 표면은 `blend_mix`(불투명에 가까운 크러스트), 균열 발광은 같은 셰이더의 밝은 색 + T1/T2 블룸. T2는 별도 가산 글로우 패스.

### 3.1 유니폼 계약

| 이름 | 타입 | 기본값 | 설명 |
|---|---|---|---|
| `zone_uv` | `vec4` | `(0,0,1,1)` | 지형 메시 UV 영역 |
| `scale` | `float` | 6.0 | 노이즈 스케일 |
| `flow_dir` | `vec2` | `(1,0)` | 흐름 방향 |
| `flow_speed` | `float` | 0.035 | 흐름 속도 |
| `octaves` | `int` | 3 | T0 2 / T1 3 / T2 4 |
| `warp_amount` | `float` | 0.15 | T0 0 / T1 0.15 / T2 0.30 |
| `hot_color` | `vec4(source_color)` | `#FFD24A` | 균열 코어 |
| `mid_color` | `vec4(source_color)` | `#FF3D0A` | 용암 중간 |
| `crust_color` | `vec4(source_color)` | `#5A0F00` | 크러스트 |
| `crust_alpha` | `float` | 0.85 | 크러스트 불투명도 |
| `bubble_density` | `float` | 0.35 | 거품 밀도 |
| `edge_softness` | `float` | 0.08 | 가장자리 페이드 |
| `time_quant` | `float` | 1.0 | T0 15Hz 양자화 값 |
| `emissive_gain` | `float` | 1.0 | T2 가산 패스 강도 |

### 3.2 슈도코드

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec4  zone_uv       = vec4(0.0, 0.0, 1.0, 1.0);
uniform float scale         = 6.0;
uniform vec2  flow_dir      = vec2(1.0, 0.0);
uniform float flow_speed    = 0.035;
uniform int   octaves       = 3;      // T0=2, T1=3, T2=4
uniform float warp_amount   = 0.15;   // T0=0, T1=0.15, T2=0.30
uniform vec4  hot_color     : source_color = vec4(1.00, 0.82, 0.29, 1.0);
uniform vec4  mid_color     : source_color = vec4(1.00, 0.24, 0.04, 1.0);
uniform vec4  crust_color   : source_color = vec4(0.35, 0.06, 0.00, 1.0);
uniform float crust_alpha   = 0.85;
uniform float bubble_density = 0.35;
uniform float edge_softness = 0.08;
uniform float time_quant    = 1.0;    // T0=15.0 -> 15Hz
uniform float emissive_gain = 1.0;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);      // smoothstep 보간
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int oct) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        if (i >= oct) break;
        v += a * vnoise(p);
        p = p * 2.03 + vec2(17.1, 9.2);
        a *= 0.5;
    }
    return v;
}

void fragment() {
    // 0) T0 15Hz 양자화: TIME을 계단식으로
    float t = floor(TIME * time_quant) / time_quant;

    // 1) 지형 메시 UV를 존 영역으로 정규화
    vec2 uv = (UV - zone_uv.xy) / max(zone_uv.zw - zone_uv.xy, vec2(0.001));
    uv *= scale;
    uv += flow_dir * t * flow_speed;

    // 2) 도메인 워프 (T1/T2). T0는 warp_amount=0
    vec2 warp = vec2(
        fbm(uv + vec2(0.0, 1.7), octaves),
        fbm(uv + vec2(5.2, 0.0), octaves)
    ) - 0.5;
    uv += warp * warp_amount;

    // 3) 용암 표면 노이즈
    float n     = fbm(uv, octaves);
    float heat  = smoothstep(0.35, 0.78, n);
    float crack = 1.0 - smoothstep(0.03, 0.12, abs(n - 0.52));
    float crust = smoothstep(0.56, 0.82, fbm(uv * 1.7 + 3.1, octaves));

    // 4) 색 램프: 크러스트 → 중간 → 균열 코어
    vec3 col = mix(mid_color.rgb, hot_color.rgb, heat);
    col = mix(col, crust_color.rgb, crust * crust_alpha);
    col = mix(col, hot_color.rgb, crack * (1.0 - crust * 0.5));

    // 5) 거품: 셀 해시 + 시간. T0는 2레이어로 축소
    vec2  cell  = floor(uv * 8.0);
    float h     = hash21(cell + floor(t * 0.5));
    float bub   = smoothstep(bubble_density, 0.0,
                             length(fract(uv * 8.0) - 0.5) - h * 0.22);
    col += hot_color.rgb * bub * 0.6;

    // 6) 가장자리 마스크: 존 경계를 노이즈로 흔들어 딱딱한 사각형 금지
    float edge_n = fbm(uv * 0.5, 2);
    float mask   = smoothstep(0.0, edge_softness,
                              min(min(uv.x, scale - uv.x), min(uv.y, scale - uv.y)) + edge_n * 0.04);

    // 7) 알파: 크러스트는 불투명, 균열은 밝게
    float alpha = mask * mix(crust_alpha, 1.0, crack * 0.5);

    // 8) T2 가산 글로우 패스는 emissive_gain으로 별도 머티리얼에서 사용
    col *= emissive_gain;

    COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}
```

### 3.3 구현 노트

- **메시:** 지형 높이맵 위에 32~64px 두께의 스트립 메시. 풀스크린 쿼드 금지. UV는 존 로컬.
- **T0:** `octaves=2`, `warp_amount=0`, `time_quant=15.0`, `bubble_density=0.25`. `fbm` 2회 호출로 끝낸다.
- **T1:** `octaves=3`, `warp_amount=0.15`, `time_quant=30.0`.
- **T2:** `octaves=4`, `warp_amount=0.30`, `time_quant=60.0`, 별도 가산 패스 `emissive_gain=1.4`. 히트 왜곡은 `screen_texture` 패스를 용암 상단에만 얇게.
- **점멸 금지:** 거품은 0.5Hz, 균열은 정적에 가깝게. `sin(TIME*10)` 같은 빠른 명멸 금지.
- **색:** 크러스트가 화면의 60% 이상을 차지해 어두운 덩어리로 보이지 않게, `crust_alpha`를 0.85 이하로. T0는 0.75.
- **성능:** 픽셀당 `fbm` 호출 3회(워프 2 + 표면 1). T0는 워프를 끄고 표면 1회 + 크러스트 1회.

---

## 4. EffectManager 연동

```gdscript
# VFX는 코어를 모른다. 이벤트/결과만 받는다.
class EffectManager:
    func play_shot(result: ShotResult) -> void:
        var scale := clampf(float(result.duration_ms) / authored_ms(result), 0.5, 1.5)
        _timeline.play(result, scale)   # 클라 이벤트 버스가 ShotResult를 이펙트 타임라인으로 변환

    func spawn_emp(e: ActiveEffect) -> void:
        var m := emp_material.duplicate()
        m.set_shader_parameter("radius_end", Fx.to_px(e.r_fx))
        m.set_shader_parameter("progress", 0.0)
        _tween_progress(m, 0.0, 1.0, 600.0)   # 600ms 단일 펄스
```

| 셰이더 | 갱신 파라미터 | 주기 |
|---|---|---|
| `emp_ring` | `progress` | 0→1, 600ms, 1회 |
| `hex_barrier` | `wall_uv`, `hit_time`, `damage`, `pulse` | 벽 높이 트윈 / 피격 시 |
| `lava_flow` | `zone_uv`, `TIME` 기반 | 지속, `ttl` 만료 200ms 전 페이드 |

**금지:** 셰이더가 `WorldState`를 읽거나 판정 반경을 임의로 바꾸는 것. 모든 반경/높이/ttl은 이벤트 페이로드에서 온다.
