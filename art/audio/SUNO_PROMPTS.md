# ArcBusters — Suno 프롬프트 & 편집 지침

- 모델: Suno Pro (프로토타입 전용)
- 모드: **Custom Mode** 고정 (Style / Lyrics 분리)
- 언어: 프롬프트는 영어. 보컬은 전곡 금지(비언어 보이스는 별도 SFX).
- 목표: 12트랙. 전투 3레이어는 **128 BPM / D minor / 180.000초 / 96마디**로 위상 고정.

> **중요:** Suno는 완성된 게임 스템을 주지 않는다. 아래 프롬프트로 레이어별 레퍼런스를 만들고, 스템 분리(Demucs/UVR5) 후 DAW에서 재편곡·EQ 카빙하는 것이 최종 파이프라인이다. 3개의 풀믹스를 그대로 겹치면 킥 3개, 베이스 3개가 되어 뭉갠다.

---

## 0. 공통 규칙

### 0.1 모든 프롬프트에 들어가는 문구

Style 끝에 붙인다:

```text
instrumental only, no vocals, no lyrics, no humming, no choir, steady tempo,
no tempo changes, no ritardando, no fade-out, dry game-ready mix, 44.1 kHz
```

Exclude Styles:

```text
vocals, singing, choir, humming, spoken word, rap, lyrics, EDM drop, dubstep,
orchestral trailer hits, guitar solo, tempo change, ritardando, fade out,
vinyl crackle, lo-fi hiss, heavy reverb wash
```

Lyrics 필드:

```text
[Instrumental]
[Intro]
[Main Loop]
[Break]
[Main Loop]
[Outro]
```

> `[Instrumental]`만 넣으면 Suno가 보컬을 넣는 경우가 있다. Style의 `instrumental only, no vocals`와 Exclude를 **둘 다** 써야 한다.

### 0.2 BPM·키 검증

Suno는 BPM을 정확히 지키지 않는다. 생성 후 반드시 측정한다.

```bash
# BPM
aubio tempo track.wav

# 키 (Rubber Band KeyFinder)
keyfinder-cli track.wav
```

- 목표 BPM ±0.5 이내: DAW에서 미세 워프(±1% 이내) 허용.
- ±2 BPM 초과: 재생성. 2% 넘는 타임스트레치는 카툰 음색을 망친다.
- 키가 반음 어긋나면 ±1반음 피치 시프트로 교정. 그 이상이면 재생성.

### 0.3 전투 3레이어를 같은 위상으로 만드는 법

1. **CALM을 먼저** 생성해 128 BPM / D minor 기준 테이크를 확정한다.
2. CLASH·CRISIS는 CALM과 **같은 8마디 프레이즈 구조**로 생성한다. 프롬프트에 `same 8-bar phrase grid as a sparse tactical cue`를 넣는다.
3. 세 파일의 첫 다운비트를 샘플 0에 맞춘다. 인트로 4마디(7.500초)를 자르고, 루프 시작을 7.500초로 통일한다.
4. 세 파일 모두 96마디(180.000초)에서 정확히 자른다. 하나라도 1샘플 다르면 루프마다 위상이 어긋난다.
5. DAW에서 3트랙을 동시에 재생하고 30회 루프. 클릭·플램·킥 겹침을 확인한다.

### 0.4 스템 재구성 (레이어별 유지/컷)

Suno 출력 또는 분리 스템을 아래 규칙으로 다시 섞는다.

| 레이어 | 유지 | 컷/제거 |
|---|---|---|
| CALM | 서브 펄스(40–120 Hz), 패드, 플럭, 소프트 킥 | 스네어·브라스·리드 제거. 300–800 Hz -3 dB |
| CLASH | 킥, 스네어, 브라스, 베이스 오스티나토 | 45 Hz 이하 HPF. 패드 -12 dB. 6 kHz 이상 -3 dB |
| CRISIS | 고음 현악, 경보 아르페지오, 스네어 롤, 팀파니(90 Hz HPF) | 킥·저역 베이스 제거(또는 -18 dB). 250 Hz 이하 HPF |

이 카빙이 "수직 믹싱"의 핵심이다. 각 레이어가 주파수 대역을 나눠 가지면 3개를 합쳐도 -18 LUFS에서 깨지지 않는다.

---

