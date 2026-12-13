# 02. 슈도코드 (구현 전 계약)

> 구현자는 이 문서만 보고 코드를 쓸 수 있어야 한다. 여기 있는 시그니처와 상수 이름을 그대로 쓴다.
> 표기: `Fx` = int(실수 × 1000). 각도는 `deg_fx`(도 ×1000), 파워는 `pct_fx`(0~100 ×1000).

---

## 0. 데이터 모델

```gdscript
# 값 객체. 모두 불변(수정 대신 복사본 반환)
class UnitState:
    id: int              # 0..5
    team: int            # 0=blue, 1=red
    x_fx, y_fx: int      # 발사 원점(지형 위)
    hp: int              # 0..UNIT_HP
    unit_def: int        # 6종 인덱스
    cooldown: int        # 턴 단위

class BaseState:
    team: int
    x_fx: int
    hp: int              # 0..BASE_HP

class ActiveEffect:      # 용암 지대, 에너지 벽, EMP
    kind: int
    x_fx, y_fx, r_fx: int
    ttl_turns: int
    owner_team: int
    payload: Dictionary   # kind별 (dps, height 등)

class WorldState:
    mode: int            # 0=1v1, 1=2v2, 2=3v3
    width_fx, height_fx: int
    terrain: HeightMap
    units: Array[UnitState]
    bases: Array[BaseState]
    wind_fx: int         # -10..+10 (×1000)
    turn_index: int      # 0부터
    turn_owner: int      # 유닛 id
    rng_state: int       # 결정적 난수 상태
    effects: Array[ActiveEffect]
    phase: int           # 0=WAITING 1=PICK 2=AIM 3=RESOLVE 4=ENDED
    winner: int          # -1 없음, 0/1 팀, 2=무승부

class ShotInput:
    actor: int           # 유닛 id
    angle_fx: int        # 0..90_000
    power_fx: int        # 0..100_000
    item: int            # -1 없음
    client_turn: int     # 중복 제출 방지

class DamageEvent:
    target_kind: int     # 0=unit 1=base
    target_id: int
    amount: int
    source_team: int
    friendly: bool

class ShotResult:
    shot: ShotInput
    trajectory_hash: int
    impacts: Array[Dictionary]    # {x_fx,y_fx,terrain_delta}
    damage: Array[DamageEvent]
    effects_added: Array[ActiveEffect]
    terrain_after_hash: int
    duration_ms: int
```

---

## 1. M0 — fx.gd

```gdscript
const SCALE := 1000
const HALF := 500

static func of(v: float) -> int:
    return int(round(v * SCALE))          # 경계에서만 호출

static func mul(a: int, b: int) -> int:
    # round-half-away-from-zero. GDScript int 나눗셈은 0쪽 절단이므로 직접 처리
    if a == 0 or b == 0: return 0
    var p := a * b
    var neg := (p < 0) != (b < 0) == false  # (주의: 부호는 p의 부호로 판단)
    var sign := 1 if p >= 0 else -1
    return int((abs(p) + HALF) / SCALE) * sign

static func div(a: int, b: int) -> int:
    assert(b != 0)
    var sign := 1 if (a >= 0) == (b >= 0) else -1
    return int((abs(a) * SCALE + abs(b) / 2) / abs(b)) * sign

static func sqrt(a: int) -> int:
    # Fx.sqrt(x) = isqrt(x * SCALE)
    if a <= 0: return 0
    var n := a * SCALE
    var x := n
    var y := (x + 1) / 2
    while y < x:
        x = y
        y = (x + n / x) / 2
    return x

# 0.5° 간격 LUT (181개). 빌드 스크립트로 생성해 data/trig.json 에 커밋.
static func cos_deg(deg_fx: int) -> int:  # deg 0..90
static func sin_deg(deg_fx: int) -> int:
```

**골든벡터:** `tests/golden/fx_sqrt.json` (0~1e6, 1000개), `trig.json`.

## 2. M0 — rng.gd (xorshift32)

```gdscript
class DetRng:
    const MASK32 := 0xFFFFFFFF
    const WARMUP := 8
    var state: int
    func _init(seed: int = 1):
        state = seed & MASK32
        if state == 0: state = 0x9E3779B9           # 0 은 고정점
        for i in WARMUP: next_u32()
    func next_u32() -> int:
        var x := state
        x = (x ^ ((x << 13) & MASK32)) & MASK32
        x = (x ^ (x >> 17)) & MASK32
        x = (x ^ ((x << 5) & MASK32)) & MASK32
        state = x
        return x
    func range_fx(lo: int, hi: int) -> int:          # [lo, hi)
        if hi <= lo: return lo
        return lo + int((next_u32() * (hi - lo)) / 4294967296)
    func gaussian_fx(sigma: int) -> int:             # Box-Muller, 결정적
```

