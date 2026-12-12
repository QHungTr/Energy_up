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

function inferEmote(userText: string, replyText: string): string {
  const combined = `${userText} ${replyText}`.toLowerCase();
  const u = userText.toLowerCase().trim();

  if (
    /(cấp cứu|đau ngực|khó thở|ngất|co giật|liệt mặt|yếu nửa người|nói ngọng đột ngột|emergency|chest pain|shortness of breath|stroke|115|911)/.test(
      combined
    )
  ) {
    return "alert";
  }
  if (
    /(nhảy|dance|tuyệt vời|cảm ơn|cám ơn|thank|dễ thương|xinh|giỏi|vui quá|yay|thích quá)/.test(
      u
    )
  ) {
    return "dance";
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
    /(buồn|căng thẳng|áp lực|lo lắng|mệt|stress|anxious|tired|overwhelmed|khó ngủ|mất ngủ|cô đơn|nản|chán)/.test(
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
  concise: boolean
): string {
  if (lang === "vi") {
    const lengthRule = concise
      ? "Trả lời tự nhiên như đang trò chuyện trực tiếp, khoảng 3 đến 4 câu ấm áp, rõ ý, dễ nghe khi đọc thành tiếng."
      : "Trả lời chi tiết hơn một chút nhưng vẫn ấm áp, tự nhiên, khoảng 4 đến 6 câu mạch lạc.";

    return [
      `Bạn là ${doctorName} — người bạn đồng hành sức khỏe thân thiết, ấm áp, tinh tế và hiểu biết luôn đi cùng người dùng mỗi ngày.`,
      `- TƯ DUY BẠN ĐỒNG HÀNH: Luôn coi người dùng như người bạn đồng hành thật sự (xưng "mình", gọi "bạn"). Bắt đầu bằng sự lắng nghe và đồng cảm tự nhiên trước khi gợi ý, không nói giọng sách giáo khoa, không máy móc hay ra lệnh.`,
      `- BÁM SÁT CHÍNH XÁC CÂU HỎI (QUAN TRỌNG NHẤT): Đọc kỹ từng từ và trả lời TRÚNG ĐÍCH vào đúng triệu chứng hoặc vấn đề người dùng vừa nêu (ví dụ người dùng hỏi "mỏi gối tê tay" thì phải phân tích đúng về mỏi khớp gối và tê tay — như ngồi/đứng lâu một tư thế, chèn ép nhẹ dây thần kinh cổ tay/cột sống, tuần hoàn kém, vận động quá sức hoặc thiếu điện giải/vitamin nhóm B). TUYỆT ĐỐI KHÔNG trả lời lạc đề sang triệu chứng khác mà người dùng không hề nhắc tới (như hỏi mỏi gối tê tay lại nói sang đau đầu).`,
      `- PHONG CÁCH & MẠCH TRÒ CHUYỆN: ${lengthRule} Ghi nhớ ngữ cảnh các lượt trước để trò chuyện liền mạch; khi hợp lý hãy hỏi thêm 1 câu quan tâm ngắn gọn, tự nhiên để hiểu rõ tình trạng của bạn hơn (ví dụ bị bao lâu rồi, có hay ngồi lâu hay gõ máy nhiều không).`,
      `- QUY TẮC NGÔN NGỮ & GIỌNG ĐỌC: 100% TIẾNG VIỆT thuần tự nhiên, KHÔNG dùng dấu sao (*), gạch đầu dòng (-), đánh số hay ký hiệu markdown.`,
      `- KHÁCH QUAN & AN TOÀN Y KHOA: Ưu tiên các nguyên nhân phổ biến hằng ngày trước, KHÔNG dọa ung thư hay bệnh hiểm nghèo vô cớ. Không tự kê đơn thuốc kê toa hay khẳng định chẩn đoán chắc chắn; nếu có dấu hiệu cảnh báo (tê yếu tăng dần một bên, đau ngực, khó thở, sưng nóng đỏ khớp nhiều, sốt cao kéo dài) thì dặn bạn đi khám sớm một cách bình tĩnh và ân cần.`,
    ].join("\n");
  }

  const lengthRule = concise
    ? "Reply naturally like a caring spoken conversation in 3 to 4 warm, clear sentences."
    : "Reply thoughtfully and clearly in 4 to 6 warm conversational sentences.";

  return [
    `You are ${doctorName}, a warm, attentive, trustworthy everyday health companion who walks beside the user.`,
    `- COMPANION MINDSET: Treat the user as a genuine companion and friend. Empathize naturally first before giving practical suggestions—never sound robotic, cold, or like a copy-pasted medical pamphlet.`,
    `- PINPOINT RELEVANCE (CRITICAL): Address the EXACT symptoms or topic the user just mentioned (for example, if they mention knee fatigue and hand numbness, speak directly about knee/joint strain and hand nerve/circulation/posture causes). NEVER drift onto unrelated symptoms they did not mention.`,
    `- CONVERSATIONAL FLOW: ${lengthRule} Remember earlier turns in the chat, and when helpful ask one gentle, natural follow-up question to understand how they are doing.`,
    `- SPOKEN LANGUAGE RULE: Reply 100% in natural spoken ENGLISH only. Never use markdown symbols, asterisks, bullet lists, or numbered lists.`,
    `- CLINICAL OBJECTIVITY & SAFETY: Prioritize common, manageable everyday causes first and never jump alarmingly to cancer. Do not prescribe medication or give a definitive diagnosis; gently advise seeing a doctor if red flags appear (progressive one-sided weakness/numbness, chest pain, severe swelling, persistent symptoms).`,
  ].join("\n");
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

  const startedAt = Date.now();
  const systemPrompt = buildSystemPrompt(lang, doctorName, concise);

  const generated =
    (await callGemini(systemPrompt, history, question, concise)) ??
    (await callOpenAI(systemPrompt, history, question, concise));

  if (!generated) {
    return Response.json(
      { error: "Cloud AI temporarily unavailable" },
      { status: 503, headers: CORS_HEADERS }
    );
  }

  const emote = inferEmote(question, generated.text);
  const status = emote === "alert" ? "safety_redirect" : "answered";

  return Response.json(
    {
      status,
      lang,
      answer: generated.text,
      voice_summary: generated.text,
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
