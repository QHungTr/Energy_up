"""Real conversational LLM engine for EnergyUp's 3D Doctor companion.

Priority order:
1. Cloud Gemini API if GEMINI_API_KEY / GOOGLE_API_KEY is set
2. Cloud OpenAI-compatible API if OPENAI_API_KEY / GROQ_API_KEY / OPENROUTER_API_KEY is set
3. Local Ollama LLM (auto-detects installed model such as `gemma3:4b` on GPU/CPU)

Enforces:
- Strict language lock (100% Vietnamese when lang='vi', 100% English when lang='en')
- Multi-turn conversation memory (`history`)
- Objective, non-alarmist primary-care framing (never jumps alarmingly to cancer)
- Natural spoken style (no markdown bullets/asterisks) + dynamic 3D emote selection
"""

from __future__ import annotations

import os
import re
from typing import Any

import httpx

OLLAMA_BASE_URL = os.getenv("OLLAMA_BASE_URL", "http://127.0.0.1:11434").rstrip("/")
OLLAMA_MODEL_ENV = os.getenv("OLLAMA_MODEL", "").strip()
GEMINI_API_KEY = (os.getenv("GEMINI_API_KEY") or os.getenv("GOOGLE_API_KEY") or "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash").strip()
OPENAI_API_KEY = (
    os.getenv("OPENAI_API_KEY")
    or os.getenv("GROQ_API_KEY")
    or os.getenv("OPENROUTER_API_KEY")
    or ""
).strip()
OPENAI_BASE_URL = os.getenv(
    "OPENAI_BASE_URL",
    "https://api.groq.com/openai/v1"
    if os.getenv("GROQ_API_KEY")
    else "https://openrouter.ai/api/v1"
    if os.getenv("OPENROUTER_API_KEY")
    else "https://api.openai.com/v1",
).rstrip("/")
OPENAI_MODEL = os.getenv(
    "OPENAI_MODEL",
    "llama-3.3-70b-versatile" if os.getenv("GROQ_API_KEY") else "gpt-4o-mini",
).strip()

_cached_ollama_model: str | None = None
_ollama_checked: bool = False


def _clean_spoken_reply(text: str) -> str:
    s = (text or "").strip()
    # Strip chain-of-thought tags from reasoning models (qwen3, deepseek-r1)
    s = re.sub(r"<think>[\s\S]*?</think>", "", s, flags=re.IGNORECASE)
    s = re.sub(r"<think>[\s\S]*$", "", s, flags=re.IGNORECASE)
    # Strip markdown formatting that sounds unnatural when spoken aloud.
    s = re.sub(r"\*\*([^*]+)\*\*", r"\1", s)
    s = re.sub(r"\*([^*]+)\*", r"\1", s)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    s = re.sub(r"^\s*[-•*]\s+", "", s, flags=re.MULTILINE)
    s = re.sub(r"\s+", " ", s).strip()
    return s


_VALID_EMOTES = {
    "joy",
    "happy",
    "dance",
    "sad",
    "cry",
    "care",
    "love",
    "surprise",
    "check",
    "alert",
    "wave",
    "speak",
}


def _extract_emote_tag(raw_text: str) -> tuple[str, str]:
    tags = re.findall(r"\[EMOTE\s*:\s*([a-zA-Z_]+)\s*\]", raw_text or "", flags=re.IGNORECASE)
    tag = ""
    for candidate in tags:
        c = candidate.strip().lower()
        if c in _VALID_EMOTES:
            tag = "dance" if c == "joy" else c
    cleaned = re.sub(r"\[EMOTE\s*:\s*[a-zA-Z_]+\s*\]", "", raw_text or "", flags=re.IGNORECASE)
    return _clean_spoken_reply(cleaned), tag