## 1. M01 — 전투 CALM

**용도:** 탐색·조준. 180초 루프, 인트로 4마디.
**태그:** `#tactical-cartoon #spy-jazz #128bpm #Dminor #sparse #loopable`

**Style (복사):**

```text
Playful tactical cartoon battle score, 128 BPM, D minor, 4/4, instrumental only, no vocals.
Sparse sneaky groove for a turn-based artillery game: muted pizzicato strings,
rubbery analog synth bass pulse on beats 1 and 3, brushed snare rim, low wooden
marimba, airy glass pad, and one muted kazoo-like brass wink every 8 bars.
Cartoon espionage mood, bouncy but tense, lots of negative space in the midrange
so cannon sound effects can sit on top. Dry close mix, tight controlled low end,
no reverb wash. Strict 8-bar phrase grid, no drum fills at phrase ends, no build-up,
no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:**

```text
vocals, singing, choir, humming, spoken word, rap, lyrics, EDM drop, dubstep,
orchestral trailer hits, guitar solo, tempo change, ritardando, fade out,
vinyl crackle, lo-fi hiss, heavy reverb wash, big drums, cymbal wash
```

**Lyrics:**

```text
[Instrumental]
[Intro]
[Main Loop]
[Break]
[Main Loop]
[Outro]
```

**생성/편집:**
- 3:00 이상 생성. 4:00가 나오면 뒤 1:00은 버린다.
- 0:00–0:07.5(4마디)를 인트로로 유지. 루프 IN = 7.500초.
- 96마디(180.000초)에서 컷. 마지막 마디에 필인·심벌 크래시가 있으면 그 마디를 잘라내고 95마디로 줄인다. 단, 3레이어 모두 같은 마디 수를 유지해야 하므로 **세 파일을 같은 길이로 다시 자른다**.
- 마지막 0.75초의 리버브 테일을 루프 시작 0.75초에 equal-power로 접어 넣는다(테일 베이크). 이렇게 해야 루프 경계에서 공간감이 끊기지 않는다.

---

## 2. M02 — 전투 CLASH

**용도:** 피해 발생. CALM 위에 더해진다. 180초, 같은 루프 포인트.
**태그:** `#cartoon-battle #brass-stabs #128bpm #Dminor #driving #loopable`

**Style:**

```text
Energetic cartoon battle cue, 128 BPM, D minor, 4/4, instrumental only, no vocals. Same
8-bar phrase grid as a sparse tactical cue, but now with boom-bap cartoon battle
drums, short brass stabs, a tuba counterline, walking bass ostinato, tambourine,
hand claps, and low tom accents. Confident, mischievous, medium-high energy,
not chaotic. Leave 2-5 kHz partly open for impact SFX; no cymbal wash, no sub-bass
drops, no huge trailer hits. Dry punchy mix, tight kick, strict 8-bar phrases,
no drum fills at phrase ends, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:**

```text
vocals, singing, choir, humming, spoken word, rap, lyrics, EDM drop, dubstep,
orchestral trailer hits, guitar solo, tempo change, ritardando, fade out,
vinyl crackle, lo-fi hiss, heavy reverb wash, cymbal wash, sub-bass drop
```

**Lyrics:** 0.1과 동일.

**생성/편집:**
- CALM과 같은 방법으로 180.000초/96마디. 루프 IN 7.500.
- 킥이 CALM의 서브 펄스와 겹치지 않도록 CLASH 킥은 45 Hz HPF, 70–100 Hz에 피크.
- 브라스 스탭은 1.2 kHz에 -2 dB 딥(착탄 SFX와 충돌 방지).
- 3:00 생성 후 4마디 인트로 유지, 나머지 92마디 루프.

---

## 3. M03 — 전투 CRISIS

**용도:** 기반 HP 30% 이하. CALM+CLASH 위에 더해진다. 180초.
**태그:** `#cartoon-thriller #high-strings #128bpm #Dminor #urgent #loopable`

**Style:**

