import crypto from "node:crypto";
import type { Config } from "@netlify/functions";
import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";
import mongoose from "mongoose";
import nodemailer from "nodemailer";

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept, Authorization",
};

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const EMAIL_TOKEN_TTL_MS = 24 * 60 * 60 * 1000;
const PHONE_OTP_TTL_MS = 5 * 60 * 1000;
const MAX_OTP_ATTEMPTS = 5;

function jsonRes(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json; charset=utf-8",
    },
  });
}

function htmlRes(html: string, status = 200): Response {
  return new Response(html, {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "text/html; charset=utf-8",
    },
  });
}

function getEnv(name: string): string {
  try {
    const netlifyGlobal = (globalThis as Record<string, unknown>).Netlify as
      | { env?: { get?: (k: string) => string | undefined } }
      | undefined;
    const val = netlifyGlobal?.env?.get?.(name);
    if (val) return val;
  } catch {
    // Fallback to process.env outside Netlify runtime
  }
  return process.env[name] || "";
}

// ---- Mongoose Connection Cache & Schemas (identical collections to backend/src/models) ----

let connectPromise: Promise<typeof mongoose> | null = null;

async function connectDb(): Promise<typeof mongoose> {
  const uri = getEnv("MONGODB_URI").trim();
  if (!uri) {
    throw new Error("Missing MONGODB_URI environment variable");
  }
  if (mongoose.connection.readyState === 1) {
    return mongoose;
  }
  if (!connectPromise) {
    connectPromise = mongoose
      .connect(uri, {
        serverSelectionTimeoutMS: 8000,
        maxPoolSize: 5,
      })
      .finally(() => {
        connectPromise = null;
      });
  }
  await connectPromise;
  if (mongoose.connection.readyState !== 1) {
    await mongoose.connect(uri, {
      serverSelectionTimeoutMS: 8000,
      maxPoolSize: 5,
    });
  }
  return mongoose;
}

const userSchema = new mongoose.Schema(
  {
    name: { type: String, required: true, trim: true, maxlength: 80 },
    email: {
      type: String,
      unique: true,
      sparse: true,
      lowercase: true,
      trim: true,
      index: true,
    },
    phone: {
      type: String,
      unique: true,
      sparse: true,
      trim: true,
      index: true,
    },
    passwordHash: { type: String, default: null },
    emailVerified: { type: Boolean, default: false },
    phoneVerified: { type: Boolean, default: false },
    lang: { type: String, enum: ["vi", "en"], default: "vi" },
    avatar: { type: String, default: "" },
    friendCode: { type: String, uppercase: true, trim: true, index: true },
    shareScore: { type: Boolean, default: true },
  },
  { timestamps: true }
);

userSchema.methods.getFriendCode = function getFriendCode() {
  if (this.friendCode && String(this.friendCode).trim()) {
    return String(this.friendCode).trim().toUpperCase();
  }
  return `EU-${this._id.toString().slice(-6).toUpperCase()}`;
};

userSchema.methods.toSafeJSON = function toSafeJSON() {
  return {
    id: this._id.toString(),
    name: this.name,
    email: this.email || null,
    phone: this.phone || null,
    emailVerified: Boolean(this.emailVerified),
    phoneVerified: Boolean(this.phoneVerified),
    lang: this.lang,
    avatar: this.avatar || "",
    friendCode: (this as any).getFriendCode(),
    shareScore: this.shareScore !== false,
    createdAt: this.createdAt ? this.createdAt.toISOString() : null,
  };
};

const checkInSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    clientId: { type: String, required: true, trim: true },
    date: { type: String, required: true },
    time: { type: String, required: true },
    timeOfDay: { type: String, required: true },
    emotion: { type: String, required: true },
    emotionEmoji: { type: String, default: "" },
    score: { type: Number, required: true, min: 0, max: 1000 },
    triggers: { type: [String], default: [] },
    reflection: { type: String, default: "" },
  },
  { timestamps: true }
);

checkInSchema.index({ userId: 1, clientId: 1 }, { unique: true });

checkInSchema.methods.toClientJSON = function toClientJSON() {
  return {
    id: this.clientId,
    date: this.date,
    time: this.time,
    timeOfDay: this.timeOfDay,
    emotion: this.emotion,
    emotionEmoji: this.emotionEmoji,
    score: this.score,
    triggers: this.triggers,
    reflection: this.reflection,
  };
};

const dailyReflectionSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    date: { type: String, required: true },
    text: { type: String, required: true },
  },
  { timestamps: true }
);

dailyReflectionSchema.index({ userId: 1, date: 1 }, { unique: true });

const verificationTokenSchema = new mongoose.Schema(
  {
    type: { type: String, enum: ["email_link", "phone_otp"], required: true },
    target: { type: String, required: true, index: true },
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      default: null,
    },
    tokenHash: { type: String, required: true, index: true },
    pendingName: { type: String, default: null },
    pendingLang: { type: String, enum: ["vi", "en"], default: "vi" },
    attempts: { type: Number, default: 0 },
    expiresAt: {
      type: Date,
      required: true,
      index: { expireAfterSeconds: 0 },
    },
  },
  { timestamps: true }
);

verificationTokenSchema.index({ type: 1, target: 1 });

const chatTurnSchema = new mongoose.Schema(
  {
    id: { type: String, required: true, trim: true },
    role: { type: String, enum: ["user", "assistant"], required: true },
    content: { type: String, required: true, trim: true },
    emote: { type: String, default: "" },
    modelMode: { type: String, default: "" },
    timestamp: { type: Date, default: Date.now },
  },
  { _id: false }
);

const chatConversationSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    clientId: { type: String, required: true, trim: true },
    mode: { type: String, enum: ["chibi3d", "assistant"], default: "chibi3d" },
    title: { type: String, required: true, trim: true, maxlength: 120 },
    doctorName: {
      type: String,
      default: "Bác sĩ của bạn",
      trim: true,
      maxlength: 80,
    },
    lang: { type: String, enum: ["vi", "en"], default: "vi" },
    messages: { type: [chatTurnSchema], default: [] },
    lastMessageAt: { type: Date, default: Date.now, index: true },
  },
  { timestamps: true }
);

chatConversationSchema.index({ userId: 1, clientId: 1 }, { unique: true });
chatConversationSchema.index({ userId: 1, lastMessageAt: -1 });

