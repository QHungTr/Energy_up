"""FastAPI service for bilingual (VI/EN) Health Assistant, Real LLM Doctor, Objective Symptom Check, STT & Neural TTS."""

from __future__ import annotations

import asyncio
import re
import time
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from pydantic import BaseModel, Field

from llm_doctor import generate_doctor_reply, get_llm_status, warmup_llm
from rag_engine import SAFETY_NOTICE, VietnameseRagEngine
from stt_service import transcribe_wav_bytes
from symptom_engine import ObjectiveSymptomEngine
from tts_service import VOICE_CONFIG, synthesize_mp3

BASE_DIR = Path(__file__).resolve().parent
KB_PATH = BASE_DIR / "data" / "knowledge_base.json"
SYMPTOMS_PATH = BASE_DIR / "data" / "symptoms_catalog.json"

engine = VietnameseRagEngine(kb_path=KB_PATH, min_score=0.14)
symptom_engine = ObjectiveSymptomEngine(catalog_path=SYMPTOMS_PATH)


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Pre-warm local Ollama gemma3:4b in the background so first voice turn replies in < 1s.
    asyncio.create_task(warmup_llm())
    yield


app = FastAPI(
    title="EnergyUp Health Assistant API (Real LLM Doctor + Bilingual RAG + Objective Symptom Checker + STT/TTS)",
    version="0.6.0",
    description="Strictly language-locked bilingual (VI/EN) Health Assistant powered by real multi-turn LLM, prevalence-weighted symptom triage, STT and female TTS.",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class ChatTurn(BaseModel):
    role: str = Field(..., pattern="^(user|assistant)$")
    content: str = Field(..., max_length=1000)


class AskRequest(BaseModel):
    question: str = Field(..., max_length=1000)
    top_k: int = Field(default=3, ge=1, le=5)
    lang: str | None = Field(default=None)
    doctor_name: str = Field(default="", max_length=60)
    concise: bool = Field(default=False)
    history: list[ChatTurn] = Field(default_factory=list)
    memory_summary: str = Field(default="", max_length=1200)
    persona_profile: str = Field(default="", max_length=1200)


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


def _shorten_spoken(text: str, max_chars: int = 260) -> str:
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


def _build_clinical_context(question: str, lang: str, rag_res: dict, extracted_ids: list[str]) -> str:
    parts: list[str] = []
    if rag_res.get("status") == "answered" and rag_res.get("sources"):
        for src in rag_res["sources"][:2]:
            excerpt = (src.get("excerpt") or "").strip()
            if excerpt:
                parts.append(f"- {src.get('publisher', 'WHO')}: {excerpt}")

    if extracted_ids:
        sym_res = symptom_engine.assess(
            symptom_ids=extracted_ids,
            free_text=question,
            lang=lang,
        )
        top_items = sym_res.get("assessments", [])[:2]
        if top_items:
            names = ", ".join(item["name"] for item in top_items)
            care = top_items[0].get("self_care", "")
            parts.append(
                f"- Nguyên nhân phổ biến thường gặp trước: {names}. Chăm sóc gợi ý: {care}"
                if lang == "vi"
                else f"- Most common primary-care causes first: {names}. Self-care: {care}"
            )
    return "\n".join(parts)


@app.get("/health")
async def health() -> dict:
    topics = sorted({c.topic for c in engine.chunks})
    llm = await get_llm_status()
    return {
        "ok": True,
        "languages": ["vi", "en"],
        "voices": VOICE_CONFIG,
        "llm": llm,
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
async def ask_question(payload: AskRequest) -> dict:
    t0 = time.perf_counter()
    eff_lang = (
        payload.lang
        if payload.lang in ("vi", "en")
        else engine.resolve_lang(payload.question, payload.lang)
    )
    doc = _resolve_doctor_name(payload.doctor_name, eff_lang)

    # 1. Deterministic emergency & clinical out-of-scope safety gate ALWAYS runs first.
    safety = engine.check_safety(payload.question, eff_lang)
    if safety is not None:
        short_alert = (
            _shorten_spoken(safety["answer"], 240) if payload.concise else safety["answer"]
        )
        return {
            "status": "safety_redirect",
            "lang": eff_lang,
            "answer": short_alert,
            "voice_summary": short_alert,
            "emote": "alert",
            "sources": [],
            "safety_notice": SAFETY_NOTICE[eff_lang],
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "safety_guardrail",
        }

    # 2. Retrieve RAG evidence + symptom context to ground the real LLM doctor.
    rag_res = engine.ask(payload.question, top_k=payload.top_k, lang=eff_lang)
    extracted = symptom_engine.extract_symptoms_from_text(payload.question)
    clinical_context = _build_clinical_context(payload.question, eff_lang, rag_res, extracted)

    # 3. REAL GENERATIVE MULTI-TURN LLM (Ollama gemma3:4b on GPU / Gemini / OpenAI)!
    # Understands ANY natural spoken question & remembers prior turns — NEVER scripted!
    history_dicts = [{"role": h.role, "content": h.content} for h in payload.history]
    llm_res = await generate_doctor_reply(
        question=payload.question,
        lang=eff_lang,
        doctor_name=doc,
        history=history_dicts,
        concise=payload.concise,
        clinical_context=clinical_context,
        memory_summary=payload.memory_summary,
        persona_profile=payload.persona_profile,
    )
    if llm_res is not None:
        reply_text = llm_res["text"]
        return {
            "status": "answered",
            "lang": eff_lang,
            "answer": reply_text,
            "voice_summary": reply_text,
            "emote": llm_res["emote"],
            "sources": rag_res.get("sources", []) if not payload.concise else [],
            "safety_notice": "" if payload.concise else SAFETY_NOTICE[eff_lang],
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": f"llm_{llm_res['provider']}:{llm_res['model']}",
        }

    # 4. Graceful offline fallback ONLY if no LLM engine (Ollama/Gemini/OpenAI) is running.
    if extracted:
        sym_res = symptom_engine.assess(
            symptom_ids=extracted,
            free_text=payload.question,
            lang=eff_lang,
        )
        if sym_res.get("assessments"):
            top = sym_res["assessments"][0]
            spoken = (
                f"Với triệu chứng bạn nêu, khả năng phổ biến nhất thường là {top['name'].lower()}. "
                f"{_shorten_spoken(top['self_care'], 150)}"
                if eff_lang == "vi"
                else f"Based on what you shared, the most common everyday cause is {top['name']}. "
                f"{_shorten_spoken(top['self_care'], 150)}"
            )
            return {
                "status": "answered",
                "lang": eff_lang,
                "answer": spoken,
                "voice_summary": spoken,
                "emote": "alert" if sym_res["urgency"] == "urgent_emergency" else "check",
                "sources": [],
                "safety_notice": "" if payload.concise else SAFETY_NOTICE[eff_lang],
                "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
                "mode": "objective_symptom_fallback",
            }

    if rag_res.get("status") == "answered" and rag_res.get("sources"):
        first_excerpt = rag_res["sources"][0].get("excerpt", "")
        short_reply = _shorten_spoken(first_excerpt or rag_res["answer"], 240)
        if payload.concise:
            rag_res["answer"] = short_reply
        rag_res["voice_summary"] = short_reply
        rag_res["emote"] = "speak"
        return rag_res

    fallback = (
        f"Mình là {doc}, mình đã nghe bạn nói '{payload.question}'. Bạn muốn mình hỗ trợ thêm về triệu chứng hay cách chăm sóc cụ thể nào không?"
        if eff_lang == "vi"
        else f"I'm {doc} and I heard you mention '{payload.question}'. Would you like tips on symptoms or daily self-care for that?"
    )
    return {
        "status": "answered",
        "lang": eff_lang,
        "answer": fallback,
        "voice_summary": fallback,
        "emote": "check",
        "sources": [],
        "safety_notice": "",
        "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
        "mode": "companion_fallback",
    }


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
