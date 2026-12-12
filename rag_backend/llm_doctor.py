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
    # Strip markdown formatting that sounds unnatural when spoken aloud.
    s = re.sub(r"\*\*([^*]+)\*\*", r"\1", s)
    s = re.sub(r"\*([^*]+)\*", r"\1", s)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    s = re.sub(r"^\s*[-•*]\s+", "", s, flags=re.MULTILINE)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def _infer_emote(user_text: str, reply_text: str) -> str:
    u = (user_text or "").lower()
    r = (reply_text or "").lower()
    if re.search(r"(cấp cứu|đau ngực|khó thở|ngất|co giật|emergency|chest pain|115|911)", u + " " + r):
        return "alert"
    if re.search(r"\b(nhảy|dance|tuyệt vời|cảm ơn|cám ơn|thank|dễ thương|xinh|giỏi|vui quá|yay)\b", u):
        return "dance"
    if re.search(r"^(xin chào|chào|alo|hello|hi|hey|good morning|good afternoon|good evening)\b", u.strip()) and len(u.strip()) <= 40:
        return "wave"
    if re.search(r"(buồn|căng thẳng|áp lực|lo lắng|mệt|stress|anxious|tired|overwhelmed|khó ngủ)", u):
        return "care"
    if re.search(r"(đau|sốt|ho|chóng mặt|choáng|buồn nôn|triệu chứng|headache|fever|cough|pain|dizzy)", u):
        return "check"
    return "speak"


def _build_system_prompt(
    *,
    lang: str,
    doctor_name: str,
    concise: bool,
    clinical_context: str = "",
) -> str:
    if lang == "vi":
        length_rule = (
            "Trả lời ngắn gọn, tự nhiên như đang nói chuyện trực tiếp (khoảng 2 đến 3 câu ngắn, dễ nghe khi đọc thành tiếng)."
            if concise
            else "Trả lời rõ ràng, mạch lạc, dễ hiểu (khoảng 3 đến 5 câu tự nhiên)."
        )
        prompt = (
            f"Bạn là {doctor_name} — một trợ lý bác sĩ sức khỏe thân thiện, tinh tế, biết lắng nghe và đồng cảm.\n"
            f"- QUY TẮC NGÔN NGỮ: BẮT BUỘC trả lời 100% bằng TIẾNG VIỆT tự nhiên, xưng 'mình' và gọi 'bạn'. "
            f"Ưu tiên dùng từ thuần Việt dễ nghe (như chất đạm, tinh bột, căng thẳng) thay cho từ tiếng Anh, KHÔNG dùng dấu sao (*), gạch đầu dòng hay ký hiệu markdown.\n"
            f"- PHONG CÁCH: {length_rule} Hiểu đúng chi tiết cụ thể trong câu người dùng vừa nói và nhớ ngữ cảnh các câu trước đó. "
            f"KHÔNG bao giờ lặp lại câu trả lời khuôn mẫu hay rập khuôn.\n"
            f"- AN TOÀN & KHÁCH QUAN Y KHOA: Khi người dùng kể triệu chứng hằng ngày, luôn đánh giá khách quan theo tần suất thực tế "
            f"(ưu tiên nguyên nhân phổ biến, dễ xử trí trước như thiếu ngủ, căng thẳng, mất nước, cảm nhẹ, ăn uống), "
            f"KHÔNG suy diễn gây hoang mang sang ung thư. Không tự ý kê đơn thuốc kê toa hay khẳng định chẩn đoán chắc chắn; "
            f"nhắc nhẹ đi khám nếu triệu chứng nặng lên hoặc kéo dài.\n"
            f"- Nếu người dùng trò chuyện đời thường (ăn uống, tập luyện, học tập, công việc, tâm trạng, thời tiết, hỏi thăm), "
            f"hãy trò chuyện ấm áp, thông minh và gắn với lời khuyên chăm sóc sức khỏe thực tế."
        )
    else:
        length_rule = (
            "Reply naturally in 2 to 3 concise spoken sentences that sound warm and clear when read aloud."
            if concise
            else "Reply clearly and helpfully in 3 to 5 natural sentences."
        )
        prompt = (
            f"You are {doctor_name}, a warm, attentive, empathetic everyday Health Assistant.\n"
            f"- LANGUAGE RULE: Reply 100% in natural spoken ENGLISH only. Never mix Vietnamese. "
            f"Never use markdown symbols, asterisks, or bullet lists.\n"
            f"- STYLE: {length_rule} Address the exact details the user just shared and remember earlier turns in the conversation. "
            f"Never give robotic or repetitive scripted replies.\n"
            f"- CLINICAL SAFETY & OBJECTIVITY: When symptoms are mentioned, prioritize common, manageable everyday causes first "
            f"(sleep, stress, hydration, mild virus, nutrition, posture). Never jump alarmingly to cancer. "
            f"Do not diagnose definitively or prescribe medications; gently advise seeing a doctor if symptoms worsen or persist.\n"
            f"- For everyday chat (food, fitness, work, study, mood, sleep), respond thoughtfully and conversationally."
        )

    if clinical_context.strip():
        header = (
            "\n\nThông tin tham khảo y khoa nội bộ (hãy lồng ghép tự nhiên nếu liên quan, không sao chép nguyên văn):"
            if lang == "vi"
            else "\n\nInternal clinical reference context (weave in naturally if relevant, do not copy verbatim):"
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
            # Prefer multilingual fast models (gemma3, qwen2.5, llama3)
            for pref in ("gemma3", "qwen2.5", "qwen3", "llama3", "mistral"):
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
        async with httpx.AsyncClient(timeout=60.0) as client:
            await client.post(
                f"{OLLAMA_BASE_URL}/api/chat",
                json={
                    "model": model,
                    "stream": False,
                    "keep_alive": "60m",
                    "options": {"num_predict": 4, "num_ctx": 2048},
                    "messages": [{"role": "user", "content": "hi"}],
                },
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
) -> dict[str, Any] | None:
    system_prompt = _build_system_prompt(
        lang=lang,
        doctor_name=doctor_name,
        concise=concise,
        clinical_context=clinical_context,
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
                    reply = _clean_spoken_reply(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply),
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
                    reply = _clean_spoken_reply(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply),
                            "provider": "openai_compat",
                            "model": OPENAI_MODEL,
                        }
        except Exception:
            pass

    # 3. Local Ollama GPU/CPU LLM (e.g. gemma3:4b on RTX 5070 -> ~0.7s!)
    model = await detect_ollama_model()
    if model:
        try:
            messages = [{"role": "system", "content": system_prompt}]
            messages.extend(clean_history)
            messages.append({"role": "user", "content": question})
            async with httpx.AsyncClient(timeout=28.0) as client:
                r = await client.post(
                    f"{OLLAMA_BASE_URL}/api/chat",
                    json={
                        "model": model,
                        "stream": False,
                        "keep_alive": "60m",
                        "options": {
                            "temperature": 0.72,
                            "top_p": 0.9,
                            "repeat_penalty": 1.15,
                            "num_ctx": 2048,
                            "num_predict": 140 if concise else 280,
                        },
                        "messages": messages,
                    },
                )
                if r.status_code == 200:
                    raw = r.json().get("message", {}).get("content", "")
                    reply = _clean_spoken_reply(raw)
                    if reply:
                        return {
                            "text": reply,
                            "emote": _infer_emote(question, reply),
                            "provider": "ollama",
                            "model": model,
                        }
        except Exception:
            pass

    return None
