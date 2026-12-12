"""FastAPI service for bilingual (VI/EN) Health Assistant, Objective Symptom Check & Neural TTS."""

from __future__ import annotations

import asyncio
import re
import time
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from pydantic import BaseModel, Field

from rag_engine import SAFETY_NOTICE, VietnameseRagEngine
from stt_service import transcribe_wav_bytes
from symptom_engine import ObjectiveSymptomEngine
from tts_service import VOICE_CONFIG, synthesize_mp3

BASE_DIR = Path(__file__).resolve().parent
KB_PATH = BASE_DIR / "data" / "knowledge_base.json"
SYMPTOMS_PATH = BASE_DIR / "data" / "symptoms_catalog.json"

engine = VietnameseRagEngine(kb_path=KB_PATH, min_score=0.14)
symptom_engine = ObjectiveSymptomEngine(catalog_path=SYMPTOMS_PATH)

app = FastAPI(
    title="EnergyUp Health Assistant API (Bilingual RAG + Objective Symptom Checker + Neural TTS)",
    version="0.5.0",
    description="Strictly language-locked bilingual (VI/EN) Health Assistant with prevalence-weighted symptom triage and neural female TTS.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class AskRequest(BaseModel):
    question: str = Field(..., max_length=1000)
    top_k: int = Field(default=3, ge=1, le=5)
    lang: str | None = Field(default=None)
    doctor_name: str = Field(default="", max_length=60)
    concise: bool = Field(default=False)


class SymptomAssessRequest(BaseModel):
    symptom_ids: list[str] = Field(default_factory=list)
    free_text: str = Field(default="", max_length=1000)
    duration: str = Field(default="acute_1_3d")
    lang: str = Field(default="vi")


class TtsRequest(BaseModel):
    text: str = Field(..., min_length=1, max_length=1200)
    lang: str = Field(default="vi")


def _resolve_doctor_name(raw: str, lang: str) -> str:
    cleaned = re.sub(r"\s+", " ", (raw or "").strip())
    if cleaned:
        return cleaned
    return "Bác sĩ của bạn" if lang == "vi" else "Your Doctor"


def _shorten_spoken(text: str, max_chars: int = 230) -> str:
    """Keep 3D Doctor spoken dialogue crisp, natural, and conversational (1–2 sentences)."""
    s = re.sub(r"\[\d+\]", "", text or "")
    s = re.sub(r"\s+", " ", s).strip()
    if len(s) <= max_chars:
        return s
    parts = re.split(r"(?<=[.!?])\s+", s)
    out = ""
    for p in parts:
        candidate = f"{out} {p}".strip() if out else p
        if len(candidate) <= max_chars:
            out = candidate
        else:
            break
    if out:
        return out
    cut = s[:max_chars]
    sp = cut.rfind(" ")
    return (cut[:sp] if sp > 80 else cut).rstrip(" ,;:") + "."


def _match_friendly_chat(question: str, lang: str, doctor_name: str) -> dict | None:
    """Handle natural interactive conversation strictly in the selected language."""
    q = re.sub(r"\s+", " ", question.strip().lower())
    t0 = time.perf_counter()
    doc = _resolve_doctor_name(doctor_name, lang)

    if (
        re.search(
            r"^(xin chào|chào bác sĩ|chào bạn|chào|alo|hello|hi|hey|good morning|good afternoon|good evening)\b",
            q,
        )
        and len(q) <= 50
    ):
        ans = (
            f"Xin chào bạn! Mình là {doc}. Hôm nay trong người bạn thấy thế nào, kể cho mình nghe nhé?"
            if lang == "vi"
            else f"Hello! I'm {doc}. How are you feeling today? Tell me anything on your mind."
        )
        return {
            "status": "answered",
            "lang": lang,
            "answer": ans,
            "voice_summary": ans,
            "emote": "wave",
            "sources": [],
            "safety_notice": "",
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "companion_chat",
        }

    if re.search(
        r"\b(bạn là ai|tên gì|tên bạn là gì|bạn làm được gì|who are you|your name|what can you do)\b",
        q,
    ):
        ans = (
            f"Mình là {doc}, luôn ở đây lắng nghe và hỗ trợ bạn theo dõi sức khỏe mỗi ngày. Bạn muốn hỏi triệu chứng hay trò chuyện thư giãn nào?"
            if lang == "vi"
            else f"I'm {doc}, here to listen and support your everyday health objectively. Would you like to talk about symptoms or wellness?"
        )
        return {
            "status": "answered",
            "lang": lang,
            "answer": ans,
            "voice_summary": ans,
            "emote": "wave",
            "sources": [],
            "safety_notice": "",
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "companion_chat",
        }

    if re.search(
        r"\b(cảm ơn|cám ơn|thank|thanks|đáng yêu|dễ thương|xinh quá|giỏi quá|cute|awesome|good job|nhảy đi|nhảy|dance)\b",
        q,
    ):
        ans = (
            "Cảm ơn bạn nhiều nha! Nhớ uống đủ nước, nghỉ ngơi nhẹ nhàng và giữ tinh thần thoải mái nhé!"
            if lang == "vi"
            else "Thank you so much! Remember to stay hydrated, take a quick breather, and take good care of yourself!"
        )
        return {
            "status": "answered",
            "lang": lang,
            "answer": ans,
            "voice_summary": ans,
            "emote": "dance",
            "sources": [],
            "safety_notice": "",
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "companion_chat",
        }

    if (
        re.search(
            r"\b(stress|căng thẳng|áp lực|lo lắng|buồn quá|mệt quá|khó ngủ|anxious|stressed|overwhelmed|tired|can't sleep)\b",
            q,
        )
        and not symptom_engine.extract_symptoms_from_text(q)
    ):
        ans = (
            "Mình hiểu bạn đang hơi căng thẳng. Thử hít sâu bốn giây rồi thở ra thật chậm cùng mình, uống một ngụm nước ấm và thả lỏng vai nhé."
            if lang == "vi"
            else "I hear you're feeling a bit tense. Let's take one slow deep breath together, relax your shoulders, and grab a glass of water."
        )
        return {
            "status": "answered",
            "lang": lang,
            "answer": ans,
            "voice_summary": ans,
            "emote": "care",
            "sources": [],
            "safety_notice": "",
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "companion_chat",
        }

    return None


@app.get("/health")
def health() -> dict:
    topics = sorted({c.topic for c in engine.chunks})
    return {
        "ok": True,
        "languages": ["vi", "en"],
        "voices": VOICE_CONFIG,
        "chunks_indexed": len(engine.chunks),
        "topics": topics,
        "symptoms_count": len(symptom_engine.symptoms),
        "conditions_count": len(symptom_engine.conditions),
    }


@app.get("/api/tts/voices")
def get_voices() -> dict:
    return {"voices": VOICE_CONFIG}


@app.get("/api/tts/speak")
async def tts_get(
    text: str = Query(..., min_length=1, max_length=1200),
    lang: str = Query(default="vi"),
) -> Response:
    eff = "en" if lang == "en" else "vi"
    try:
        audio, voice_name = await synthesize_mp3(text, lang=eff)
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"TTS failed: {exc}") from exc
    return Response(
        content=audio,
        media_type="audio/mpeg",
        headers={
            "X-TTS-Voice": voice_name,
            "X-TTS-Lang": eff,
            "Cache-Control": "public, max-age=86400",
        },
    )


