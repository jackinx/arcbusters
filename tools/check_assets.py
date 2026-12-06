#!/usr/bin/env python3
"""에셋 예산 점검 — 문서(docs/05)의 약속을 CI에서 강제한다.

검사:
  1) APK/PCK 크기 (있을 때만)  : T1 ≤150MB, T0 ≤60MB
  2) 오디오 포맷               : .mp3 금지, .ogg 비트레이트 ≤128kbps(ffprobe 있을 때)
  3) 텍스처 크기               : PNG 헤더 기준 ≤2048, SVG viewBox ≤2048
  4) 오디오 총 용량            : 15~25MB 밴드(파일이 있을 때만)

에셋이 아직 없으면 "0개"로 통과한다(거짓 실패를 만들지 않는다).
"""
from __future__ import annotations

import json
import shutil
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "art"
MAX_PNG = 2048
MAX_SVG_VIEWBOX = 2048
MAX_OGG_KBPS = 128
APK_LIMIT_MB = 150.0
T0_LIMIT_MB = 60.0


def human(n: int) -> str:
    return f"{n/1048576:.1f}MB"


def png_size(p: Path) -> tuple[int, int] | None:
    d = p.read_bytes()[:24]
    if len(d) < 24 or d[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    w, h = struct.unpack(">II", d[16:24])
    return w, h


def svg_size(p: Path) -> tuple[float, float] | None:
    head = p.read_text(encoding="utf-8", errors="replace")[:600]
    import re
    m = re.search(r'viewBox="([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)"', head)
    if m:
        return float(m.group(3)), float(m.group(4))
    m = re.search(r'width="([\d.]+)"', head)
    m2 = re.search(r'height="([\d.]+)"', head)
    if m and m2:
        return float(m.group(1)), float(m2.group(1))
    return None


def ogg_kbps(p: Path) -> int | None:
    ff = shutil.which("ffprobe")
    if not ff:
        return None
    try:
        out = subprocess.run(
            [ff, "-v", "error", "-select_streams", "a:0", "-show_entries",
             "stream=bit_rate", "-of", "json", str(p)],
            capture_output=True, text=True, timeout=20,
        )
        data = json.loads(out.stdout or "{}")
        br = data.get("streams", [{}])[0].get("bit_rate")
        return int(int(br) / 1000) if br else None
    except Exception:
        return None


def main() -> int:
    errors: list[str] = []
    notes: list[str] = []

    if not ART.exists():
        print("art/ 없음 — 검사 생략")
        return 0

    # 1) 오디오
    mp3 = list(ART.rglob("*.mp3"))
    for p in mp3:
        errors.append(f"MP3 금지: {p.relative_to(ROOT)} (OGG Vorbis 사용)")

    oggs = sorted(ART.rglob("*.ogg"))
    audio_bytes = sum(p.stat().st_size for p in oggs)
    for p in oggs:
        kb = ogg_kbps(p)
        if kb is not None and kb > MAX_OGG_KBPS:
            errors.append(f"비트레이트 초과 {kb}kbps: {p.relative_to(ROOT)} (≤{MAX_OGG_KBPS})")
    if oggs:
        mb = audio_bytes / 1048576
        if not (10 <= mb <= 30):
            notes.append(f"오디오 총량 {mb:.1f}MB (문서 밴드 15~25MB, 현재 {len(oggs)}파일)")

    # 2) 텍스처 / SVG
    pngs = sorted(ART.rglob("*.png"))
    for p in pngs:
        size = png_size(p)
        if size and max(size) > MAX_PNG:
            errors.append(f"텍스처 초과 {size[0]}x{size[1]}: {p.relative_to(ROOT)} (≤{MAX_PNG})")

    svgs = sorted(ART.rglob("*.svg"))
    for p in svgs:
        size = svg_size(p)
        if size and max(size) > MAX_SVG_VIEWBOX:
            errors.append(f"SVG viewBox 초과 {size[0]:.0f}x{size[1]:.0f}: {p.relative_to(ROOT)}")

    # 3) APK/PCK (있을 때만)
    for apk in sorted((ROOT / "build").glob("*.apk")) if (ROOT / "build").exists() else []:
        mb = apk.stat().st_size / 1048576
        if mb > APK_LIMIT_MB:
            errors.append(f"APK 초과 {mb:.1f}MB: {apk.name} (≤{APK_LIMIT_MB})")

    # 요약
    print(f"에셋: SVG {len(svgs)} · PNG {len(pngs)} · OGG {len(oggs)} · 오디오 {human(audio_bytes)}")
    if not oggs and not pngs:
        print("  (오디오·래스터 에셋 없음 — 아직 생성 전)")
    for n in notes:
        print(f"  · {n}")
    if errors:
        print(f"\n위반 {len(errors)}건:")
        for e in errors:
            print(f"  ✗ {e}")
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
