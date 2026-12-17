const express = require('express');
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');

const User = require('../models/User');
const CheckIn = require('../models/CheckIn');
const DailyReflection = require('../models/DailyReflection');
const ChatConversation = require('../models/ChatConversation');
const Friendship = require('../models/Friendship');
const FriendEncouragement = require('../models/FriendEncouragement');
const PetGroup = require('../models/PetGroup');
const { requireAuth, requireAdmin } = require('../middleware/auth');

const router = express.Router();

router.use(requireAuth, requireAdmin);

function getUsername(u) {
  return String(u?.username || u?.firstName || u?.name || '').trim();
}

function getFullName(u) {
  return String(u?.fullName || u?.name || '').trim();
}

function getFriendCode(u) {
  if (u?.friendCode && String(u.friendCode).trim()) {
    return String(u.friendCode).trim().toUpperCase();
  }
  return `EU-${String(u._id).slice(-6).toUpperCase()}`;
}

function defaultEmotionForScore(score) {
  if (score >= 1000) return { emotion: 'Thuần thức', emoji: '✨' };
  if (score >= 700) return { emotion: 'Giác ngộ', emoji: '🌟' };
  if (score >= 600) return { emotion: 'Bình yên', emoji: '🕊' };
  if (score >= 540) return { emotion: 'Niềm vui', emoji: '😄' };
  if (score >= 500) return { emotion: 'Tình yêu thương', emoji: '💛' };
  if (score >= 350) return { emotion: 'Chấp nhận', emoji: '🌿' };
  if (score >= 200) return { emotion: 'Can đảm', emoji: '🔥' };
  return { emotion: 'Sợ hãi', emoji: '🌧' };
}

// GET /api/admin/overview
router.get('/overview', async (req, res, next) => {
  try {
    const todayStr = String(req.query.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.query.today)
      : new Date().toISOString().slice(0, 10);

    const [
      users,
      checkIns,
      totalConversations,
      totalFriendships,
      petGroups,
      totalEncouragements,
    ] = await Promise.all([
      User.find({})
        .sort({ createdAt: -1 })
        .select(
          'name fullName username firstName email phone role emailVerified phoneVerified friendCode avatar shareScore lang createdAt'
        )
        .lean(),
      CheckIn.find({})
        .sort({ date: -1, time: -1, createdAt: -1 })
        .select('userId date time score emotion')
        .lean(),
      ChatConversation.countDocuments({}),
      Friendship.countDocuments({ status: 'accepted' }),
      PetGroup.find({}).sort({ updatedAt: -1 }).limit(30).lean(),
      FriendEncouragement.countDocuments({}),
    ]);

    const grouped = new Map();
    let totalScoreSum = 0;
    let totalScoreCount = 0;
    let todayScoreSum = 0;
    let todayCheckInsCount = 0;

    for (const c of checkIns) {
      const uid = String(c.userId);
      if (!grouped.has(uid)) grouped.set(uid, []);
      grouped.get(uid).push(c);
      if (typeof c.score === 'number') {
        totalScoreSum += c.score;
        totalScoreCount++;
        if (c.date === todayStr) {
          todayScoreSum += c.score;
          todayCheckInsCount++;
        }
      }
    }

    const auraDistribution = {
      under200: 0,
      tier200: 0,
      tier350: 0,
      tier500: 0,
      tier700: 0,
      tier1000: 0,
    };

    const userMap = new Map();
    const userRows = users.map((u) => {
      const uid = String(u._id);
      userMap.set(uid, u);
      const items = grouped.get(uid) || [];
      const todayItems = items.filter(
        (i) => i.date === todayStr && typeof i.score === 'number'
      );
      const todayAverageScore = todayItems.length
        ? Math.round(
            todayItems.reduce((a, b) => a + b.score, 0) / todayItems.length
          )
        : null;
      const latestScore =
        items.length && typeof items[0].score === 'number'
          ? items[0].score
          : null;
      const bestScore = items.length
        ? Math.max(
            ...items
              .filter((i) => typeof i.score === 'number')
              .map((i) => i.score)
          )
        : null;

      const eff = todayAverageScore ?? latestScore ?? 0;
      if (eff >= 1000) auraDistribution.tier1000++;
      else if (eff >= 700) auraDistribution.tier700++;
      else if (eff >= 500) auraDistribution.tier500++;
      else if (eff >= 350) auraDistribution.tier350++;
      else if (eff >= 200) auraDistribution.tier200++;
      else if (eff > 0) auraDistribution.under200++;

      return {
        id: uid,
        username: getUsername(u),
        fullName: getFullName(u),
        name: getFullName(u),
        email: u.email || null,
        phone: u.phone || null,
        role: u.role === 'admin' ? 'admin' : 'user',
        emailVerified: Boolean(u.emailVerified),
        phoneVerified: Boolean(u.phoneVerified),
        friendCode: getFriendCode(u),
        avatar: u.avatar || '',
        totalCheckIns: items.length,
        todayAverageScore,
        latestScore,
        bestScore,
        createdAt: u.createdAt ? new Date(u.createdAt).toISOString() : null,
      };
    });

    const todayPrefix = `${todayStr}`;
    const newUsersToday = userRows.filter(
      (u) => u.createdAt && u.createdAt.startsWith(todayPrefix)
    ).length;

    const petGroupRows = petGroups.map((g) => ({
      id: String(g._id),
      name: g.name || 'Mầm Nắng',
      xp: Number(g.xp || 0),
      memberCount: Array.isArray(g.memberIds) ? g.memberIds.length : 0,
      dualFedDays: Number(g.dualFedDays || 0),
      members: (g.memberIds || []).map((id) => {
        const u = userMap.get(String(id));
        return u ? getUsername(u) : String(id).slice(-6);
      }),
    }));

    return res.json({
      stats: {
        totalUsers: userRows.length,
        verifiedUsers: userRows.filter((u) => u.emailVerified || u.phoneVerified)
          .length,
        adminUsers: userRows.filter((u) => u.role === 'admin').length,
        newUsersToday,
        totalCheckIns: checkIns.length,
        todayCheckIns: todayCheckInsCount,
        avgScoreAll: totalScoreCount
          ? Math.round(totalScoreSum / totalScoreCount)
          : 0,
        avgScoreToday: todayCheckInsCount
          ? Math.round(todayScoreSum / todayCheckInsCount)
          : 0,
        totalConversations,
        totalFriendships,
        totalPetGroups: petGroups.length,
        totalEncouragements,
      },
      auraDistribution,
      users: userRows,
      petGroups: petGroupRows,
    });
  } catch (err) {
    return next(err);
  }
});

