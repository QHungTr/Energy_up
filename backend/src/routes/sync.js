const express = require('express');

const CheckIn = require('../models/CheckIn');
const DailyReflection = require('../models/DailyReflection');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.use(requireAuth);

async function loadUserData(userId) {
  const [checkIns, reflections] = await Promise.all([
    CheckIn.find({ userId }).sort({ date: 1, time: 1 }),
    DailyReflection.find({ userId }),
  ]);

  const dailyReflections = {};
  for (const r of reflections) {
    dailyReflections[r.date] = r.text;
  }

  return {
    checkIns: checkIns.map((c) => c.toClientJSON()),
    dailyReflections,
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

// POST /api/sync (bulk upsert local check-ins + reflections, returns merged cloud state)
router.post('/sync', async (req, res, next) => {
  try {
    const checkIns = Array.isArray(req.body.checkIns) ? req.body.checkIns : [];
    const dailyReflections =
      req.body.dailyReflections && typeof req.body.dailyReflections === 'object'
        ? req.body.dailyReflections
        : {};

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

    const merged = await loadUserData(req.userId);
    return res.json(merged);
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