```text
Urgent cartoon thriller cue, 128 BPM, D minor, 4/4, instrumental only, no vocals. High
string ostinato in sixteenth notes, alarm-like synth arpeggio, distorted low
brass, driving snare, timpani hits, metallic percussion and a rising chromatic
tension line. Same 8-bar phrase grid as the calmer battle layers. Panicked but
still playful, like a chase scene in a bold 2D cartoon. No vocals, no choir,
no sub-bass drop, no cymbal wash. Controlled low end, bright 5-10 kHz presence,
dry punchy mix, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:**

```text
vocals, singing, choir, humming, spoken word, rap, lyrics, EDM drop, dubstep,
orchestral trailer hits, guitar solo, tempo change, ritardando, fade out,
vinyl crackle, lo-fi hiss, heavy reverb wash, sub-bass drop, horror screaming
```

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 180.000초/96마디, 루프 IN 7.500.
- 팀파니는 90 Hz HPF. 실제 기반 피격음과 혼동되지 않게 90 Hz 이하를 남기지 않는다.
- 250 Hz 이하를 HPF해 CALM/CLASH의 저역과 분리. CRISIS는 5 kHz 이상의 주인이다.
- 3:00 생성. 마지막 4마디에 상승 클라이맥스가 있으면 루프 끝이 아니라 **루프 중간**으로 옮긴다. 루프는 절정에서 끊기면 안 된다.

---

## 4. M04 — 로비

**용도:** 로비·매치메이킹. 144초 루프, 인트로 4마디.
**태그:** `#circus-workshop #calliope #120bpm #Gmajor #welcoming #loopable`

**Style:**

```text
Cheerful cartoon circus workshop theme, 120 BPM, G major, 4/4, instrumental only, no vocals.
Calliope organ melody, tuba oompah bass, junkyard percussion, plucked synth,
bright tambourine, handclaps, and a synthetic whistling lead (no human voice).
Warm analog cartoon sound, inviting and slightly mischievous, like a workshop
full of talking cannons. Medium energy, clean midrange, no wall of sound.
Strict 8-bar phrases, loopable, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일 + `human whistling`.

**Lyrics:**

```text
[Instrumental]
[Intro]
[Main Loop]
[Break]
[Main Loop]
[Outro]
```

**생성/편집:**
- 2:24(144.000초) 목표. 4:00 생성 후 72마디로 자른다.
- 인트로 4마디(8.000초), 루프 IN 8.000.
- 콜리오페 멜로디가 보컬처럼 들리지 않도록 리드에 비브라토를 과하게 넣지 않는다.
- 마지막 마디는 다음 마디로 자연스럽게 이어지는 턴어라운드. 종지(도미넌트→토닉)로 끝내면 루프가 "끝난 곡"처럼 들린다.

---

## 5. M05 — 승리 (원샷)

**용도:** 결과 화면. 45초, 루프 없음.
**태그:** `#victory-fanfare #cartoon-brass #128bpm #Dmajor #triumphant #ending`

**Style:**

```text
Triumphant cartoon victory fanfare, 128 BPM, D major, 4/4, instrumental only, no vocals.
Bold brass section, snare rolls, timpani, confetti-cannon pops, bright piccolo,
and a rising four-note hero motif. Big playful "we won!" energy, like the end of
a 2D artillery match. Clear final triple hit on the tonic, tight ending, no
fade-out, no reverb tail longer than one second. 45 seconds total, steady tempo,
44.1 kHz.
```

**Exclude:** 0.1과 동일 + `long outro, repeated chorus`.

**Lyrics:**

```text
[Instrumental]
[Intro]
[Fanfare]
[Final Hit]
[End]
```

**생성/편집:**
- 45초보다 길게 나오면 마지막 종지까지 남기고 앞을 자른다. **끝은 자르지 않는다.**
- 마지막 음의 릴리즈가 1초를 넘으면 0.8초에서 페이드(원샷이므로 루프 클릭 없음).
- D major는 전투 D minor의 병행장조(Picardy third). 같은 모티프가 밝게 해결되는 느낌을 준다.

---

## 6. M06 — 패배 (원샷)

**용도:** 결과 화면. 48초, 루프 없음.
**태그:** `#defeat-sting #sad-trombone #90bpm #Dminor #comic #ending`

**Style:**

```text
Comic but sympathetic defeat sting, 90 BPM, D minor, 4/4, instrumental only, no vocals.
Deflating steam, a sad muted trombone, music box, low bassoon, soft timpani and
a lonely plucked bass. The feeling of a cartoon cannon slumping over with a
whistle of escaping air. Not mocking, just gently funny and tired. Ends with a
single low thud and an air leak, no fade-out, 48 seconds total, steady tempo,
44.1 kHz.
```

