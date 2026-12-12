"""Server-side Speech-to-Text fallback for browsers without native cloud Web Speech API.

Accepts standard 16-bit PCM WAV bytes recorded from the browser microphone and
transcribes strictly in the selected language (`vi-VN` or `en-US`).
"""

from __future__ import annotations

import io

import speech_recognition as sr


def transcribe_wav_bytes(wav_bytes: bytes, lang: str = "vi") -> str:
    if not wav_bytes or len(wav_bytes) < 100:
        return ""
    locale = "en-US" if lang == "en" else "vi-VN"
    recognizer = sr.Recognizer()
    with sr.AudioFile(io.BytesIO(wav_bytes)) as source:
        audio = recognizer.record(source)
    try:
        text = recognizer.recognize_google(audio, language=locale)
        return (text or "").strip()
    except sr.UnknownValueError:
        return ""
