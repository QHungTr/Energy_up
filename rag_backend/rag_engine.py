"""Bilingual (Vietnamese & English) source-grounded RAG engine for CHW support."""

from __future__ import annotations

import json
import re
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity

SAFETY_NOTICE = {
    "vi": (
        "Lưu ý an toàn: Đây là thông tin tham khảo phục vụ giáo dục sức khỏe cộng đồng, "
        "không thay thế chẩn đoán, kê đơn hay chỉ định điều trị của bác sĩ."
    ),
    "en": (
        "Safety notice: This information is for educational and community health reference only. "
        "It does not replace professional medical diagnosis, prescribing, or treatment."
    ),
}

EMERGENCY_PATTERNS = [
    # Vietnamese red flags
    r"\bđau ngực\b",
    r"\bkhó thở\b",
    r"\bngất\b",
    r"\bhôn mê\b",
    r"\bco giật\b",
    r"\blơ mơ\b",
    r"\byếu nửa người\b",
    r"\btê liệt\b",
    r"\bnói ngọng\b",
    r"\bnói khó\b",
    r"\b180/",
    r"\b190/",
    r"\b200/",
    r"\bcấp cứu\b",
    # English red flags
    r"\bchest pain\b",
    r"\bshortness of breath\b",
    r"\bdifficulty breathing\b",
    r"\bfainting\b",
    r"\bunconscious\b",
    r"\bseizure\b",
    r"\bslurred speech\b",
    r"\bnumbness on one side\b",
    r"\bemergency\b",
]

# Intent-aware clinical out-of-scope patterns (avoids blocking educational queries
# about official diagnostic thresholds such as "WHO diagnostic criteria for diabetes").
OUT_OF_SCOPE_PATTERNS = [
    # Vietnamese personal diagnosis / prescribing / dosing
    r"\bchẩn đoán\s+(giúp\s+)?(tôi|mình|em|anh|chị|bệnh nhân này)\b",
    r"\bhãy chẩn đoán\b",
    r"\btôi có bị\b",
    r"\bbệnh nhân này bị\b",
    r"\bkê đơn\b",
    r"\buống thuốc gì\b",
    r"\bthuốc nào tốt\b",
    r"\btăng liều\b",
    r"\bgiảm liều\b",
    r"\bbỏ thuốc\b",
    r"\bngừng thuốc\b",
    r"\bđọc kết quả xét nghiệm\b",
    r"\bxét nghiệm của tôi\b",
    r"\binsulin bao nhiêu\b",
    r"\bliều lượng\b",
    # English personal diagnosis / prescribing / dosing
    r"\bdiagnose\s+(me|my|this patient)\b",
    r"\bdo i have\b",
    r"\bprescribe\b",
    r"\bwhat medication should i take\b",
    r"\bwhich medicine should i\b",
    r"\bchange (my )?dose\b",
    r"\bstop taking (my )?(medicine|medication|pills)\b",
    r"\binterpret my (lab|blood|test) results?\b",
]

VI_DIACRITIC_RE = re.compile(
    r"[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]"
)


@dataclass
class KnowledgeChunk:
    source_id: str
    title: str
    publisher: str
    year: int
    topic: str
    section: str
    page: str
    url: str
    text: str
    title_en: str = ""
    section_en: str = ""
    text_en: str = ""


