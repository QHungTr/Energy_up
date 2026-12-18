const express = require('express');
const mongoose = require('mongoose');

const User = require('../models/User');
const CheckIn = require('../models/CheckIn');
const Friendship = require('../models/Friendship');
const FriendEncouragement = require('../models/FriendEncouragement');
const PetGroup = require('../models/PetGroup');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

const HONEST_PET_MIN_SCORE = 220;
const MIN_PET_MEMBERS = 2;
const MAX_PET_MEMBERS = 10;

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

function getPetStageMeta(xpRaw) {
  const xp = Math.max(0, Number(xpRaw || 0));
  if (xp >= 900) {
    return {
      level: 5,
      stage: 'phoenix',
      stageVi: 'Phượng Hoàng Hào Quang',
      stageEn: 'Celestial Phoenix',
      minXp: 900,
      nextLevelXp: 1200,
    };
  }
  if (xp >= 500) {
    return {
      level: 4,
      stage: 'guardian',
      stageVi: 'Linh Thú Mặt Trời',
      stageEn: 'Solar Guardian',
      minXp: 500,
      nextLevelXp: 900,
    };
  }
  if (xp >= 250) {
    return {
      level: 3,
      stage: 'fox',
      stageVi: 'Cáo Nắng Tích Cực',
      stageEn: 'Radiant Fox',
      minXp: 250,
      nextLevelXp: 500,
    };
  }
  if (xp >= 100) {
    return {
      level: 2,
      stage: 'sprout',
      stageVi: 'Bé Mầm Năng Lượng',
      stageEn: 'Energy Sprout',
      minXp: 100,
      nextLevelXp: 250,
    };
  }
  return {
    level: 1,
    stage: 'egg',
    stageVi: 'Trứng Ánh Sáng',
    stageEn: 'Luminous Egg',
    minXp: 0,
    nextLevelXp: 100,
  };
}

function computeDualXpGain(myScore, friendScore) {
  const avg = (Number(myScore || 0) + Number(friendScore || 0)) / 2;
  return Math.min(65, Math.max(25, 25 + Math.floor((avg - HONEST_PET_MIN_SCORE) / 15)));
}

function shiftDateStr(dateStr, deltaDays) {
  const m = String(dateStr || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) return '';
  const dt = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
  dt.setUTCDate(dt.getUTCDate() + deltaDays);
  return dt.toISOString().slice(0, 10);
}

function getPetStreakBonusXp(streakDays) {
  const s = Math.max(0, Number(streakDays || 0));
  if (s >= 30) return 80;
  if (s >= 14) return 45;
  if (s >= 7) return 25;
  if (s >= 3) return 10;
  return 0;
}

function getNextPetStreakMilestone(streakDays) {
  const s = Math.max(0, Number(streakDays || 0));
  if (s < 3) return { nextMilestoneDays: 3, nextMilestoneBonusXp: 10 };
  if (s < 7) return { nextMilestoneDays: 7, nextMilestoneBonusXp: 25 };
  if (s < 14) return { nextMilestoneDays: 14, nextMilestoneBonusXp: 45 };
  if (s < 30) return { nextMilestoneDays: 30, nextMilestoneBonusXp: 80 };
  return { nextMilestoneDays: 0, nextMilestoneBonusXp: 80 };
}

function computePetStreakState(petObj, todayStr) {
  const lastDate = String(petObj?.lastDualFedDate || '');
  const yesterdayStr = shiftDateStr(todayStr, -1);
  const storedStreak = Math.max(0, Number(petObj?.streakDays || 0));
  const storedBest = Math.max(storedStreak, Number(petObj?.bestStreak || 0));
  const fedToday = lastDate === todayStr;

  let activeStreak = 0;
  if (fedToday || lastDate === yesterdayStr) {
    activeStreak = storedStreak > 0 ? storedStreak : 1;
  }

  const nextStreakDays = fedToday
    ? activeStreak
    : (lastDate === yesterdayStr ? activeStreak + 1 : 1);
  const streakBonusXp = getPetStreakBonusXp(nextStreakDays);
  const milestone = getNextPetStreakMilestone(activeStreak);

  return {
    fedToday,
    streakDays: activeStreak,
    bestStreak: Math.max(storedBest, activeStreak),
    nextStreakDays,
    streakBonusXp,
    nextMilestoneDays: milestone.nextMilestoneDays,
    nextMilestoneBonusXp: milestone.nextMilestoneBonusXp,
  };
}