@app.post("/api/tts/speak")
async def tts_post(payload: TtsRequest) -> Response:
    eff = "en" if payload.lang == "en" else "vi"
    try:
        audio, voice_name = await synthesize_mp3(payload.text, lang=eff)
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"TTS failed: {exc}") from exc
    return Response(
        content=audio,
        media_type="audio/mpeg",
        headers={
            "X-TTS-Voice": voice_name,
            "X-TTS-Lang": eff,
            "Cache-Control": "public, max-age=86400",
        },
    )


@app.post("/api/stt/transcribe")
async def stt_transcribe(
    request: Request,
    lang: str = Query(default="vi"),
) -> dict:
    eff = "en" if lang == "en" else "vi"
    raw = await request.body()
    if not raw or len(raw) < 100:
        return {"ok": True, "lang": eff, "text": ""}
    if len(raw) > 8 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="Audio clip too large (max 8 MB).")
    try:
        text = await asyncio.to_thread(transcribe_wav_bytes, raw, eff)
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"STT failed: {exc}") from exc
    return {"ok": True, "lang": eff, "text": text}


@app.get("/api/rag/sources")
def list_sources(lang: str = Query(default="vi")) -> dict:
    use_en = lang == "en"
    return {
        "count": len(engine.chunks),
        "sources": [
            {
                "source_id": c.source_id,
                "title": (c.title_en or c.title) if use_en else c.title,
                "publisher": c.publisher,
                "year": c.year,
                "topic": c.topic,
                "section": (c.section_en or c.section) if use_en else c.section,
                "url": c.url,
            }
            for c in engine.chunks
        ],
    }