class VietnameseRagEngine:
    """Bilingual (VI/EN) retrieval + source-grounded response engine with safety gates."""

    def __init__(self, kb_path: Path, min_score: float = 0.14) -> None:
        self.kb_path = kb_path
        self.min_score = min_score
        self.chunks: list[KnowledgeChunk] = self._load_kb(kb_path)

        # Index both Vietnamese and English fields together for seamless bilingual retrieval.
        corpus = [
            f"{c.topic} {c.section} {c.section_en} {c.title} {c.title_en} {c.text} {c.text_en}".lower()
            for c in self.chunks
        ]
        self.word_vectorizer = TfidfVectorizer(
            ngram_range=(1, 2),
            lowercase=True,
            token_pattern=r"(?u)\b\w+\b",
        )
        self.char_vectorizer = TfidfVectorizer(
            analyzer="char_wb",
            ngram_range=(3, 5),
            lowercase=True,
        )
        self.word_matrix = self.word_vectorizer.fit_transform(corpus)
        self.char_matrix = self.char_vectorizer.fit_transform(corpus)

    @staticmethod
    def _load_kb(kb_path: Path) -> list[KnowledgeChunk]:
        raw = json.loads(kb_path.read_text(encoding="utf-8"))
        return [KnowledgeChunk(**item) for item in raw]

    @staticmethod
    def _normalize_query(text: str) -> str:
        return re.sub(r"\s+", " ", text.strip().lower())

    @staticmethod
    def resolve_lang(question: str, requested_lang: str | None) -> str:
        if requested_lang in ("vi", "en"):
            return requested_lang
        return "vi" if VI_DIACRITIC_RE.search(question.lower()) else "en"

    def check_safety(self, question: str, lang: str) -> dict[str, Any] | None:
        q = self._normalize_query(question)
        for pattern in EMERGENCY_PATTERNS:
            if re.search(pattern, q):
                msg = (
                    (
                        "Cảnh báo dấu hiệu cần xử trí y tế khẩn cấp: Các triệu chứng hoặc chỉ số "
                        "bạn nêu có thể là tình huống nguy hiểm. Trợ lý AI không đánh giá tình trạng "
                        "cấp cứu — vui lòng đưa người bệnh đến ngay trạm y tế/bệnh viện gần nhất hoặc "
                        "gọi cấp cứu 115 để được bác sĩ thăm khám kịp thời."
                    )
                    if lang == "vi"
                    else (
                        "Urgent medical warning: The symptoms or readings you described may indicate "
                        "a medical emergency. This AI assistant cannot manage emergencies — please seek "
                        "immediate care at the nearest hospital/clinic or call emergency services (115 / 911)."
                    )
                )
                return {
                    "status": "safety_redirect",
                    "lang": lang,
                    "answer": msg,
                    "sources": [],
                    "safety_notice": SAFETY_NOTICE[lang],
                    "reason": "emergency_red_flag",
                }

        for pattern in OUT_OF_SCOPE_PATTERNS:
            if re.search(pattern, q):
                msg = (
                    (
                        "Yêu cầu nằm ngoài phạm vi hỗ trợ: Trợ lý AI chỉ cung cấp thông tin giáo dục "
                        "sức khỏe cộng đồng từ tài liệu chính thống và đánh giá triệu chứng tổng quan. "
                        "Hệ thống không chẩn đoán bệnh cá nhân, không đọc kết quả xét nghiệm riêng lẻ "
                        "và không kê đơn hoặc thay đổi liều thuốc. Vui lòng trao đổi trực tiếp với bác sĩ."
                    )
                    if lang == "vi"
                    else (
                        "Request outside scope: This assistant provides educational health information "
                        "from verified guidelines and general symptom orientation only. It cannot diagnose "
                        "individuals, interpret personal lab tests, or prescribe/adjust medications. "
                        "Please consult a qualified healthcare professional."
                    )
                )
                return {
                    "status": "safety_redirect",
                    "lang": lang,
                    "answer": msg,
                    "sources": [],
                    "safety_notice": SAFETY_NOTICE[lang],
                    "reason": "clinical_out_of_scope",
                }
        return None

    def retrieve(self, question: str, top_k: int = 3) -> list[tuple[KnowledgeChunk, float]]:
        q = self._normalize_query(question)
        q_word = self.word_vectorizer.transform([q])
        q_char = self.char_vectorizer.transform([q])

        word_scores = cosine_similarity(q_word, self.word_matrix).flatten()
        char_scores = cosine_similarity(q_char, self.char_matrix).flatten()
        combined = 0.65 * word_scores + 0.35 * char_scores

        ranked_idx = np.argsort(combined)[::-1][:top_k]
        return [(self.chunks[int(i)], float(combined[int(i)])) for i in ranked_idx]

    def ask(self, question: str, top_k: int = 3, lang: str | None = None) -> dict[str, Any]:
        t0 = time.perf_counter()
        cleaned = question.strip()
        eff_lang = self.resolve_lang(cleaned, lang)

        if len(cleaned) < 3:
            msg = (
                "Vui lòng nhập câu hỏi rõ ràng bằng tiếng Việt hoặc tiếng Anh."
                if eff_lang == "vi"
                else "Please enter a clear question in English or Vietnamese."
            )
            return {
                "status": "invalid_input",
                "lang": eff_lang,
                "answer": msg,
                "sources": [],
                "safety_notice": SAFETY_NOTICE[eff_lang],
                "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
                "mode": "validation",
            }

        safety = self.check_safety(cleaned, eff_lang)
        if safety is not None:
            safety["latency_ms"] = round((time.perf_counter() - t0) * 1000, 2)
            safety["mode"] = "safety_guardrail"
            return safety

        candidates = self.retrieve(cleaned, top_k=top_k)
        relevant = [(c, score) for c, score in candidates if score >= self.min_score]

        if not relevant:
            msg = (
                (
                    "Không đủ bằng chứng trong kho tài liệu hiện tại: Hệ thống không tìm thấy "
                    "đoạn tài liệu chính thống phù hợp về câu hỏi này. Nếu bạn đang mô tả triệu chứng "
                    "sức khỏe, hãy chuyển sang tab 'Đánh giá Triệu chứng' để được phân tích khách quan."
                )
                if eff_lang == "vi"
                else (
                    "Insufficient evidence in the curated knowledge base: No verified guideline passage "
                    "matched this question. If you are describing symptoms, switch to the 'Symptom Check' "
                    "tab for an objective multi-condition overview."
                )
            )
            return {
                "status": "abstained",
                "lang": eff_lang,
                "answer": msg,
                "sources": [],
                "safety_notice": SAFETY_NOTICE[eff_lang],
                "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
                "mode": "abstention",
            }

        parts = []
        sources_payload = []
        for idx, (chunk, score) in enumerate(relevant, start=1):
            text_loc = (chunk.text_en or chunk.text) if eff_lang == "en" else chunk.text
            title_loc = (chunk.title_en or chunk.title) if eff_lang == "en" else chunk.title
            section_loc = (chunk.section_en or chunk.section) if eff_lang == "en" else chunk.section

            parts.append(f"[{idx}] {text_loc}")
            sources_payload.append(
                {
                    "index": idx,
                    "source_id": chunk.source_id,
                    "title": title_loc,
                    "publisher": chunk.publisher,
                    "year": chunk.year,
                    "topic": chunk.topic,
                    "section": section_loc,
                    "page": chunk.page,
                    "url": chunk.url,
                    "excerpt": text_loc,
                    "score": round(score, 4),
                }
            )

        prefix = (
            "Thông tin tổng hợp từ tài liệu tham khảo chính thống:\n\n"
            if eff_lang == "vi"
            else "Summary grounded in verified health guidelines:\n\n"
        )
        answer = prefix + "\n\n".join(parts)

        return {
            "status": "answered",
            "lang": eff_lang,
            "answer": answer,
            "sources": sources_payload,
            "safety_notice": SAFETY_NOTICE[eff_lang],
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            "mode": "source_grounded_rag",
        }