**Exclude:** 0.1과 동일 + `sad piano ballad, crying`.

**Lyrics:**

```text
[Instrumental]
[Intro]
[Sad Theme]
[Air Leak]
[End]
```

**생성/편집:**
- 90 BPM, 18마디 = 48.000초. 마지막 "퍽"이 다운비트에 오도록 정렬.
- 끝의 공기 빠지는 소리는 0.5초 이내. 길면 다음 재시작이 답답하다.
- 48초 초과 시 중간 반복을 잘라낸다.

---

## 7. M07 — 유닛: 러스티 (RUSTY)

**용도:** 유닛 선택/미리보기. 72초 루프, 인트로 2마디.
**태그:** `#junkyard-march #underdog #120bpm #Eminor #cheeky #loopable`

**Style:**

```text
Scrappy underdog junkyard march, 120 BPM, E minor, 4/4, instrumental only, no vocals.
Metal bucket percussion, detuned honky-tonk piano, kazoo-like synth lead,
stomping kick, hand claps, rubbery bass and occasional scrap-metal clangs.
Warm, cheeky, low-budget hero energy, like a rusty cannon that refuses to give up.
Bold cartoon arrangement, clean midrange, loopable 8-bar phrases, no vocals,
no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 1:12(72.000초)/36마디. 2마디 인트로(4.000초), 루프 IN 4.000.
- 카주 리드는 합성. 실제 카주 녹음은 숨소리가 들어가 보컬로 오인될 수 있다.
- 2:00 생성 후 36마디만 사용. 나머지는 버린다.

---

## 8. M08 — 유닛: 아이언하이드 (IRONHIDE)

**용도:** 유닛 선택. 72초 루프, 인트로 2마디.
**태그:** `#cast-iron-stomp #heavy #90bpm #Gminor #imposing #loopable`

**Style:**

```text
Heavyweight cast-iron stomp, 90 BPM, G minor, 4/4, instrumental only, no vocals. Anvil
hits, low brass, sludge bass, chain rattles, slow marching snare and deep toms.
Deliberate, imposing, slightly comic, like a walking furnace with a cannon on
top. Huge but controlled low end, no sub-bass drop, no distortion wall. Sparse
enough for UI sounds, loopable 8-bar phrases, no vocals, no fade-out, steady
tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일 + `double kick metal`.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 90 BPM, 27마디 = 72.000초. 2마디 인트로(5.3333초), 루프 IN 5.3333.
- 앤빌 타격이 UI 클릭과 겹치지 않도록 2–4 kHz를 살짝 덜어낸다.
- 90 BPM은 느리므로 Suno가 60–70 BPM으로 늘리는 경우가 있다. 측정 후 재생성.

---

## 9. M09 — 유닛: 브라스버스트 (BRASSBURST)

**용도:** 유닛 선택. 80초 루프, 인트로 2마디.
**태그:** `#circus-brass #showman #132bpm #Bbmajor #cocky #loopable`

**Style:**

```text
Showman circus brass number, 132 BPM, B-flat major, 4/4, instrumental only, no vocals.
Fast oompah tuba, trumpet fanfare stabs, rudimental snare, slapstick clicks,
confetti-cannon pops and a calliope countermelody. Bright, cocky, acrobatic,
like a ringmaster who is also a cannon. Tight and punchy, no cymbal wash, leave
space for SFX, loopable 8-bar phrases, no vocals, no fade-out, steady tempo,
44.1 kHz.
```

**Exclude:** 0.1과 동일.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 132 BPM, 44마디 = 80.000초. 2마디 인트로(3.6364초), 루프 IN 3.6364.
- 3연발 유닛이므로 프레이즈 끝에 3연타 태그를 넣으면 게임플레이와 맞는다.
- 트럼펫이 너무 앞에 나오면 -2 dB. 발사 SFX와 경쟁하지 않게.

---

## 10. M10 — 유닛: 스팀롤러 (STEAMROLLER)

**용도:** 유닛 선택. 80초 루프, 인트로 2마디.
**태그:** `#steam-locomotive #industrial #144bpm #Aminor #relentless #loopable`

**Style:**

