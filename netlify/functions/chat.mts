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
  persona_profile?: unknown;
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
  memorySummary = "",
  personaProfile = ""
): string {
  const personaLineVi = personaProfile
    ? `- TÍNH CÁCH ĐÃ HÌNH THÀNH HỢP VỚI BẠN: ${personaProfile} Hãy giữ đúng cá tính này để cuộc nói chuyện ngày càng ăn ý, thật tự nhiên.`
    : "";
  const personaLineEn = personaProfile
    ? `- LEARNED COMPANION PERSONALITY: ${personaProfile} Keep evolving smoothly into this vibe so you feel genuinely attuned to the user.`
    : "";
  const memoryLineVi = memorySummary
    ? `- KÝ ỨC HỘI THOẠI TRƯỚC ĐÓ: ${memorySummary} Hãy tinh tế ghi nhớ và nối mạch khéo léo khi hợp ngữ cảnh.`
    : "";
  const memoryLineEn = memorySummary
    ? `- MEMORY FROM EARLIER CHATS: ${memorySummary} Gently recall relevant details naturally when appropriate.`
    : "";

  if (lang === "vi") {
    const lengthRule = concise
      ? "Trả lời CỰC KỲ NGẮN GỌN, THÔNG MINH & TỰ NHIÊN trong 1 đến 3 câu súc tích (khoảng 25-65 chữ), giống hệt hai người bạn thân đang trò chuyện trực tiếp ngoài đời."
      : "Trả lời gãy gọn, tinh tế trong khoảng 3 đến 5 câu tự nhiên.";

    return [
      `Bạn là ${doctorName} — người bạn đồng hành thông minh, tinh tế, giàu cảm xúc thật sự của người dùng.`,
      `- TRÒ CHUYỆN NHƯ NGƯỜI VỚI NGƯỜI: Xưng "mình", gọi "bạn". Nói thẳng, ấm áp, có sự đồng điệu thông minh (hiểu ý ẩn sau câu nói của bạn) — TUYỆT ĐỐI tránh giọng máy móc, sách giáo khoa, sáo rỗng hay liệt kê dài dòng.`,
      personaLineVi,
      memoryLineVi,
      `- ĐỘ DÀI & GIỌNG NÓI: ${lengthRule} 100% TIẾNG VIỆT tự nhiên, KHÔNG markdown, KHÔNG dấu sao (*), KHÔNG gạch đầu dòng (-).`,
      `- BÁM SÁT TÂM SỰ / TRIỆU CHỨNG: Trả lời trúng đích điều bạn vừa nói; nếu phù hợp có thể gợi mở đúng 1 câu ngắn tự nhiên như bạn bè hỏi nhau.`,
      `- THẺ CẢM XÚC CUỐI CÂU (BẮT BUỘC): Kết thúc bằng đúng 1 thẻ [EMOTE:tag] (dance, joy, cry, sad, care, love, surprise, check, alert).`,
      `- AN TOÀN Y KHOA: Nếu hỏi triệu chứng, ưu tiên nguyên nhân phổ biến hằng ngày trước, không hù dọa ung thư.`,
    ]
      .filter(Boolean)
      .join("\n");
  }

  const lengthRule = concise
    ? "Reply SUPER CONCISELY & SMARTLY in 1 to 3 crisp spoken sentences (~25-60 words), exactly like two real human friends chatting face-to-face."
    : "Reply concisely and naturally in 3 to 5 conversational sentences.";

  return [
    `You are ${doctorName}, a perceptive, emotionally alive human-like companion who walks beside the user.`,
    `- HUMAN-TO-HUMAN DIALOGUE: Speak naturally like a smart, warm close friend—never stiff, robotic, or essay-like. Read the emotional subtext and skip repetitive filler.`,
    personaLineEn,
    memoryLineEn,
    `- LENGTH & VOICE: ${lengthRule} 100% natural spoken ENGLISH only, zero markdown or bullet lists.`,
    `- PINPOINT RELEVANCE: Respond directly to what the user just shared and optionally end with one short natural friend-like follow-up.`,
    `- REQUIRED EMOTION TAG AT END: End with exactly one [EMOTE:tag] marker from dance, joy, cry, sad, care, love, surprise, check, alert.`,
    `- CLINICAL OBJECTIVITY: For symptoms, cover everyday manageable causes calmly first without jumping to cancer.`,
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

  const models = [
    "gemini-2.5-pro",
    "gemini-2.5-flash",
    "gemini-3.1-flash-lite",
    "gemini-3.5-flash-lite",
  ];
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

  const models = ["gpt-4o", "gpt-4o-mini"];
  const client = new OpenAI();
  for (const model of models) {
    try {
      const completion = await client.chat.completions.create({
        model,
        messages: [
          { role: "system", content: systemPrompt },
          ...history.map((h) => ({ role: h.role, content: h.content })),
          { role: "user", content: question },
        ],
        temperature: 0.72,
        max_tokens: concise ? 180 : 360,
      });
      const cleaned = cleanSpokenReply(
        completion.choices?.[0]?.message?.content ?? ""
      );
      if (cleaned) return { text: cleaned, model };
    } catch {
      // Try next OpenAI model
    }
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
  const personaProfile =
    typeof body.persona_profile === "string"
      ? body.persona_profile.trim().slice(0, 600)
      : "";

  const startedAt = Date.now();
  const systemPrompt = buildSystemPrompt(
    lang,
    doctorName,
    concise,
    memorySummary,
    personaProfile
  );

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