> xorshift32 는 모든 단계를 32bit 마스킹하므로 GDScript int64 wrap 에 의존하지 않고 파이썬 생성기·서버와 같은 값을 낸다. 골든: `tests/golden/rng_seed42.json` (T0.03).

## 3. M0 — codec.gd

```gdscript
# 정규 바이트: 버전(1) + 필드 순서 고정 + little-endian varint
func encode_world(w: WorldState) -> PackedByteArray
func decode_world(b: PackedByteArray) -> WorldState
func encode_shot(s: ShotInput) -> PackedByteArray
func fnv1a32(bytes: PackedByteArray) -> int      # state_hash / trajectory_hash. offset 2166136261, prime 16777619, 각 단계 & 0xFFFFFFFF
```

규칙: Dictionary는 키 정렬 후 기록. 배열 순서는 의미 있음(정렬 금지).

## 4. M2 — terrain.gd

```gdscript
class HeightMap:
    const STEP := 8                     # px
    const BASE_FLOOR := 620_000         # 이보다 깊게 못 파임 (Fx)
    var h: PackedInt32Array             # 지표면 y (Fx). 작을수록 높음
    var walls: Array[Dictionary]        # {x,w,h_y,ttl}

    func height_at(x_fx: int) -> int:
        var i := clampi(x_fx / (STEP*1000), 0, h.size()-1)
        return h[i]                      # 선형 보간 없음(결정성 우선)

    func carve(cx_fx: int, r_fx: int, depth_fx: int) -> int:
        var changed := 0
        var i0 := floor_div(cx_fx - r_fx, STEP*1000)
        var i1 := ceil_div(cx_fx + r_fx, STEP*1000)
        for i in range(max(0,i0), min(h.size()-1,i1)+1):
            var dx_fx := abs(i*STEP*1000 - cx_fx)
            if dx_fx >= r_fx: continue
            # 원형 프로파일: d = depth * (1 - (dx/r)^2)
            var t := Fx.div(dx_fx, r_fx)
            var d := Fx.mul(depth_fx, Fx.SCALE - Fx.mul(t, t))
            var nh := min(h[i] + d, BASE_FLOOR)     # ← 기반부 불변
            changed += abs(nh - h[i])
            h[i] = nh
        return changed

    func apply_wall(x_fx, w_fx, height_fx, ttl): ...
    func tick_turn() -> void:  # wall ttl 감소, 만료 제거
    func hash() -> int:
        return fnv1a32(h.to_byte_array())
```

**불변식:** `h[i] ∈ [MIN_H, BASE_FLOOR]`. 파기는 단조(깊어지기만) — T2.01/T2.03의 근거.

## 5. M1 — ballistics.gd

```gdscript
const GRAVITY := 900_000            # Fx px/s²
const POWER_MAX_SPEED := 1_100_000  # Fx px/s at 100%
const DT_MS := 8                    # 0.008s
const PROJ_R := 6_000
const TERRAIN_EPS := 500

func simulate(shot: ShotInput, w: WorldState, cfg, rng: DetRng) -> ShotResult:
    var unit := w.units[shot.actor]
    var ud := cfg.units[unit.unit_def]
    var angle := clampi(shot.angle_fx, 0, 90_000)
    var power := clampi(shot.power_fx, 0, 100_000)
    var v := Fx.div(Fx.mul(power, POWER_MAX_SPEED), 100_000)
    var vx := Fx.mul(v, Fx.cos_deg(angle))
    var vy := -Fx.mul(v, Fx.sin_deg(angle))        # y는 아래가 +
    var wind_k := ud.wind_coeff                     # 1.0 / 1.5 / 0.4
    var ax := Fx.mul(Fx.mul(w.wind_fx, WIND_K), wind_k)
    var pos := Vector2i(unit.x_fx, unit.y_fx - 20_000)  # 포구 높이
    var t := 0
    var impacts := []
    while t < MAX_FLIGHT_MS (12_000):
        # 1스텝을 1px 이하로 세분화해 터널링 방지
        var steps := max(1, int(max(abs(vx), abs(vy)) * DT_MS / 1000 / 1000))
        for s in steps:
            vx += Fx.mul(ax, DT_MS/1000/steps)      # 정수 ms로 계산
            vy += Fx.mul(GRAVITY, DT_MS/1000/steps)
            var nx := pos.x + Fx.mul(vx, dt)
            var ny := pos.y + Fx.mul(vy, dt)
            if out_of_bounds(nx, w): return miss(...)
            if ny + PROJ_R >= w.terrain.height_at(nx) or wall_hit(nx, ny):
                return resolve_impact(...)
            pos = Vector2i(nx, ny)
        t += DT_MS
    return miss(...)     # 하늘로 사라짐

func resolve_impact(pos, shooter_team, w, cfg) -> ShotResult:
    # 1) 지형 파괴
    w.terrain.carve(pos.x, ud.crater_r, ud.crater_depth)
    # 2) 범위 피해 (선형 감쇠)
    for target in w.units + w.bases:
        var d := dist(pos, target.pos)
        if d >= ud.splash_r: continue
        var dmg := Fx.mul(ud.base_damage, Fx.SCALE - Fx.div(d, ud.splash_r))
        if target.team == shooter_team: dmg = dmg / 2      # 아군 오사 50%, 내림
        damage.append(...)
    # 3) 유닛 스킬 훅
    ud.ability.on_impact(ctx, result)
```