```text
Industrial steam locomotive groove, 144 BPM, A minor, 4/4, instrumental only, no vocals.
Piston percussion, chugging train rhythm, steam-whistle melody, rolling toms,
dirty bass and anvil ticks. Relentless forward motion, heavy but cartoonish,
like a steamroller that has decided to become a war machine. No sub-bass drop,
no metal distortion wall, clean enough for SFX, loopable 8-bar phrases, no
vocals, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 144 BPM, 48마디 = 80.000초. 2마디 인트로(3.3333초), 루프 IN 3.3333.
- 증기 휘슬 멜로디는 2–4 kHz. 지형 붕괴 SFX와 대역이 겹치므로 -2 dB.
- 기관차 리듬이 계속 돌아가므로 루프 경계에서 휘슬이 끊기지 않게 마지막 마디를 테일 베이크.

---

## 11. M11 — 유닛: 마그네토 (MAGNETO)

**용도:** 유닛 선택. 72초 루프, 인트로 2마디.
**태그:** `#magnetic-hover #elegant #100bpm #Fsharpminor #eerie #loopable`

**Style:**

```text
Smooth magnetic hover theme, 100 BPM, F-sharp minor, 4/4, instrumental only, no vocals.
Shimmering synth arpeggios, warm controlled sub pad, magnetic hum, glitch ticks,
soft electronic kick and a plucked glass lead. Elegant, slightly eerie, floating
above the battlefield, like a cannon held up by invisible force. No EDM drop, no
big drums, no vocals, loopable 8-bar phrases, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일 + `EDM build-up, supersaw drop`.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 100 BPM, 30마디 = 72.000초. 2마디 인트로(4.800초), 루프 IN 4.800.
- 서브 패드는 40–80 Hz를 모노로. 차량 모드에서 저역이 사라져도 아르페지오가 남게.
- 글리치 틱은 3–8 kHz. UI 틱과 혼동되지 않도록 간격을 불규칙하게.

---

## 12. M12 — 유닛: 아크코일 (ARCCOIL)

**용도:** 유닛 선택. 72초 루프, 인트로 2마디.
**태그:** `#electro-cartoon #tesla #150bpm #Cminor #nervous #loopable`

**Style:**

```text
High-voltage electro-cartoon theme, 150 BPM, C minor, 4/4, instrumental only, no vocals.
Buzzing saw bass, Tesla-coil zap percussion used musically, fast staccato synth
arpeggio, arc-welder ticks, tight kick and metallic claps. Nervous, electric,
playful menace, like a cartoon mad scientist's cannon. No dubstep, no EDM drop,
no vocals, loopable 8-bar phrases, no fade-out, steady tempo, 44.1 kHz.
```

**Exclude:** 0.1과 동일 + `dubstep wobble, EDM drop`.

**Lyrics:** 0.1과 동일.

**생성/편집:**
- 150 BPM, 45마디 = 72.000초. 2마디 인트로(3.200초), 루프 IN 3.200.
- 테슬라 잽은 음정을 맞춰야 한다. 무작위 노이즈를 그대로 쓰면 키가 흐려진다. C minor 스케일로 피치.
- 150 BPM에서 16분 아르페지오가 너무 촘촘하면 8분으로 낮춘다. 모바일 스피커에서 뭉개진다.

---

## 13. 루프 포인트 만드는 법 (공통 레시피)

### 13.1 준비

```text
DAW: Reaper / Ableton / Logic 아무거나
프로젝트: 44.1 kHz, 24-bit (익스포트만 16-bit)
스냅: Bar
```

1. 생성 WAV를 트랙에 놓고 프로젝트 BPM을 목표 BPM으로 설정한다.
2. 첫 다운비트를 찾아 샘플 0에 맞춘다. 앞의 무음·리버브 프리롤은 자른다.
3. `aubio tempo`로 실제 BPM을 확인한다. ±0.5 이내면 그대로, 아니면 워프 또는 재생성.

### 13.2 자르기

| 트랙 | 인트로 | 루프 시작 | 루프 끝 | 총 마디 |
|---|---:|---:|---:|---:|
| 전투 3종 | 4마디 (7.500 s) | 7.500 s | 180.000 s | 96 |
| 로비 | 4마디 (8.000 s) | 8.000 s | 144.000 s | 72 |
| 유닛 6종 | 2마디 | 표의 값 | 72.000 / 80.000 s | 36/27/44/48/30/45 |