function evaluateSharedPet(linkDoc, myStats, otherStats, otherUser, todayStr) {
  const petRaw = linkDoc?.pet || {};
  const xp = Math.max(0, Number(petRaw.xp || 0));
  const stageMeta = getPetStageMeta(xp);
  const myScore = myStats?.todayAverageScore ?? myStats?.latestScore ?? null;
  const friendScore = otherStats?.todayAverageScore ?? otherStats?.latestScore ?? null;
  const hideFriendScore = otherUser?.shareScore === false;

  const myQualified220 = typeof myScore === 'number' && myScore >= HONEST_PET_MIN_SCORE;
  const friendQualified220 =
    typeof friendScore === 'number' && friendScore >= HONEST_PET_MIN_SCORE;
  const bothQualified220 = myQualified220 && friendQualified220;
  const streakState = computePetStreakState(petRaw, todayStr);
  const fedToday = streakState.fedToday;
  const span = Math.max(1, stageMeta.nextLevelXp - stageMeta.minXp);
  const progress = xp >= 900 ? 1.0 : Math.min(1, Math.max(0, (xp - stageMeta.minXp) / span));

  let honestStatus = 'BOTH_NEED_220';
  if (bothQualified220) honestStatus = 'BOTH_QUALIFIED';
  else if (myQualified220 && !friendQualified220) honestStatus = 'FRIEND_SCORE_LOW';
  else if (!myQualified220 && friendQualified220) honestStatus = 'MY_SCORE_LOW';

  const baseDailyXp = bothQualified220 ? computeDualXpGain(myScore, friendScore) : 0;
  const streakBonusXp = bothQualified220 ? streakState.streakBonusXp : 0;

  return {
    name: String(petRaw.name || 'Mầm Nắng').trim() || 'Mầm Nắng',
    xp,
    level: stageMeta.level,
    stage: stageMeta.stage,
    stageVi: stageMeta.stageVi,
    stageEn: stageMeta.stageEn,
    nextLevelXp: stageMeta.nextLevelXp,
    progress: Number(progress.toFixed(3)),
    dualFedDays: Number(petRaw.dualFedDays || 0),
    streakDays: streakState.streakDays,
    bestStreak: streakState.bestStreak,
    nextStreakDays: streakState.nextStreakDays,
    streakBonusXp,
    baseDailyXp,
    nextMilestoneDays: streakState.nextMilestoneDays,
    nextMilestoneBonusXp: streakState.nextMilestoneBonusXp,
    totalFeedCount: Number(petRaw.totalFeedCount || 0),
    lastDualFedDate: petRaw.lastDualFedDate || '',
    fedToday,
    minRequiredScore: HONEST_PET_MIN_SCORE,
    myScore,
    friendScore: hideFriendScore ? null : friendScore,
    myQualified220,
    friendQualified220,
    bothQualified220,
    honestStatus,
    dailyPotentialXp: bothQualified220 ? baseDailyXp + streakBonusXp : 0,
  };
}

function evaluateGroupPet(groupDoc, userMap, statsMap, todayStr, myUserId) {
  const xp = Math.max(0, Number(groupDoc?.xp || 0));
  const stageMeta = getPetStageMeta(xp);
  const memberIds = Array.isArray(groupDoc?.memberIds)
    ? groupDoc.memberIds.map((id) => String(id))
    : [];

  const members = memberIds.map((uid) => {
    const u = userMap.get(uid);
    const s = statsMap.get(uid);
    const score = s?.todayAverageScore ?? s?.latestScore ?? null;
    const isSelf = uid === String(myUserId);
    const hideScore = !isSelf && u?.shareScore === false;
    const qualified220 = typeof score === 'number' && score >= HONEST_PET_MIN_SCORE;
    return {
      id: uid,
      name: u?.name || 'Thành viên',
      avatar: u?.avatar || '',
      friendCode: u ? getFriendCode(u) : '',
      score: hideScore ? null : score,
      qualified220,
      scoreHidden: hideScore,
      isSelf,
    };
  });

  const qualifiedScores = members
    .map((m) => statsMap.get(m.id)?.todayAverageScore ?? statsMap.get(m.id)?.latestScore ?? null)
    .filter((v) => typeof v === 'number');
  const allQualified220 =
    members.length >= MIN_PET_MEMBERS &&
    members.length <= MAX_PET_MEMBERS &&
    members.every((m) => m.qualified220);

  const avgScore = qualifiedScores.length
    ? qualifiedScores.reduce((a, b) => a + b, 0) / qualifiedScores.length
    : 0;
  const streakState = computePetStreakState(groupDoc, todayStr);
  const baseDailyXp = allQualified220
    ? Math.min(75, Math.max(25, 25 + Math.floor((avgScore - HONEST_PET_MIN_SCORE) / 15) + Math.max(0, members.length - 2) * 3))
    : 0;
  const streakBonusXp = allQualified220 ? streakState.streakBonusXp : 0;
  const dailyPotentialXp = allQualified220 ? baseDailyXp + streakBonusXp : 0;

  const span = Math.max(1, stageMeta.nextLevelXp - stageMeta.minXp);
  const progress = xp >= 900 ? 1.0 : Math.min(1, Math.max(0, (xp - stageMeta.minXp) / span));

  return {
    id: groupDoc._id.toString(),
    name: String(groupDoc.name || 'Mầm Nắng').trim() || 'Mầm Nắng',
    creatorId: String(groupDoc.creatorId || ''),
    xp,
    level: stageMeta.level,
    stage: stageMeta.stage,
    stageVi: stageMeta.stageVi,
    stageEn: stageMeta.stageEn,
    nextLevelXp: stageMeta.nextLevelXp,
    progress: Number(progress.toFixed(3)),
    dualFedDays: Number(groupDoc.dualFedDays || 0),
    streakDays: streakState.streakDays,
    bestStreak: streakState.bestStreak,
    nextStreakDays: streakState.nextStreakDays,
    streakBonusXp,
    baseDailyXp,
    nextMilestoneDays: streakState.nextMilestoneDays,
    nextMilestoneBonusXp: streakState.nextMilestoneBonusXp,
    totalFeedCount: Number(groupDoc.totalFeedCount || 0),
    lastDualFedDate: groupDoc.lastDualFedDate || '',
    fedToday: streakState.fedToday,
    minRequiredScore: HONEST_PET_MIN_SCORE,
    minMembers: MIN_PET_MEMBERS,
    maxMembers: MAX_PET_MEMBERS,
    allQualified220,
    dailyPotentialXp,
    members,
  };
}

