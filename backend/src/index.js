require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const mongoose = require('mongoose');

const authRoutes = require('./routes/auth');
const friendsRoutes = require('./routes/friends');
const syncRoutes = require('./routes/sync');

const PORT = process.env.PORT || 4000;
const MONGODB_URI = process.env.MONGODB_URI;
const JWT_SECRET = process.env.JWT_SECRET;

if (!MONGODB_URI) {
  console.error('Missing MONGODB_URI in environment (.env)');
  process.exit(1);
}
if (!JWT_SECRET) {
  console.error('Missing JWT_SECRET in environment (.env)');
  process.exit(1);
}

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '2mb' }));

app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    dbState: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
  });
});

app.use('/api/auth', authRoutes);
app.use('/api/friends', friendsRoutes);
app.use('/api', syncRoutes);

// 404 fallback
app.use((_req, res) => {
  res.status(404).json({ error: 'Not found' });
});

// Central error handler
// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  console.error('[EnergyUp API Error]', err);
  if (err && err.code === 11000) {
    return res.status(409).json({ error: 'Duplicate entry' });
  }
  return res.status(500).json({ error: 'Internal server error' });
});

async function start() {
  await mongoose.connect(MONGODB_URI);
  console.log('Connected to MongoDB Cloud (Atlas)');
  app.listen(PORT, () => {
    console.log(`EnergyUp API listening on http://localhost:${PORT}`);
  });
}

start().catch((err) => {
  console.error('Failed to start EnergyUp API:', err);
  process.exit(1);
});
