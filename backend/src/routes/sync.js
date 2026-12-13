const express = require('express');

const CheckIn = require('../models/CheckIn');
const DailyReflection = require('../models/DailyReflection');
const ChatConversation = require('../models/ChatConversation');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.use(requireAuth);

function normalizeChatPayload(raw) {
  const clientId = String(raw?.id || '').trim();
  if (!clientId) return null;

  const rawMsgs = Array.isArray(raw?.messages) ? raw.messages : [];
  const messages = rawMsgs
    .filter(
      (m) =>
        m &&
        (m.role === 'user' || m.role === 'assistant') &&
        typeof m.content === 'string' &&
        m.content.trim().length > 0
    )
    .slice(-120)
    .map((m, idx) => {
      const parsedDate = m.timestamp ? new Date(m.timestamp) : new Date();
      return {
        id: String(m.id || `msg_${idx}_${Date.now()}`).trim(),
        role: m.role,
        content: String(m.content).trim(),
        emote: String(m.emote || '').trim(),
        modelMode: String(m.modelMode || '').trim(),
        timestamp: Number.isNaN(parsedDate.getTime()) ? new Date() : parsedDate,
      };
    });

  if (messages.length === 0) return null;

  const firstUserMsg = messages.find((m) => m.role === 'user')?.content || messages[0].content;
  const fallbackTitle =
    firstUserMsg.length > 64 ? `${firstUserMsg.slice(0, 61).trim()}...` : firstUserMsg;
  const title = (String(raw?.title || '').trim() || fallbackTitle).slice(0, 120);
  const mode = raw?.mode === 'assistant' ? 'assistant' : 'chibi3d';
  const lang = raw?.lang === 'en' ? 'en' : 'vi';
  const doctorName = String(raw?.doctorName || 'Bác sĩ của bạn').trim().slice(0, 80);
  const parsedUpdated = raw?.updatedAt
    ? new Date(raw.updatedAt)
    : messages[messages.length - 1].timestamp;
  const lastMessageAt = Number.isNaN(parsedUpdated.getTime()) ? new Date() : parsedUpdated;

  return { clientId, mode, title, doctorName, lang, messages, lastMessageAt };
}

async function loadUserData(userId) {
  const [checkIns, reflections, conversations] = await Promise.all([
    CheckIn.find({ userId }).sort({ date: 1, time: 1 }),
    DailyReflection.find({ userId }),
    ChatConversation.find({ userId }).sort({ lastMessageAt: -1 }).limit(100),
  ]);

  const dailyReflections = {};
  for (const r of reflections) {
    dailyReflections[r.date] = r.text;
  }

  return {
    checkIns: checkIns.map((c) => c.toClientJSON()),
    dailyReflections,
    chatConversations: conversations.map((c) => c.toClientJSON()),
  };
}

// GET /api/data
router.get('/data', async (req, res, next) => {
  try {
    const data = await loadUserData(req.userId);
    return res.json(data);
  } catch (err) {
    return next(err);
  }
});