async function getAcceptedFriendIdSet(userId) {
  const myObjId = new mongoose.Types.ObjectId(userId);
  const links = await Friendship.find({
    status: 'accepted',
    $or: [{ requesterId: myObjId }, { recipientId: myObjId }],
  })
    .select('requesterId recipientId')
    .lean();
  const set = new Set();
  for (const l of links) {
    const reqId = String(l.requesterId);
    const recId = String(l.recipientId);
    set.add(reqId === String(userId) ? recId : reqId);
  }
  return set;
}

function getUsername(userDoc) {
  if (userDoc?.username && String(userDoc.username).trim()) {
    return String(userDoc.username).trim();
  }
  if (userDoc?.firstName && String(userDoc.firstName).trim()) {
    return String(userDoc.firstName).trim();
  }
  return String(userDoc?.name || '').trim();
}

function getFullName(userDoc) {
  if (userDoc?.fullName && String(userDoc.fullName).trim()) {
    return String(userDoc.fullName).trim();
  }
  return String(userDoc?.name || '').trim();
}

function buildLifeLovingMessage({
  kind,
  recipientUsername,
  recipientName,
  recipientFirstName,
  score,
  lang = 'vi',
}) {
  const callName =
    String(recipientUsername || '').trim() ||
    String(recipientFirstName || '').trim() ||
    String(recipientName || '').trim() ||
    (lang === 'en' ? 'friend' : 'bạn');
  const low = typeof score === 'number' && score > 0 && score < 200;

  if (lang === 'en') {
    if (kind === 'comfort' || low) {
      return `Hey ${callName}, even cloudy days pass—be gentle with yourself today and take one calm breath. Every small step forward proves how resilient and lovable your life truly is!`;
    }
    return `Way to shine today, ${callName}! Keep carrying this warm, joyful spark into every moment—you make life brighter for both of us!`;
  }

  if (kind === 'comfort' || low) {
    return `${callName} ơi, hôm nay năng lượng hơi xuống chút cũng không sao đâu, hãy cho bản thân được nghỉ ngơi thật dịu dàng nhé. Mọi cơn mưa rồi sẽ tạnh và bạn xứng đáng đón nhận thật nhiều niềm vui, bình an và yêu đời trở lại!`;
  }
  return `Tuyệt vời lắm ${callName} ơi, năng lượng tích cực hôm nay của bạn thật rạng rỡ! Hãy giữ nụ cười ấm áp và tinh thần yêu đời này để hai đứa cùng lan tỏa ánh sáng nhé!`;
}

