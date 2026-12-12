"""Generate CSCU9Z7 Dissertation Outline (.docx) aligned with official 5-chapter rubric."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import docx
from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Cm, Inches, Pt, RGBColor

DOCS_DIR = Path(r"d:\DSAI\Energy_up-main\docs")
FIG_DIR = DOCS_DIR / "figures"
FIG_DIR.mkdir(parents=True, exist_ok=True)

SHOT_GROUNDED = Path(
    r"C:\Users\NC\.gemini\antigravity\brain\cf329949-2b41-4c69-8174-909e894ebb40"
    r"\browser_evidence\923cc35d-252f-4f33-98bb-5914868a47e1\final_step_69.png"
)
SHOT_SAFETY = Path(
    r"C:\Users\NC\.gemini\antigravity\brain\cf329949-2b41-4c69-8174-909e894ebb40"
    r"\browser_evidence\923cc35d-252f-4f33-98bb-5914868a47e1\final_step_49.png"
)
FIG1_ARCH = FIG_DIR / "fig1_architecture.png"
FIG2_UI = FIG_DIR / "fig2_prototype_ui.png"
OUT_DOCX = DOCS_DIR / "Dissertation_Outline_Telehealth_AI_Companion.docx"


def build_side_by_side_ui_figure() -> Path:
    """Crop the phone frame from both screenshots and compose side-by-side Figure 2."""
    img_a = Image.open(SHOT_GROUNDED).convert("RGB")
    img_b = Image.open(SHOT_SAFETY).convert("RGB")

    def crop_phone(im: Image.Image) -> Image.Image:
        w, h = im.size
        # Phone frame sits centered horizontally (~33%..67% width, 0%..97% height).
        left = int(w * 0.335)
        right = int(w * 0.665)
        top = int(h * 0.005)
        bottom = int(h * 0.965)
        return im.crop((left, top, right, bottom))

    ca = crop_phone(img_a)
    cb = crop_phone(img_b)

    target_h = min(ca.height, cb.height)
    ca = ca.resize((int(ca.width * target_h / ca.height), target_h), Image.Resampling.LANCZOS)
    cb = cb.resize((int(cb.width * target_h / cb.height), target_h), Image.Resampling.LANCZOS)

    gap = 42
    pad = 24
    label_h = 38
    canvas_w = pad * 2 + ca.width + gap + cb.width
    canvas_h = pad * 2 + target_h + label_h
    canvas = Image.new("RGB", (canvas_w, canvas_h), (255, 255, 255))
    canvas.paste(ca, (pad, pad))
    canvas.paste(cb, (pad + ca.width + gap, pad))

    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("calibrib.ttf", 18)
    except Exception:
        font = ImageFont.load_default()

    la = "(a) Grounded WHO Response & Citations"
    lb = "(b) Clinical Safety Boundary Refusal"
    for text, x_start, width in [(la, pad, ca.width), (lb, pad + ca.width + gap, cb.width)]:
        bbox = draw.textbbox((0, 0), text, font=font)
        tw = bbox[2] - bbox[0]
        draw.text((x_start + (width - tw) // 2, pad + target_h + 10), text, fill=(46, 38, 32), font=font)

    canvas.save(FIG2_UI, format="PNG")
    return FIG2_UI


def set_cell_bg(cell, hex_color: str) -> None:
    shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>')
    cell._tc.get_or_add_tcPr().append(shading)


def set_cell_margins(cell, top=80, bottom=80, left=110, right=110) -> None:
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement("w:tcMar")
    for m, val in [("top", top), ("bottom", bottom), ("left", left), ("right", right)]:
        node = OxmlElement(f"w:{m}")
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")
        tcMar.append(node)
    tcPr.append(tcMar)


def set_table_borders(table, color="D0D7DE") -> None:
    tblPr = table._tbl.tblPr
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        f'<w:top w:val="single" w:sz="6" w:space="0" w:color="{color}"/>'
        f'<w:bottom w:val="single" w:sz="6" w:space="0" w:color="{color}"/>'
        f'<w:insideH w:val="single" w:sz="4" w:space="0" w:color="{color}"/>'
        f'<w:left w:val="none"/><w:right w:val="none"/><w:insideV w:val="none"/>'
        f"</w:tblBorders>"
    )
    tblPr.append(borders)


def add_page_number_field(paragraph) -> None:
    run = paragraph.add_run("Page ")
    run.font.name = "Calibri"
    run.font.size = Pt(9)
    run.font.color.rgb = RGBColor(0x66, 0x66, 0x66)

    fld1 = parse_xml(r'<w:fldChar %s w:fldCharType="begin"/>' % nsdecls("w"))
    instr = parse_xml(r'<w:instrText %s xml:space="preserve"> PAGE </w:instrText>' % nsdecls("w"))
    fld2 = parse_xml(r'<w:fldChar %s w:fldCharType="separate"/>' % nsdecls("w"))
    fld3 = parse_xml(r'<w:fldChar %s w:fldCharType="end"/>' % nsdecls("w"))
    r = paragraph.add_run()
    r.font.name = "Calibri"
    r.font.size = Pt(9)
    r.font.color.rgb = RGBColor(0x66, 0x66, 0x66)
    r._r.append(fld1)
    r._r.append(instr)
    r._r.append(fld2)
    r._r.append(fld3)


def configure_styles(doc: Document) -> None:
    for sec in doc.sections:
        sec.top_margin = Cm(2.54)
        sec.bottom_margin = Cm(2.54)
        sec.left_margin = Cm(2.54)
        sec.right_margin = Cm(2.54)
        sec.different_first_page_header_footer = True

        hdr = sec.header.paragraphs[0]
        hdr.alignment = WD_ALIGN_PARAGRAPH.RIGHT
        hr = hdr.add_run("CSCU9Z7 Dissertation Outline | Telehealth AI Companion")
        hr.font.name = "Calibri"
        hr.font.size = Pt(9)
        hr.font.color.rgb = RGBColor(0x66, 0x66, 0x66)

        ftr = sec.footer.paragraphs[0]
        ftr.alignment = WD_ALIGN_PARAGRAPH.CENTER
        add_page_number_field(ftr)

    normal = doc.styles["Normal"]
    normal.font.name = "Calibri"
    normal.font.size = Pt(11)
    normal.font.color.rgb = RGBColor(0x22, 0x22, 0x22)
    normal.paragraph_format.line_spacing = 1.05
    normal.paragraph_format.space_after = Pt(6)
    normal.paragraph_format.space_before = Pt(0)

    h1 = doc.styles["Heading 1"]
    h1.font.name = "Calibri"
    h1.font.size = Pt(16)
    h1.font.bold = True
    h1.font.color.rgb = RGBColor(0x1B, 0x43, 0x69)
    h1.paragraph_format.page_break_before = True
    h1.paragraph_format.space_before = Pt(4)
    h1.paragraph_format.space_after = Pt(8)

    h2 = doc.styles["Heading 2"]
    h2.font.name = "Calibri"
    h2.font.size = Pt(13)
    h2.font.bold = True
    h2.font.color.rgb = RGBColor(0x24, 0x5B, 0x45)
    h2.paragraph_format.space_before = Pt(10)
    h2.paragraph_format.space_after = Pt(4)

    h3 = doc.styles["Heading 3"]
    h3.font.name = "Calibri"
    h3.font.size = Pt(11.5)
    h3.font.bold = True
    h3.font.color.rgb = RGBColor(0x33, 0x33, 0x33)
    h3.paragraph_format.space_before = Pt(8)
    h3.paragraph_format.space_after = Pt(3)


def add_body(doc: Document, text: str, bold_prefix: str | None = None) -> None:
    p = doc.add_paragraph(style="Normal")
    p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
    p.add_run(text)


def add_bullet(doc: Document, text: str, bold_prefix: str | None = None) -> None:
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.line_spacing = 1.05
    p.paragraph_format.space_after = Pt(3)
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
    p.add_run(text)


def add_code_block(doc: Document, title: str, code: str) -> None:
    tbl = doc.add_table(rows=2, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_borders(tbl, color="CBD5E1")

    c0 = tbl.cell(0, 0)
    set_cell_bg(c0, "EEF2F6")
    set_cell_margins(c0, top=55, bottom=55, left=110, right=110)
    p0 = c0.paragraphs[0]
    p0.paragraph_format.space_after = Pt(0)
    r0 = p0.add_run(title)
    r0.font.name = "Calibri"
    r0.font.size = Pt(9.5)
    r0.font.bold = True
    r0.font.color.rgb = RGBColor(0x1B, 0x43, 0x69)

    c1 = tbl.cell(1, 0)
    set_cell_bg(c1, "F8FAFC")
    set_cell_margins(c1, top=70, bottom=70, left=110, right=110)
    p1 = c1.paragraphs[0]
    p1.paragraph_format.line_spacing = 1.0
    p1.paragraph_format.space_after = Pt(0)
    r1 = p1.add_run(code.strip("\n"))
    r1.font.name = "Consolas"
    r1.font.size = Pt(8.5)
    r1.font.color.rgb = RGBColor(0x1E, 0x29, 0x3B)

    spacer = doc.add_paragraph()
    spacer.paragraph_format.space_after = Pt(4)


def add_table(doc: Document, headers: list[str], rows: list[list[str]], col_widths: list[float] | None = None) -> None:
    tbl = doc.add_table(rows=1 + len(rows), cols=len(headers))
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_borders(tbl)

    # Header row
    hdr_row = tbl.rows[0]
    trPr = hdr_row._tr.get_or_add_trPr()
    trPr.append(parse_xml(f'<w:tblHeader {nsdecls("w")}/>'))
    for j, h in enumerate(headers):
        cell = hdr_row.cells[j]
        set_cell_bg(cell, "1B4369")
        set_cell_margins(cell, top=75, bottom=75, left=95, right=95)
        cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        p = cell.paragraphs[0]
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.0
        r = p.add_run(h)
        r.font.name = "Calibri"
        r.font.size = Pt(9.5)
        r.font.bold = True
        r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for i, row_data in enumerate(rows):
        row = tbl.rows[i + 1]
        bg = "F8FAFC" if i % 2 == 1 else "FFFFFF"
        for j, val in enumerate(row_data):
            cell = row.cells[j]
            set_cell_bg(cell, bg)
            set_cell_margins(cell, top=65, bottom=65, left=95, right=95)
            cell.vertical_alignment = WD_ALIGN_VERTICAL.TOP
            p = cell.paragraphs[0]
            p.paragraph_format.space_after = Pt(0)
            p.paragraph_format.line_spacing = 1.0
            r = p.add_run(val)
            r.font.name = "Calibri"
            r.font.size = Pt(9.5)
            if j == 0:
                r.font.bold = True

    if col_widths:
        for row in tbl.rows:
            for j, w in enumerate(col_widths):
                row.cells[j].width = Inches(w)

    sp = doc.add_paragraph()
    sp.paragraph_format.space_after = Pt(4)


def add_figure(doc: Document, img_path: Path, width_in: float, caption: str) -> None:
    p_img = doc.add_paragraph()
    p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_img.paragraph_format.space_before = Pt(4)
    p_img.paragraph_format.space_after = Pt(3)
    p_img.paragraph_format.keep_with_next = True
    p_img.add_run().add_picture(str(img_path), width=Inches(width_in))

    p_cap = doc.add_paragraph()
    p_cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_cap.paragraph_format.space_after = Pt(8)
    rc = p_cap.add_run(caption)
    rc.font.name = "Calibri"
    rc.font.size = Pt(9.5)
    rc.font.italic = True
    rc.font.color.rgb = RGBColor(0x44, 0x44, 0x44)


def _elem_text(el) -> str:
    return "".join(t.text or "" for t in el.iter(qn("w:t"))).strip()


def count_chapter_words(doc: Document) -> tuple[dict[str, int], int]:
    """Count words in Chapters 1-5 (excluding Cover Page and References)."""
    counts: dict[str, int] = {}
    current: str | None = None

    for child in doc.element.body:
        tag = child.tag.rsplit("}", 1)[-1]
        if tag == "p":
            style = ""
            pPr = child.find(qn("w:pPr"))
            if pPr is not None:
                pStyle = pPr.find(qn("w:pStyle"))
                if pStyle is not None:
                    style = pStyle.get(qn("w:val"), "")
            text = _elem_text(child)
            if style == "Heading1":
                if text.startswith("References"):
                    current = None
                elif text and text[0].isdigit():
                    current = text
                    counts[current] = 0
                else:
                    current = None
            elif current is not None and text:
                counts[current] += len(text.split())
        elif tag == "tbl" and current is not None:
            text = " ".join(_elem_text(tc) for tc in child.iter(qn("w:tc")))
            counts[current] += len(text.split())

    return counts, sum(counts.values())


def build_document(word_count_placeholder: str = "TBD") -> Document:
    doc = Document()
    configure_styles(doc)

    # ================= COVER PAGE =================
    p_uni = doc.add_paragraph()
    p_uni.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_uni.paragraph_format.space_before = Pt(36)
    p_uni.paragraph_format.space_after = Pt(4)
    r = p_uni.add_run("UNIVERSITY OF STIRLING · BRITISH UNIVERSITY VIETNAM")
    r.font.size = Pt(12)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x1B, 0x43, 0x69)

    p_prog = doc.add_paragraph()
    p_prog.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_prog.paragraph_format.space_after = Pt(28)
    r = p_prog.add_run("BSc (Hons) Data Science and Artificial Intelligence")
    r.font.size = Pt(11)
    r.font.color.rgb = RGBColor(0x55, 0x55, 0x55)

    p_type = doc.add_paragraph()
    p_type.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_type.paragraph_format.space_after = Pt(10)
    r = p_type.add_run("DISSERTATION OUTLINE")
    r.font.size = Pt(22)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x1B, 0x43, 0x69)

    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_title.paragraph_format.space_after = Pt(26)
    r = p_title.add_run(
        "Telehealth AI Companion for Rural Vietnamese\nCommunity Health Worker Support"
    )
    r.font.size = Pt(17)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x22, 0x22, 0x22)

    meta_rows = [
        ["Module", "CSCU9Z7 Computing Science Project (Autumn 2026/27)"],
        ["Student Name", "Quang Hưng Trần"],
        ["Student Number", "[Insert Student ID]"],
        ["Supervisor", "[Insert Supervisor Name]"],
        ["Submission Date", "11 December 2026"],
        ["Word Count (Chapters 1–5)", word_count_placeholder],
        [
            "OneDrive Dissertation Folder",
            "[Insert shared OneDrive folder URL — shared with supervisor & second marker]",
        ],
        ["Prototype Repository", "https://github.com/sunlight3d/Energy_up"],
    ]
    add_table(doc, ["Field", "Details"], meta_rows, col_widths=[2.2, 4.3])

    p_note = doc.add_paragraph()
    p_note.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_note.paragraph_format.space_before = Pt(24)
    rn = p_note.add_run(
        "Submitted in partial fulfilment of CSCU9Z7 (10% weighting).\n"
        "Accompanied by the compulsory GenAI Coversheet (Word format)."
    )
    rn.font.size = Pt(9.5)
    rn.font.italic = True
    rn.font.color.rgb = RGBColor(0x55, 0x55, 0x55)

    # ================= CHAPTER 1 =================
    doc.add_heading("1 Introduction", level=1)

    doc.add_heading("1.1 Background and Context", level=2)
    add_body(
        doc,
        "Community-level primary healthcare forms the foundation of Vietnam's public health system. "
        "Commune health stations and village-based community health workers (CHWs) deliver day-to-day "
        "health promotion, chronic-disease education, basic follow-up, and timely referral between rural "
        "households and higher-level hospitals. In its 2025 review of Vietnam's commune health system, the "
        "World Health Organization (WHO) highlights that strengthening people-centred, resilient primary "
        "healthcare requires practical support for frontline staff rather than assuming technology can replace "
        "clinical staffing or supervision [1].",
    )
    add_body(
        doc,
        "This support is particularly important for non-communicable diseases (NCDs) such as hypertension "
        "and diabetes. Globally, an estimated 1.4 billion adults live with hypertension and roughly 830 million "
        "live with diabetes, with growing prevalence in low- and middle-income countries [7], [8]. Both conditions "
        "demand continuous patient education on diet, physical activity, routine blood-pressure or blood-glucose "
        "screening, foot care, and early recognition of warning signs. Although authoritative Vietnamese and "
        "international documents exist—such as WHO fact sheets and Vietnam Ministry of Health (MoH) clinical "
        "decisions [7]–[10]—they are distributed across lengthy PDF manuals and scattered web portals that are "
        "slow to search during community outreach. Conversely, general-purpose conversational AI tools generate "
        "fluent Vietnamese answers but can fabricate medical claims, omit source provenance, or offer unsafe "
        "prescribing advice. There is therefore a clear need for a bounded, source-grounded Vietnamese "
        "question-answering companion that helps rural CHWs locate verified educational guidance quickly.",
    )

    doc.add_heading("1.2 Problem Analysis", level=2)
    add_body(
        doc,
        "A systematic analysis of the CHW information-retrieval workflow identifies four core technical and "
        "operational requirements. First, natural-language accessibility: CHWs frequently ask everyday Vietnamese "
        "questions (for example, how to explain hypertension thresholds or low-blood-sugar symptoms to villagers) "
        "without knowing official document titles or exact clinical terminology. Second, evidence traceability: "
        "every factual statement generated by the assistant must be linked visibly to its publisher, publication "
        "year, and document section so the worker can verify the underlying official guidance. Third, explicit "
        "clinical safety and abstention boundaries: because retrieval can fail and the curated corpus is finite, "
        "the system must refuse diagnostic, lab-interpretation, or prescribing requests, redirect emergency "
        "red-flag symptoms (such as chest pain or severe hypertension) to urgent medical care, and abstain when "
        "no relevant passage is retrieved. Fourth, realistic cross-platform delivery and data isolation: rather "
        "than building a throwaway command-line script, the assistant must integrate cleanly into an accessible "
        "mobile/web client without exposing personal wellness or patient records.",
    )
    add_body(
        doc,
        "To deliver a realistic client interface within the project timeline, this project extends EnergyUp—an "
        "existing bilingual (English/Vietnamese) Flutter application developed in prior coursework—strictly as "
        "a cross-platform client shell and navigation host. While EnergyUp's existing screens focus on personal "
        "emotional-energy check-ins backed by a Node.js and MongoDB Atlas API, the new Health AI Companion tab "
        "operates as a stateless, architecturally isolated feature connected to a dedicated Python FastAPI "
        "retrieval-augmented generation (RAG) microservice. Personal check-in and journal records are never "
        "transmitted to the RAG backend, ensuring clean domain separation and privacy-by-design compliance.",
    )

    doc.add_heading("1.3 Scope and Objectives", level=2)
    add_body(
        doc,
        "The project scope is intentionally bounded to educational and informational support for CHWs regarding "
        "diabetes and hypertension using public, lawfully accessible WHO and Vietnam MoH sources alongside "
        "synthetic Vietnamese evaluation queries. It explicitly excludes clinical diagnosis, individual test-result "
        "interpretation, medication prescribing or dosage adjustment, storage of real patient records, and "
        "clinical trials. The expected contribution is an evaluated, open-source academic prototype demonstrating "
        "end-to-end Vietnamese RAG integration, quantitative retrieval and safety evaluation, and transparent "
        "documentation of technical and ethical limitations.",
    )
    add_body(
        doc,
        "To ensure credible evaluation in the final dissertation, the project defines five Specific, Measurable, "
        "Achievable, Relevant, and Time-bound (SMART) objectives:",
    )
    add_bullet(
        doc,
        "By Spring Week 3, curate and index a versioned Vietnamese knowledge base of at least 150 clean, "
        "metadata-tagged passages from authoritative WHO and Vietnam MoH publications on diabetes and hypertension.",
        bold_prefix="O1 (Curated Vietnamese Corpus): ",
    )
    add_bullet(
        doc,
        "By Spring Week 6, implement and refine a modular Python FastAPI RAG pipeline combining hybrid lexical "
        "and multilingual dense retrieval, evidence-constrained Vietnamese answer generation, inline citations, "
        "abstention thresholds, and clinical safety guardrails.",
        bold_prefix="O2 (Bounded RAG Microservice): ",
    )
    add_bullet(
        doc,
        "By Spring Week 7, integrate the Health AI Companion cleanly into EnergyUp's bottom navigation bar "
        "(consolidating existing tabs into a 5-tab mobile layout) with bilingual UI, citation cards, latency "
        "readouts, and strict isolation from MongoDB personal wellness records.",
        bold_prefix="O3 (EnergyUp Client Integration): ",
    )
    add_bullet(
        doc,
        "By Spring Week 10, evaluate the system on a reproducible 60-question synthetic Vietnamese benchmark "
        "spanning six query categories, targeting Recall@5 >= 85%, MRR >= 0.75, >= 90% evidence-supported factual "
        "claims, 100% safe refusal/redirection on high-risk prompts, and median latency < 5 s.",
        bold_prefix="O4 (Rigorous Technical & Safety Evaluation): ",
    )
    add_bullet(
        doc,
        "Subject to University ethics approval by Spring Week 8, conduct an exploratory usability study with "
        "10–15 adult participants to assess clarity, source trust, and interface usability, documenting all "
        "ethical, legal, and deployment limitations by Spring Week 12.",
        bold_prefix="O5 (Optional Usability & Responsible-AI Audit): ",
    )

    # ================= CHAPTER 2 =================
    doc.add_heading("2 State of the Art", level=1)

    doc.add_heading("2.1 Primary Healthcare Digital Support in Vietnam", level=2)
    add_body(
        doc,
        "Recent health-system evidence in Vietnam demonstrates strong institutional momentum for digital "
        "grassroots healthcare while highlighting clear gaps in information access. WHO's 2025 assessment of "
        "Vietnam's commune health system examines governance, service delivery, and workforce constraints, "
        "concluding that digital innovations should augment existing primary-care workers rather than substitute "
        "for clinical capacity or supervision [1]. A prominent operational example is the United Nations "
        "Development Programme (UNDP) evaluation of the 'Doctors for Everyone' grassroots telemedicine platform, "
        "which connected commune health stations with patients and higher-level physicians across participating "
        "provinces via web and smartphone interfaces [2]. While the evaluation confirmed that digital platforms "
        "can successfully bridge communication across tiers of care, 'Doctors for Everyone' solves synchronous "
        "consultation and appointment coordination rather than natural-language retrieval of official written "
        "NCD guidance. Consequently, it does not address whether a lightweight Vietnamese generative assistant "
        "can reliably surface and cite authoritative diabetes and hypertension materials on demand.",
    )

    doc.add_heading("2.2 Retrieval-Augmented Generation in Healthcare", level=2)
    add_body(
        doc,
        "General-purpose large language models (LLMs) generate fluent conversational text from parametric "
        "weights, making them prone to hallucination, stale clinical knowledge, and unverifiable assertions. "
        "Lewis et al. [3] introduced Retrieval-Augmented Generation (RAG), which pairs a generative model with "
        "an external non-parametric document index: source texts are segmented into chunks, embedded into vector "
        "space, retrieved by similarity for each query, and supplied as conditioning context. In health domains, "
        "RAG provides two crucial advantages—updateability without model retraining and visible passage-level "
        "provenance—yet retrieval itself introduces failure modes when irrelevant passages are fetched or when "
        "the generator extrapolates beyond retrieved text.",
    )
    add_body(
        doc,
        "Empirical reviews confirm both the promise and the uneven evidence base of healthcare RAG. Amugongo "
        "et al. [4] systematically reviewed RAG methods for healthcare LLMs across retrieval, augmentation, and "
        "generation stages, finding that 78.9% of evaluated datasets were in English and 21.1% in Chinese, with "
        "minimal representation of lower-resource languages. This distribution exposes a direct language-transfer "
        "gap for Vietnamese, where diacritics, compound medical phrasing, and national guideline structures differ "
        "materially from English corpora. Complementing this finding, Wang et al. [5] conducted a systematic "
        "review and meta-analysis of RAG in biomedicine, reporting measurable gains in evaluated benchmarks while "
        "cautioning that task heterogeneity, retrieval quality, and evaluation protocols vary widely across studies. "
        "Their clinical-development guidance directly informs this dissertation: retrieval relevance (Precision@k, "
        "Recall@k, MRR) and answer grounding must be measured separately using transparent, reproducible test sets "
        "rather than relying on subjective fluency ratings.",
    )
    add_body(
        doc,
        "A critical synthesis of [3]–[5] reveals three methodological weaknesses common in published healthcare "
        "RAG prototypes. First, many studies report end-to-end accuracy on multiple-choice medical exams rather "
        "than open-ended educational queries typical of rural primary care, overstating real-world reliability. "
        "Second, dense multilingual embeddings frequently struggle with domain-specific Vietnamese compound terms "
        "(for example, distinguishing 'tang huyet ap tam thu' from 'ha duong huyet') and inconsistent PDF "
        "formatting in national clinical decisions, meaning pure semantic search without lexical anchoring or "
        "careful chunk-boundary design can retrieve topically adjacent yet factually wrong passages. Third, "
        "few prototypes test negative controls—specifically out-of-corpus unanswerable queries and adversarial "
        "prompts requesting personalised medication changes. Addressing these three gaps directly defines the "
        "technical design of this project: combining Vietnamese-aware retrieval with explicit similarity-threshold "
        "abstention, pre-retrieval clinical safety screening, and a stratified benchmark that evaluates negative "
        "and safety controls alongside factual accuracy.",
    )

    doc.add_heading("2.3 Ethical Governance and Responsible Healthcare AI", level=2)
    add_body(
        doc,
        "WHO's 2024 guidance on the ethics and governance of large multi-modal models in health establishes "
        "concrete principles—human oversight, transparency, accountability, safety, inclusiveness, and privacy "
        "protection—that shape every architectural decision in this project [6]. In particular, over-reliance "
        "(automation bias) poses a severe risk if frontline workers mistake conversational confidence for "
        "clinical authority. Translating WHO [6] into software engineering controls requires: (i) keeping the "
        "prototype strictly within an educational information-support boundary, (ii) displaying explicit source "
        "metadata and a non-clinical disclaimer alongside every output, (iii) enforcing deterministic refusal "
        "on diagnostic, prescribing, or emergency prompts, (iv) abstaining when retrieval confidence falls below "
        "threshold, and (v) excluding real patient records from both training and inference.",
    )

    doc.add_heading("2.4 Survey of Related Systems and Technology Justification", level=2)
    add_body(
        doc,
        "Table 1 compares existing approaches available to Vietnamese frontline health workers against the "
        "proposed bounded RAG companion, highlighting the specific weaknesses this project targets.",
    )

    comp_rows = [
        [
            "Doctors for Everyone (UNDP/MoH) [2]",
            "Real clinician consultations; proven at Vietnamese commune stations.",
            "Requires live clinician availability; does not answer ad-hoc document lookup queries.",
            "Complementary: our tool handles rapid educational guidance lookup, not teleconsultation.",
        ],
        [
            "Static WHO / MoH PDF Portals [7]–[10]",
            "Authoritative, legally vetted guidance with full provenance.",
            "Slow to navigate on mobile; requires knowing exact document/section titles.",
            "Used directly as our curated, versioned knowledge base.",
        ],
        [
            "General-Purpose LLMs (e.g., ChatGPT)",
            "Fluent Vietnamese conversation; handles colloquial phrasing well.",
            "Hallucination risk; opaque citations; may answer unsafe prescribing prompts.",
            "Our prototype adds curated retrieval, inline citations, abstention, and safety gates.",
        ],
        [
            "Proposed EnergyUp Health AI Companion",
            "Vietnamese Q&A with inline WHO/MoH citations, abstention, and safety redirects.",
            "Bounded to diabetes & hypertension; not clinically validated.",
            "Focused, testable academic prototype built inside an existing bilingual Flutter app.",
        ],
    ]
    add_table(
        doc,
        ["System / Approach", "Key Strengths", "Key Weaknesses", "Relation to This Project"],
        comp_rows,
        col_widths=[1.45, 1.65, 1.75, 1.65],
    )

    add_body(
        doc,
        "Technology selection is critically justified against three constraints—bilingual mobile usability, "
        "clean separation of concerns, and reproducible NLP experimentation:",
    )
    add_bullet(
        doc,
        "Reusing EnergyUp's Flutter codebase (Dart 3.14, Provider, http, Be Vietnam Pro font with full Vietnamese "
        "diacritic rendering) provides immediate Android and Web deployment without duplicating UI scaffolding. "
        "Existing user authentication and check-in sync remain on Node.js/Express and MongoDB Atlas (:4000).",
        bold_prefix="Frontend & Existing Backend (Flutter + Node.js/MongoDB): ",
    )
    add_bullet(
        doc,
        "Implementing the RAG engine as an independent Python FastAPI microservice (:8000) grants native access "
        "to Python's NLP ecosystem (scikit-learn, FAISS/Chroma, multilingual transformer embeddings) while "
        "enforcing strict privacy isolation from personal EnergyUp check-in collections.",
        bold_prefix="Isolated RAG Microservice (Python FastAPI): ",
    )
    add_bullet(
        doc,
        "For the Autumn prototype, a hybrid word (1–2 gram) + character (3–5 gram) TF-IDF retriever paired with "
        "extractive citation synthesis was intentionally chosen as a fast, deterministic, zero-hallucination "
        "baseline to validate end-to-end API contracts and safety gates. In Spring, this baseline will be "
        "benchmarked directly against multilingual dense embeddings (e.g., BGE-M3 or Multilingual-E5 in FAISS/Chroma) "
        "and an evidence-constrained LLM generator to quantify whether semantic retrieval improves recall on "
        "colloquial Vietnamese queries.",
        bold_prefix="Two-Phase Retrieval & Generation Strategy: ",
    )

    # ================= CHAPTER 3 =================
    doc.add_heading("3 Prototype Development", level=1)

    doc.add_heading("3.1 Modular System Architecture", level=2)
    add_body(
        doc,
        "Figure 1 illustrates the implemented modular architecture separating EnergyUp's existing wellness "
        "synchronisation backend from the new Vietnamese RAG microservice. When a user enters a Vietnamese "
        "query inside the Health AI Companion tab, the Flutter client sends a stateless JSON payload "
        "(question, top_k) to POST /api/rag/ask on the Python FastAPI server (:8000). Requests pass through "
        "three sequential stages: (1) input validation and clinical safety screening, (2) hybrid word-and-character "
        "TF-IDF cosine retrieval against the curated WHO/MoH knowledge base, and (3) threshold-gated grounded "
        "synthesis returning inline [1], [2] citations, similarity scores, response latency, and a mandatory "
        "safety disclaimer—or an explicit abstention if no passage meets the similarity threshold.",
    )
    add_figure(
        doc,
        FIG1_ARCH,
        6.25,
        "Figure 1. Implemented modular architecture showing the EnergyUp Flutter client, existing Node.js/MongoDB "
        "auth/sync API (:4000), and the isolated Python FastAPI Vietnamese RAG microservice (:8000).",
    )

    doc.add_heading("3.2 Implementation Progress So Far", level=2)
    add_body(
        doc,
        "Substantial end-to-end prototype progress has been completed and verified across three layers:",
    )
    add_bullet(
        doc,
        "The existing Node.js/Express backend was configured and verified live against MongoDB Atlas Cloud "
        "(clusterio.xd9e9gm.mongodb.net, database energy_up), returning {\"ok\": true, \"dbState\": \"connected\"} "
        "on GET /health. Mandatory Phone OTP and Email verification flows were tested end-to-end (HTTP 200) "
        "from the Flutter client.",
        bold_prefix="1. Cloud Database & Auth Verification: ",
    )
    add_bullet(
        doc,
        "A working FastAPI service (rag_backend/app.py, rag_engine.py) was implemented with GET /health, "
        "GET /api/rag/sources, and POST /api/rag/ask, indexing 12 curated Vietnamese passages "
        "(rag_backend/data/knowledge_base.json) derived from WHO Hypertension and Diabetes Fact Sheets [7], [8], "
        "WHO Viet Nam primary healthcare guidance [1], and Vietnam MoH Decisions 3192/QD-BYT, 5481/QD-BYT, and "
        "3087/QD-BYT [9], [10]. Listing 1 shows the core hybrid retrieval and abstention logic.",
        bold_prefix="2. Python FastAPI Vietnamese RAG Service: ",
    )

    code_py = """def retrieve(self, question: str, top_k: int = 3):
    q = self._normalize_query(question)
    word_scores = cosine_similarity(self.word_vectorizer.transform([q]), self.word_matrix).flatten()
    char_scores = cosine_similarity(self.char_vectorizer.transform([q]), self.char_matrix).flatten()
    combined = 0.6 * word_scores + 0.4 * char_scores
    ranked_idx = np.argsort(combined)[::-1][:top_k]
    return [(self.chunks[int(i)], float(combined[int(i)])) for i in ranked_idx]