@app.post("/api/rag/ask")
def ask_question(payload: AskRequest) -> dict:
    # Strictly respect user's selected UI language (VI -> Vietnamese only, EN -> English only).
    eff_lang = (
        payload.lang
        if payload.lang in ("vi", "en")
        else engine.resolve_lang(payload.question, payload.lang)
    )

    # 1. Friendly interactive conversation
    chat = _match_friendly_chat(payload.question, eff_lang, payload.doctor_name)
    if chat is not None:
        return chat

    # 2. Check safety & RAG / objective symptoms
    extracted = symptom_engine.extract_symptoms_from_text(payload.question)
    res = engine.ask(payload.question, top_k=payload.top_k, lang=eff_lang)

    if res.get("status") == "safety_redirect":
        short_alert = _shorten_spoken(res["answer"], 240) if payload.concise else res["answer"]
        res["answer"] = short_alert
        res["voice_summary"] = short_alert
        res["emote"] = "alert"
        return res

    if extracted and (res.get("status") == "abstained" or len(extracted) >= 2):
        sym_res = symptom_engine.assess(
            symptom_ids=extracted,
            free_text=payload.question,
            lang=eff_lang,
        )
        if sym_res.get("assessments"):
            top = sym_res["assessments"][0]
            if payload.concise:
                spoken = (
                    f"Với triệu chứng bạn nêu, khả năng phổ biến nhất thường là {top['name'].lower()}. "
                    f"{_shorten_spoken(top['self_care'], 140)}"
                    if eff_lang == "vi"
                    else f"Based on what you shared, the most common everyday cause is {top['name']}. "
                    f"{_shorten_spoken(top['self_care'], 140)}"
                )
                return {
                    "status": "answered",
                    "lang": eff_lang,
                    "answer": spoken,
                    "voice_summary": spoken,
                    "emote": "alert" if sym_res["urgency"] == "urgent_emergency" else "check",
                    "sources": [],
                    "safety_notice": "",
                    "latency_ms": sym_res["latency_ms"],
                    "mode": "objective_symptom_voice",
                }

            lines = [
                f"{sym_res['urgency_label']} — {sym_res['objective_note']}",
                "",
            ]
            for idx, item in enumerate(sym_res["assessments"][:3], start=1):
                lines.append(
                    f"{idx}. {item['name']} ({item['likelihood_label']}): "
                    f"{item['summary']} {item['self_care']}"
                )
            return {
                "status": "answered",
                "lang": eff_lang,
                "answer": "\n".join(lines),
                "voice_summary": sym_res["voice_summary"],
                "emote": "alert" if sym_res["urgency"] == "urgent_emergency" else "check",
                "sources": [],
                "safety_notice": SAFETY_NOTICE[eff_lang],
                "latency_ms": sym_res["latency_ms"],
                "mode": "objective_symptom_assistant",
            }

    if res.get("status") == "answered" and res.get("sources"):
        first_excerpt = res["sources"][0].get("excerpt", "")
        short_reply = _shorten_spoken(first_excerpt or res["answer"], 230)
        if payload.concise:
            res["answer"] = short_reply
        res["voice_summary"] = short_reply
        res["emote"] = "speak"
    else:
        if payload.concise:
            fallback = (
                "Mình đang lắng nghe bạn đây. Bạn có thể kể rõ hơn triệu chứng đang gặp như đau đầu, ho, sốt hay khó ngủ không?"
                if eff_lang == "vi"
                else "I'm listening closely. Could you tell me a bit more about what you're feeling, like a headache, cough, fatigue, or sleep trouble?"
            )
            res["answer"] = fallback
            res["voice_summary"] = fallback
            res["emote"] = "check"
        else:
            res["voice_summary"] = _shorten_spoken(res.get("answer", ""), 230)
            res["emote"] = "idle"
    return res


@app.get("/api/symptoms/catalog")
def get_symptoms_catalog(lang: str = Query(default="vi")) -> dict:
    eff = "en" if lang == "en" else "vi"
    return symptom_engine.get_catalog(lang=eff)


@app.post("/api/symptoms/assess")
def assess_symptoms(payload: SymptomAssessRequest) -> dict:
    eff = "en" if payload.lang == "en" else "vi"
    return symptom_engine.assess(
        symptom_ids=payload.symptom_ids,
        free_text=payload.free_text,
        duration=payload.duration,
        lang=eff,
    )