// PATCH /api/admin/users/:userId
router.patch('/users/:userId', async (req, res, next) => {
  try {
    const userId = String(req.params.userId || '');
    if (!mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(400).json({ error: 'Invalid userId' });
    }

    const updates = {};
    if (req.body.role === 'admin' || req.body.role === 'user') {
      if (userId === String(req.userId) && req.body.role !== 'admin') {
        return res
          .status(400)
          .json({ error: 'Cannot revoke your own admin role' });
      }
      updates.role = req.body.role;
    }
    if (typeof req.body.emailVerified === 'boolean') {
      updates.emailVerified = req.body.emailVerified;
    }
    if (typeof req.body.fullName === 'string' && req.body.fullName.trim().length >= 2) {
      const fn = req.body.fullName.trim().slice(0, 80);
      updates.fullName = fn;
      updates.name = fn;
    }
    if (typeof req.body.username === 'string' && req.body.username.trim().length >= 2) {
      const un = req.body.username.trim().slice(0, 40);
      const unLower = un.toLowerCase();
      const clash = await User.findOne({
        usernameLower: unLower,
        _id: { $ne: userId },
      }).lean();
      if (clash) {
        return res.status(409).json({ error: 'Username is already taken' });
      }
      updates.username = un;
      updates.usernameLower = unLower;
      updates.firstName = un;
    }

    const user = await User.findByIdAndUpdate(
      userId,
      { $set: updates },
      { new: true }
    );
    if (!user) return res.status(404).json({ error: 'User not found' });
    return res.json({ ok: true, user: user.toSafeJSON() });
  } catch (err) {
    return next(err);
  }
});

// DELETE /api/admin/users/:userId
router.delete('/users/:userId', async (req, res, next) => {
  try {
    const userId = String(req.params.userId || '');
    if (!mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(400).json({ error: 'Invalid userId' });
    }
    if (userId === String(req.userId)) {
      return res.status(400).json({ error: 'Cannot delete your own admin account' });
    }

    const objId = new mongoose.Types.ObjectId(userId);
    await Promise.all([
      User.deleteOne({ _id: objId }),
      CheckIn.deleteMany({ userId: objId }),
      DailyReflection.deleteMany({ userId: objId }),
      ChatConversation.deleteMany({ userId: objId }),
      Friendship.deleteMany({ $or: [{ requesterId: objId }, { recipientId: objId }] }),
      FriendEncouragement.deleteMany({
        $or: [{ senderId: objId }, { recipientId: objId }],
      }),
      PetGroup.updateMany({ memberIds: objId }, { $pull: { memberIds: objId } }),
    ]);

    return res.json({ ok: true, deletedUserId: userId });
  } catch (err) {
    return next(err);
  }
});

