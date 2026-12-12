"""Generate a publication-grade system architecture diagram for Chapter 3."""

from pathlib import Path
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches

OUT_DIR = Path(r"d:\DSAI\Energy_up-main\docs\figures")
OUT_DIR.mkdir(parents=True, exist_ok=True)


def draw_box(ax, x, y, w, h, title, subtitle="", fc="#FFFBF4", ec="#5E9E72", lw=1.6, title_color="#2E2620"):
    box = mpatches.FancyBboxPatch(
        (x, y), w, h,
        boxstyle="round,pad=0.02,rounding_size=0.03",
        facecolor=fc, edgecolor=ec, linewidth=lw,
    )
    ax.add_patch(box)
    if subtitle:
        ax.text(x + w / 2, y + h * 0.65, title, ha="center", va="center",
                fontsize=9.5, fontweight="bold", color=title_color, family="DejaVu Sans")
        ax.text(x + w / 2, y + h * 0.28, subtitle, ha="center", va="center",
                fontsize=7.8, color="#5C4A3C", family="DejaVu Sans")
    else:
        ax.text(x + w / 2, y + h / 2, title, ha="center", va="center",
                fontsize=9.5, fontweight="bold", color=title_color, family="DejaVu Sans")


def draw_arrow(ax, x1, y1, x2, y2, label="", color="#5C4A3C", rad=0.0, lx_off=0.0, ly_off=0.0):
    ax.annotate(
        "",
        xy=(x2, y2), xytext=(x1, y1),
        arrowprops=dict(arrowstyle="-|>,head_width=0.25,head_length=0.45",
                        color=color, lw=1.4, connectionstyle=f"arc3,rad={rad}"),
    )
    if label:
        mx = (x1 + x2) / 2 + lx_off
        my = (y1 + y2) / 2 + ly_off
        ax.text(mx, my, label, ha="center", va="center", fontsize=7.5, color=color,
                bbox=dict(boxstyle="round,pad=0.18", fc="white", ec="none", alpha=0.85))


fig, ax = plt.subplots(figsize=(10.5, 6.2), dpi=240)
ax.set_xlim(0, 10)
ax.set_ylim(0, 6.2)
ax.axis("off")
fig.patch.set_facecolor("white")

# Title banner
ax.text(5.0, 5.95, "Modular System Architecture: EnergyUp Client + Isolated Vietnamese RAG Microservice",
        ha="center", va="center", fontsize=11.5, fontweight="bold", color="#2E2620")

# Left column: Client Shell (EnergyUp Flutter)
client_bg = mpatches.FancyBboxPatch((0.25, 1.35), 2.8, 4.25,
    boxstyle="round,pad=0.02,rounding_size=0.05", facecolor="#FAF1E5", edgecolor="#C2895C", lw=1.4, ls="--")
ax.add_patch(client_bg)
ax.text(1.65, 5.42, "EnergyUp Flutter Client (EN | VI)", ha="center", va="center",
        fontsize=9, fontweight="bold", color="#8C5932")

draw_box(ax, 0.45, 4.35, 2.4, 0.8, "Wellness Tabs",
         "Today · Journal · Energy\nInsights · Journey · Profile", fc="#FFFBF4", ec="#C2895C")
draw_box(ax, 0.45, 2.95, 2.4, 0.95, "Health AI Companion Tab",
         "health_ai_screen.dart\nQuick Prompts · Cited Cards", fc="#EAF3EC", ec="#5E9E72", lw=2.0)
draw_box(ax, 0.45, 1.60, 2.4, 0.95, "REST Clients (api_config.dart)",
         "ApiService (:4000) — Auth/Sync\nRagService (:8000) — Stateless", fc="#FFFBF4", ec="#94806B")

# Data isolation note
ax.text(1.65, 0.85, "Privacy Boundary:\nCheck-in & journal records are NEVER\nsent to the RAG backend.",
        ha="center", va="center", fontsize=7.8, style="italic", color="#9E4A36",
        bbox=dict(boxstyle="round,pad=0.35", fc="#FBE8DB", ec="#C57E63", lw=1.0))

