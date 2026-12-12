"""Objective, prevalence-weighted multi-disease symptom assessment engine (VI & EN).

Designed explicitly to counter alarmist symptom checkers that jump to cancer or rare
catastrophic conditions for everyday symptoms. Prioritises common primary-care causes
using base-rate weighting while keeping clear red-flag emergency triage.
"""

from __future__ import annotations

import json
import re
import time
from pathlib import Path
from typing import Any


DISCLAIMER = {
    "vi": (
        "Đánh giá khách quan chỉ mang tính tham khảo ban đầu, không phải chẩn đoán y khoa. "
        "Các nguyên nhân phổ biến và nhẹ thường chiếm đa số trong thực tế; bệnh lý nghiêm trọng "
        "(như ung thư) hiếm khi là nguyên nhân đầu tiên của triệu chứng thông thường ngắn ngày, "
        "nhưng cần đi khám bác sĩ nếu triệu chứng kéo dài bất thường hoặc có dấu hiệu cảnh báo."
    ),
    "en": (
        "This objective overview is for initial orientation only, not a medical diagnosis. "
        "Common, manageable conditions account for the vast majority of everyday symptoms; "
        "serious conditions (such as cancer) are statistically uncommon causes of short-term "
        "nonspecific symptoms, though persistent or worsening symptoms should always be checked by a doctor."
    ),
}

URGENCY_META = {
    "urgent_emergency": {
        "vi_label": "Cần đi khám / Cấp cứu ngay",
        "en_label": "Seek Urgent / Emergency Care Now",
        "vi_advice": (
            "Bạn đã chọn hoặc mô tả dấu hiệu cảnh báo nguy hiểm. Không nên tự theo dõi tại nhà — "
            "hãy đến cơ sở y tế gần nhất hoặc gọi cấp cứu 115 ngay."
        ),
        "en_advice": (
            "One or more red-flag warning signs were detected. Do not wait at home — "
            "seek immediate evaluation at the nearest emergency clinic or call 115 / 911."
        ),
    },
    "soon_24_48h": {
        "vi_label": "Nên khám bác sĩ trong 24–48 giờ",
        "en_label": "See a Doctor Within 24–48 Hours",
        "vi_advice": (
            "Các triệu chứng nên được bác sĩ hoặc trạm y tế kiểm tra sớm (xét nghiệm cơ bản "
            "hoặc đo chỉ số) để xử trí chính xác, thay vì tự dùng thuốc."
        ),
        "en_advice": (
            "These symptoms benefit from timely clinical evaluation (such as basic blood, "
            "urine, or blood-pressure checks) rather than self-medication."
        ),
    },
    "routine_clinic": {
        "vi_label": "Theo dõi & hẹn khám định kỳ nếu không giảm",
        "en_label": "Monitor & Schedule a Routine Check if Persistent",
        "vi_advice": (
            "Chưa thấy dấu hiệu cấp cứu. Nếu triệu chứng đã kéo dài hơn 1–2 tuần hoặc lặp lại "
            "nhiều lần, hãy đặt lịch khám tổng quát để bác sĩ kiểm tra nguyên nhân cụ thể."
        ),
        "en_advice": (
            "No emergency red flags detected. Because symptoms are ongoing or multi-system, "
            "booking a routine primary-care visit is a sensible next step if they do not improve."
        ),
    },
    "self_care": {
        "vi_label": "Chăm sóc tại nhà & theo dõi 3–5 ngày",
        "en_label": "Home Care & Monitor for 3–5 Days",
        "vi_advice": (
            "Triệu chứng hiện tại thường gặp ở các nguyên nhân lành tính/tự giới hạn. "
            "Hãy áp dụng biện pháp chăm sóc an toàn và đi khám nếu nặng lên hoặc kéo dài hơn 7 ngày."
        ),
        "en_advice": (
            "These symptoms most commonly reflect mild, self-limiting causes. Use supportive "
            "self-care and consult a clinician if symptoms worsen or persist beyond 7 days."
        ),
    },
}

LIKELIHOOD_BANDS = {
    "high": {
        "vi": "Phù hợp cao · Nguyên nhân thường gặp",
        "en": "Strong match · Common primary-care cause",
    },
    "moderate": {
        "vi": "Khả năng trung bình · Đáng cân nhắc",
        "en": "Moderate match · Worth considering",
    },
    "lower": {
        "vi": "Ít điển hình hơn · Cân nhắc nếu kéo dài",
        "en": "Lower match · Consider if persistent",
    },
}

BASE_RATE_LABEL = {
    "very_common": {"vi": "Rất phổ biến", "en": "Very common"},
    "common": {"vi": "Phổ biến", "en": "Common"},
    "moderate": {"vi": "Trung bình", "en": "Moderate"},
}


