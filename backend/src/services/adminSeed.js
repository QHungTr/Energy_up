const bcrypt = require('bcryptjs');
const User = require('../models/User');

let seededOnce = false;

function getAdminConfig() {
  const username = String(process.env.ADMIN_USERNAME || 'admin').trim();
  const email = String(process.env.ADMIN_EMAIL || 'admin@energyup.app')
    .trim()
    .toLowerCase();
  const password = String(process.env.ADMIN_PASSWORD || 'Admin@EnergyUp2026');
  const fullName = String(
    process.env.ADMIN_FULL_NAME || 'EnergyUp Administrator'
  ).trim();
  return { username, email, password, fullName };
}

async function ensureDefaultAdmin({ force = false } = {}) {
  if (seededOnce && !force) return null;
  const { username, email, password, fullName } = getAdminConfig();
  const usernameLower = username.toLowerCase();

  let existing = await User.findOne({
    $or: [{ email }, { usernameLower }],
  });

  if (existing) {
    let dirty = false;
    if (existing.role !== 'admin') {
      existing.role = 'admin';
      dirty = true;
    }
    if (!existing.emailVerified) {
      existing.emailVerified = true;
      dirty = true;
    }
    if (!existing.username) {
      existing.username = username;
      existing.usernameLower = usernameLower;
      dirty = true;
    }
    if (!existing.fullName) {
      existing.fullName = existing.name || fullName;
      dirty = true;
    }
    if (dirty) {
      await existing.save();
    }
    seededOnce = true;
    return existing;
  }

  const passwordHash = await bcrypt.hash(password, 10);
  const created = await User.create({
    name: fullName,
    fullName,
    username,
    usernameLower,
    firstName: username,
    email,
    passwordHash,
    emailVerified: true,
    role: 'admin',
    lang: 'vi',
    friendCode: 'EU-ADMIN1',
  });
  seededOnce = true;
  return created;
}

module.exports = { ensureDefaultAdmin, getAdminConfig };