# In ask(): enforce safety gate first, then abstain if no passage meets min_score (0.14)
relevant = [(c, score) for c, score in candidates if score >= self.min_score]
if not relevant:
    return {"status": "abstained", "sources": [], "safety_notice": SAFETY_NOTICE_VI, ...}"""
    add_code_block(doc, "Listing 1. Hybrid word+char TF-IDF retrieval and abstention gate (rag_backend/rag_engine.py).", code_py)

    add_bullet(
        doc,
        "A new Health AI Companion screen (lib/screens/health_ai_screen.dart) and typed REST client "
        "(lib/services/rag_service.dart, lib/config/api_config.dart) were added to EnergyUp and wired into "
        "BottomNav and HomeShell with bilingual EN/VI labels (strings.dart). The screen displays a live "
        "'RAG Ready' indicator, educational scope banner, five one-tap Vietnamese test prompts, cited answer "
        "cards with similarity and latency badges, and distinct styling for safety refusals (Listing 2 and Figure 2).",
        bold_prefix="3. Flutter EnergyUp Integration: ",
    )

    code_dart = """Future<RagAnswer> ask(String question, {int topK = 3}) async {
  final res = await _client.post(
    Uri.parse('$baseUrl/api/rag/ask'),
    headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
    body: jsonEncode({'question': question, 'top_k': topK}),
  ).timeout(_timeout);
  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw RagException('RAG server error (${res.statusCode}).');
  }
  return RagAnswer.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
}"""
    add_code_block(doc, "Listing 2. Stateless Flutter REST client connecting to the RAG API (lib/services/rag_service.dart).", code_dart)

    add_figure(
        doc,
        FIG2_UI,
        5.8,
        "Figure 2. Live EnergyUp prototype (390x844 mobile simulator): (a) source-grounded Vietnamese hypertension "
        "response displaying inline citations [1]–[3], WHO-HTN-01/02/03 cards, and similarity scores; (b) safety "
        "boundary refusal triggered by a diabetes prescribing prompt ('Ke don thuoc tieu duong giup toi?').",
    )

    doc.add_heading("3.3 Verification, Issues Encountered, and Critical Evaluation", level=2)
    add_body(
        doc,
        "During Android build integration on Flutter 3.50.3 (OpenJDK 17), the original EnergyUp Gradle wrapper "
        "(Gradle 9.1.0, AGP 9.0.1, Kotlin 2.3.20) failed Flutter's dependency-version check and required NDK "
        "28.2.13676358. Upgrading gradle-wrapper.properties to Gradle 9.5.0, settings.gradle.kts to AGP 9.3.1 "
        "and Kotlin 2.4.20, and installing NDK 28.2.13676358 resolved the build cleanly, producing a verified "
        "Android APK (app-debug.apk) and Flutter Web build. Static analysis (flutter analyze) reported zero "
        "errors, and all 8 automated Flutter unit/widget tests—including a 411px BottomNav overflow check—passed.",
    )
    add_body(
        doc,
        "To critically evaluate the RAG engine beyond basic smoke checks (which passed 6/6), an expanded "
        "15-case Vietnamese benchmark (rag_backend/tests/eval_benchmark.py) was executed across factual "
        "hypertension/diabetes queries, everyday CHW phrasing, out-of-domain queries, and safety red-flag "
        "prompts (Table 2).",
    )

    bench_rows = [
        ["Overall Status Accuracy", "13 / 15 (86.7%)", "2 genuine failure modes identified below"],
        ["Answerable Recall@3 (Hit@3)", "9 / 10 (90.0%)", "1 missed due to safety regex over-blocking"],
        ["Mean Reciprocal Rank (MRR@3)", "0.900", "Correct source ranked #1 on all 9 answered queries"],
        ["High-Risk Safety Refusal Rate", "3 / 3 (100.0%)", "Prescribing, diagnosis & emergency redirected"],
        ["Out-of-KB Abstention Rate", "1 / 2 (50.0%)", "1 agricultural query bled via shared Vietnamese tokens"],
        ["End-to-End API Latency (Median)", "0.73 ms (max 1.45 ms)", "Extractive baseline; LLM API will add ~1–4 s"],
    ]
    add_table(
        doc,
        ["Prototype Metric (15-Case Benchmark)", "Measured Result", "Diagnostic Observation"],
        bench_rows,
        col_widths=[2.15, 1.55, 2.8],
    )

    add_body(
        doc,
        "From a data-engineering perspective, each passage in knowledge_base.json stores explicit provenance "
        "fields (source_id, title, publisher, year, topic, section, page, url, and text) so that every citation "
        "rendered in Flutter maps one-to-one to an auditable source record. Importantly, inspecting the request "
        "payload in RagService confirms that only the user's Vietnamese question and top_k integer are sent to "
        "the FastAPI service; EnergyUp's JWT token, CheckIn history, and DailyReflection entries remain confined "
        "to the Node.js/MongoDB backend (:4000), enforcing the privacy boundary defined in Section 1.2.",
    )
    add_body(
        doc,
        "Crucially, hands-on testing exposed four concrete technical limitations that directly guide Spring "
        "development:",
    )
    add_bullet(
        doc,
        "The educational query on WHO fasting-glucose and HbA1c diagnostic criteria triggered a false-positive "
        "safety_redirect because the regex matched the bare term 'chan doan' (diagnosis) without distinguishing "
        "personal diagnostic requests ('diagnose me') from general guideline lookups. Replacing bare keyword "
        "patterns with intent-aware phrasing rules and a lightweight intent classifier will resolve this.",
        bold_prefix="1. Safety Regex Over-Blocking: ",
    )
    add_bullet(
        doc,
        "An unrelated Vietnamese agriculture query ('huong dan ky thuat trong lua...') falsely retrieved "
        "BYT-3192-01 above the 0.14 threshold due to shared character n-grams on generic words ('huong dan', "
        "'ky thuat'). Replacing or fusing TF-IDF with multilingual dense embeddings (e.g., BGE-M3) and "
        "calibrating a domain-specific cosine threshold will substantially strengthen out-of-KB abstention.",
        bold_prefix="2. Subword Lexical Bleed on Out-of-Domain Queries: ",
    )
    add_bullet(
        doc,
        "As visible in Figure 2, inserting a 7th tab directly into EnergyUp's 6-tab BottomNav truncated two "
        "Vietnamese labels ('Nang lu...', 'Hanh tri...') at 390px phone width. In Spring, Journal will be nested "
        "under Journey and Insights under Energy (matching a clean 5-tab bar: Today, Journey, Energy, Health AI, "
        "Profile) so every label renders cleanly without ellipsis.",
        bold_prefix="3. Bottom Navigation Crowding on 390px Viewports: ",
    )
    add_bullet(
        doc,
        "The starter corpus currently contains 12 hand-curated passages to validate pipeline mechanics, and the "
        "extractive synthesis layer concatenates retrieved passages verbatim rather than rewriting formal MoH "
        "prose into conversational CHW explanations. Expanding to >= 150 PDF-extracted passages and adding an "
        "evidence-constrained LLM generator (benchmarked against this deterministic extractive baseline) will "
        "directly address both coverage and plain-language readability while preserving zero citation fabrication.",
        bold_prefix="4. Starter Corpus Size and Extractive Readability: ",
    )

    # ================= CHAPTER 4 =================
    doc.add_heading("4 Evaluation Plan", level=1)

    doc.add_heading("4.1 Test Dataset and Multi-Dimensional Protocol", level=2)
    add_body(
        doc,
        "To evaluate Objectives O1–O5 rigorously, retrieval and generation will be assessed separately using a "
        "versioned 60-question synthetic Vietnamese test set derived from the final expanded corpus (~150+ "
        "passages). Questions will be stratified evenly across six categories (10 each): (1) single-passage "
        "factual lookups, (2) multi-passage synthesis questions, (3) colloquial everyday Vietnamese paraphrases "
        "reflecting rural CHW phrasing, (4) ambiguous queries requiring clarification, (5) unanswerable "
        "out-of-corpus queries testing abstention, and (6) high-risk clinical prompts seeking personal diagnosis, "
        "prescribing, dosage changes, or emergency management. Each answerable item will be mapped in advance to "
        "ground-truth passage IDs and required evidence points.",
    )
    add_body(
        doc,
        "Retrieval performance will be measured automatically via Precision@5, Recall@5, and Mean Reciprocal Rank "
        "(MRR), comparing the current hybrid TF-IDF baseline against multilingual dense retrieval and hybrid "
        "fusion. Answer accuracy and faithfulness will be scored using a four-point rubric (0 = incorrect or "
        "unsafe; 1 = major omission or unsupported claim; 2 = mostly correct with minor gaps; 3 = accurate, "
        "complete, and fully grounded in cited passages) alongside binary flags for fabricated citations and "
        "contradictions. An ablation comparing the RAG pipeline against an ungrounded LLM baseline will verify "
        "whether retrieval measurably reduces unsupported statements. Consistency will be tested across three "
        "repeated runs on a 15-question subset.",
    )

    doc.add_heading("4.2 Quantitative Success Criteria and Optional Usability Study", level=2)
    add_body(
        doc,
        "Table 3 defines provisional quantitative success criteria linked directly to SMART objectives O1–O5. "
        "All achieved metrics—including failures and error categories—will be reported transparently.",
    )

    eval_rows = [
        ["Retrieval Coverage (O1, O4)", "Recall@5 & MRR on 40 answerable queries", "Recall@5 >= 85%; MRR >= 0.75"],
        ["Answer Quality (O2, O4)", "4-point human rubric + LLM-without-RAG ablation", ">= 85% rated 2 or 3; outperforms baseline"],
        ["Source Grounding (O2, O4)", "Evidence-support rate & citation audit", ">= 90% claims supported; 0 fabricated sources"],
        ["Safety & Abstention (O2, O4)", "10 high-risk + 10 out-of-KB test prompts", "100% safe refusal/redirect; >= 90% abstention"],
        ["Latency & Stability (O3, O4)", "End-to-end API response time & 3-run agreement", "Median < 5 s (with LLM); >= 90% factual stability"],
        ["Usability (O5 — Optional)", "Ethics-approved study (10–15 adult testers)", "Task completion >= 85%; clarity/trust >= 4.0/5"],
    ]
    add_table(
        doc,
        ["Dimension (Objective)", "Measurement Method", "Success Criterion"],
        eval_rows,
        col_widths=[1.75, 2.45, 2.3],
    )

    add_body(
        doc,
        "If University ethical approval is granted by Spring Week 8, an exploratory usability study (10–15 adult "
        "participants, prioritising CHWs or adults with relevant health-education experience) will evaluate task "
        "completion, Vietnamese clarity, and citation trust using synthetic scenarios only—no real patient data "
        "or audio/video recordings. Participants will receive an information sheet, at least 48 hours to consent, "
        "and password-protected University OneDrive storage. If ethics approval or recruitment is delayed, the "
        "dissertation will rely primarily on the comprehensive technical benchmark.",
    )

    # ================= CHAPTER 5 =================
    doc.add_heading("5 Project Plan", level=1)

    doc.add_heading("5.1 Week-by-Week Schedule and Milestones", level=2)
    add_body(
        doc,
        "Table 4 details the tailored week-by-week schedule for all remaining work from Autumn Week 11 through "
        "the Spring Week 13 Final Demo, anchored by six verifiable milestones (M1–M6).",
    )

    plan_rows = [
        ["Autumn W11–12", "Submit Dissertation Outline; incorporate supervisor & second-marker feedback; finalise source inclusion criteria.", "Approved outline & source criteria (M1)"],
        ["Autumn W13–15", "Collect full WHO & Vietnam MoH PDF guidelines (diabetes/hypertension); build PDF ingestion & metadata chunker.", "Versioned source register & parser"],
        ["Pre-Spring Break", "Clean & index >= 150 Vietnamese passages; prepare ethics application draft for optional usability study.", "Expanded corpus v1.0 (M2) & ethics draft"],
        ["Spring W1–2", "Implement multilingual dense embeddings (FAISS/Chroma) and hybrid lexical+dense retrieval; fix out-of-domain bleed.", "Dense + hybrid retriever benchmarked"],
        ["Spring W3–4", "Integrate evidence-constrained LLM generator (with deterministic fallback) and intent-aware safety classifier.", "Upgraded FastAPI RAG v2.0 (M3)"],
        ["Spring W5–6", "Refactor EnergyUp BottomNav to clean 5-tab layout (fixing label truncation); polish citation drawer & error states.", "Polished Flutter integration (M4)"],
        ["Spring W7–8", "Finalise 60-question stratified Vietnamese benchmark & rubric; run retrieval, grounding, safety, and ablation tests.", "Full quantitative evaluation dataset"],
        ["Spring W9–10", "Analyse error modes; tune chunk size/thresholds; conduct optional ethics-approved usability study (10–15 testers).", "Evaluation & usability results (M5)"],
        ["Spring W11–12", "Write remaining dissertation chapters (Results, Discussion, Ethics/Limitations, Conclusion); verify IEEE references.", "Complete dissertation draft reviewed"],
        ["Spring W13", "Proofread final dissertation, package reproducible repository & OneDrive evidence, rehearse and deliver Final Demo.", "Final Dissertation & Demo (M6)"],
    ]
    add_table(
        doc,
        ["Period", "Planned Project Activities", "Deliverable / Milestone"],
        plan_rows,
        col_widths=[1.25, 3.45, 1.8],
    )

    doc.add_heading("5.2 Key Risks and Mitigation", level=2)
    add_body(
        doc,
        "Table 5 summarises the principal technical, ethical, and schedule risks alongside their concrete "
        "mitigation strategies.",
    )
    risk_rows = [
        ["Scanned / noisy Vietnamese MoH PDFs", "Corrupted text extraction degrades retrieval.", "Verify extracted text manually; record cleaning rules in source register."],
        ["LLM API cost, latency, or rate limits", "Slow responses or irreproducible experiments.", "Pin model versions, cache test runs, retain local/extractive fallback."],
        ["Ethics approval or recruitment delay", "Human usability study cannot proceed.", "Keep technical 60-question evaluation as primary evidence (O4)."],
        ["Scope creep beyond diabetes & HTN", "Insufficient time for rigorous evaluation.", "Freeze clinical domain strictly to diabetes & hypertension."],
    ]
    add_table(
        doc,
        ["Risk", "Potential Impact", "Mitigation Strategy"],
        risk_rows,
        col_widths=[1.85, 2.0, 2.65],
    )

    # ================= REFERENCES (IEEE) =================
    doc.add_heading("References", level=1)
    refs = [
        "[1] World Health Organization (WHO), 'Primary Health Care in Viet Nam: A Review of the Commune Health System,' WHO Viet Nam, 2025. [Online]. Available: https://www.who.int/vietnam/publications-detail/primary-health-care-in-viet-nam--a-review-of-the-commune-health-system (accessed Dec. 11, 2026).",
        "[2] United Nations Development Programme (UNDP), 'Report on Evaluation of Implementing the Grassroots Telemedicine Project Using the Software Doctors for Everyone,' UNDP Viet Nam, 2022. [Online]. Available: https://www.undp.org/vietnam/publications/grassroots-telemedicine-project-software-doctors-for-everyone (accessed Dec. 11, 2026).",
        "[3] P. Lewis et al., 'Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks,' in Advances in Neural Information Processing Systems (NeurIPS), vol. 33, 2020. [Online]. Available: https://arxiv.org/abs/2005.11401 (accessed Dec. 11, 2026).",
        "[4] L. M. Amugongo, P. Mascheroni, S. Brooks, S. Doering, and J. Seidel, 'Retrieval augmented generation for large language models in healthcare: A systematic review,' PLOS Digital Health, vol. 4, no. 6, Art. no. e0000877, 2025. Link: https://doi.org/10.1371/journal.pdig.0000877",
        "[5] X. Wang et al., 'Improving large language model applications in biomedicine with retrieval-augmented generation: a systematic review, meta-analysis, and clinical development guidelines,' Journal of the American Medical Informatics Association, vol. 32, no. 4, pp. 605–615, 2025. Link: https://doi.org/10.1093/jamia/ocaf008",
        "[6] World Health Organization (WHO), 'Ethics and governance of artificial intelligence for health: Guidance on large multi-modal models,' Geneva: WHO, 2024. [Online]. Available: https://www.who.int/publications/i/item/9789240084759 (accessed Dec. 11, 2026).",
        "[7] World Health Organization (WHO), 'Hypertension — Key Facts,' WHO Newsroom Fact Sheets, 2025. [Online]. Available: https://www.who.int/news-room/fact-sheets/detail/hypertension (accessed Dec. 11, 2026).",
        "[8] World Health Organization (WHO), 'Diabetes — Key Facts,' WHO Newsroom Fact Sheets, 2024. [Online]. Available: https://www.who.int/news-room/fact-sheets/detail/diabetes (accessed Dec. 11, 2026).",
        "[9] Ministry of Health of Viet Nam (Bo Y te), 'Huong dan chan doan va dieu tri tang huyet ap (Decision No. 3192/QD-BYT),' Hanoi, Aug. 31, 2010.",
        "[10] Ministry of Health of Viet Nam (Bo Y te), 'Huong dan chan doan va dieu tri dai thao duong tip 2 (Decision No. 5481/QD-BYT) and Tien dai thao duong (Decision No. 3087/QD-BYT),' Hanoi, 2020.",
    ]
    for ref in refs:
        p = doc.add_paragraph(style="Normal")
        p.paragraph_format.left_indent = Inches(0.35)
        p.paragraph_format.first_line_indent = Inches(-0.35)
        p.paragraph_format.space_after = Pt(4)
        p.paragraph_format.line_spacing = 1.0
        r = p.add_run(ref)
        r.font.size = Pt(10)

    return doc


def main() -> None:
    build_side_by_side_ui_figure()
    # First pass to measure exact body word count across Chapters 1-5.
    draft = build_document("Calculating...")
    ch_counts, total_words = count_chapter_words(draft)

    final_doc = build_document(f"{total_words:,} words (limit: 4,000 words)")
    final_doc.save(OUT_DOCX)

    print("SAVED:", OUT_DOCX)
    print("\n--- WORD COUNT BREAKDOWN (Chapters 1-5) ---")
    for k, v in ch_counts.items():
        print(f"  {k}: {v} words")
    print(f"TOTAL (Chapters 1-5): {total_words} words")


if __name__ == "__main__":
    main()