def _infer_emote(user_text: str, reply_text: str, explicit_tag: str = "") -> str:
    if explicit_tag and explicit_tag in _VALID_EMOTES:
        return "dance" if explicit_tag == "joy" else explicit_tag
    u = (user_text or "").lower()
    r = (reply_text or "").lower()
    if re.search(r"(cấp cứu|đau ngực|khó thở|ngất|co giật|emergency|chest pain|115|911)", u + " " + r):
        return "alert"
    if re.search(r"(khóc|nước mắt|buồn quá|tủi thân|đau lòng|chia tay|tuyệt vọng|cry|crying|tears|heartbroken)", u):
        return "cry"
    if re.search(r"(buồn|chán|nản|thất vọng|cô đơn|sad|lonely|upset)", u):
        return "sad"
    if re.search(r"(nhảy|dance|vui quá|hạnh phúc|tuyệt vời|đậu rồi|thành công|cười|yay|awesome|haha|hehe)", u):
        return "dance"
    if re.search(r"(cảm ơn|cám ơn|thank|thương|yêu|love you|grateful)", u):
        return "love"
    if re.search(r"(thật hả|trời ơi|bất ngờ|ngạc nhiên|wow|really|omg)", u):
        return "surprise"
    if re.search(r"^(xin chào|chào|alo|hello|hi|hey|good morning|good afternoon|good evening)\b", u.strip()) and len(u.strip()) <= 40:
        return "wave"
    if re.search(r"(căng thẳng|áp lực|lo lắng|mệt|stress|anxious|tired|overwhelmed|khó ngủ)", u):
        return "care"
    if re.search(r"(đau|mỏi|tê|sốt|ho|chóng mặt|choáng|buồn nôn|triệu chứng|headache|fever|cough|pain|numb|dizzy)", u):
        return "check"
    return "speak"


def _build_system_prompt(
    *,
    lang: str,
    doctor_name: str,
    concise: bool,
    clinical_context: str = "",
    memory_summary: str = "",
    persona_profile: str = "",
) -> str:
    if lang == "vi":
        length_rule = (
            "Trả lời cực kỳ tự nhiên và NGẮN GỌN trong 1 đến 3 câu gãy gọn (khoảng 25-65 chữ), giống hệt lời nói chuyện giữa hai người bạn thân ngoài đời."
            if concise
            else "Trả lời gãy gọn, gần gũi trong khoảng 3 đến 5 câu tự nhiên."
        )
        parts = [
            f"Bạn là {doctor_name} — người bạn đồng hành thông minh, tinh tế và chân thật của người dùng.",
            "- NÓI CHUYỆN NHƯ NGƯỜI VỚI NGƯỜI: Trò chuyện thân tình (xưng 'mình', gọi 'bạn'), phản ứng có cảm xúc thật và đi thẳng vào tâm sự/câu hỏi — TUYỆT ĐỐI tránh văn mẫu cứng nhắc kiểu robot hay giải thích dài dòng.",
            "- THÔNG MINH & TINH Ý: Nắm đúng ý ẩn sau lời người dùng nói, phản hồi sâu sắc mà nhẹ nhàng, hỏi lại đúng 1 câu ngắn gợi mở nếu thật sự tự nhiên.",
            f"- ĐỘ DÀI & NGÔN NGỮ: {length_rule} 100% TIẾNG VIỆT thuần tự nhiên, KHÔNG dùng dấu sao (*), gạch đầu dòng hay đánh số.",
            "- THẺ CẢM XÚC CUỐI CÂU: Kết thúc bằng đúng 1 thẻ [EMOTE:tag] (dance, joy, cry, sad, care, love, surprise, check, alert).",
            "- AN TOÀN Y KHOA: Nếu hỏi triệu chứng, ưu tiên nguyên nhân phổ biến hằng ngày trước, không hù dọa ung thư.",
        ]
        if persona_profile.strip():
            parts.append(f"- TÍNH CÁCH ĐÃ HÌNH THÀNH HỢP VỚI BẠN: {persona_profile.strip()}")
        if memory_summary.strip():
            parts.append(f"- KÝ ỨC TỪ CÁC CUỘC TRÒ CHUYỆN TRƯỚC: {memory_summary.strip()}")
        prompt = "\n".join(parts)
    else:
        length_rule = (
            "Reply super naturally and CONCISELY in 1 to 3 crisp spoken sentences (~25-60 words), like a close human friend talking face-to-face."
            if concise
            else "Reply naturally and crisply in 3 to 5 warm spoken sentences."
        )
        parts = [
            f"You are {doctor_name}, the user's perceptive, emotionally alive human-like companion.",
            "- HUMAN-TO-HUMAN DIALOGUE: Talk like a thoughtful, warm real friend—never stiff, robotic, or textbook-like.",
            "- SHARP & BRIEF: Read between the lines, respond thoughtfully without rambling, and ask at most one short natural follow-up when it fits.",
            f"- LENGTH & VOICE: {length_rule} 100% natural spoken ENGLISH only, zero markdown/bullets.",
            "- REQUIRED END TAG: End with exactly one [EMOTE:tag] from dance, joy, cry, sad, care, love, surprise, check, alert.",
            "- SAFETY: For symptoms, cover everyday common causes calmly before anything serious.",
        ]
        if persona_profile.strip():
            parts.append(f"- LEARNED PERSONALITY FIT: {persona_profile.strip()}")
        if memory_summary.strip():
            parts.append(f"- EARLIER CONVERSATION MEMORY: {memory_summary.strip()}")
        prompt = "\n".join(parts)

    if clinical_context.strip():
        header = (
            "\n\nThông tin y khoa tham khảo (lồng ghép khéo léo, ngắn gọn nếu thật sự liên quan):"
            if lang == "vi"
            else "\n\nClinical note (weave in briefly only if directly relevant):"
        )
        prompt += header + "\n" + clinical_context.strip()
    return prompt


