const crypto = require('crypto');
const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');

const User = require('../models/User');
const VerificationToken = require('../models/VerificationToken');
const { requireAuth } = require('../middleware/auth');
const { ensureDefaultAdmin } = require('../services/adminSeed');
const {
  normalizePhone,
  sendEmailVerificationLink,
  sendSmsOtp,
} = require('../services/notifier');

function escapeRegex(raw) {
  return String(raw || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

const router = express.Router();

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const EMAIL_TOKEN_TTL_MS = 24 * 60 * 60 * 1000; // 24 hours
const PHONE_OTP_TTL_MS = 5 * 60 * 1000; // 5 minutes
const MAX_OTP_ATTEMPTS = 5;

function signToken(userId) {
  return jwt.sign({ sub: userId.toString() }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '30d',
  });
}

function hashSecret(value) {
  return crypto.createHash('sha256').update(String(value)).digest('hex');
}

function getBaseUrl(req) {
  if (process.env.APP_BASE_URL && process.env.APP_BASE_URL.trim()) {
    return process.env.APP_BASE_URL.trim().replace(/\/+$/, '');
  }
  return `${req.protocol}://${req.get('host')}`;
}

async function issueEmailVerification(req, user) {
  await VerificationToken.deleteMany({
    type: 'email_link',
    target: user.email,
  });

  const rawToken = crypto.randomBytes(32).toString('hex');
  await VerificationToken.create({
    type: 'email_link',
    target: user.email,
    userId: user._id,
    tokenHash: hashSecret(rawToken),
    expiresAt: new Date(Date.now() + EMAIL_TOKEN_TTL_MS),
  });

  const verifyUrl = `${getBaseUrl(req)}/api/auth/verify-email?token=${rawToken}`;
  return sendEmailVerificationLink({
    to: user.email,
    name: user.name,
    verifyUrl,
    lang: user.lang,
  });
}

function renderVerifyHtml({ ok, title, message }) {
  const accent = ok ? '#5E9E72' : '#C57E63';
  const badge = ok ? '✓' : '!';
  return `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>${title} — EnergyUp</title>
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
    <h1>${title}</h1>
    <p>${message}</p>
  </div>
</body>
</html>`;
}

// POST /api/auth/register (Username + Full name + Email + Password -> sends verification link)
router.post('/register', async (req, res, next) => {
  try {
    const fullName = String(req.body.fullName || req.body.name || '').trim().slice(0, 80);
    const username = String(req.body.username || req.body.firstName || fullName)
      .trim()
      .slice(0, 40);
    const usernameLower = username.toLowerCase();
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');
    const lang = req.body.lang === 'en' ? 'en' : 'vi';

    if (!username || username.length < 2) {
      return res.status(400).json({ error: 'Username must be at least 2 characters' });
    }
    if (!fullName || fullName.length < 2) {
      return res.status(400).json({ error: 'Full name must be at least 2 characters' });
    }
    if (!EMAIL_RE.test(email)) {
      return res.status(400).json({ error: 'Invalid email address' });
    }
    if (password.length < 6) {
      return res.status(400).json({ error: 'Password must be at least 6 characters' });
    }

    const existing = await User.findOne({ email });
    if (existing) {
      if (!existing.emailVerified) {
        const delivery = await issueEmailVerification(req, existing);
        return res.status(200).json({
          requiresEmailVerification: true,
          email: existing.email,
          delivery: delivery.delivery,
          message: 'Verification email resent. Please check your inbox.',
          ...(process.env.NODE_ENV !== 'production' && delivery.devVerificationLink
            ? { devVerificationLink: delivery.devVerificationLink }
            : {}),
        });
      }
      return res.status(409).json({ error: 'Email is already registered' });
    }

    const usernameClash = await User.findOne({ usernameLower }).lean();
    if (usernameClash) {
      return res.status(409).json({ error: 'Username is already taken' });
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const user = await User.create({
      name: fullName,
      fullName,
      username,
      usernameLower,
      firstName: username,
      email,
      passwordHash,
      emailVerified: false,
      lang,
    });

    const delivery = await issueEmailVerification(req, user);

    return res.status(201).json({
      requiresEmailVerification: true,
      email: user.email,
      delivery: delivery.delivery,
      message: 'Account created. Please verify your email via the link we sent.',
      ...(process.env.NODE_ENV !== 'production' && delivery.devVerificationLink
        ? { devVerificationLink: delivery.devVerificationLink }
        : {}),
    });
  } catch (err) {
    return next(err);
  }
});

// GET /api/auth/verify-email?token=...
router.get('/verify-email', async (req, res, next) => {
  try {
    const rawToken = String(req.query.token || '').trim();
    const wantsJson =
      req.query.format === 'json' ||
      (req.headers.accept || '').includes('application/json');

    if (!rawToken) {
      if (wantsJson) return res.status(400).json({ error: 'Missing verification token' });
      return res.status(400).send(
        renderVerifyHtml({
          ok: false,
          title: 'Liên kết không hợp lệ',
          message: 'Thiếu mã xác nhận. Vui lòng yêu cầu gửi lại email xác nhận trong ứng dụng EnergyUp.',
        })
      );
    }

    const tokenDoc = await VerificationToken.findOne({
      type: 'email_link',
      tokenHash: hashSecret(rawToken),
      expiresAt: { $gt: new Date() },
    });

    if (!tokenDoc || !tokenDoc.userId) {
      if (wantsJson) return res.status(400).json({ error: 'Verification link is invalid or expired' });
      return res.status(400).send(
        renderVerifyHtml({
          ok: false,
          title: 'Liên kết đã hết hạn',
          message: 'Liên kết xác nhận không hợp lệ hoặc đã hết hạn. Vui lòng mở ứng dụng EnergyUp để gửi lại liên kết mới.',
        })
      );
    }

    const user = await User.findByIdAndUpdate(
      tokenDoc.userId,
      { $set: { emailVerified: true } },
      { new: true }
    );
    await VerificationToken.deleteMany({ type: 'email_link', target: tokenDoc.target });

    if (!user) {
      if (wantsJson) return res.status(404).json({ error: 'User not found' });
      return res.status(404).send(
        renderVerifyHtml({
          ok: false,
          title: 'Không tìm thấy tài khoản',
          message: 'Tài khoản liên kết với email này không còn tồn tại.',
        })
      );
    }

    if (wantsJson) {
      return res.json({ verified: true, email: user.email });
    }

    return res.send(
      renderVerifyHtml({
        ok: true,
        title: 'Xác nhận email thành công!',
        message: `Email ${user.email} đã được xác thực. Bạn có thể quay lại ứng dụng EnergyUp và đăng nhập ngay bây giờ.`,
      })
    );
  } catch (err) {
    return next(err);
  }
});

// POST /api/auth/resend-verification
router.post('/resend-verification', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    if (!EMAIL_RE.test(email)) {
      return res.status(400).json({ error: 'Invalid email address' });
    }

    const user = await User.findOne({ email });
    if (!user) {
      return res.status(404).json({ error: 'No account found with this email' });
    }
    if (user.emailVerified) {
      return res.status(200).json({
        requiresEmailVerification: false,
        email: user.email,
        message: 'Email is already verified. You can sign in now.',
      });
    }

    const delivery = await issueEmailVerification(req, user);
    return res.json({
      requiresEmailVerification: true,
      email: user.email,
      delivery: delivery.delivery,
      message: 'Verification email resent.',
      ...(process.env.NODE_ENV !== 'production' && delivery.devVerificationLink
        ? { devVerificationLink: delivery.devVerificationLink }
        : {}),
    });
  } catch (err) {
    return next(err);
  }
});