class ObjectiveSymptomEngine:
    """Base-rate-weighted multi-disease symptom assessment engine."""

    def __init__(self, catalog_path: Path) -> None:
        raw = json.loads(catalog_path.read_text(encoding="utf-8"))
        self.categories: list[dict[str, Any]] = raw["categories"]
        self.symptoms: list[dict[str, Any]] = raw["symptoms"]
        self.conditions: list[dict[str, Any]] = raw["conditions"]
        self.symptom_by_id: dict[str, dict[str, Any]] = {s["id"]: s for s in self.symptoms}

    def get_catalog(self, lang: str = "vi") -> dict[str, Any]:
        eff = "en" if lang == "en" else "vi"
        return {
            "lang": eff,
            "categories": [
                {"id": c["id"], "label": c[eff]} for c in self.categories
            ],
            "symptoms": [
                {
                    "id": s["id"],
                    "category": s["category"],
                    "label": s[eff],
                    "red_flag": bool(s.get("red_flag", False)),
                }
                for s in self.symptoms
            ],
            "condition_count": len(self.conditions),
        }

    def extract_symptoms_from_text(self, text: str) -> list[str]:
        if not text or not text.strip():
            return []
        q = re.sub(r"\s+", " ", text.strip().lower())
        found: list[str] = []
        for s in self.symptoms:
            for syn in s.get("synonyms", []):
                syn_low = syn.lower()
                # Match multi-word phrases directly, short tokens with word boundaries.
                if " " in syn_low or "/" in syn_low:
                    if syn_low in q:
                        found.append(s["id"])
                        break
                else:
                    if re.search(rf"(?<!\w){re.escape(syn_low)}(?!\w)", q):
                        found.append(s["id"])
                        break
        return found

    def assess(
        self,
        symptom_ids: list[str] | None = None,
        free_text: str = "",
        duration: str = "acute_1_3d",
        lang: str = "vi",
    ) -> dict[str, Any]:
        t0 = time.perf_counter()
        eff = "en" if lang == "en" else "vi"

        selected: list[str] = []
        seen: set[str] = set()
        for sid in (symptom_ids or []):
            if sid in self.symptom_by_id and sid not in seen:
                selected.append(sid)
                seen.add(sid)
        for sid in self.extract_symptoms_from_text(free_text):
            if sid not in seen:
                selected.append(sid)
                seen.add(sid)

        if not selected:
            msg = (
                "Chưa nhận diện được triệu chứng cụ thể. Hãy chọn ít nhất 1 triệu chứng từ danh sách "
                "hoặc nói/nhập rõ biểu hiện của bạn (ví dụ: đau đầu, mệt mỏi, sốt, ho, ợ chua...)."
                if eff == "vi"
                else "No specific symptoms detected yet. Please select at least one symptom chip or "
                "type/speak what you are experiencing (e.g., headache, fatigue, fever, cough, heartburn)."
            )
            return {
                "status": "no_symptoms",
                "lang": eff,
                "urgency": "self_care",
                "urgency_label": URGENCY_META["self_care"][f"{eff}_label"],
                "urgency_advice": msg,
                "detected_symptoms": [],
                "red_flags": [],
                "objective_note": DISCLAIMER[eff],
                "assessments": [],
                "voice_summary": msg,
                "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
            }

        red_flags = [
            self.symptom_by_id[sid][eff]
            for sid in selected
            if self.symptom_by_id[sid].get("red_flag", False)
        ]

        # Score every condition with prevalence weighting so common causes rank objectively first.
        scored: list[tuple[float, float, dict[str, Any], list[str]]] = []
        selected_set = set(selected)
        for cond in self.conditions:
            c_syms: dict[str, float] = cond["symptoms"]
            matched_ids = [sid for sid in selected if sid in c_syms]
            if not matched_ids:
                continue

            matched_weight = sum(c_syms[sid] for sid in matched_ids)
            query_coverage = len(matched_ids) / max(len(selected_set), 1)
            cond_coverage = matched_weight / max(sum(c_syms.values()), 1e-6)
            # Combine query coverage, condition fit, and primary-care base-rate prior.
            raw_fit = 0.58 * query_coverage + 0.42 * cond_coverage
            weighted_score = raw_fit * float(cond.get("prevalence_weight", 1.0))

            # Mild bonus when multiple symptoms corroborate the same condition.
            if len(matched_ids) >= 2:
                weighted_score *= 1.15
            if len(matched_ids) >= 3:
                weighted_score *= 1.10

            scored.append((weighted_score, raw_fit, cond, matched_ids))

        scored.sort(key=lambda x: x[0], reverse=True)
        top_items = scored[:4]

        # Determine objective urgency level without alarmism.
        if red_flags:
            urgency = "urgent_emergency"
        elif any(sid in selected_set for sid in ("painful_urination", "cold_sweat_tremor")) or (
            "fever" in selected_set and ("skin_rash_itch" in selected_set or duration != "acute_1_3d")
        ):
            urgency = "soon_24_48h"
        elif duration == "chronic_over_2w" or any(
            sid in selected_set for sid in ("high_bp_reading", "excessive_thirst", "weight_loss", "pale_skin_breathless")
        ):
            urgency = "routine_clinic"
        else:
            urgency = "self_care"

        top_score = top_items[0][0] if top_items else 1.0
        assessments: list[dict[str, Any]] = []
        for idx, (w_score, raw_fit, cond, matched_ids) in enumerate(top_items):
            ratio = w_score / max(top_score, 1e-6)
            if idx == 0 and (raw_fit >= 0.35 or len(matched_ids) >= 2):
                band = "high"
            elif ratio >= 0.72:
                band = "moderate"
            else:
                band = "lower"

            assessments.append(
                {
                    "id": cond["id"],
                    "name": cond[f"{eff}_name"],
                    "base_rate": BASE_RATE_LABEL[cond["base_rate"]][eff],
                    "likelihood_band": band,
                    "likelihood_label": LIKELIHOOD_BANDS[band][eff],
                    "matched_symptoms": [self.symptom_by_id[m][eff] for m in matched_ids],
                    "summary": cond[f"{eff}_summary"],
                    "self_care": cond[f"{eff}_care"],
                    "when_to_see_doctor": cond[f"{eff}_doctor"],
                }
            )

        # Objective anti-alarmism explanation calibrated to duration and red flags.
        if red_flags:
            obj_note = URGENCY_META["urgent_emergency"][f"{eff}_advice"]
        elif duration == "chronic_over_2w":
            obj_note = (
                "Triệu chứng kéo dài trên 2 tuần vẫn thường do nguyên nhân lành tính hoặc mạn tính "
                "dễ quản lý (như trào ngược dạ dày, viêm mũi dị ứng, thiếu máu, căng thẳng hoặc tăng huyết áp), "
                "không nên tự suy đoán bệnh hiểm nghèo — tuy nhiên bạn nên đi khám tổng quát để làm xét nghiệm xác định."
                if eff == "vi"
                else "Even when symptoms last over 2 weeks, benign or manageable chronic causes (such as reflux, "
                "allergies, anaemia, stress, or elevated blood pressure) remain far more common than cancer — "
                "still, a routine clinic check is recommended to confirm the exact cause."
            )
        else:
            obj_note = (
                "Đánh giá khách quan theo tần suất thực tế: các triệu chứng bạn nêu thường liên quan "
                "đến những nguyên nhân phổ biến và dễ kiểm soát (như nhiễm siêu vi nhẹ, căng thẳng, tiêu hóa hoặc dị ứng) "
                "hơn là bệnh hiếm gặp hay ung thư. Dưới đây là các khả năng phổ biến cần cân nhắc trước."
                if eff == "vi"
                else "Objective prevalence-based view: these symptoms are statistically much more likely to come "
                "from common, manageable causes (such as mild viral illness, stress, reflux, or allergies) "
                "than from rare serious illnesses like cancer. Here are the most common possibilities first."
            )

        # Build concise natural spoken summary for TTS voice assistant.
        top_names = ", ".join(a["name"] for a in assessments[:2])
        if eff == "vi":
            if red_flags:
                voice_summary = (
                    f"Cảnh báo khẩn cấp. Ghi nhận dấu hiệu nguy hiểm gồm {', '.join(red_flags)}. "
                    "Bạn nên đến ngay cơ sở y tế gần nhất hoặc gọi cấp cứu 115."
                )
            elif assessments:
                voice_summary = (
                    f"Mức độ khuyến nghị: {URGENCY_META[urgency]['vi_label']}. "
                    f"Theo đánh giá khách quan ưu tiên nguyên nhân phổ biến, các khả năng thường gặp nhất là: {top_names}. "
                    f"{assessments[0]['self_care']} {assessments[0]['when_to_see_doctor']}"
                )
            else:
                voice_summary = URGENCY_META[urgency]["vi_advice"]
        else:
            if red_flags:
                voice_summary = (
                    f"Urgent medical alert. Red flag symptoms detected: {', '.join(red_flags)}. "
                    "Please seek immediate emergency care or call emergency services."
                )
            elif assessments:
                voice_summary = (
                    f"Recommended care level: {URGENCY_META[urgency]['en_label']}. "
                    f"Based on common primary-care causes rather than alarmist rare diagnoses, the top possibilities are: {top_names}. "
                    f"{assessments[0]['self_care']} {assessments[0]['when_to_see_doctor']}"
                )
            else:
                voice_summary = URGENCY_META[urgency]["en_advice"]

        return {
            "status": "assessed",
            "lang": eff,
            "urgency": urgency,
            "urgency_label": URGENCY_META[urgency][f"{eff}_label"],
            "urgency_advice": URGENCY_META[urgency][f"{eff}_advice"],
            "detected_symptoms": [self.symptom_by_id[sid][eff] for sid in selected],
            "red_flags": red_flags,
            "objective_note": obj_note,
            "disclaimer": DISCLAIMER[eff],
            "assessments": assessments,
            "voice_summary": voice_summary,
            "latency_ms": round((time.perf_counter() - t0) * 1000, 2),
        }
