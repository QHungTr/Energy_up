"""Neural & Cloud Female TTS service with instant automatic failover and disk caching.

Strictly language-locked:
- Vietnamese (`vi`): Primary `vi-VN-HoaiMyNeural` (Edge Neural) -> Instant failover `gTTS` Vietnamese Female (`vi`, `com.vn`)
- English (`en`): Primary `en-US-JennyNeural` (Edge Neural) -> Instant failover `gTTS` English Female (`en`, `com`)
"""

from __future__ import annotations

import asyncio
import hashlib
import io
import re
import time
from pathlib import Path

import edge_tts
from gtts import gTTS

CACHE_DIR = Path(__file__).resolve().parent / "tts_cache"
CACHE_DIR.mkdir(parents=True, exist_ok=True)

VOICE_CONFIG = {
    "vi": {
        "voice": "vi-VN-HoaiMyNeural",
        "fallback_voice": "gtts-vi-female",
        "label": "Hoài My · Nữ Tiếng Việt",
        "rate": "+2%",
        "pitch": "+3Hz",
    },
    "en": {
        "voice": "en-US-JennyNeural",
        "fallback_voice": "gtts-en-female",
        "label": "Jenny · Female English",
        "rate": "+1%",
        "pitch": "+2Hz",
    },
}

# If Edge TTS rate-limits / drops connection, cool down briefly so failover stays instant (~0.3s).
_edge_cooldown_until: float = 0.0


def clean_for_speech(text: str, lang: str = "vi") -> str:
    s = text.strip()
    s = re.sub(r"\[\d+\]", "", s)
    s = re.sub(r"https?://\S+", "", s)
    s = s.replace(">=", " từ " if lang == "vi" else " at least ")
    s = s.replace("<=", " dưới " if lang == "vi" else " up to ")
    s = s.replace("·", ", ").replace("—", ", ").replace("•", "")

    if lang == "vi":
        replacements = [
            (r"\bHealth\s*AI\b", "Trợ lý sức khỏe"),
            (r"\bEnergyUp\b", "ứng dụng"),
            (r"\bDr\.?\s*Chibi\b", "bác sĩ của bạn"),
            (r"\bChibi\b", ""),
            (r"\b3D\b", ""),
            (r"\bstress\b", "căng thẳng"),
            (r"\bmmHg\b", "mi li mét thủy ngân"),
            (r"\bWHO\b", "Tổ chức Y tế Thế giới"),
        ]
        for pat, rep in replacements:
            s = re.sub(pat, rep, s, flags=re.IGNORECASE)
    else:
        s = re.sub(r"\bmmHg\b", "millimeters of mercury", s)

    s = re.sub(r"\s+", " ", s).strip()
    if len(s) > 480:
        cut = s[:480]
        last_punct = max(cut.rfind("."), cut.rfind("!"), cut.rfind("?"))
        s = cut[: last_punct + 1] if last_punct > 160 else cut.rstrip() + "."
    return s


async def _try_edge_tts(cleaned: str, cfg: dict) -> bytes:
    comm = edge_tts.Communicate(
        cleaned,
        cfg["voice"],
        rate=cfg["rate"],
        pitch=cfg["pitch"],
    )
    chunks: list[bytes] = []
    async for chunk in comm.stream():
        if chunk["type"] == "audio":
            chunks.append(chunk["data"])
    return b"".join(chunks)


def _synth_gtts_sync(cleaned: str, lang: str) -> bytes:
    buf = io.BytesIO()
    tts = gTTS(
        text=cleaned,
        lang="en" if lang == "en" else "vi",
        tld="com" if lang == "en" else "com.vn",
        slow=False,
    )
    tts.write_to_fp(buf)
    return buf.getvalue()


async def synthesize_mp3(text: str, lang: str = "vi") -> tuple[bytes, str]:
    global _edge_cooldown_until
    eff = "en" if lang == "en" else "vi"
    cfg = VOICE_CONFIG[eff]
    cleaned = clean_for_speech(text, eff)
    if not cleaned:
        cleaned = "Xin chào bạn!" if eff == "vi" else "Hello there!"

    # 1. Check cached Edge Neural MP3 first
    edge_key = hashlib.sha256(
        f"{cfg['voice']}|{cfg['rate']}|{cfg['pitch']}|{cleaned}".encode("utf-8")
    ).hexdigest()[:24]
    edge_cache = CACHE_DIR / f"{eff}_{edge_key}.mp3"
    if edge_cache.exists() and edge_cache.stat().st_size > 200:
        return edge_cache.read_bytes(), cfg["voice"]

    # 2. Try Edge Neural TTS with fast timeout (unless temporarily cooling down)
    now = time.monotonic()
    if now >= _edge_cooldown_until:
        try:
            audio_bytes = await asyncio.wait_for(_try_edge_tts(cleaned, cfg), timeout=3.5)
            if len(audio_bytes) > 200:
                edge_cache.write_bytes(audio_bytes)
                return audio_bytes, cfg["voice"]
        except Exception:
            _edge_cooldown_until = time.monotonic() + 90.0

    # 3. Instant reliable failover: crystal-clear Female Vietnamese / English gTTS MP3
    gtts_key = hashlib.sha256(
        f"{cfg['fallback_voice']}|{cleaned}".encode("utf-8")
    ).hexdigest()[:24]
    gtts_cache = CACHE_DIR / f"{eff}_g_{gtts_key}.mp3"
    if gtts_cache.exists() and gtts_cache.stat().st_size > 200:
        return gtts_cache.read_bytes(), cfg["fallback_voice"]

    audio_bytes = await asyncio.to_thread(_synth_gtts_sync, cleaned, eff)
    if len(audio_bytes) > 200:
        gtts_cache.write_bytes(audio_bytes)
    return audio_bytes, cfg["fallback_voice"]