**핵심:** `simulate()` 는 `WorldState` 를 **복사해서** 만지고 결과만 반환한다. 상태 변경은 `MatchState.apply()` 한 곳.

## 6. M3 — abilities (유닛 6종)

```gdscript
class Ability:
    func modify_wind_coeff(base: int) -> int            # 제피르 1.5, 몰디 0.4
    func modify_projectiles(n: int) -> int              # 피닉스 3
    func on_before_shot(ctx) -> void
    func on_impact(ctx, result: ShotResult) -> void
    func on_turn_start(ctx, w: WorldState) -> void      # 용암 틱
```

| 유닛 | 훅 사용 |
|---|---|
| 볼케이노 | `on_impact`: crater_r ×1.6, `effects_added` 에 용암(tll 2턴, 턴 시작 피해) |
| 제피르 | `modify_wind_coeff`=1.5, `on_impact`: 정점 고도 ≥ 기준이면 피해 ×1.25 |
| 몰디 | `modify_wind_coeff`=0.4, `on_impact`: 관통 깊이 D까지 지형 무시(충돌 검사에서 `penetration_left` 차감) |
| 테슬라 | `on_impact`: 반경 R 내 최근접 적 1기 추가 피해 ×0.6, `effects_added` EMP(대상 아이템 1턴 봉인) |
| 바스티온 | `on_impact`: 지형 파괴 대신 `terrain.apply_wall(h=180px, ttl=3)` |
| 피닉스 | `modify_projectiles`=3, 각 발 각도 ±4°, **총 피해 상한 = 단일샷 ×1.2** (가드) |

**밸런스 가드:** 피닉스 총 피해 상한은 테스트(T3.12)가 강제한다. 데이터로 상한을 올리면 테스트가 깨진다.

## 7. M4 — match_state.gd

```gdscript
enum Phase { WAITING, PICK, AIM, RESOLVE, ENDED }

func submit(shot: ShotInput, now_ms: int) -> Dictionary:
    if phase != AIM:                    return err("ERR_PHASE")
    if shot.actor != turn_owner:        return err("ERR_NOT_YOUR_TURN")
    if shot.client_turn != turn_index:  return err("ERR_STALE_TURN")
    if shot.item >= 0:
        if mode_is_ranked():            return err("ERR_ITEM_RANKED")
        if items_this_turn >= 1:        return err("ERR_ITEM_TURN_CAP")
        if items_this_match >= 2:       return err("ERR_ITEM_MATCH_CAP")
    if not (0 <= shot.angle_fx <= 90_000): return err("ERR_ANGLE")
    if not (0 <= shot.power_fx <= 100_000): return err("ERR_POWER")

    phase = RESOLVE
    var r := Ballistics.simulate(shot, world.duplicate_deep(), cfg, rng)
    var applied := apply(r)               # HP/지형/이펙트 반영, 이벤트 발행
    turn_index += 1
    check_end()                            # 기반 0 / 유닛 전멸 / 30턴 캡
    if phase != ENDED:
        begin_turn(next_actor(), now_ms)
    return ok({events: applied, state_hash: world.hash()})

func begin_turn(actor: int, now_ms: int) -> void:
    phase = AIM
    turn_owner = actor
    turn_deadline_ms = now_ms + TURN_MS[mode]      # 15s / 12s
    grace_used = false
    Ability.on_turn_start_all(world)               # 용암 틱 → 연쇄 사망 가능

func on_first_aim_input(now_ms: int) -> void:
    if grace_used: return
    grace_used = true
    turn_deadline_ms += 3_000

func tick(now_ms: int) -> void:
    if phase == AIM and now_ms >= turn_deadline_ms:
        submit(ShotInput(actor=turn_owner, angle_fx=current_angle, power_fx=25_000, ...))
```