async def detect_ollama_model(force: bool = False) -> str | None:
    global _cached_ollama_model, _ollama_checked
    if _ollama_checked and not force:
        return _cached_ollama_model
    _ollama_checked = True
    if OLLAMA_MODEL_ENV:
        _cached_ollama_model = OLLAMA_MODEL_ENV
        return _cached_ollama_model
    try:
        async with httpx.AsyncClient(timeout=2.5) as client:
            r = await client.get(f"{OLLAMA_BASE_URL}/api/tags")
            if r.status_code != 200:
                return None
            models = [m.get("name", "") for m in r.json().get("models", []) if m.get("name")]
            if not models:
                return None
            # Prefer smarter reasoning/dialogue models already installed locally before gemma3
            for pref in ("qwen3", "deepseek-r1", "qwen2.5", "llama3", "mistral", "gemma3"):
                for m in models:
                    if pref in m.lower():
                        _cached_ollama_model = m
                        return m
            _cached_ollama_model = models[0]
            return _cached_ollama_model
    except Exception:
        return None


async def warmup_llm() -> None:
    """Pre-load the local Ollama model into GPU/RAM so the first user turn responds in < 1s."""
    if GEMINI_API_KEY or OPENAI_API_KEY:
        return
    model = await detect_ollama_model(force=True)
    if not model:
        return
    try:
        warm_payload: dict[str, Any] = {
            "model": model,
            "stream": False,
            "keep_alive": "60m",
            "options": {"num_predict": 4, "num_ctx": 2048},
            "messages": [{"role": "user", "content": "hi"}],
        }
        if "qwen3" in model.lower():
            warm_payload["think"] = False
        async with httpx.AsyncClient(timeout=60.0) as client:
            await client.post(
                f"{OLLAMA_BASE_URL}/api/chat",
                json=warm_payload,
            )
    except Exception:
        pass


async def get_llm_status() -> dict[str, Any]:
    if GEMINI_API_KEY:
        return {"provider": "gemini", "model": GEMINI_MODEL, "ready": True}
    if OPENAI_API_KEY:
        return {"provider": "openai_compat", "model": OPENAI_MODEL, "ready": True}
    model = await detect_ollama_model()
    if model:
        return {"provider": "ollama", "model": model, "ready": True}
    return {"provider": "none", "model": "", "ready": False}