chatConversationSchema.methods.toClientJSON = function toClientJSON() {
  return {
    id: this.clientId,
    mode: this.mode,
    title: this.title,
    doctorName: this.doctorName || "",
    lang: this.lang || "vi",
    messages: (this.messages || []).map((m: any) => ({
      id: m.id,
      role: m.role,
      content: m.content,
      emote: m.emote || "",
      modelMode: m.modelMode || "",
      timestamp: m.timestamp
        ? new Date(m.timestamp).toISOString()
        : new Date().toISOString(),
    })),
    createdAt: this.createdAt
      ? this.createdAt.toISOString()
      : new Date().toISOString(),
    updatedAt: (this.lastMessageAt || this.updatedAt || new Date()).toISOString(),
  };
};

const friendshipSchema = new mongoose.Schema(
  {
    pairKey: { type: String, required: true, unique: true, index: true },
    requesterId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    recipientId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    status: {
      type: String,
      enum: ["pending", "accepted"],
      default: "pending",
      index: true,
    },
  },
  { timestamps: true }
);

const User =
  (mongoose.models.User as mongoose.Model<mongoose.Document & Record<string, any>>) ||
  mongoose.model("User", userSchema);
const CheckIn =
  (mongoose.models.CheckIn as mongoose.Model<mongoose.Document & Record<string, any>>) ||
  mongoose.model("CheckIn", checkInSchema);
const DailyReflection =
  (mongoose.models.DailyReflection as mongoose.Model<
    mongoose.Document & Record<string, any>
  >) || mongoose.model("DailyReflection", dailyReflectionSchema);
const VerificationToken =
  (mongoose.models.VerificationToken as mongoose.Model<
    mongoose.Document & Record<string, any>
  >) || mongoose.model("VerificationToken", verificationTokenSchema);
const ChatConversation =
  (mongoose.models.ChatConversation as mongoose.Model<
    mongoose.Document & Record<string, any>
  >) || mongoose.model("ChatConversation", chatConversationSchema);
const Friendship =
  (mongoose.models.Friendship as mongoose.Model<
    mongoose.Document & Record<string, any>
  >) || mongoose.model("Friendship", friendshipSchema);

function makePairKey(a: unknown, b: unknown): string {
  return [String(a), String(b)].sort().join("_");
}