// POST /api/check-ins (idempotent upsert by clientId)
router.post('/check-ins', async (req, res, next) => {
  try {
    const {
      id,
      date,
      time,
      timeOfDay,
      emotion,
      emotionEmoji = '',
      score,
      triggers = [],
      reflection = '',
    } = req.body;

    if (!id || !date || !time || !timeOfDay || !emotion || typeof score !== 'number') {
      return res.status(400).json({ error: 'Invalid check-in payload' });
    }

    const doc = await CheckIn.findOneAndUpdate(
      { userId: req.userId, clientId: String(id) },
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

    return res.status(201).json({ checkIn: doc.toClientJSON() });
  } catch (err) {
    return next(err);
  }
});

// DELETE /api/check-ins/:id
router.delete('/check-ins/:id', async (req, res, next) => {
  try {
    const clientId = String(req.params.id || '').trim();
    if (!clientId) {
      return res.status(400).json({ error: 'Missing check-in id' });
    }
    await CheckIn.deleteOne({ userId: req.userId, clientId });
    return res.json({ ok: true, id: clientId });
  } catch (err) {
    return next(err);
  }
});

// PUT /api/daily-reflections/:date
router.put('/daily-reflections/:date', async (req, res, next) => {
  try {
    const date = String(req.params.date || '').trim();
    const text = String(req.body.text || '').trim();
    if (!date || !text) {
      return res.status(400).json({ error: 'Date and text are required' });
    }

    await DailyReflection.findOneAndUpdate(
      { userId: req.userId, date },
      { $set: { text } },
      { upsert: true, new: true }
    );

    return res.json({ date, text });
  } catch (err) {
    return next(err);
  }
});

// DELETE /api/daily-reflections/:date
router.delete('/daily-reflections/:date', async (req, res, next) => {
  try {
    const date = String(req.params.date || '').trim();
    if (!date) {
      return res.status(400).json({ error: 'Date is required' });
    }
    await DailyReflection.deleteOne({ userId: req.userId, date });
    return res.json({ ok: true, date });
  } catch (err) {
    return next(err);
  }
});

// GET /api/chat-conversations
router.get('/chat-conversations', async (req, res, next) => {
  try {
    const conversations = await ChatConversation.find({ userId: req.userId })
      .sort({ lastMessageAt: -1 })
      .limit(100);
    return res.json({
      conversations: conversations.map((c) => c.toClientJSON()),
    });
  } catch (err) {
    return next(err);
  }
});

// POST /api/chat-conversations
router.post('/chat-conversations', async (req, res, next) => {
  try {
    const normalized = normalizeChatPayload(req.body);
    if (!normalized) {
      return res.status(400).json({ error: 'Invalid chat conversation payload' });
    }
    const doc = await ChatConversation.findOneAndUpdate(
      { userId: req.userId, clientId: normalized.clientId },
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
    return res.status(201).json({ conversation: doc.toClientJSON() });
  } catch (err) {
    return next(err);
  }
});

// DELETE /api/chat-conversations/:id
router.delete('/chat-conversations/:id', async (req, res, next) => {
  try {
    const clientId = String(req.params.id || '').trim();
    if (!clientId) {
      return res.status(400).json({ error: 'Missing conversation id' });
    }
    await ChatConversation.deleteOne({ userId: req.userId, clientId });
    return res.json({ ok: true, id: clientId });
  } catch (err) {
    return next(err);
  }
});

// POST /api/sync (bulk upsert local check-ins + reflections + chat history, returns merged cloud state)
router.post('/sync', async (req, res, next) => {
  try {
    const checkIns = Array.isArray(req.body.checkIns) ? req.body.checkIns : [];
    const dailyReflections =
      req.body.dailyReflections && typeof req.body.dailyReflections === 'object'
        ? req.body.dailyReflections
        : {};
    const incomingConversations = Array.isArray(req.body.chatConversations)
      ? req.body.chatConversations
      : [];

    if (checkIns.length > 0) {
      const ops = checkIns
        .filter((c) => c && c.id && c.date && c.time && c.timeOfDay && c.emotion && typeof c.score === 'number')
        .map((c) => ({
          updateOne: {
            filter: { userId: req.userId, clientId: String(c.id) },
            update: {
              $setOnInsert: {
                userId: req.userId,
                clientId: String(c.id),
                date: String(c.date),
                time: String(c.time),
                timeOfDay: String(c.timeOfDay),
                emotion: String(c.emotion),
                emotionEmoji: String(c.emotionEmoji || ''),
                score: Math.round(c.score),
                triggers: Array.isArray(c.triggers) ? c.triggers.map(String) : [],
                reflection: String(c.reflection || ''),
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
      ([date, text]) => date && typeof text === 'string' && text.trim().length > 0
    );
    if (reflectionEntries.length > 0) {
      const ops = reflectionEntries.map(([date, text]) => ({
        updateOne: {
          filter: { userId: req.userId, date: String(date) },
          update: { $set: { text: text.trim() } },
          upsert: true,
        },
      }));
      await DailyReflection.bulkWrite(ops, { ordered: false });
    }

    if (incomingConversations.length > 0) {
      const normalizedList = incomingConversations
        .map(normalizeChatPayload)
        .filter(Boolean);
      if (normalizedList.length > 0) {
        const existingDocs = await ChatConversation.find({
          userId: req.userId,
          clientId: { $in: normalizedList.map((c) => c.clientId) },
        }).select('clientId messages');
        const existingCount = new Map();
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
              filter: { userId: req.userId, clientId: c.clientId },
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

    const merged = await loadUserData(req.userId);
    return res.json(merged);
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
