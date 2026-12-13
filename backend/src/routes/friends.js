const express = require('express');
const mongoose = require('mongoose');

const User = require('../models/User');
const CheckIn = require('../models/CheckIn');
const Friendship = require('../models/Friendship');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

function escapeRegex(raw) {
  return String(raw || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function getFriendCode(userDoc) {
  if (userDoc.friendCode && String(userDoc.friendCode).trim()) {
    return String(userDoc.friendCode).trim().toUpperCase();
  }
  return `EU-${userDoc._id.toString().slice(-6).toUpperCase()}`;
}

function computeStreak(datesSet, todayStr) {
  if (!datesSet || datesSet.size === 0) return 0;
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

async function buildStatsMap(userIds, todayStr) {
  const objectIds = userIds
    .map((id) => String(id))
    .filter((id) => mongoose.Types.ObjectId.isValid(id))
    .map((id) => new mongoose.Types.ObjectId(id));

  const map = new Map();
  if (objectIds.length === 0) return map;

  const docs = await CheckIn.find({ userId: { $in: objectIds } })
    .sort({ date: -1, time: -1, createdAt: -1 })
    .select('userId date time score emotion')
    .lean();

  const grouped = new Map();
  for (const d of docs) {
    const uid = String(d.userId);
    if (!grouped.has(uid)) grouped.set(uid, []);
    grouped.get(uid).push(d);
  }

  for (const [uid, items] of grouped.entries()) {
    const latest = items[0];
    const todayScores = items
      .filter((i) => i.date === todayStr && typeof i.score === 'number')
      .map((i) => i.score);
    const todayAverageScore = todayScores.length
      ? Math.round(todayScores.reduce((a, b) => a + b, 0) / todayScores.length)
      : null;
    const allScores = items
      .filter((i) => typeof i.score === 'number')
      .map((i) => i.score);
    const bestScore = allScores.length ? Math.max(...allScores) : null;
    const datesSet = new Set(items.map((i) => i.date).filter(Boolean));
    map.set(uid, {
      latestScore: typeof latest?.score === 'number' ? latest.score : null,
      todayAverageScore,
      bestScore,
      latestEmotion: latest?.emotion || null,
      totalCheckIns: items.length,
      streak: computeStreak(datesSet, todayStr),
    });
  }

  return map;
}

function toPublicFriendJson(userDoc, stats, { friendshipId = null, relationship = 'none' } = {}) {
  const s = stats || {
    latestScore: null,
    todayAverageScore: null,
    bestScore: null,
    latestEmotion: null,
    totalCheckIns: 0,
    streak: 0,
  };
  const hideScore = relationship !== 'self' && userDoc.shareScore === false;
  const effectiveScore = hideScore ? 0 : (s.todayAverageScore ?? s.latestScore ?? 0);
  return {
    id: userDoc._id.toString(),
    friendshipId,
    name: userDoc.name,
    avatar: userDoc.avatar || '',
    friendCode: getFriendCode(userDoc),
    latestScore: hideScore ? null : s.latestScore,
    todayAverageScore: hideScore ? null : s.todayAverageScore,
    bestScore: hideScore ? null : s.bestScore,
    latestEmotion: hideScore ? null : s.latestEmotion,
    totalCheckIns: s.totalCheckIns,
    streak: s.streak,
    scoreHidden: hideScore,
    hasAuraFrame: effectiveScore >= 200,
    relationship,
  };
}

// GET /api/friends
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const todayStr = String(req.query.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.query.today)
      : new Date().toISOString().slice(0, 10);

    const me = await User.findById(req.userId);
    if (!me) return res.status(404).json({ error: 'User not found' });
    if (!me.friendCode) {
      me.friendCode = getFriendCode(me);
      await me.save().catch(() => {});
    }

    const myObjId = new mongoose.Types.ObjectId(req.userId);
    const links = await Friendship.find({
      $or: [{ requesterId: myObjId }, { recipientId: myObjId }],
    })
      .sort({ updatedAt: -1 })
      .lean();

    const otherIds = Array.from(
      new Set(
        links.map((l) =>
          String(l.requesterId) === String(req.userId)
            ? String(l.recipientId)
            : String(l.requesterId)
        )
      )
    );

    const otherUsers = otherIds.length
      ? await User.find({ _id: { $in: otherIds } }).select('name avatar friendCode shareScore').lean()
      : [];
    const userMap = new Map(otherUsers.map((u) => [String(u._id), u]));

    const statsMap = await buildStatsMap([req.userId, ...otherIds], todayStr);

    const friends = [];
    const incomingRequests = [];
    const outgoingRequests = [];

    for (const link of links) {
      const isRequester = String(link.requesterId) === String(req.userId);
      const otherId = isRequester ? String(link.recipientId) : String(link.requesterId);
      const other = userMap.get(otherId);
      if (!other) continue;

      if (link.status === 'accepted') {
        friends.push(
          toPublicFriendJson(other, statsMap.get(otherId), {
            friendshipId: String(link._id),
            relationship: 'accepted',
          })
        );
      } else if (isRequester) {
        outgoingRequests.push(
          toPublicFriendJson(other, statsMap.get(otherId), {
            friendshipId: String(link._id),
            relationship: 'pending_sent',
          })
        );
      } else {
        incomingRequests.push(
          toPublicFriendJson(other, statsMap.get(otherId), {
            friendshipId: String(link._id),
            relationship: 'pending_received',
          })
        );
      }
    }

    friends.sort((a, b) => {
      const sa = a.todayAverageScore ?? a.latestScore ?? 0;
      const sb = b.todayAverageScore ?? b.latestScore ?? 0;
      return sb - sa;
    });

    res.json({
      myProfile: toPublicFriendJson(me, statsMap.get(String(req.userId)), {
        relationship: 'self',
      }),
      friends,
      incomingRequests,
      outgoingRequests,
    });
  } catch (err) {
    next(err);
  }
});