function toPublicFriendJson(
  userDoc,
  stats,
  { friendshipId = null, relationship = 'none', pet = null } = {}
) {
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
    name: getFullName(userDoc),
    fullName: getFullName(userDoc),
    username: getUsername(userDoc),
    firstName: userDoc.firstName || '',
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
    hasSunbeams: effectiveScore >= 500,
    hasPinnacleAura: effectiveScore >= 1000,
    relationship,
    ...(pet ? { pet } : {}),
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
      ? await User.find({ _id: { $in: otherIds } })
          .select('name fullName username firstName avatar friendCode shareScore lang')
          .lean()
      : [];
    const userMap = new Map(otherUsers.map((u) => [String(u._id), u]));

    const statsMap = await buildStatsMap([req.userId, ...otherIds], todayStr);
    const myStats = statsMap.get(String(req.userId));

    const friends = [];
    const incomingRequests = [];
    const outgoingRequests = [];

    for (const link of links) {
      const isRequester = String(link.requesterId) === String(req.userId);
      const otherId = isRequester ? String(link.recipientId) : String(link.requesterId);
      const other = userMap.get(otherId);
      if (!other) continue;

      if (link.status === 'accepted') {
        const otherStats = statsMap.get(otherId);
        let workingLink = link;

        // Honest automatic growth once per day when BOTH friends reach >= 220
        const myScore = myStats?.todayAverageScore ?? myStats?.latestScore ?? null;
        const friendScore = otherStats?.todayAverageScore ?? otherStats?.latestScore ?? null;
        const myTodayEligible =
          myStats?.todayAverageScore != null && myStats.todayAverageScore >= HONEST_PET_MIN_SCORE;
        const friendTodayEligible =
          otherStats?.todayAverageScore != null &&
          otherStats.todayAverageScore >= HONEST_PET_MIN_SCORE;

        if (
          myTodayEligible &&
          friendTodayEligible &&
          link.pet?.lastDualFedDate !== todayStr
        ) {
          const xpGain = computeDualXpGain(myScore, friendScore);
          const updated = await Friendship.findByIdAndUpdate(
            link._id,
            {
              $inc: {
                'pet.xp': xpGain,
                'pet.dualFedDays': 1,
                'pet.totalFeedCount': 1,
              },
              $set: {
                'pet.lastDualFedDate': todayStr,
              },
            },
            { new: true }
          ).lean();
          if (updated) {
            workingLink = updated;
          }
        }

        const pet = evaluateSharedPet(workingLink, myStats, otherStats, other, todayStr);
        friends.push(
          toPublicFriendJson(other, otherStats, {
            friendshipId: String(link._id),
            relationship: 'accepted',
            pet,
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

    const encouragementsRaw = await FriendEncouragement.find({
      $or: [{ recipientId: myObjId }, { senderId: myObjId }],
    })
      .sort({ createdAt: -1 })
      .limit(25)
      .lean();

    const encouragements = encouragementsRaw.map((e) => {
      const isMine = String(e.senderId) === String(req.userId);
      const otherId = isMine ? String(e.recipientId) : String(e.senderId);
      const other = userMap.get(otherId);
      return {
        id: String(e._id),
        friendshipId: String(e.friendshipId),
        senderId: String(e.senderId),
        recipientId: String(e.recipientId),
        senderName: isMine ? getUsername(me) : (getUsername(other) || 'Bạn bè'),
        senderAvatar: isMine ? (me.avatar || '') : (other?.avatar || ''),
        recipientName: isMine ? (getUsername(other) || 'Bạn bè') : getUsername(me),
        friendCode: other ? getFriendCode(other) : '',
        kind: e.kind || 'cheer',
        message: e.message,
        isAuto: Boolean(e.isAuto),
        isMine,
        recipientScore: e.recipientScore ?? null,
        createdAt: e.createdAt ? new Date(e.createdAt).toISOString() : new Date().toISOString(),
      };
    });

    // Fetch group co-pets (2 to 10 members) that include req.userId
    const rawPetGroups = await PetGroup.find({ memberIds: myObjId })
      .sort({ updatedAt: -1 })
      .lean();
    const extraGroupUserIds = Array.from(
      new Set(
        rawPetGroups
          .flatMap((g) => (g.memberIds || []).map(String))
          .filter((id) => id !== String(req.userId) && !userMap.has(id))
      )
    );
    if (extraGroupUserIds.length > 0) {
      const [extraUsers, extraStats] = await Promise.all([
        User.find({ _id: { $in: extraGroupUserIds } })
          .select('name fullName username firstName avatar friendCode shareScore lang')
          .lean(),
        buildStatsMap(extraGroupUserIds, todayStr),
      ]);
      for (const u of extraUsers) userMap.set(String(u._id), u);
      for (const [k, v] of extraStats.entries()) statsMap.set(k, v);
    }
    userMap.set(String(me._id), me);

    const petGroups = [];
    for (const g of rawPetGroups) {
      let workingGroup = g;
      const gMembers = (g.memberIds || []).map(String);
      const allToday220 =
        gMembers.length >= MIN_PET_MEMBERS &&
        gMembers.length <= MAX_PET_MEMBERS &&
        gMembers.every((uid) => {
          const st = statsMap.get(uid);
          return st?.todayAverageScore != null && st.todayAverageScore >= HONEST_PET_MIN_SCORE;
        });

      if (allToday220 && g.lastDualFedDate !== todayStr) {
        const scores = gMembers.map((uid) => statsMap.get(uid).todayAverageScore);
        const avg = scores.reduce((a, b) => a + b, 0) / scores.length;
        const xpGain = Math.min(
          75,
          Math.max(25, 25 + Math.floor((avg - HONEST_PET_MIN_SCORE) / 15) + Math.max(0, gMembers.length - 2) * 3)
        );
        const updatedGroup = await PetGroup.findByIdAndUpdate(
          g._id,
          {
            $inc: { xp: xpGain, dualFedDays: 1, totalFeedCount: 1 },
            $set: { lastDualFedDate: todayStr },
          },
          { new: true }
        ).lean();
        if (updatedGroup) workingGroup = updatedGroup;
      }
      petGroups.push(evaluateGroupPet(workingGroup, userMap, statsMap, todayStr, req.userId));
    }

    res.json({
      myProfile: toPublicFriendJson(me, myStats, {
        relationship: 'self',
      }),
      friends,
      incomingRequests,
      outgoingRequests,
      encouragements,
      petGroups,
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/pet-groups (Create co-pet group with 2 to 10 members, optionally seeded from a 2-friend pet)
router.post('/pet-groups', requireAuth, async (req, res, next) => {
  try {
    const { name, memberUserIds, seedFriendUserId, today } = req.body || {};
    const todayStr = String(today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(today)
      : new Date().toISOString().slice(0, 10);

    const acceptedSet = await getAcceptedFriendIdSet(req.userId);
    const uniqueIds = [String(req.userId)];
    const rawMembers = Array.isArray(memberUserIds) ? memberUserIds : [];
    for (const rawId of rawMembers) {
      const id = String(rawId || '').trim();
      if (id && id !== String(req.userId) && acceptedSet.has(id) && !uniqueIds.includes(id)) {
        uniqueIds.push(id);
      }
    }

    if (uniqueIds.length < MIN_PET_MEMBERS) {
      return res.status(400).json({
        error: `Cần ít nhất ${MIN_PET_MEMBERS} thành viên (bạn và ít nhất 1 bạn bè) để nuôi Pet.`,
      });
    }
    if (uniqueIds.length > MAX_PET_MEMBERS) {
      return res.status(400).json({
        error: `Nhóm nuôi Pet tối đa ${MAX_PET_MEMBERS} người.`,
      });
    }

    let seedXp = 0;
    let seedDays = 0;
    let seedCount = 0;
    let seedDate = '';
    let seedName = typeof name === 'string' && name.trim().length >= 2 ? name.trim().slice(0, 36) : '';

    if (seedFriendUserId && mongoose.Types.ObjectId.isValid(String(seedFriendUserId))) {
      const pairKey = Friendship.makePairKey(req.userId, seedFriendUserId);
      const link = await Friendship.findOne({ pairKey, status: 'accepted' }).lean();
      if (link?.pet) {
        seedXp = Number(link.pet.xp || 0);
        seedDays = Number(link.pet.dualFedDays || 0);
        seedCount = Number(link.pet.totalFeedCount || 0);
        seedDate = link.pet.lastDualFedDate || '';
        if (!seedName && link.pet.name) seedName = String(link.pet.name).slice(0, 36);
      }
    }

    const created = await PetGroup.create({
      name: seedName || 'Mầm Nắng',
      creatorId: req.userId,
      memberIds: uniqueIds.map((id) => new mongoose.Types.ObjectId(id)),
      xp: seedXp,
      dualFedDays: seedDays,
      totalFeedCount: seedCount,
      lastDualFedDate: seedDate,
    });

    const [users, statsMap] = await Promise.all([
      User.find({ _id: { $in: uniqueIds } })
        .select('name avatar friendCode shareScore')
        .lean(),
      buildStatsMap(uniqueIds, todayStr),
    ]);
    const userMap = new Map(users.map((u) => [String(u._id), u]));

    res.status(201).json({
      ok: true,
      petGroup: evaluateGroupPet(created.toObject(), userMap, statsMap, todayStr, req.userId),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/pet-groups/:groupId/members (Add friend(s) into Pet group, max 10)
router.post('/pet-groups/:groupId/members', requireAuth, async (req, res, next) => {
  try {
    const groupId = String(req.params.groupId || '');
    if (!mongoose.Types.ObjectId.isValid(groupId)) {
      return res.status(400).json({ error: 'Invalid groupId' });
    }
    const group = await PetGroup.findById(groupId);
    if (!group) return res.status(404).json({ error: 'Pet group not found' });

    const existingIds = group.memberIds.map((id) => String(id));
    if (!existingIds.includes(String(req.userId))) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    const acceptedSet = await getAcceptedFriendIdSet(req.userId);
    const incoming = [];
    if (req.body?.friendUserId) incoming.push(String(req.body.friendUserId));
    if (Array.isArray(req.body?.memberUserIds)) {
      incoming.push(...req.body.memberUserIds.map(String));
    }

    for (const uid of incoming) {
      const clean = uid.trim();
      if (clean && acceptedSet.has(clean) && !existingIds.includes(clean)) {
        existingIds.push(clean);
      }
    }

    if (existingIds.length > MAX_PET_MEMBERS) {
      return res.status(400).json({
        error: `Nhóm nuôi Pet tối đa ${MAX_PET_MEMBERS} người.`,
      });
    }

    group.memberIds = existingIds.map((id) => new mongoose.Types.ObjectId(id));
    await group.save();

    const todayStr = String(req.body?.today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(req.body.today)
      : new Date().toISOString().slice(0, 10);
    const [users, statsMap] = await Promise.all([
      User.find({ _id: { $in: existingIds } })
        .select('name avatar friendCode shareScore')
        .lean(),
      buildStatsMap(existingIds, todayStr),
    ]);
    const userMap = new Map(users.map((u) => [String(u._id), u]));

    res.json({
      ok: true,
      petGroup: evaluateGroupPet(group.toObject(), userMap, statsMap, todayStr, req.userId),
    });
  } catch (err) {
    next(err);
  }
});

// DELETE /api/friends/pet-groups/:groupId/members/:memberId (Min 2 members enforced)
router.delete('/pet-groups/:groupId/members/:memberId', requireAuth, async (req, res, next) => {
  try {
    const groupId = String(req.params.groupId || '');
    const targetId = String(req.params.memberId || '');
    if (!mongoose.Types.ObjectId.isValid(groupId) || !mongoose.Types.ObjectId.isValid(targetId)) {
      return res.status(400).json({ error: 'Invalid id' });
    }
    const group = await PetGroup.findById(groupId);
    if (!group) return res.status(404).json({ error: 'Pet group not found' });

    const existingIds = group.memberIds.map((id) => String(id));
    if (!existingIds.includes(String(req.userId))) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    const nextIds = existingIds.filter((id) => id !== targetId);
    if (nextIds.length < MIN_PET_MEMBERS) {
      return res.status(400).json({
        error: `Nhóm nuôi Pet cần tối thiểu ${MIN_PET_MEMBERS} người.`,
      });
    }

    group.memberIds = nextIds.map((id) => new mongoose.Types.ObjectId(id));
    await group.save();

    const todayStr = new Date().toISOString().slice(0, 10);
    const [users, statsMap] = await Promise.all([
      User.find({ _id: { $in: nextIds } })
        .select('name avatar friendCode shareScore')
        .lean(),
      buildStatsMap(nextIds, todayStr),
    ]);
    const userMap = new Map(users.map((u) => [String(u._id), u]));

    res.json({
      ok: true,
      petGroup: evaluateGroupPet(group.toObject(), userMap, statsMap, todayStr, req.userId),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/pet-groups/:groupId/nurture
router.post('/pet-groups/:groupId/nurture', requireAuth, async (req, res, next) => {
  try {
    const groupId = String(req.params.groupId || '');
    const { petName, today, renameOnly } = req.body || {};
    const todayStr = String(today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(today)
      : new Date().toISOString().slice(0, 10);

    if (!mongoose.Types.ObjectId.isValid(groupId)) {
      return res.status(400).json({ error: 'Valid groupId is required' });
    }
    const group = await PetGroup.findById(groupId);
    if (!group) return res.status(404).json({ error: 'Pet group not found' });

    const memberIds = group.memberIds.map((id) => String(id));
    if (!memberIds.includes(String(req.userId))) {
      return res.status(403).json({ error: 'Forbidden' });
    }

    if (typeof petName === 'string' && petName.trim().length >= 2) {
      group.name = petName.trim().slice(0, 36);
      await group.save();
    }

    const [users, statsMap] = await Promise.all([
      User.find({ _id: { $in: memberIds } })
        .select('name avatar friendCode shareScore')
        .lean(),
      buildStatsMap(memberIds, todayStr),
    ]);
    const userMap = new Map(users.map((u) => [String(u._id), u]));
    let petEval = evaluateGroupPet(group.toObject(), userMap, statsMap, todayStr, req.userId);

    if (renameOnly === true) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'RENAMED',
        xpGained: 0,
        petGroup: petEval,
      });
    }

    if (!petEval.allQualified220) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'NEEDS_220',
        xpGained: 0,
        petGroup: petEval,
        messageVi: `Đánh giá chân thật (${memberIds.length} thành viên): Tất cả thành viên cần đạt từ 220 trở lên thì Pet mới lớn!`,
        messageEn: `Honest check (${memberIds.length} members): All members need 220+ for your group Pet to grow!`,
      });
    }

    if (petEval.fedToday) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'ALREADY_FED_TODAY',
        xpGained: 0,
        petGroup: petEval,
        messageVi: 'Hôm nay Pet nhóm đã nhận đủ năng lượng 220+ từ cả nhóm rồi!',
        messageEn: 'Your group Pet already received today’s 220+ boost!',
      });
    }

    const xpGained = petEval.dailyPotentialXp;
    const nextStreak = petEval.nextStreakDays || 1;
    const nextBestStreak = Math.max(Number(group.bestStreak || 0), nextStreak);
    const bonusXp = petEval.streakBonusXp || 0;
    const updated = await PetGroup.findByIdAndUpdate(
      group._id,
      {
        $inc: { xp: xpGained, dualFedDays: 1, totalFeedCount: 1 },
        $set: {
          lastDualFedDate: todayStr,
          streakDays: nextStreak,
          bestStreak: nextBestStreak,
        },
      },
      { new: true }
    ).lean();

    petEval = evaluateGroupPet(updated, userMap, statsMap, todayStr, req.userId);
    return res.json({
      ok: true,
      fed: true,
      reason: 'FED',
      xpGained,
      streakBonusXp: bonusXp,
      petGroup: petEval,
      messageVi: bonusXp > 0
        ? `Cả nhóm ${memberIds.length} bạn đều đạt 220+! Pet ${petEval.name} nhận +${xpGained} XP (gồm +${bonusXp} XP thưởng Streak ${nextStreak} ngày 🔥).`
        : `Cả nhóm ${memberIds.length} bạn đều đạt 220+! Pet ${petEval.name} nhận +${xpGained} XP chân thật (Streak ${nextStreak} ngày 🔥).`,
      messageEn: bonusXp > 0
        ? `All ${memberIds.length} members reached 220+! ${petEval.name} gained +${xpGained} XP (includes +${bonusXp} XP ${nextStreak}-day streak bonus 🔥).`
        : `All ${memberIds.length} members reached 220+! ${petEval.name} gained +${xpGained} XP (${nextStreak}-day streak 🔥).`,
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/pet/nurture
router.post('/pet/nurture', requireAuth, async (req, res, next) => {
  try {
    const { friendUserId, petName, today, renameOnly } = req.body || {};
    const todayStr = String(today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(today)
      : new Date().toISOString().slice(0, 10);

    if (!friendUserId || !mongoose.Types.ObjectId.isValid(String(friendUserId))) {
      return res.status(400).json({ error: 'Valid friendUserId is required' });
    }

    const pairKey = Friendship.makePairKey(req.userId, friendUserId);
    const link = await Friendship.findOne({ pairKey, status: 'accepted' });
    if (!link) {
      return res.status(404).json({ error: 'Accepted friendship not found' });
    }

    if (typeof petName === 'string' && petName.trim().length >= 2) {
      if (!link.pet) link.pet = {};
      link.pet.name = petName.trim().slice(0, 36);
      await link.save();
    }

    const otherUser = await User.findById(String(friendUserId))
      .select('name avatar friendCode shareScore')
      .lean();
    const statsMap = await buildStatsMap([req.userId, friendUserId], todayStr);
    const myStats = statsMap.get(String(req.userId));
    const otherStats = statsMap.get(String(friendUserId));

    const petEval = evaluateSharedPet(link.toObject(), myStats, otherStats, otherUser, todayStr);

    if (renameOnly === true) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'RENAMED',
        xpGained: 0,
        pet: petEval,
      });
    }

    if (!petEval.bothQualified220) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'NEEDS_220',
        xpGained: 0,
        pet: petEval,
        messageVi:
          'Đánh giá chân thật: Cả 2 bạn cần đạt điểm ghi nhận từ 220 trở lên thì Pet năng lượng mới đủ dưỡng chất để lớn!',
        messageEn:
          'Honest check: Both friends need a check-in score of 220+ for your shared Energy Pet to grow!',
      });
    }

    if (petEval.fedToday) {
      return res.json({
        ok: true,
        fed: false,
        reason: 'ALREADY_FED_TODAY',
        xpGained: 0,
        pet: petEval,
        messageVi:
          'Hôm nay Pet đã nhận đủ năng lượng 220+ từ cả hai bạn rồi. Mai cùng ghi nhận tiếp nhé!',
        messageEn:
          'Your shared Pet already received today’s 220+ energy boost from both of you!',
      });
    }

    const xpGained = petEval.dailyPotentialXp;
    const nextStreak = petEval.nextStreakDays || 1;
    const nextBestStreak = Math.max(Number(link.pet?.bestStreak || 0), nextStreak);
    const bonusXp = petEval.streakBonusXp || 0;

    const updated = await Friendship.findByIdAndUpdate(
      link._id,
      {
        $inc: {
          'pet.xp': xpGained,
          'pet.dualFedDays': 1,
          'pet.totalFeedCount': 1,
        },
        $set: {
          'pet.lastDualFedDate': todayStr,
          'pet.streakDays': nextStreak,
          'pet.bestStreak': nextBestStreak,
        },
      },
      { new: true }
    ).lean();

    const updatedPet = evaluateSharedPet(updated, myStats, otherStats, otherUser, todayStr);
    return res.json({
      ok: true,
      fed: true,
      reason: 'FED',
      xpGained,
      streakBonusXp: bonusXp,
      pet: updatedPet,
      messageVi: bonusXp > 0
        ? `Cả 2 bạn đều đạt 220+! Pet ${updatedPet.name} nhận +${xpGained} XP (gồm +${bonusXp} XP thưởng Streak ${nextStreak} ngày 🔥).`
        : `Cả 2 bạn đều đạt 220+! Pet ${updatedPet.name} nhận +${xpGained} XP chân thật (Streak ${nextStreak} ngày 🔥).`,
      messageEn: bonusXp > 0
        ? `Both of you reached 220+! ${updatedPet.name} gained +${xpGained} XP (includes +${bonusXp} XP ${nextStreak}-day streak bonus 🔥).`
        : `Both of you reached 220+! ${updatedPet.name} gained +${xpGained} XP (${nextStreak}-day streak 🔥).`,
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/friends/encourage
router.post('/encourage', requireAuth, async (req, res, next) => {
  try {
    const { friendUserId, kind, message, isAuto, today } = req.body || {};
    const todayStr = String(today || '').match(/^\d{4}-\d{2}-\d{2}$/)
      ? String(today)
      : new Date().toISOString().slice(0, 10);

    if (!friendUserId || !mongoose.Types.ObjectId.isValid(String(friendUserId))) {
      return res.status(400).json({ error: 'Valid friendUserId is required' });
    }

    const pairKey = Friendship.makePairKey(req.userId, friendUserId);
    const link = await Friendship.findOne({ pairKey, status: 'accepted' }).lean();
    if (!link) {
      return res.status(404).json({ error: 'Accepted friendship not found' });
    }

    const [sender, recipient, statsMap] = await Promise.all([
      User.findById(req.userId).select('name fullName username firstName avatar lang').lean(),
      User.findById(String(friendUserId)).select('name fullName username firstName avatar friendCode lang').lean(),
      buildStatsMap([friendUserId], todayStr),
    ]);
    if (!recipient) return res.status(404).json({ error: 'Friend not found' });

    const rStats = statsMap.get(String(friendUserId));
    const rScore = rStats?.todayAverageScore ?? rStats?.latestScore ?? null;
    const cleanKind = kind === 'comfort' ? 'comfort' : 'cheer';
    const customMsg = String(message || '').trim().slice(0, 400);
    const finalMsg =
      customMsg ||
      buildLifeLovingMessage({
        kind: cleanKind,
        recipientUsername: getUsername(recipient),
        recipientName: getFullName(recipient),
        recipientFirstName: recipient.firstName,
        score: rScore,
        lang: sender?.lang === 'en' ? 'en' : 'vi',
      });

    const autoKey = isAuto ? `${req.userId}_${recipient._id}_${todayStr}` : undefined;
    if (autoKey) {
      const existingAuto = await FriendEncouragement.findOne({ autoDailyKey: autoKey }).lean();
      if (existingAuto) {
        return res.json({
          ok: true,
          alreadySentToday: true,
          encouragement: {
            id: String(existingAuto._id),
            friendshipId: String(existingAuto.friendshipId),
            senderId: String(existingAuto.senderId),
            recipientId: String(existingAuto.recipientId),
            senderName: getUsername(sender) || '',
            senderAvatar: sender?.avatar || '',
            recipientName: getUsername(recipient),
            friendCode: getFriendCode(recipient),
            kind: existingAuto.kind,
            message: existingAuto.message,
            isAuto: true,
            isMine: true,
            recipientScore: existingAuto.recipientScore ?? null,
            createdAt: existingAuto.createdAt
              ? new Date(existingAuto.createdAt).toISOString()
              : new Date().toISOString(),
          },
        });
      }
    }

    const doc = await FriendEncouragement.create({
      friendshipId: link._id,
      senderId: req.userId,
      recipientId: recipient._id,
      kind: cleanKind,
      message: finalMsg,
      isAuto: Boolean(isAuto),
      recipientScore: rScore,
      ...(autoKey ? { autoDailyKey: autoKey } : {}),
    });

    res.status(201).json({
      ok: true,
      alreadySentToday: false,
      encouragement: {
        id: doc._id.toString(),
        friendshipId: link._id.toString(),
        senderId: String(req.userId),
        recipientId: recipient._id.toString(),
        senderName: getUsername(sender) || '',
        senderAvatar: sender?.avatar || '',
        recipientName: getUsername(recipient),
        friendCode: getFriendCode(recipient),
        kind: doc.kind,
        message: doc.message,
        isAuto: doc.isAuto,
        isMine: true,
        recipientScore: doc.recipientScore ?? null,
        createdAt: doc.createdAt ? doc.createdAt.toISOString() : new Date().toISOString(),
      },
    });
  } catch (err) {
    if (err && err.code === 11000) {
      return res.json({ ok: true, alreadySentToday: true });
    }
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
        { username: rx },
        { fullName: rx },
        { name: rx },
        { email: rx },
        { phone: rx },
        { friendCode: rx },
      ],
    })
      .limit(20)
      .select('name fullName username firstName avatar friendCode shareScore')
      .lean();

    if (candidates.length < 10 && /^[0-9A-F]{4,6}$/.test(codeQuery)) {
      const allUsers = await User.find({ _id: { $ne: myObjId } })
        .limit(150)
        .select('name fullName username firstName avatar friendCode shareScore')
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
          { usernameLower: raw.toLowerCase() },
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