# Top-right: Existing Auth/Sync Backend
draw_box(ax, 3.85, 4.45, 2.55, 0.95, "Node.js + Express API (:4000)",
         "JWT Auth (Email / Phone OTP)\nCheck-In & Reflection Sync", fc="#FFF8EE", ec="#C2895C")
draw_box(ax, 7.15, 4.45, 2.55, 0.95, "MongoDB Atlas Cloud",
         "Database: energy_up\nUsers · CheckIns · Reflections", fc="#FFF8EE", ec="#C2895C")

# Bottom-right: New Vietnamese RAG Backend
rag_bg = mpatches.FancyBboxPatch((3.65, 0.35), 6.15, 3.65,
    boxstyle="round,pad=0.02,rounding_size=0.05", facecolor="#F3F9F4", edgecolor="#5E9E72", lw=1.6)
ax.add_patch(rag_bg)
ax.text(6.72, 3.80, "Isolated Python FastAPI Vietnamese RAG Service (:8000)",
        ha="center", va="center", fontsize=9.2, fontweight="bold", color="#2E6B42")

draw_box(ax, 3.85, 2.70, 2.55, 0.85, "1. Input & Safety Guardrail",
         "Emergency Red-Flag & Clinical\nDiagnosis/Prescribing Refusal", fc="#FFF5F3", ec="#C57E63")
draw_box(ax, 3.85, 1.55, 2.55, 0.85, "2. Hybrid Vietnamese Retriever",
         "Word (1–2) + Char (3–5) TF-IDF\nCosine Similarity + Min-Score Gate", fc="#FFFFFF", ec="#5E9E72")
draw_box(ax, 3.85, 0.50, 2.55, 0.80, "3. Grounded Synthesis / Abstain",
         "Inline [1],[2] Citations + Safety Notice\n(Abstain if score < 0.14)", fc="#FFFFFF", ec="#5E9E72")

draw_box(ax, 7.05, 2.30, 2.55, 1.15, "Curated Knowledge Base",
         "knowledge_base.json (12 Chunks)\nWHO Fact Sheets + Vietnam MoH\n(QD 3192, 5481, 3087)", fc="#FFFBF4", ec="#B07A35")
draw_box(ax, 7.05, 0.65, 2.55, 1.15, "Planned Spring Upgrade",
         "Dense Vietnamese Embeddings\n(FAISS/Chroma) + Constrained LLM\n+ 60-Question Benchmark", fc="#F5F7FA", ec="#6B7C93", lw=1.2)

# Arrows
draw_arrow(ax, 2.85, 4.80, 3.85, 4.92, "HTTPS/REST", color="#8C5932", ly_off=0.18)
draw_arrow(ax, 6.40, 4.92, 7.15, 4.92, "Mongoose", color="#8C5932", ly_off=0.18)
draw_arrow(ax, 2.85, 3.30, 3.85, 3.12, "POST /api/rag/ask", color="#2E6B42", ly_off=0.22)
draw_arrow(ax, 5.12, 2.70, 5.12, 2.40, "", color="#2E6B42")
draw_arrow(ax, 5.12, 1.55, 5.12, 1.30, "", color="#2E6B42")
draw_arrow(ax, 7.05, 2.75, 6.40, 2.05, "Top-k\nChunks", color="#B07A35", lx_off=0.05, ly_off=0.12)
draw_arrow(ax, 3.85, 0.90, 2.85, 2.95, "Answer +\nCitations", color="#2E6B42", rad=-0.22, lx_off=-0.28, ly_off=-0.1)
draw_arrow(ax, 8.32, 1.80, 8.32, 2.30, "", color="#6B7C93")

out_path = OUT_DIR / "fig1_architecture.png"
plt.tight_layout()
plt.savefig(out_path, dpi=240, bbox_inches="tight", facecolor="white")
plt.close()
print("SAVED:", out_path)