function escapeRegex(raw: string): string {
  return String(raw || "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function getFriendCodeForDoc(doc: Record<string, any>): string {
  if (doc.friendCode && String(doc.friendCode).trim()) {
    return String(doc.friendCode).trim().toUpperCase();
  }
  return `EU-${String(doc._id).slice(-6).toUpperCase()}`;
}

function computeStreakForDates(datesSet: Set<string>, todayStr: string): number {
  if (datesSet.size === 0) return 0;
  const cursor = new Date(`${todayStr}T00:00:00Z`);
  if (!datesSet.has(todayStr)) {
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  let streak = 0;
  while (true) {
    const key = cursor.toISOString().slice(0, 10);
    if (!datesSet.has(key)) break;
    streak++;
    cursor.setUTCDate(cursor.getUTCDate() - 1);
  }
  return streak;
}

async function buildFriendStatsMap(userIds: string[], todayStr: string) {
  const objectIds = userIds
    .filter((id) => mongoose.Types.ObjectId.isValid(id))
    .map((id) => new mongoose.Types.ObjectId(id));
  const map = new Map<
    string,
    {
      latestScore: number | null;
      todayAverageScore: number | null;
      bestScore: number | null;
      latestEmotion: string | null;
      totalCheckIns: number;
      streak: number;
    }
  >();
  if (objectIds.length === 0) return map;

  const docs = await CheckIn.find({ userId: { $in: objectIds } })
    .sort({ date: -1, time: -1, createdAt: -1 })
    .select("userId date time score emotion")
    .lean();

  const grouped = new Map<string, any[]>();
  for (const d of docs) {
    const uid = String(d.userId);
    const list = grouped.get(uid) || [];
    list.push(d);
    grouped.set(uid, list);
  }

  for (const [uid, items] of grouped.entries()) {
    const latest = items[0];
    const todayScores = items
      .filter((i) => i.date === todayStr && typeof i.score === "number")
      .map((i) => i.score as number);
    const todayAverageScore = todayScores.length
      ? Math.round(todayScores.reduce((a, b) => a + b, 0) / todayScores.length)
      : null;
    const allScores = items
      .filter((i) => typeof i.score === "number")
      .map((i) => i.score as number);
    const bestScore = allScores.length ? Math.max(...allScores) : null;
    const datesSet = new Set<string>(items.map((i) => String(i.date || "")).filter(Boolean));
    map.set(uid, {
      latestScore: typeof latest?.score === "number" ? latest.score : null,
      todayAverageScore,
      bestScore,
      latestEmotion: latest?.emotion ? String(latest.emotion) : null,
      totalCheckIns: items.length,
      streak: computeStreakForDates(datesSet, todayStr),
    });
  }
  return map;
}

function toPublicFriendJson(
  userDoc: Record<string, any>,
  stats:
    | {
        latestScore: number | null;
        todayAverageScore: number | null;
        bestScore: number | null;
        latestEmotion: string | null;
        totalCheckIns: number;
        streak: number;
      }
    | undefined,
  opts: { friendshipId?: string | null; relationship?: string } = {}
) {
  const s = stats || {
    latestScore: null,
    todayAverageScore: null,
    bestScore: null,
    latestEmotion: null,
    totalCheckIns: 0,
    streak: 0,
  };
  const hideScore = opts.relationship !== "self" && userDoc.shareScore === false;
  const effectiveScore = hideScore ? 0 : (s.todayAverageScore ?? s.latestScore ?? 0);
  return {
    id: String(userDoc._id),
    friendshipId: opts.friendshipId ?? null,
    name: String(userDoc.name || ""),
    avatar: String(userDoc.avatar || ""),
    friendCode: getFriendCodeForDoc(userDoc),
    latestScore: hideScore ? null : s.latestScore,
    todayAverageScore: hideScore ? null : s.todayAverageScore,
    bestScore: hideScore ? null : s.bestScore,
    latestEmotion: hideScore ? null : s.latestEmotion,
    totalCheckIns: s.totalCheckIns,
    streak: s.streak,
    scoreHidden: hideScore,
    hasAuraFrame: effectiveScore >= 200,
    relationship: opts.relationship || "none",
  };
}

// ---- Helpers ----

function normalizePhone(raw: unknown): string {
  const cleaned = String(raw || "").replace(/[\s\-().]/g, "");
  if (!cleaned) return "";
  if (cleaned.startsWith("+")) {
    return /^\+\d{9,15}$/.test(cleaned) ? cleaned : "";
  }
  if (cleaned.startsWith("0") && /^0\d{9,10}$/.test(cleaned)) {
    return `+84${cleaned.slice(1)}`;
  }
  if (/^84\d{9,10}$/.test(cleaned)) {
    return `+${cleaned}`;
  }
  return "";
}

function hashSecret(value: string): string {
  return crypto.createHash("sha256").update(String(value)).digest("hex");
}

function signToken(userId: string): string {
  const secret = getEnv("JWT_SECRET").trim();
  if (!secret) throw new Error("Missing JWT_SECRET environment variable");
  const expiresIn = getEnv("JWT_EXPIRES_IN").trim() || "30d";
  return jwt.sign({ sub: userId }, secret, { expiresIn });
}

function requireUserId(req: Request): string | null {
  const secret = getEnv("JWT_SECRET").trim();
  if (!secret) throw new Error("Missing JWT_SECRET environment variable");
  const header = req.headers.get("authorization") || "";
  const [scheme, token] = header.split(" ");
  if (scheme !== "Bearer" || !token) return null;
  try {
    const payload = jwt.verify(token, secret) as { sub?: string };
    return typeof payload.sub === "string" ? payload.sub : null;
  } catch {
    return null;
  }
}

async function parseJson(req: Request): Promise<Record<string, any>> {
  try {
    const parsed = await req.json();
    return parsed && typeof parsed === "object"
      ? (parsed as Record<string, any>)
      : {};
  } catch {
    return {};
  }
}

function getBaseUrl(req: Request): string {
  const explicit = getEnv("APP_BASE_URL").trim();
  if (explicit) return explicit.replace(/\/+$/, "");
  const url = new URL(req.url);
  return `${url.protocol}//${url.host}`;
}

async function sendTwilioSmsIfConfigured(
  to: string,
  otp: string,
  lang: string
): Promise<boolean> {
  const sid = getEnv("TWILIO_ACCOUNT_SID").trim();
  const token = getEnv("TWILIO_AUTH_TOKEN").trim();
  const from = getEnv("TWILIO_FROM_NUMBER").trim();
  if (!sid || !token || !from) return false;

  const bodyText =
    lang === "en"
      ? `Your EnergyUp verification code is: ${otp}. It expires in 5 minutes.`
      : `Ma OTP xac thuc EnergyUp cua ban la: ${otp}. Ma co hieu luc trong 5 phut.`;

  const params = new URLSearchParams({ To: to, From: from, Body: bodyText });
  const auth = Buffer.from(`${sid}:${token}`).toString("base64");
  const resp = await fetch(
    `https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`,
    {
      method: "POST",
      headers: {
        Authorization: `Basic ${auth}`,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: params.toString(),
    }
  );
  if (!resp.ok) {
    throw new Error(`Twilio SMS failed (${resp.status})`);
  }
  return true;
}

async function sendEmailIfConfigured(
  to: string,
  name: string,
  verifyUrl: string,
  lang: string
): Promise<"smtp" | "resend" | null> {
  const vi = lang !== "en";
  const subject = vi
    ? "Xác nhận địa chỉ email — EnergyUp"
    : "Verify your email — EnergyUp";
  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background:#FAF1E5; padding:32px; color:#3E322A;">
      <div style="max-width:480px; margin:0 auto; background:#FFFBF4; border-radius:20px; padding:28px; border:1px solid #E6BE93;">
        <h2 style="margin:0 0 12px; color:#3E322A;">EnergyUp</h2>
        <p style="font-size:15px; line-height:1.6;">
          ${vi ? `Xin chào <strong>${name}</strong>,` : `Hello <strong>${name}</strong>,`}
        </p>
        <p style="font-size:15px; line-height:1.6;">
          ${
            vi
              ? "Nhấn vào nút bên dưới để xác nhận email và kích hoạt tài khoản EnergyUp của bạn:"
              : "Click the button below to verify your email address and activate your EnergyUp account:"
          }
        </p>
        <p style="margin:24px 0; text-align:center;">
          <a href="${verifyUrl}" style="display:inline-block; background:#C2895C; color:#ffffff; text-decoration:none; padding:13px 26px; border-radius:14px; font-weight:600; font-size:15px;">
            ${vi ? "Xác nhận Email" : "Verify Email"}
          </a>
        </p>
        <p style="font-size:12.5px; color:#94806B; word-break:break-all;">
          ${vi ? "Hoặc mở đường dẫn sau:" : "Or open this link:"}<br/>
          <a href="${verifyUrl}" style="color:#C2895C;">${verifyUrl}</a>
        </p>
        <p style="font-size:12px; color:#94806B; margin-top:20px;">
          ${vi ? "Đường link có hiệu lực trong 24 giờ." : "This link expires in 24 hours."}
        </p>
      </div>
    </div>
  `;

  // 1. SMTP (e.g. Gmail App Password)
  const smtpUser = getEnv("SMTP_USER").trim();
  const smtpPass = getEnv("SMTP_PASS").trim().replace(/\s+/g, "");
  if (smtpUser && smtpPass) {
    const smtpHost = getEnv("SMTP_HOST").trim() || "smtp.gmail.com";
    const smtpPort = Number(getEnv("SMTP_PORT").trim() || "587");
    const smtpSecure = getEnv("SMTP_SECURE").trim().toLowerCase() === "true" || smtpPort === 465;
    const transporter = nodemailer.createTransport({
      host: smtpHost,
      port: smtpPort,
      secure: smtpSecure,
      auth: { user: smtpUser, pass: smtpPass },
    });
    await transporter.sendMail({
      from: getEnv("SMTP_FROM").trim() || `EnergyUp <${smtpUser}>`,
      to,
      subject,
      html,
    });
    return "smtp";
  }

  // 2. Resend HTTP API
  const apiKey = getEnv("RESEND_API_KEY").trim();
  const from = getEnv("EMAIL_FROM").trim() || "EnergyUp <onboarding@resend.dev>";
  if (!apiKey) return null;

  const resp = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from,
      to: [to],
      subject,
      html,
    }),
  });
  return resp.ok ? "resend" : null;
}

function renderVerifyHtml(opts: {
  ok: boolean;
  title: string;
  message: string;
}): string {
  const accent = opts.ok ? "#5E9E72" : "#C57E63";
  const badge = opts.ok ? "✓" : "!";
  return `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>${opts.title} — EnergyUp</title>
  <style>
    body { margin:0; font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif; background:#FAF1E5; color:#3E322A; display:flex; align-items:center; justify-content:center; min-height:100vh; padding:20px; }
    .card { max-width:440px; width:100%; background:#FFFBF4; border:1px solid #E6BE93; border-radius:24px; padding:32px 26px; text-align:center; box-shadow:0 12px 32px rgba(122,90,32,0.12); }
    .icon { width:64px; height:64px; border-radius:50%; background:${accent}; color:#fff; font-size:32px; line-height:64px; margin:0 auto 18px; font-weight:700; }
    h1 { margin:0 0 10px; font-size:24px; }
    p { margin:0; font-size:15px; line-height:1.6; color:#5C4A3C; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">${badge}</div>
    <h1>${opts.title}</h1>
    <p>${opts.message}</p>
  </div>
</body>
</html>`;
}

async function issueEmailVerification(
  req: Request,
  user: Record<string, any>
): Promise<{ delivery: string; devVerificationLink?: string }> {
  await VerificationToken.deleteMany({
    type: "email_link",
    target: user.email,
  });

  const rawToken = crypto.randomBytes(32).toString("hex");
  await VerificationToken.create({
    type: "email_link",
    target: user.email,
    userId: user._id,
    tokenHash: hashSecret(rawToken),
    expiresAt: new Date(Date.now() + EMAIL_TOKEN_TTL_MS),
  });

  const verifyUrl = `${getBaseUrl(req)}/api/auth/verify-email?token=${rawToken}`;
  const sentMethod = await sendEmailIfConfigured(
    user.email,
    user.name,
    verifyUrl,
    user.lang
  );
  if (sentMethod) {
    return { delivery: sentMethod };
  }
  return {
    delivery: "console",
    devVerificationLink: verifyUrl,
  };
}

function normalizeChatPayload(raw: any) {
  const clientId = String(raw?.id || "").trim();
  if (!clientId) return null;

  const rawMsgs = Array.isArray(raw?.messages) ? raw.messages : [];
  const messages = rawMsgs
    .filter(
      (m: any) =>
        m &&
        (m.role === "user" || m.role === "assistant") &&
        typeof m.content === "string" &&
        m.content.trim().length > 0
    )
    .slice(-120)
    .map((m: any, idx: number) => {
      const parsedDate = m.timestamp ? new Date(m.timestamp) : new Date();
      return {
        id: String(m.id || `msg_${idx}_${Date.now()}`).trim(),
        role: m.role as "user" | "assistant",
        content: String(m.content).trim(),
        emote: String(m.emote || "").trim(),
        modelMode: String(m.modelMode || "").trim(),
        timestamp: Number.isNaN(parsedDate.getTime()) ? new Date() : parsedDate,
      };
    });

  if (messages.length === 0) return null;

  const firstUserMsg = messages.find((m: any) => m.role === "user")?.content || messages[0].content;
  const fallbackTitle =
    firstUserMsg.length > 64 ? `${firstUserMsg.slice(0, 61).trim()}...` : firstUserMsg;
  const title = (String(raw?.title || "").trim() || fallbackTitle).slice(0, 120);
  const mode = raw?.mode === "assistant" ? "assistant" : "chibi3d";
  const lang = raw?.lang === "en" ? "en" : "vi";
  const doctorName = String(raw?.doctorName || "Bác sĩ của bạn").trim().slice(0, 80);

  const parsedUpdated = raw?.updatedAt
    ? new Date(raw.updatedAt)
    : messages[messages.length - 1].timestamp;
  const lastMessageAt = Number.isNaN(parsedUpdated.getTime())
    ? new Date()
    : parsedUpdated;

  return { clientId, mode, title, doctorName, lang, messages, lastMessageAt };
}

async function loadUserData(userId: string) {
  const [checkIns, reflections, conversations] = await Promise.all([
    CheckIn.find({ userId }).sort({ date: 1, time: 1 }),
    DailyReflection.find({ userId }),
    ChatConversation.find({ userId }).sort({ lastMessageAt: -1 }).limit(100),
  ]);

  const dailyReflections: Record<string, string> = {};
  for (const r of reflections) {
    dailyReflections[String(r.date)] = String(r.text);
  }

  return {
    checkIns: checkIns.map((c: any) => c.toClientJSON()),
    dailyReflections,
    chatConversations: conversations.map((c: any) => c.toClientJSON()),
  };
}

// ---- Router ----

export default async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  const url = new URL(req.url);
  const path = url.pathname.replace(/\/+$/, "") || "/";
  const method = req.method.toUpperCase();

  try {
    await connectDb();

    // GET /api/health
    if (method === "GET" && (path === "/api/health" || path === "/health")) {
      const dbOk = mongoose.connection.readyState === 1;
      if (dbOk && mongoose.connection.db) {
        await mongoose.connection.db.admin().ping();
      }
      return jsonRes({
        ok: true,
        dbState: dbOk ? "connected" : "disconnected",
        db: mongoose.connection.name || "energy_up",
        features: ["friends", "avatar", "shareScore"],
      });
    }

    // POST /api/auth/register
    if (method === "POST" && path === "/api/auth/register") {
      const body = await parseJson(req);
      const name = String(body.name || "").trim();
      const email = String(body.email || "").trim().toLowerCase();
      const password = String(body.password || "");
      const lang = body.lang === "en" ? "en" : "vi";

      if (!name || name.length < 2) {
        return jsonRes({ error: "Name must be at least 2 characters" }, 400);
      }
      if (!EMAIL_RE.test(email)) {
        return jsonRes({ error: "Invalid email address" }, 400);
      }
      if (password.length < 6) {
        return jsonRes(
          { error: "Password must be at least 6 characters" },
          400
        );
      }

      const existing = await User.findOne({ email });
      if (existing) {
        if (!existing.emailVerified) {
          const delivery = await issueEmailVerification(req, existing);
          return jsonRes({
            requiresEmailVerification: true,
            email: existing.email,
            delivery: delivery.delivery,
            message: "Verification email resent. Please check your inbox.",
            ...(delivery.devVerificationLink
              ? { devVerificationLink: delivery.devVerificationLink }
              : {}),
          });
        }
        return jsonRes({ error: "Email is already registered" }, 409);
      }

      const passwordHash = await bcrypt.hash(password, 10);
      const user = await User.create({
        name,
        email,
        passwordHash,
        emailVerified: false,
        lang,
      });

      const delivery = await issueEmailVerification(req, user);
      return jsonRes(
        {
          requiresEmailVerification: true,
          email: user.email,
          delivery: delivery.delivery,
          message:
            "Account created. Please verify your email via the link we sent.",
          ...(delivery.devVerificationLink
            ? { devVerificationLink: delivery.devVerificationLink }
            : {}),
        },
        201
      );
    }

    // GET /api/auth/verify-email
    if (method === "GET" && path === "/api/auth/verify-email") {
      const rawToken = String(url.searchParams.get("token") || "").trim();
      const wantsJson =
        url.searchParams.get("format") === "json" ||
        (req.headers.get("accept") || "").includes("application/json");

      if (!rawToken) {
        if (wantsJson) return jsonRes({ error: "Missing verification token" }, 400);
        return htmlRes(
          renderVerifyHtml({
            ok: false,
            title: "Liên kết không hợp lệ",
            message:
              "Thiếu mã xác nhận. Vui lòng yêu cầu gửi lại email xác nhận trong ứng dụng EnergyUp.",
          }),
          400
        );
      }

      const tokenDoc = await VerificationToken.findOne({
        type: "email_link",
        tokenHash: hashSecret(rawToken),
        expiresAt: { $gt: new Date() },
      });

      if (!tokenDoc || !tokenDoc.userId) {
        if (wantsJson) {
          return jsonRes(
            { error: "Verification link is invalid or expired" },
            400
          );
        }
        return htmlRes(
          renderVerifyHtml({
            ok: false,
            title: "Liên kết đã hết hạn",
            message:
              "Liên kết xác nhận không hợp lệ hoặc đã hết hạn. Vui lòng mở ứng dụng EnergyUp để gửi lại liên kết mới.",
          }),
          400
        );
      }

      const user = await User.findByIdAndUpdate(
        tokenDoc.userId,
        { $set: { emailVerified: true } },
        { new: true }
      );
      await VerificationToken.deleteMany({
        type: "email_link",
        target: tokenDoc.target,
      });

      if (!user) {
        if (wantsJson) return jsonRes({ error: "User not found" }, 404);
        return htmlRes(
          renderVerifyHtml({
            ok: false,
            title: "Không tìm thấy tài khoản",
            message: "Tài khoản liên kết với email này không còn tồn tại.",
          }),
          404
        );
      }

      if (wantsJson) {
        return jsonRes({ verified: true, email: user.email });
      }
      return htmlRes(
        renderVerifyHtml({
          ok: true,
          title: "Xác nhận email thành công!",
          message: `Email ${user.email} đã được xác thực. Bạn có thể quay lại ứng dụng EnergyUp và đăng nhập ngay bây giờ.`,
        })
      );
    }

    // POST /api/auth/resend-verification
    if (method === "POST" && path === "/api/auth/resend-verification") {
      const body = await parseJson(req);
      const email = String(body.email || "").trim().toLowerCase();
      if (!EMAIL_RE.test(email)) {
        return jsonRes({ error: "Invalid email address" }, 400);
      }

      const user = await User.findOne({ email });
      if (!user) {
        return jsonRes({ error: "No account found with this email" }, 404);
      }
      if (user.emailVerified) {
        return jsonRes({
          requiresEmailVerification: false,
          email: user.email,
          message: "Email is already verified. You can sign in now.",
        });
      }

      const delivery = await issueEmailVerification(req, user);
      return jsonRes({
        requiresEmailVerification: true,
        email: user.email,
        delivery: delivery.delivery,
        message: "Verification email resent.",
        ...(delivery.devVerificationLink
          ? { devVerificationLink: delivery.devVerificationLink }
          : {}),
      });
    }

    // POST /api/auth/login
    if (method === "POST" && path === "/api/auth/login") {
      const body = await parseJson(req);
      const email = String(body.email || "").trim().toLowerCase();
      const password = String(body.password || "");

      if (!EMAIL_RE.test(email) || !password) {
        return jsonRes({ error: "Email and password are required" }, 400);
      }

      const user = await User.findOne({ email });
      if (!user || !user.passwordHash) {
        return jsonRes({ error: "Invalid email or password" }, 401);
      }

      const ok = await bcrypt.compare(password, String(user.passwordHash));
      if (!ok) {
        return jsonRes({ error: "Invalid email or password" }, 401);
      }

      if (!user.emailVerified) {
        return jsonRes(
          {
            error:
              "Email not verified. Please click the verification link sent to your email.",
            code: "EMAIL_NOT_VERIFIED",
            email: user.email,
          },
          403
        );
      }

      const token = signToken(user._id.toString());
      return jsonRes({ token, user: (user as any).toSafeJSON() });
    }

    // POST /api/auth/phone/request-otp
    if (method === "POST" && path === "/api/auth/phone/request-otp") {
      const body = await parseJson(req);
      const mode = body.mode === "register" ? "register" : "login";
      const phone = normalizePhone(body.phone);
      const name = String(body.name || "").trim();
      const lang = body.lang === "en" ? "en" : "vi";

      if (!phone) {
        return jsonRes(
          {
            error:
              "Invalid phone number (use e.g. 0912345678 or +84912345678)",
          },
          400
        );
      }

      const existing = await User.findOne({ phone });
      if (mode === "register") {
        if (!name || name.length < 2) {
          return jsonRes({ error: "Name must be at least 2 characters" }, 400);
        }
        if (existing) {
          return jsonRes(
            {
              error:
                "Phone number is already registered. Please sign in instead.",
            },
            409
          );
        }
      } else if (!existing) {
        return jsonRes(
          {
            error:
              "No account found with this phone number. Please register first.",
          },
          404
        );
      }

      await VerificationToken.deleteMany({ type: "phone_otp", target: phone });

      const otp = String(crypto.randomInt(100000, 1000000));
      await VerificationToken.create({
        type: "phone_otp",
        target: phone,
        userId: existing ? existing._id : null,
        tokenHash: hashSecret(otp),
        pendingName: mode === "register" ? name : null,
        pendingLang: lang,
        attempts: 0,
        expiresAt: new Date(Date.now() + PHONE_OTP_TTL_MS),
      });

      const sentSms = await sendTwilioSmsIfConfigured(phone, otp, lang);
      return jsonRes({
        phone,
        expiresInSeconds: Math.floor(PHONE_OTP_TTL_MS / 1000),
        delivery: sentSms ? "sms" : "console",
        ...(!sentSms ? { devOtp: otp } : {}),
      });
    }

    // POST /api/auth/phone/verify-otp
    if (method === "POST" && path === "/api/auth/phone/verify-otp") {
      const body = await parseJson(req);
      const phone = normalizePhone(body.phone);
      const otp = String(body.otp || "").trim();

      if (!phone || !/^\d{6}$/.test(otp)) {
        return jsonRes(
          { error: "Phone number and 6-digit OTP are required" },
          400
        );
      }

      const tokenDoc = await VerificationToken.findOne({
        type: "phone_otp",
        target: phone,
        expiresAt: { $gt: new Date() },
      });

      if (!tokenDoc) {
        return jsonRes({ error: "OTP is invalid or has expired" }, 400);
      }

      if (Number(tokenDoc.attempts || 0) >= MAX_OTP_ATTEMPTS) {
        await VerificationToken.deleteOne({ _id: tokenDoc._id });
        return jsonRes(
          { error: "Too many failed attempts. Please request a new OTP." },
          429
        );
      }

      if (tokenDoc.tokenHash !== hashSecret(otp)) {
        await VerificationToken.updateOne(
          { _id: tokenDoc._id },
          { $inc: { attempts: 1 } }
        );
        return jsonRes({ error: "Incorrect OTP code" }, 401);
      }

      let user;
      if (tokenDoc.userId) {
        user = await User.findByIdAndUpdate(
          tokenDoc.userId,
          { $set: { phoneVerified: true } },
          { new: true }
        );
      } else {
        user = await User.create({
          name: tokenDoc.pendingName || "EnergyUp User",
          phone,
          phoneVerified: true,
          lang: tokenDoc.pendingLang || "vi",
        });
      }

      await VerificationToken.deleteMany({ type: "phone_otp", target: phone });

      if (!user) {
        return jsonRes({ error: "User not found" }, 404);
      }

      const token = signToken(user._id.toString());
      return jsonRes({ token, user: (user as any).toSafeJSON() });
    }

    // ---- Protected Routes (require valid Bearer JWT) ----
    const userId = requireUserId(req);
    if (!userId) {
      return jsonRes({ error: "Unauthorized: invalid or missing token" }, 401);
    }

    // GET /api/auth/me
    if (method === "GET" && path === "/api/auth/me") {
      const user = await User.findById(userId);
      if (!user) return jsonRes({ error: "User not found" }, 404);
      return jsonRes({ user: (user as any).toSafeJSON() });
    }

    // PATCH /api/auth/me
    if (method === "PATCH" && path === "/api/auth/me") {
      const body = await parseJson(req);
      const updates: Record<string, any> = {};
      if (typeof body.name === "string" && body.name.trim().length >= 2) {
        updates.name = body.name.trim();
      }
      if (body.lang === "en" || body.lang === "vi") {
        updates.lang = body.lang;
      }
      if (typeof body.shareScore === "boolean") {
        updates.shareScore = body.shareScore;
      }
      if (
        typeof body.avatar === "string" &&
        (body.avatar === "" ||
          (body.avatar.startsWith("data:image/") &&
            body.avatar.length <= 250000))
      ) {
        updates.avatar = body.avatar;
      }

      const user = await User.findByIdAndUpdate(
        userId,
        { $set: updates },
        { new: true }
      );
      if (!user) return jsonRes({ error: "User not found" }, 404);
      return jsonRes({ user: (user as any).toSafeJSON() });
    }

    // ---- Friends & High-Score Aura Leaderboard ----
    const reqUrlObj = new URL(req.url);
    const todayParam = reqUrlObj.searchParams.get("today") || "";
    const todayStr = /^\d{4}-\d{2}-\d{2}$/.test(todayParam)
      ? todayParam
      : new Date().toISOString().slice(0, 10);

    // GET /api/friends
    if (method === "GET" && path === "/api/friends") {
      const me = await User.findById(userId);
      if (!me) return jsonRes({ error: "User not found" }, 404);
      if (!me.friendCode) {
        me.friendCode = getFriendCodeForDoc(me as any);
        await me.save().catch(() => {});
      }

      const myObjId = new mongoose.Types.ObjectId(userId);
      const links = await Friendship.find({
        $or: [{ requesterId: myObjId }, { recipientId: myObjId }],
      })
        .sort({ updatedAt: -1 })
        .lean();

      const otherIds = Array.from(
        new Set(
          links.map((l: any) =>
            String(l.requesterId) === userId
              ? String(l.recipientId)
              : String(l.requesterId)
          )
        )
      );

      const otherUsers = otherIds.length
        ? await User.find({ _id: { $in: otherIds } })
            .select("name avatar friendCode shareScore")
            .lean()
        : [];
      const userMap = new Map(otherUsers.map((u: any) => [String(u._id), u]));
      const statsMap = await buildFriendStatsMap([userId, ...otherIds], todayStr);

      const friends: any[] = [];
      const incomingRequests: any[] = [];
      const outgoingRequests: any[] = [];

      for (const link of links as any[]) {
        const isRequester = String(link.requesterId) === userId;
        const otherId = isRequester ? String(link.recipientId) : String(link.requesterId);
        const other = userMap.get(otherId);
        if (!other) continue;

        if (link.status === "accepted") {
          friends.push(
            toPublicFriendJson(other, statsMap.get(otherId), {
              friendshipId: String(link._id),
              relationship: "accepted",
            })
          );
        } else if (isRequester) {
          outgoingRequests.push(
            toPublicFriendJson(other, statsMap.get(otherId), {
              friendshipId: String(link._id),
              relationship: "pending_sent",
            })
          );
        } else {
          incomingRequests.push(
            toPublicFriendJson(other, statsMap.get(otherId), {
              friendshipId: String(link._id),
              relationship: "pending_received",
            })
          );
        }
      }

      friends.sort((a, b) => {
        const sa = a.todayAverageScore ?? a.latestScore ?? 0;
        const sb = b.todayAverageScore ?? b.latestScore ?? 0;
        return sb - sa;
      });

      return jsonRes({
        myProfile: toPublicFriendJson(me as any, statsMap.get(userId), {
          relationship: "self",
        }),
        friends,
        incomingRequests,
        outgoingRequests,
      });
    }

    // GET /api/friends/search?q=...
    if (method === "GET" && path === "/api/friends/search") {
      const q = (reqUrlObj.searchParams.get("q") || "").trim();
      if (!q) return jsonRes({ results: [] });

      const myObjId = new mongoose.Types.ObjectId(userId);
      const rx = new RegExp(escapeRegex(q), "i");
      const upper = q.toUpperCase();
      const codeQuery = upper.startsWith("EU-") ? upper.slice(3) : upper;

      const candidates = (await User.find({
        _id: { $ne: myObjId },
        $or: [{ name: rx }, { email: rx }, { phone: rx }, { friendCode: rx }],
      })
        .limit(20)
        .select("name avatar friendCode shareScore")
        .lean()) as any[];

      if (candidates.length < 10 && /^[0-9A-F]{4,6}$/.test(codeQuery)) {
        const allUsers = (await User.find({ _id: { $ne: myObjId } })
          .limit(150)
          .select("name avatar friendCode shareScore")
          .lean()) as any[];
        const seen = new Set(candidates.map((c) => String(c._id)));
        for (const u of allUsers) {
          if (!seen.has(String(u._id)) && getFriendCodeForDoc(u).endsWith(codeQuery)) {
            candidates.push(u);
            seen.add(String(u._id));
          }
        }
      }

      const candIds = candidates.map((c) => String(c._id));
      const links = candIds.length
        ? ((await Friendship.find({
            $or: [
              { requesterId: myObjId, recipientId: { $in: candIds } },
              { recipientId: myObjId, requesterId: { $in: candIds } },
            ],
          }).lean()) as any[])
        : [];
      const linkByOther = new Map<string, any>();
      for (const l of links) {
        const isReq = String(l.requesterId) === userId;
        const otherId = isReq ? String(l.recipientId) : String(l.requesterId);
        linkByOther.set(otherId, l);
      }

      const statsMap = await buildFriendStatsMap(candIds, todayStr);
      const results = candidates.slice(0, 15).map((u) => {
        const uid = String(u._id);
        const link = linkByOther.get(uid);
        let relationship = "none";
        if (link) {
          if (link.status === "accepted") relationship = "accepted";
          else if (String(link.requesterId) === userId) relationship = "pending_sent";
          else relationship = "pending_received";
        }
        return toPublicFriendJson(u, statsMap.get(uid), {
          friendshipId: link ? String(link._id) : null,
          relationship,
        });
      });

      return jsonRes({ results });
    }

    // POST /api/friends/request
    if (method === "POST" && path === "/api/friends/request") {
      const body = await parseJson(req);
      const targetUserId = body.targetUserId ? String(body.targetUserId) : "";
      const identifier = body.identifier ? String(body.identifier).trim() : "";

      let target: any = null;
      if (targetUserId && mongoose.Types.ObjectId.isValid(targetUserId)) {
        target = await User.findById(targetUserId);
      } else if (identifier) {
        const upper = identifier.toUpperCase();
        const withPrefix = upper.startsWith("EU-") ? upper : `EU-${upper}`;
        const suffix = upper.startsWith("EU-") ? upper.slice(3) : upper;
        const normPhone = normalizePhone(identifier);
        const exactRx = new RegExp(`^${escapeRegex(identifier)}$`, "i");
        target = await User.findOne({
          $or: [
            ...(mongoose.Types.ObjectId.isValid(identifier)
              ? [{ _id: identifier }]
              : []),
            { email: exactRx },
            { phone: identifier },
            ...(normPhone ? [{ phone: normPhone }] : []),
            { friendCode: upper },
            { friendCode: withPrefix },
          ],
        });
        if (!target && /^[0-9A-F]{4,6}$/.test(suffix)) {
          const recentUsers = (await User.find({})
            .select("_id friendCode")
            .lean()) as any[];
          const match = recentUsers.find(
            (u) =>
              getFriendCodeForDoc(u) === withPrefix ||
              getFriendCodeForDoc(u).endsWith(suffix)
          );
          if (match) target = await User.findById(match._id);
        }
        if (!target && !identifier.includes("@")) {
          const nameMatches = (await User.find({ name: exactRx })
            .limit(2)
            .select("_id")
            .lean()) as any[];
          if (nameMatches.length === 1) {
            target = await User.findById(nameMatches[0]._id);
          }
        }
      }

      if (!target) return jsonRes({ error: "User not found" }, 404);
      if (String(target._id) === userId) {
        return jsonRes({ error: "Cannot add yourself as a friend" }, 400);
      }

      const pairKey = makePairKey(userId, target._id);
      const existing = await Friendship.findOne({ pairKey });
      if (existing) {
        if (existing.status === "accepted") {
          return jsonRes({ error: "Already friends" }, 409);
        }
        if (String(existing.requesterId) === userId) {
          return jsonRes({ error: "Friend request already sent" }, 409);
        }
        existing.status = "accepted";
        await existing.save();
        return jsonRes({ status: "accepted", friendshipId: existing._id.toString() });
      }

      const created = await Friendship.create({
        pairKey,
        requesterId: userId,
        recipientId: target._id,
        status: "pending",
      });
      return jsonRes(
        { status: "pending", friendshipId: created._id.toString() },
        201
      );
    }

    // POST /api/friends/respond
    if (method === "POST" && path === "/api/friends/respond") {
      const body = await parseJson(req);
      const friendshipId = String(body.friendshipId || "");
      const action = String(body.action || "");
      if (!friendshipId || !mongoose.Types.ObjectId.isValid(friendshipId)) {
        return jsonRes({ error: "Valid friendshipId is required" }, 400);
      }
      const link = await Friendship.findById(friendshipId);
      if (!link) return jsonRes({ error: "Friend request not found" }, 404);

      const isRecipient = String(link.recipientId) === userId;
      const isRequester = String(link.requesterId) === userId;
      if (action === "accept") {
        if (!isRecipient) return jsonRes({ error: "Only recipient can accept" }, 403);
        link.status = "accepted";
        await link.save();
        return jsonRes({ ok: true, status: "accepted" });
      }
      if (action === "decline") {
        if (!isRecipient && !isRequester) {
          return jsonRes({ error: "Forbidden" }, 403);
        }
        await Friendship.deleteOne({ _id: link._id });
        return jsonRes({ ok: true, status: "removed" });
      }
      return jsonRes({ error: "Invalid action (use accept or decline)" }, 400);
    }

    // DELETE /api/friends/:friendUserId
    if (method === "DELETE" && path.startsWith("/api/friends/")) {
      const targetId = decodeURIComponent(path.slice("/api/friends/".length));
      if (!targetId || !mongoose.Types.ObjectId.isValid(targetId)) {
        return jsonRes({ error: "Invalid user id" }, 400);
      }
      const pairKey = makePairKey(userId, targetId);
      await Friendship.deleteOne({ pairKey });
      return jsonRes({ ok: true });
    }

    // GET /api/data
    if (method === "GET" && path === "/api/data") {
      const data = await loadUserData(userId);
      return jsonRes(data);
    }

    // POST /api/check-ins
    if (method === "POST" && path === "/api/check-ins") {
      const body = await parseJson(req);
      const {
        id,
        date,
        time,
        timeOfDay,
        emotion,
        emotionEmoji = "",
        score,
        triggers = [],
        reflection = "",
      } = body;

      if (
        !id ||
        !date ||
        !time ||
        !timeOfDay ||
        !emotion ||
        typeof score !== "number"
      ) {
        return jsonRes({ error: "Invalid check-in payload" }, 400);
      }

      const doc = await CheckIn.findOneAndUpdate(
        { userId, clientId: String(id) },
        {
          $set: {
            date: String(date),
            time: String(time),
            timeOfDay: String(timeOfDay),
            emotion: String(emotion),
            emotionEmoji: String(emotionEmoji),
            score: Math.round(score),
            triggers: Array.isArray(triggers) ? triggers.map(String) : [],
            reflection: String(reflection),
          },
        },
        { upsert: true, new: true }
      );
      return jsonRes({ checkIn: (doc as any).toClientJSON() }, 201);
    }

    // DELETE /api/check-ins/:id
    const checkInDeleteMatch = path.match(/^\/api\/check-ins\/([^/]+)$/);
    if (method === "DELETE" && checkInDeleteMatch) {
      const clientId = decodeURIComponent(checkInDeleteMatch[1] || "").trim();
      if (!clientId) {
        return jsonRes({ error: "Missing check-in id" }, 400);
      }
      await CheckIn.deleteOne({ userId, clientId });
      return jsonRes({ ok: true, id: clientId });
    }

    // PUT /api/daily-reflections/:date
    const reflMatch = path.match(/^\/api\/daily-reflections\/([^/]+)$/);
    if (method === "PUT" && reflMatch) {
      const body = await parseJson(req);
      const date = decodeURIComponent(reflMatch[1] || "").trim();
      const text = String(body.text || "").trim();
      if (!date || !text) {
        return jsonRes({ error: "Date and text are required" }, 400);
      }

      await DailyReflection.findOneAndUpdate(
        { userId, date },
        { $set: { text } },
        { upsert: true, new: true }
      );
      return jsonRes({ date, text });
    }

    // DELETE /api/daily-reflections/:date
    if (method === "DELETE" && reflMatch) {
      const date = decodeURIComponent(reflMatch[1] || "").trim();
      if (!date) {
        return jsonRes({ error: "Date is required" }, 400);
      }
      await DailyReflection.deleteOne({ userId, date });
      return jsonRes({ ok: true, date });
    }

    // GET /api/chat-conversations
    if (method === "GET" && path === "/api/chat-conversations") {
      const conversations = await ChatConversation.find({ userId })
        .sort({ lastMessageAt: -1 })
        .limit(100);
      return jsonRes({
        conversations: conversations.map((c: any) => c.toClientJSON()),
      });
    }

    // POST /api/chat-conversations
    if (method === "POST" && path === "/api/chat-conversations") {
      const body = await parseJson(req);
      const normalized = normalizeChatPayload(body);
      if (!normalized) {
        return jsonRes({ error: "Invalid chat conversation payload" }, 400);
      }

      const doc = await ChatConversation.findOneAndUpdate(
        { userId, clientId: normalized.clientId },
        {
          $set: {
            mode: normalized.mode,
            title: normalized.title,
            doctorName: normalized.doctorName,
            lang: normalized.lang,
            messages: normalized.messages,
            lastMessageAt: normalized.lastMessageAt,
          },
        },
        { upsert: true, new: true }
      );
      return jsonRes({ conversation: (doc as any).toClientJSON() }, 201);
    }

    // DELETE /api/chat-conversations/:id
    const chatDeleteMatch = path.match(/^\/api\/chat-conversations\/([^/]+)$/);
    if (method === "DELETE" && chatDeleteMatch) {
      const clientId = decodeURIComponent(chatDeleteMatch[1] || "").trim();
      if (!clientId) {
        return jsonRes({ error: "Missing conversation id" }, 400);
      }
      await ChatConversation.deleteOne({ userId, clientId });
      return jsonRes({ ok: true, id: clientId });
    }

    // POST /api/sync
    if (method === "POST" && path === "/api/sync") {
      const body = await parseJson(req);
      const checkIns = Array.isArray(body.checkIns) ? body.checkIns : [];
      const dailyReflections =
        body.dailyReflections && typeof body.dailyReflections === "object"
          ? (body.dailyReflections as Record<string, unknown>)
          : {};
      const incomingConversations = Array.isArray(body.chatConversations)
        ? body.chatConversations
        : [];

      if (checkIns.length > 0) {
        const ops = checkIns
          .filter(
            (c: any) =>
              c &&
              c.id &&
              c.date &&
              c.time &&
              c.timeOfDay &&
              c.emotion &&
              typeof c.score === "number"
          )
          .map((c: any) => ({
            updateOne: {
              filter: { userId, clientId: String(c.id) },
              update: {
                $setOnInsert: {
                  userId,
                  clientId: String(c.id),
                  date: String(c.date),
                  time: String(c.time),
                  timeOfDay: String(c.timeOfDay),
                  emotion: String(c.emotion),
                  emotionEmoji: String(c.emotionEmoji || ""),
                  score: Math.round(c.score),
                  triggers: Array.isArray(c.triggers)
                    ? c.triggers.map(String)
                    : [],
                  reflection: String(c.reflection || ""),
                },
              },
              upsert: true,
            },
          }));

        if (ops.length > 0) {
          await CheckIn.bulkWrite(ops, { ordered: false });
        }
      }

      const reflectionEntries = Object.entries(dailyReflections).filter(
        ([date, text]) => date && typeof text === "string" && text.trim().length > 0
      );
      if (reflectionEntries.length > 0) {
        const ops = reflectionEntries.map(([date, text]) => ({
          updateOne: {
            filter: { userId, date: String(date) },
            update: { $set: { text: String(text).trim() } },
            upsert: true,
          },
        }));
        await DailyReflection.bulkWrite(ops, { ordered: false });
      }

      if (incomingConversations.length > 0) {
        const normalizedList = incomingConversations
          .map(normalizeChatPayload)
          .filter((item): item is NonNullable<typeof item> => Boolean(item));
        if (normalizedList.length > 0) {
          const existingDocs = await ChatConversation.find({
            userId,
            clientId: { $in: normalizedList.map((c) => c.clientId) },
          }).select("clientId messages");
          const existingCount = new Map<string, number>();
          for (const d of existingDocs) {
            existingCount.set(
              String(d.clientId),
              Array.isArray(d.messages) ? d.messages.length : 0
            );
          }

          const convOps = normalizedList
            .filter(
              (c) =>
                !existingCount.has(c.clientId) ||
                c.messages.length > (existingCount.get(c.clientId) ?? 0)
            )
            .map((c) => ({
              updateOne: {
                filter: { userId, clientId: c.clientId },
                update: {
                  $set: {
                    mode: c.mode,
                    title: c.title,
                    doctorName: c.doctorName,
                    lang: c.lang,
                    messages: c.messages,
                    lastMessageAt: c.lastMessageAt,
                  },
                },
                upsert: true,
              },
            }));

          if (convOps.length > 0) {
            await ChatConversation.bulkWrite(convOps, { ordered: false });
          }
        }
      }

      const merged = await loadUserData(userId);
      return jsonRes(merged);
    }

    return jsonRes({ error: "Not found" }, 404);
  } catch (err: any) {
    console.error("[EnergyUp Netlify API Error]", err);
    if (err && err.code === 11000) {
      return jsonRes({ error: "Duplicate entry" }, 409);
    }
    return jsonRes(
      { error: err instanceof Error ? err.message : "Internal server error" },
      500
    );
  }
};

export const config: Config = {
  path: ["/api/*"],
};