**종료 판정 순서 (결정 D3):**
```
1) 기반 HP 0 인 팀이 있으면 → 그 팀 패배. 양 팀 동시 0 → 무승부
2) 살아있는 유닛 0 인 팀 → 패배
3) turn_index >= 30 → ① 기반 HP% ② 생존 유닛 수 ③ 무승부
```

## 8. M5 — bot_brain.gd

```gdscript
func decide(view: BotView, rng: DetRng) -> BotDecision:
    var delay := rng.range_fx(1500, 4000) // skill 보정
    var target := pick_target(view)                 # 시야 내 적만
    var ideal := solve_ballistic(view, target)      # 아래
    # 오버슈트 → 미세 보정 연출
    var over := ideal.angle_fx + rng.range_fx(-900, 900)
    var final_angle := over - clamp((over - ideal.angle_fx) / 3, -1000, 1000)
    # 실력 오차
    var sigma := SIGMA[band(view.mmr)] * rubberband_mult(view)
    final_angle += rng.gaussian_fx(sigma)
    return BotDecision{ angle_fx: clamp(final_angle, 0, 90_000),
                        power_fx: ideal.power_fx,
                        delay_ms: delay, confidence: ... }

func solve_ballistic(view, target) -> {angle_fx, power_fx}:
    # 1) 바람 무시 해석해: tanθ = (v² − sqrt(v⁴ − g(gx² + 2yv²))) / (gx)  [저각]
    # 2) 실제 sim으로 3회 보정(바람 반영), 각 후보는 파워 3단만 탐색
    # 3) Zephyr는 고각해 선택
```

**성능:** sim 1회 ≈ 0.4ms → 후보 9개 ≈ 4ms. 예산 20ms 내.

**러버밴딩:** 3연속 명중 시 σ ×1.3(상한 2.0), 2연속 미스 시 σ ×0.8(하한 0.5). 팀 단위 아님, 봇 개인 단위.

## 9. M6 — runner (서버 권위)

```gdscript
# 매치 러너: 방 하나 = MatchState 하나. 프로세스당 N방(기본 50).
func handle(msg):
    match msg.t:
        "join":    verify_token(msg.token) → state = MatchState.new(seed)
        "aim":     var r = state.submit(ShotInput(...), now_ms)
                   if r.ok: broadcast({t:"turn", events:r.events, hash:state.hash(), actor:...})
                   else:     unicast({t:"reject", code:r.code})
        "resync":  unicast({t:"snapshot", world: Codec.encode(state.world)})
        "ping":    reply pong
    # 클라가 보낸 damage/result 필드는 존재하지 않는다 (프로토콜에 없음)
```

프로토콜 메시지 화이트리스트: `join, aim, resync, ping, surrender`. 그 외 타입은 드롭+로그.

## 10. M7 — offline ledger

```gdscript
# entry = {seq, session_id, seed, start_ms, dur_ms, result_hash, prev_hash}
func append(entry) -> void:
    var canonical := Codec.encode_ledger_entry(entry)
    entry.mac = HMAC_SHA256(key, entry.prev_hash + canonical)
    entries.append(entry)

func verify_all() -> {ok: bool, reason: String}:
    for i in 1..n:
        if entry[i].prev_hash != entry[i-1].mac: return {false, "CHAIN"}
        if recompute(entry[i]) != entry[i].mac:  return {false, "TAMPER"}
    return {true, ""}

func validate_session(s, server_ctx) -> Reward:
    # ① 체인 ② seed 재실행 결과 해시 대조
    # ③ 시간 정합성: sum(dur) <= elapsed*1.2, dur in [30s, 15min]
    # ④ 상한: min(계산 보상, 일일상한 - 오늘지급)
```

> `HMACContext`(SHA256)는 엔진 클래스지만 **암호 프리미티브 예외**로 `core/ledger` 에서만 허용한다. 물리에는 쓰지 않는다.

---

## 11. 실패 모드 체크리스트 (구현자가 반드시 방어)

| 상황 | 처리 |
|---|---|
| 두 발이 같은 프레임에 지형을 파는가 | 턴제라 불가. 다발(피닉스)은 **순차** 적용 |
| 피해로 유닛이 죽었는데 그 유닛이 턴 주인 | 턴 스킵, 다음 유닛으로 |
| 용암 틱으로 양 팀 동시 사망 | 무승부(D3) |
| 지형이 BASE_FLOOR 까지 파임 | 추가 파기 무시, 크레이터 시각효과만 |
| 발사체가 맵 밖 | miss, 피해 0, 턴 소모 |
| 재접속 중 턴 만료 | 서버 시계 기준 유지, 클라 복귀 시 남은 시간만 |
| 클라 예측이 서버와 다름 | 스냅샷 교체, 클라 예측 폐기 |
