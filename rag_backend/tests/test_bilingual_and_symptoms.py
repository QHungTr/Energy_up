"""Verify bilingual (VI/EN) RAG engine and objective multi-disease symptom checker."""

from pathlib import Path
import sys

BASE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BASE))

from rag_engine import VietnameseRagEngine  # noqa: E402
from symptom_engine import ObjectiveSymptomEngine  # noqa: E402

rag = VietnameseRagEngine(BASE / "data" / "knowledge_base.json", min_score=0.14)
sym = ObjectiveSymptomEngine(BASE / "data" / "symptoms_catalog.json")

# 1. Bilingual RAG tests
r_vi_diag_criteria = rag.ask(
    "Tiêu chuẩn xét nghiệm đường huyết lúc đói và HbA1c chẩn đoán đái tháo đường?",
    lang="vi",
)
assert r_vi_diag_criteria["status"] == "answered", f"Expected answered, got {r_vi_diag_criteria}"
assert any(s["source_id"] == "WHO-DM-02" for s in r_vi_diag_criteria["sources"])

r_en_htn = rag.ask("What is the WHO blood pressure threshold for hypertension?", lang="en")
assert r_en_htn["status"] == "answered", r_en_htn
assert "140/90" in r_en_htn["answer"], r_en_htn["answer"]
assert r_en_htn["lang"] == "en"

r_en_safety = rag.ask("Please prescribe diabetes medication for me", lang="en")
assert r_en_safety["status"] == "safety_redirect", r_en_safety
assert r_en_safety["lang"] == "en"

r_vi_safety = rag.ask("Hãy chẩn đoán tôi có bị tiểu đường không?", lang="vi")
assert r_vi_safety["status"] == "safety_redirect", r_vi_safety

# 2. Objective Symptom Assessment tests (anti-alarmism & multi-system coverage)
s_headache = sym.assess(free_text="Tôi bị đau đầu và mệt mỏi mấy hôm nay", lang="vi")
assert s_headache["status"] == "assessed"
assert s_headache["urgency"] == "self_care", s_headache
assert s_headache["assessments"][0]["id"] == "tension_headache_fatigue", s_headache["assessments"]
assert "ung thư" not in s_headache["assessments"][0]["name"].lower()

s_en_cold = sym.assess(free_text="I have a runny nose, sore throat and dry cough", lang="en")
assert s_en_cold["status"] == "assessed"
assert s_en_cold["assessments"][0]["id"] == "common_cold", s_en_cold["assessments"]
assert s_en_cold["lang"] == "en"
assert s_en_cold["voice_summary"]

s_gerd = sym.assess(free_text="hay bị ợ chua và đau bụng đầy hơi sau khi ăn", lang="vi")
assert s_gerd["assessments"][0]["id"] == "gerd_gastritis", s_gerd["assessments"]

s_dm = sym.assess(symptom_ids=["excessive_thirst", "frequent_urination", "fatigue"], lang="en")
assert s_dm["assessments"][0]["id"] == "diabetes_screening", s_dm["assessments"]
assert s_dm["urgency"] == "routine_clinic", s_dm

s_urgent = sym.assess(symptom_ids=["chest_pain", "shortness_of_breath"], lang="en")
assert s_urgent["urgency"] == "urgent_emergency", s_urgent
assert len(s_urgent["red_flags"]) == 2

print("ALL BILINGUAL RAG + OBJECTIVE SYMPTOM TESTS PASSED!")
print("Catalog:", len(sym.categories), "categories,", len(sym.symptoms), "symptoms,", len(sym.conditions), "conditions")