// GET /api/friends/search?q=...
router.get('/search', requireAuth, async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim();
    const todayStr = String(req.query.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.query.today)
      : new Date().toISOString().slice(0, 10);

    if (!q) return res.json({ results: [] });

    const myObjId = new mongoose.Types.ObjectId(req.userId);
    const rx = new RegExp(escapeRegex(q), 'i');
    const codeQuery = q.toUpperCase().startsWith('EU-') ? q.toUpperCase().slice(3) : q.toUpperCase();

    const candidates = await User.find({
      _id: { $ne: myObjId },
      $or: [
        { name: rx },
        { email: rx },
        { phone: rx },
        { friendCode: rx },
      ],
    })
      .limit(20)
      .select('name avatar friendCode shareScore')
      .lean();

    // Also allow matching by deterministic EU-XXXXXX suffix if user never saved friendCode yet
    if (candidates.length < 10 && /^[0-9A-F]{4,6}$/.test(codeQuery)) {
      const allUsers = await User.find({ _id: { $ne: myObjId } })
        .limit(150)
        .select('name avatar friendCode shareScore')
        .lean();
      const existingSet = new Set(candidates.map((c) => String(c._id)));
      for (const u of allUsers) {
        if (!existingSet.has(String(u._id)) && getFriendCode(u).endsWith(codeQuery)) {
          candidates.push(u);
          existingSet.add(String(u._id));
        }
      }
    }

    const candIds = candidates.map((c) => String(c._id));
    const links = candIds.length
      ? await Friendship.find({
          $or: [
            { requesterId: myObjId, recipientId: { $in: candIds } },
            { recipientId: myObjId, requesterId: { $in: candIds } },
          ],
        }).lean()
      : [];

    const linkByOther = new Map();
    for (const l of links) {
      const isReq = String(l.requesterId) === String(req.userId);
      const otherId = isReq ? String(l.recipientId) : String(l.requesterId);
      linkByOther.set(otherId, l);
    }

    const statsMap = await buildStatsMap(candIds, todayStr);
    const results = candidates.slice(0, 15).map((u) => {
      const uid = String(u._id);
      const link = linkByOther.get(uid);
      let relationship = 'none';
      if (link) {
        if (link.status === 'accepted') relationship = 'accepted';
        else if (String(link.requesterId) === String(req.userId)) relationship = 'pending_sent';
        else relationship = 'pending_received';
      }
      return toPublicFriendJson(u, statsMap.get(uid), {
        friendshipId: link ? String(link._id) : null,
        relationship,
      });
    });

    res.json({ results });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/request
router.post('/request', requireAuth, async (req, res, next) => {
  try {
    const { targetUserId, identifier } = req.body || {};
    let target = null;

    if (targetUserId && mongoose.Types.ObjectId.isValid(String(targetUserId))) {
      target = await User.findById(String(targetUserId));
    } else if (identifier && String(identifier).trim()) {
      const raw = String(identifier).trim();
      const upper = raw.toUpperCase();
      const withPrefix = upper.startsWith('EU-') ? upper : `EU-${upper}`;
      const suffix = upper.startsWith('EU-') ? upper.slice(3) : upper;
      const emailRx = new RegExp(`^${escapeRegex(raw)}$`, 'i');
      target = await User.findOne({
        $or: [
          ...(mongoose.Types.ObjectId.isValid(raw) ? [{ _id: raw }] : []),
          { email: emailRx },
          { phone: raw },
          { friendCode: upper },
          { friendCode: withPrefix },
        ],
      });
      if (!target && /^[0-9A-F]{4,6}$/.test(suffix)) {
        const recentUsers = await User.find({}).select('_id friendCode').lean();
        const match = recentUsers.find(
          (u) => getFriendCode(u) === withPrefix || getFriendCode(u).endsWith(suffix)
        );
        if (match) target = await User.findById(match._id);
      }
      if (!target && !raw.includes('@')) {
        const nameMatches = await User.find({ name: emailRx }).limit(2).select('_id').lean();
        if (nameMatches.length === 1) {
          target = await User.findById(nameMatches[0]._id);
        }
      }
    }

    if (!target) {
      return res.status(404).json({ error: 'User not found' });
    }
    if (String(target._id) === String(req.userId)) {
      return res.status(400).json({ error: 'Cannot add yourself as a friend' });
    }

    const pairKey = Friendship.makePairKey(req.userId, target._id);
    const existing = await Friendship.findOne({ pairKey });
    if (existing) {
      if (existing.status === 'accepted') {
        return res.status(409).json({ error: 'Already friends' });
      }
      if (String(existing.requesterId) === String(req.userId)) {
        return res.status(409).json({ error: 'Friend request already sent' });
      }
      existing.status = 'accepted';
      await existing.save();
      return res.json({ status: 'accepted', friendshipId: existing._id.toString() });
    }

    const created = await Friendship.create({
      pairKey,
      requesterId: req.userId,
      recipientId: target._id,
      status: 'pending',
    });

    res.status(201).json({
      status: 'pending',
      friendshipId: created._id.toString(),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/respond
router.post('/respond', requireAuth, async (req, res, next) => {
  try {
    const { friendshipId, action } = req.body || {};
    if (!friendshipId || !mongoose.Types.ObjectId.isValid(String(friendshipId))) {
      return res.status(400).json({ error: 'Valid friendshipId is required' });
    }
    const link = await Friendship.findById(String(friendshipId));
    if (!link) return res.status(404).json({ error: 'Friend request not found' });

    const isRecipient = String(link.recipientId) === String(req.userId);
    const isRequester = String(link.requesterId) === String(req.userId);

    if (action === 'accept') {
      if (!isRecipient) return res.status(403).json({ error: 'Only recipient can accept' });
      link.status = 'accepted';
      await link.save();
      return res.json({ ok: true, status: 'accepted' });
    }

    if (action === 'decline') {
      if (!isRecipient && !isRequester) {
        return res.status(403).json({ error: 'Forbidden' });
      }
      await Friendship.deleteOne({ _id: link._id });
      return res.json({ ok: true, status: 'removed' });
    }

    return res.status(400).json({ error: 'Invalid action (use accept or decline)' });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/friends/:friendUserId
router.delete('/:friendUserId', requireAuth, async (req, res, next) => {
  try {
    const targetId = String(req.params.friendUserId || '');
    if (!mongoose.Types.ObjectId.isValid(targetId)) {
      return res.status(400).json({ error: 'Invalid user id' });
    }
    const pairKey = Friendship.makePairKey(req.userId, targetId);
    await Friendship.deleteOne({ pairKey });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