// POST /api/auth/login (Username or Email + Password)
router.post('/login', async (req, res, next) => {
  try {
    await ensureDefaultAdmin().catch(() => {});

    const rawId = String(
      req.body.identifier || req.body.username || req.body.email || ''
    ).trim();
    const lowerId = rawId.toLowerCase();
    const password = String(req.body.password || '');

    if (!rawId || !password) {
      return res.status(400).json({ error: 'Username or email and password are required' });
    }

    const exactNameRx = new RegExp(`^${escapeRegex(rawId)}$`, 'i');
    const user = await User.findOne({
      $or: [
        { email: lowerId },
        { usernameLower: lowerId },
        { username: exactNameRx },
        { name: exactNameRx },
      ],
    });
    if (!user || !user.passwordHash) {
      return res.status(401).json({ error: 'Invalid username/email or password' });
    }

    const ok = await bcrypt.compare(password, user.passwordHash);
    if (!ok) {
      return res.status(401).json({ error: 'Invalid username/email or password' });
    }

    if (!user.emailVerified && user.role !== 'admin') {
      return res.status(403).json({
        error: 'Email not verified. Please click the verification link sent to your email.',
        code: 'EMAIL_NOT_VERIFIED',
        email: user.email,
      });
    }

    const token = signToken(user._id);
    return res.json({
      token,
      user: user.toSafeJSON(),
    });
  } catch (err) {
    return next(err);
  }
});