- 루프 끝은 **마디의 끝**, 즉 다음 다운비트 직전에서 자른다.
- 마지막 마디에 필인·크래시가 있으면 루프가 "끝난 곡"처럼 들린다. 그 마디를 제거하고 전체 마디 수를 줄인다. 단, 전투 3종은 **모두 같은 마디 수**로 다시 맞춘다.
- 컷 지점에서 5 ms 이하의 등파워 페이드를 적용해 클릭을 막는다. 그 이상 페이드하면 루프가 숨는다.

### 13.3 테일 베이크 (리버브 끊김 방지)

1. 루프 끝 이후 1마디를 더 렌더링한다(원본이 4:00이면 충분한 여유가 있다).
2. 그 1마디 테일을 루프 시작 지점에 겹친다.
3. 0.5–0.75초 equal-power 크로스페이드. 루프 시작의 어택은 살리고 테일만 얹는다.
4. 결과 파일은 루프 끝에서 정확히 180.000초. 테일은 파일 안에 구워져 있다.

### 13.4 라우드니스

```bash
# 1패스: 측정
ffmpeg -i loop.wav -af loudnorm=I=-23:TP=-2:LRA=7:print_format=json -f null -

# 2패스: 측정값 반영 (measured_I, measured_TP, measured_LRA, measured_thresh 입력)
ffmpeg -i loop.wav -af loudnorm=I=-23:TP=-2:LRA=7:measured_I=-18.2:measured_TP=-0.8:measured_LRA=5.1:measured_thresh=-28.4:offset=0.3 -ar 44100 loop_norm.wav
```

- 전투 스템은 모두 **-23.0 LUFS-I**, TP -2.0 dBTP.
- 로비/유닛 -21.0, 승리 -19.0, 패배 -20.0.
- OGG 인코딩 후 다시 측정. ±0.3 LUFS 변동은 허용하되 3스템 편차는 0.2 이내로 맞춘다.

### 13.5 인코딩

```bash
# T1/T2: 128 kbps stereo
ffmpeg -i loop_norm.wav -ar 44100 -c:a libvorbis -b:a 128k mus_btl_calm.ogg

# T0: 96 kbps mono
ffmpeg -i loop_norm.wav -ar 44100 -ac 1 -c:a libvorbis -b:a 96k mus_btl_calm.ogg
```

또는:

```bash
oggenc -q 5 -b 128 -M 128 loop_norm.wav   # stereo
oggenc -q 2 -b 96  -M 96  --downmix loop_norm.wav
```

### 13.6 검증

```bash
ffprobe -v error -show_entries stream=codec_name,sample_rate,channels,bit_rate \
        -of default=nw=1 mus_btl_calm.ogg
```

- `codec_name=vorbis`, `sample_rate=44100`, `channels=2`, `bit_rate≈128000`.
- Godot에서 루프 30회 재생. 클릭·드롭아웃 0건.
- 3스템 동시 재생에서 LUFS -18.2±0.5, TP ≤ -1.0.

---

## 14. 생성 순서 & 테이크 관리

| 순서 | 트랙 | 이유 |
|---:|---|---|
| 1 | M01 CALM | 전투 3레이어의 기준 템포·키·프레이즈를 확정 |
| 2 | M02 CLASH | CALM과 같은 그리드로 생성 |
| 3 | M03 CRISIS | 동일 |
| 4 | M04 로비 | 게임의 첫인상 |
| 5 | M07–M12 유닛 | 6개를 한 번에 만들지 말고 2개씩 |
| 6 | M05/M06 승패 | 마지막. 전투 모티프를 인용 |

- 트랙당 **3~5 테이크**. 첫 테이크를 쓰지 않는다.
- 파일명에 테이크 번호를 붙여 보관: `mus_btl_calm_take03.wav`. 최종 납품만 `mus_btl_calm.ogg`.
- 프롬프트·시드·생성일·테이크를 `art/audio/SUNO_LOG.md`에 기록한다(라이선스 증빙).
- Suno Pro 약관상 프로토타입 사용은 허용되지만, 상용 빌드 전 **전량 교체**한다. 자세한 내용은 `SPEC.md` §10.