// POST /api/admin/test/set-score (Admin Test Lab: set today's energy score to test auras/bubbles/pets)
router.post('/test/set-score', async (req, res, next) => {
  try {
    const targetUserId = String(req.body?.userId || req.userId);
    const score = Math.max(20, Math.min(1000, Math.round(Number(req.body?.score))));
    if (!mongoose.Types.ObjectId.isValid(targetUserId) || Number.isNaN(score)) {
      return res.status(400).json({ error: 'Valid userId and numeric score (20-1000) required' });
    }
    const todayStr = String(req.body?.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.body.today)
      : new Date().toISOString().slice(0, 10);

    const user = await User.findById(targetUserId).lean();
    if (!user) return res.status(404).json({ error: 'User not found' });

    if (req.body?.clearToday !== false) {
      await CheckIn.deleteMany({ userId: targetUserId, date: todayStr });
    }

    const meta = defaultEmotionForScore(score);
    const clientId = `admin_test_${Date.now()}`;
    const doc = await CheckIn.create({
      userId: targetUserId,
      clientId,
      date: todayStr,
      time: '10:00',
      timeOfDay: String(req.body?.timeOfDay || 'Morning'),
      emotion: String(req.body?.emotion || meta.emotion),
      emotionEmoji: meta.emoji,
      score,
      triggers: ['Admin Test'],
      reflection: `Admin Test Lab score: ${score}`,
    });

    return res.status(201).json({
      ok: true,
      userId: targetUserId,
      score,
      checkIn: doc.toClientJSON(),
    });
  } catch (err) {
    return next(err);
  }
});

// POST /api/admin/test/seed-demo (Create 2 demo friends + accepted friendships + 3-member Co-Pet for instant testing)
router.post('/test/seed-demo', async (req, res, next) => {
  try {
    const todayStr = String(req.body?.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.body.today)
      : new Date().toISOString().slice(0, 10);

    const demoSpecs = [
      {
        username: 'linh_sunny',
        fullName: 'Nguyễn Khánh Linh',
        email: 'demo.linh@energyup.app',
        friendCode: 'EU-DEMO01',
        score: 700,
      },
      {
        username: 'minh_chill',
        fullName: 'Lê Gia Minh',
        email: 'demo.minh@energyup.app',
        friendCode: 'EU-DEMO02',
        score: 150,
      },
    ];

    const demoPasswordHash = await bcrypt.hash('Demo@EnergyUp2026', 10);
    const createdUsers = [];

    for (const spec of demoSpecs) {
      let u = await User.findOne({
        $or: [{ email: spec.email }, { usernameLower: spec.username.toLowerCase() }],
      });
      if (!u) {
        u = await User.create({
          name: spec.fullName,
          fullName: spec.fullName,
          username: spec.username,
          usernameLower: spec.username.toLowerCase(),
          firstName: spec.username,
          email: spec.email,
          passwordHash: demoPasswordHash,
          emailVerified: true,
          role: 'user',
          friendCode: spec.friendCode,
          lang: 'vi',
        });
      }
      createdUsers.push(u);

      // Ensure today's score exists for visual testing
      const meta = defaultEmotionForScore(spec.score);
      await CheckIn.deleteMany({ userId: u._id, date: todayStr });
      await CheckIn.create({
        userId: u._id,
        clientId: `seed_${spec.username}_${todayStr}`,
        date: todayStr,
        time: '09:30',
        timeOfDay: 'Morning',
        emotion: meta.emotion,
        emotionEmoji: meta.emoji,
        score: spec.score,
        triggers: ['Demo'],
        reflection: 'Demo check-in for Admin Test Lab',
      });

      // Link as accepted friend with calling admin
      const pairKey = Friendship.makePairKey(req.userId, u._id);
      await Friendship.findOneAndUpdate(
        { pairKey },
        {
          $set: {
            requesterId: req.userId,
            recipientId: u._id,
            status: 'accepted',
          },
          $setOnInsert: {
            pet: { name: 'Mầm Nắng', xp: 140, dualFedDays: 3, totalFeedCount: 3 },
          },
        },
        { upsert: true, new: true }
      );
    }

    // Ensure a 3-member demo PetGroup exists
    const memberObjIds = [
      new mongoose.Types.ObjectId(req.userId),
      ...createdUsers.map((u) => u._id),
    ];
    let group = await PetGroup.findOne({
      creatorId: req.userId,
      name: 'Biệt đội Test EnergyUp',
    });
    if (!group) {
      group = await PetGroup.create({
        name: 'Biệt đội Test EnergyUp',
        creatorId: req.userId,
        memberIds: memberObjIds,
        xp: 260,
        dualFedDays: 5,
        totalFeedCount: 5,
      });
    }

    return res.status(201).json({
      ok: true,
      demoUsers: createdUsers.map((u) => u.toSafeJSON()),
      petGroupId: String(group._id),
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