// POST /api/auth/phone/request-otp (Register or Login via SMS OTP)
router.post('/phone/request-otp', async (req, res, next) => {
  try {
    const mode = req.body.mode === 'register' ? 'register' : 'login';
    const phone = normalizePhone(req.body.phone);
    const name = String(req.body.name || '').trim();
    const lang = req.body.lang === 'en' ? 'en' : 'vi';

    if (!phone) {
      return res.status(400).json({
        error: 'Invalid phone number (use e.g. 0912345678 or +84912345678)',
      });
    }

    const existing = await User.findOne({ phone });
    if (mode === 'register') {
      if (!name || name.length < 2) {
        return res.status(400).json({ error: 'Name must be at least 2 characters' });
      }
      if (existing) {
        return res.status(409).json({
          error: 'Phone number is already registered. Please sign in instead.',
        });
      }
    } else if (!existing) {
      return res.status(404).json({
        error: 'No account found with this phone number. Please register first.',
      });
    }

    await VerificationToken.deleteMany({ type: 'phone_otp', target: phone });

    const otp = String(crypto.randomInt(100000, 1000000));
    await VerificationToken.create({
      type: 'phone_otp',
      target: phone,
      userId: existing ? existing._id : null,
      tokenHash: hashSecret(otp),
      pendingName: mode === 'register' ? name : null,
      pendingLang: lang,
      attempts: 0,
      expiresAt: new Date(Date.now() + PHONE_OTP_TTL_MS),
    });

    const delivery = await sendSmsOtp({ to: phone, otp, lang });

    return res.json({
      phone,
      expiresInSeconds: Math.floor(PHONE_OTP_TTL_MS / 1000),
      delivery: delivery.delivery,
      ...(process.env.NODE_ENV !== 'production' && delivery.devOtp
        ? { devOtp: delivery.devOtp }
        : {}),
    });
  } catch (err) {
    return next(err);
  }
});

// POST /api/auth/phone/verify-otp
router.post('/phone/verify-otp', async (req, res, next) => {
  try {
    const phone = normalizePhone(req.body.phone);
    const otp = String(req.body.otp || '').trim();

    if (!phone || !/^\d{6}$/.test(otp)) {
      return res.status(400).json({ error: 'Phone number and 6-digit OTP are required' });
    }

    const tokenDoc = await VerificationToken.findOne({
      type: 'phone_otp',
      target: phone,
      expiresAt: { $gt: new Date() },
    });

    if (!tokenDoc) {
      return res.status(400).json({ error: 'OTP is invalid or has expired' });
    }

    if (tokenDoc.attempts >= MAX_OTP_ATTEMPTS) {
      await VerificationToken.deleteOne({ _id: tokenDoc._id });
      return res.status(429).json({ error: 'Too many failed attempts. Please request a new OTP.' });
    }

    if (tokenDoc.tokenHash !== hashSecret(otp)) {
      await VerificationToken.updateOne({ _id: tokenDoc._id }, { $inc: { attempts: 1 } });
      return res.status(401).json({ error: 'Incorrect OTP code' });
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
        name: tokenDoc.pendingName || 'EnergyUp User',
        phone,
        phoneVerified: true,
        lang: tokenDoc.pendingLang || 'vi',
      });
    }

    await VerificationToken.deleteMany({ type: 'phone_otp', target: phone });

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const token = signToken(user._id);
    return res.json({
      token,
      user: user.toSafeJSON(),
    });
  } catch (err) {
    return next(err);
  }
});

// GET /api/auth/me
router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId);
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    return res.json({ user: user.toSafeJSON() });
  } catch (err) {
    return next(err);
  }
});

// PATCH /api/auth/me
router.patch('/me', requireAuth, async (req, res, next) => {
  try {
    const updates = {};
    const incomingFullName =
      typeof req.body.fullName === 'string' && req.body.fullName.trim().length >= 2
        ? req.body.fullName.trim().slice(0, 80)
        : typeof req.body.name === 'string' && req.body.name.trim().length >= 2
          ? req.body.name.trim().slice(0, 80)
          : null;
    if (incomingFullName) {
      updates.fullName = incomingFullName;
      updates.name = incomingFullName;
    }
    if (typeof req.body.username === 'string' && req.body.username.trim().length >= 2) {
      const cleanUsername = req.body.username.trim().slice(0, 40);
      const cleanLower = cleanUsername.toLowerCase();
      const clash = await User.findOne({
        usernameLower: cleanLower,
        _id: { $ne: req.userId },
      }).lean();
      if (clash) {
        return res.status(409).json({ error: 'Username is already taken' });
      }
      updates.username = cleanUsername;
      updates.usernameLower = cleanLower;
      updates.firstName = cleanUsername;
    } else if (typeof req.body.firstName === 'string') {
      updates.firstName = req.body.firstName.trim().slice(0, 40);
    }
    if (req.body.lang === 'en' || req.body.lang === 'vi') {
      updates.lang = req.body.lang;
    }
    if (
      typeof req.body.avatar === 'string' &&
      (req.body.avatar.trim() === '' ||
        (req.body.avatar.trim().startsWith('data:image/') &&
          req.body.avatar.trim().length <= 800000))
    ) {
      updates.avatar = req.body.avatar.trim();
    }
    if (typeof req.body.shareScore === 'boolean') {
      updates.shareScore = req.body.shareScore;
    }

    const user = await User.findByIdAndUpdate(
      req.userId,
      { $set: updates },
      { new: true }
    );
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }
    return res.json({ user: user.toSafeJSON() });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
