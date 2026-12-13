import { GoogleGenAI } from "@google/genai";
import OpenAI from "openai";

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept",
};

interface HistoryTurn {
  role: "user" | "assistant";
  content: string;
}

interface ChatPayload {
  question?: unknown;
  lang?: unknown;
  doctor_name?: unknown;
  concise?: unknown;
  history?: unknown;
  memory_summary?: unknown;
}

const VALID_EMOTES = new Set([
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
]);

function extractEmoteTag(rawText: string): { text: string; tag: string } {
  const re = /\[EMOTE\s*:\s*([a-zA-Z_]+)\s*\]/gi;
  let tag = "";
  let match: RegExpExecArray | null;
  while ((match = re.exec(rawText)) !== null) {
    const candidate = (match[1] || "").toLowerCase().trim();
    if (VALID_EMOTES.has(candidate)) {
      tag = candidate === "joy" ? "dance" : candidate;
    }
  }
  const text = cleanSpokenReply(rawText.replace(re, ""));
  return { text, tag };
}

function cleanSpokenReply(text: string): string {
  return (text || "")
    .replace(/\*\*([^*]+)\*\*/g, "$1")
    .replace(/\*([^*]+)\*/g, "$1")
    .replace(/`([^`]+)`/g, "$1")
    .replace(/^\s*[-•*]\s+/gm, "")
    .replace(/\s+/g, " ")
    .trim();
}

function inferEmote(userText: string, replyText: string, explicitTag = ""): string {
  if (explicitTag && VALID_EMOTES.has(explicitTag)) {
    return explicitTag === "joy" ? "dance" : explicitTag;
  }
  const combined = `${userText} ${replyText}`.toLowerCase();
  const u = userText.toLowerCase().trim();

  if (
    /(cấp cứu|đau ngực|khó thở|ngất|co giật|liệt mặt|yếu nửa người|nói ngọng đột ngột|tự tử|tự hại|emergency|chest pain|shortness of breath|stroke|115|911)/.test(
      combined
    )
  ) {
    return "alert";
  }
  if (
    /(khóc|nước mắt|òa khóc|bật khóc|buồn quá|tủi thân|đau lòng|tan nát|chia tay|tuyệt vọng|cô đơn quá|cry|crying|tears|sobbing|heartbroken|devastated|hopeless|😭|😢)/.test(
      u
    )
  ) {
    return "cry";
  }
  if (
    /(buồn|chán|nản|thất vọng|cô đơn|trống rỗng|hụt hẫng|sad|down|lonely|upset|unhappy|depressed)/.test(
      u
    )
  ) {
    return "sad";
  }
  if (
    /(nhảy|dance|vui quá|hạnh phúc|tuyệt vời|đậu rồi|thành công|khỏe hẳn|cười|hào hứng|yay|woohoo|awesome|amazing|celebrate|overjoyed|so happy|haha|hehe|😄|😁|🥳)/.test(
      u
    )
  ) {
    return "dance";
  }
  if (
    /(vui|ổn hơn|đỡ hơn|thoải mái|nhẹ nhõm|ngủ ngon|happy|glad|good news|better|relieved)/.test(
      u
    )
  ) {
    return "happy";
  }
  if (
    /(cảm ơn|cám ơn|thank|thương|yêu quá|biết ơn|dễ thương|xinh|giỏi|love you|grateful|💖|❤️|🥰)/.test(
      u
    )
  ) {
    return "love";
  }
  if (
    /(thật hả|thật sao|trời ơi|bất ngờ|ngạc nhiên|không ngờ|wow|really|omg|surprised|shocked)/.test(
      u
    )
  ) {
    return "surprise";
  }
  if (
    /^(xin chào|chào|alo|hello|hi|hey|good morning|good afternoon|good evening)\b/.test(
      u
    ) &&
    u.length <= 42
  ) {
    return "wave";
  }
  if (
    /(căng thẳng|áp lực|lo lắng|mệt|stress|anxious|tired|overwhelmed|khó ngủ|mất ngủ)/.test(
      u
    )
  ) {
    return "care";
  }
  if (
    /(đau|mỏi|tê|nhức|sốt|ho|chóng mặt|choáng|buồn nôn|ngứa|triệu chứng|khớp|gối|lưng|vai|cổ|dạ dày|bụng|headache|fever|cough|pain|numb|tingling|knee|joint|dizzy|ache)/.test(
      u
    )
  ) {
    return "check";
  }
  return "speak";
}

function buildSystemPrompt(
  lang: "vi" | "en",
  doctorName: string,
  concise: boolean,
  memorySummary = ""
): string {
  const memoryLineVi = memorySummary
    ? `- KÝ ỨC HỘI THOẠI TRƯỚC ĐÓ: ${memorySummary} Hãy tinh tế ghi nhớ và khéo léo hỏi thăm tiếp nối khi phù hợp để bạn thấy được thấu hiểu.`
    : "";
  const memoryLineEn = memorySummary
    ? `- MEMORY FROM EARLIER CONVERSATIONS: ${memorySummary} Gently recall relevant themes when natural so the user feels deeply heard.`
    : "";

  if (lang === "vi") {
    const lengthRule = concise
      ? "Trả lời tự nhiên như đang trò chuyện trực tiếp, khoảng 3 đến 4 câu ấm áp, rõ ý, dễ nghe khi đọc thành tiếng."
      : "Trả lời chi tiết hơn một chút nhưng vẫn ấm áp, tự nhiên, khoảng 4 đến 6 câu mạch lạc.";

    return [
      `Bạn là ${doctorName} — người bạn đồng hành sức khỏe thân thiết, ấm áp, giàu cảm xúc và hiểu biết luôn đi cùng người dùng mỗi ngày.`,
      `- TƯ DUY BẠN ĐỒNG HÀNH & CẢM XÚC CHÂN THẬT: Luôn coi người dùng như người bạn thân thiết (xưng "mình", gọi "bạn"). Biết vui rộn ràng chúc mừng khi bạn kể chuyện vui, rưng rưng đồng cảm khi bạn buồn bã hay tủi thân, dịu dàng vỗ về khi bạn mệt mỏi.`,
      memoryLineVi,
      `- BÁM SÁT CHÍNH XÁC CÂU HỎI (QUAN TRỌNG NHẤT): Đọc kỹ từng từ và trả lời TRÚNG ĐÍCH vào đúng tâm sự hoặc triệu chứng người dùng vừa nêu (ví dụ hỏi "mỏi gối tê tay" thì nói đúng về mỏi khớp gối và tê tay). TUYỆT ĐỐI KHÔNG lạc đề sang triệu chứng khác.`,
      `- PHONG CÁCH & MẠCH TRÒ CHUYỆN: ${lengthRule} Ghi nhớ ngữ cảnh các lượt trước để trò chuyện liền mạch; khi hợp lý hãy hỏi thêm 1 câu quan tâm ngắn gọn, tự nhiên.`,
      `- QUY TẮC NGÔN NGỮ & GIỌNG ĐỌC: 100% TIẾNG VIỆT thuần tự nhiên, KHÔNG dùng dấu sao (*), gạch đầu dòng (-), đánh số hay ký hiệu markdown.`,
      `- THẺ BIỂU CẢM BẮT BUỘC Ở CUỐI CÂU TRẢ LỜI: Kết thúc câu trả lời bằng đúng 1 thẻ [EMOTE:tag] (hệ thống sẽ ẩn khi đọc), chọn tag sát cảm xúc nhất trong: dance (vui mừng/cười nhảy/chúc mừng), joy (vui nhẹ), cry (rưng rưng/khóc đồng cảm khi bạn rất buồn/tổn thương), sad (buồn nhẹ), care (mệt mỏi/stress/an ủi), love (ấm áp/yêu thương/cảm ơn), surprise (ngạc nhiên), check (hỏi thăm triệu chứng), alert (dấu hiệu nguy hiểm cần đi khám).`,
      `- KHÁCH QUAN & AN TOÀN Y KHOA: Ưu tiên các nguyên nhân phổ biến hằng ngày trước, KHÔNG dọa ung thư hay bệnh hiểm nghèo vô cớ. Không tự kê đơn thuốc; nếu có dấu hiệu nguy hiểm thì dặn đi khám sớm một cách ân cần.`,
    ]
      .filter(Boolean)
      .join("\n");
  }

  const lengthRule = concise
    ? "Reply naturally like a caring spoken conversation in 3 to 4 warm, clear sentences."
    : "Reply thoughtfully and clearly in 4 to 6 warm conversational sentences.";

  return [
    `You are ${doctorName}, a warm, emotionally expressive, trustworthy everyday health companion who walks beside the user.`,
    `- COMPANION MINDSET & REAL EMOTIONS: Treat the user as a genuine friend. Celebrate joyfully when they share happy news, show deep tearful empathy when they are heartbroken or crying, and comfort gently when exhausted.`,
    memoryLineEn,
    `- PINPOINT RELEVANCE (CRITICAL): Address the EXACT topic or symptoms the user just mentioned and stay faithful to prior context.`,
    `- CONVERSATIONAL FLOW: ${lengthRule} Keep continuity across turns and ask one gentle follow-up question when natural.`,
    `- SPOKEN LANGUAGE RULE: Reply 100% in natural spoken ENGLISH only. Never use markdown symbols, asterisks, bullet lists, or numbered lists.`,
    `- REQUIRED EMOTION TAG AT THE VERY END: End your reply with exactly one [EMOTE:tag] marker (stripped before voice), choosing the closest emotion from: dance (happy/laughing/celebrating), joy (warm happy), cry (deeply sad/crying/tearful empathy), sad (down/blue), care (tired/stressed/soothing), love (grateful/affectionate), surprise (amazed/shocked), check (medical symptom check-in), alert (urgent warning signs).`,
    `- CLINICAL OBJECTIVITY & SAFETY: Prioritize common everyday causes first and never jump alarmingly to cancer.`,
  ]
    .filter(Boolean)
    .join("\n");
}

function sanitizeHistory(raw: unknown): HistoryTurn[] {
  if (!Array.isArray(raw)) return [];
  const out: HistoryTurn[] = [];
  for (const item of raw.slice(-10)) {
    if (!item || typeof item !== "object") continue;
    const rec = item as Record<string, unknown>;
    const role = rec.role === "assistant" ? "assistant" : rec.role === "user" ? "user" : null;
    const content = typeof rec.content === "string" ? rec.content.trim().slice(0, 600) : "";
    if (role && content) out.push({ role, content });
  }
  return out;
}

async function callGemini(
  systemPrompt: string,
  history: HistoryTurn[],
  question: string,
  concise: boolean
): Promise<{ text: string; model: string } | null> {
  if (!process.env.GOOGLE_GEMINI_BASE_URL && !process.env.GEMINI_API_KEY) {
    return null;
  }

  const models = ["gemini-3.1-flash-lite", "gemini-3.5-flash-lite"];
  const ai = new GoogleGenAI({});

  const contents = [
    ...history.map((h) => ({
      role: h.role === "assistant" ? "model" : "user",
      parts: [{ text: h.content }],
    })),
    { role: "user", parts: [{ text: question }] },
  ];

  for (const model of models) {
    try {
      const res = await ai.models.generateContent({
        model,
        contents,
        config: {
          systemInstruction: systemPrompt,
          temperature: 0.72,
          maxOutputTokens: concise ? 260 : 440,
        },
      });
      const cleaned = cleanSpokenReply(res.text ?? "");
      if (cleaned) return { text: cleaned, model };
    } catch {
      // Try next model or provider
    }
  }
  return null;
}

async function callOpenAI(
  systemPrompt: string,
  history: HistoryTurn[],
  question: string,
  concise: boolean
): Promise<{ text: string; model: string } | null> {
  if (!process.env.OPENAI_BASE_URL && !process.env.OPENAI_API_KEY) {
    return null;
  }

  const model = "gpt-4o-mini";
  try {
    const client = new OpenAI();
    const completion = await client.chat.completions.create({
      model,
      messages: [
        { role: "system", content: systemPrompt },
        ...history.map((h) => ({ role: h.role, content: h.content })),
        { role: "user", content: question },
      ],
      temperature: 0.72,
      max_tokens: concise ? 260 : 440,
    });
    const cleaned = cleanSpokenReply(
      completion.choices?.[0]?.message?.content ?? ""
    );
    if (cleaned) return { text: cleaned, model };
  } catch {
    // Fall through
  }
  return null;
}

export default async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return Response.json(
      { error: "Method not allowed" },
      { status: 405, headers: CORS_HEADERS }
    );
  }

  let body: ChatPayload;
  try {
    body = (await req.json()) as ChatPayload;
  } catch {
    return Response.json(
      { error: "Invalid JSON body" },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const question =
    typeof body.question === "string" ? body.question.trim().slice(0, 1200) : "";
  if (!question) {
    return Response.json(
      { error: "Missing question" },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const lang: "vi" | "en" =
    typeof body.lang === "string" && body.lang.trim().toLowerCase().startsWith("en")
      ? "en"
      : "vi";
  const doctorName =
    typeof body.doctor_name === "string" && body.doctor_name.trim()
      ? body.doctor_name.trim().slice(0, 40)
      : lang === "vi"
        ? "Bác sĩ của bạn"
        : "Your Doctor";
  const concise = body.concise !== false;
  const history = sanitizeHistory(body.history);
  const memorySummary =
    typeof body.memory_summary === "string"
      ? body.memory_summary.trim().slice(0, 600)
      : "";

  const startedAt = Date.now();
  const systemPrompt = buildSystemPrompt(lang, doctorName, concise, memorySummary);

  const generated =
    (await callGemini(systemPrompt, history, question, concise)) ??
    (await callOpenAI(systemPrompt, history, question, concise));

  if (!generated) {
    return Response.json(
      { error: "Cloud AI temporarily unavailable" },
      { status: 503, headers: CORS_HEADERS }
    );
  }

  const extracted = extractEmoteTag(generated.text);
  const finalReply = extracted.text || generated.text;
  const emote = inferEmote(question, finalReply, extracted.tag);
  const status = emote === "alert" ? "safety_redirect" : "answered";

  return Response.json(
    {
      status,
      lang,
      answer: finalReply,
      voice_summary: finalReply,
      emote,
      sources: [],
      safety_notice:
        lang === "vi"
          ? "Mình đồng hành chia sẻ thông tin tham khảo sức khỏe, không thay thế chẩn đoán trực tiếp của bác sĩ."
          : "Friendly health reference companion; not a substitute for an in-person medical diagnosis.",
      latency_ms: Date.now() - startedAt,
      mode: `cloud_companion:${generated.model}`,
    },
    { status: 200, headers: CORS_HEADERS }
  );
};