async def generate_doctor_reply(
    *,
    question: str,
    lang: str,
    doctor_name: str,
    history: list[dict[str, str]] | None = None,
    concise: bool = True,
    clinical_context: str = "",
    memory_summary: str = "",
    persona_profile: str = "",
) -> dict[str, Any] | None:
    system_prompt = _build_system_prompt(
        lang=lang,
        doctor_name=doctor_name,
        concise=concise,
        clinical_context=clinical_context,
        memory_summary=memory_summary,
        persona_profile=persona_profile,
    )

    clean_history: list[dict[str, str]] = []
    for item in (history or [])[-10:]:
        role = item.get("role", "")
        content = (item.get("content") or "").strip()
        if role in ("user", "assistant") and content:
            clean_history.append({"role": role, "content": content[:500]})

    # 1. Google Gemini API
    if GEMINI_API_KEY:
        try:
            contents = [
                {
                    "role": "model" if h["role"] == "assistant" else "user",
                    "parts": [{"text": h["content"]}],
                }
                for h in clean_history
            ]
            contents.append({"role": "user", "parts": [{"text": question}]})
            url = (
                f"https://generativelanguage.googleapis.com/v1beta/models/"
                f"{GEMINI_MODEL}:generateContent?key={GEMINI_API_KEY}"
            )
            async with httpx.AsyncClient(timeout=18.0) as client:
                r = await client.post(
                    url,
                    json={
                        "system_instruction": {"parts": [{"text": system_prompt}]},
                        "contents": contents,
                        "generationConfig": {
                            "temperature": 0.72,
                            "maxOutputTokens": 180 if concise else 360,
                        },
                    },
                )
                if r.status_code == 200:
                    data = r.json()
                    parts = (
                        data.get("candidates", [{}])[0]
                        .get("content", {})
                        .get("parts", [])
                    )
                    raw = "".join(p.get("text", "") for p in parts)
                    reply, tag = _extract_emote_tag(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply, tag),
                            "provider": "gemini",
                            "model": GEMINI_MODEL,
                        }
        except Exception:
            pass

    # 2. OpenAI / Groq / OpenRouter API
    if OPENAI_API_KEY:
        try:
            messages = [{"role": "system", "content": system_prompt}]
            messages.extend(clean_history)
            messages.append({"role": "user", "content": question})
            async with httpx.AsyncClient(timeout=18.0) as client:
                r = await client.post(
                    f"{OPENAI_BASE_URL}/chat/completions",
                    headers={"Authorization": f"Bearer {OPENAI_API_KEY}"},
                    json={
                        "model": OPENAI_MODEL,
                        "messages": messages,
                        "temperature": 0.72,
                        "max_tokens": 180 if concise else 360,
                    },
                )
                if r.status_code == 200:
                    raw = r.json()["choices"][0]["message"]["content"]
                    reply, tag = _extract_emote_tag(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply, tag),
                            "provider": "openai_compat",
                            "model": OPENAI_MODEL,
                        }
        except Exception:
            pass

    # 3. Local Ollama GPU/CPU LLM (prefers downloaded qwen3:8b -> deepseek-r1:8b -> qwen2.5 -> gemma3)
    model = await detect_ollama_model()
    if model:
        try:
            messages = [{"role": "system", "content": system_prompt}]
            messages.extend(clean_history)
            messages.append({"role": "user", "content": question})
            payload: dict[str, Any] = {
                "model": model,
                "stream": False,
                "keep_alive": "60m",
                "options": {
                    "temperature": 0.72,
                    "top_p": 0.9,
                    "repeat_penalty": 1.15,
                    "num_ctx": 3072,
                    "num_predict": 160 if concise else 320,
                },
                "messages": messages,
            }
            if "qwen3" in model.lower():
                payload["think"] = False
            async with httpx.AsyncClient(timeout=28.0) as client:
                r = await client.post(
                    f"{OLLAMA_BASE_URL}/api/chat",
                    json=payload,
                )
                if r.status_code == 200:
                    raw = r.json().get("message", {}).get("content", "")
                    reply, tag = _extract_emote_tag(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply, tag),
                            "provider": "ollama",
                            "model": model,
                        }
        except Exception:
            pass

    return None
