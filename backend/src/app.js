const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const mongoose = require('mongoose');

const authRoutes = require('./routes/auth');
const friendsRoutes = require('./routes/friends');
const syncRoutes = require('./routes/sync');

let connectPromise = null;

async function connectDb() {
  if (mongoose.connection.readyState === 1) {
    return mongoose;
  }
  const uri = process.env.MONGODB_URI;
  if (!uri) {
    throw new Error('Missing MONGODB_URI environment variable');
  }
  if (!connectPromise) {
    connectPromise = mongoose
      .connect(uri, { serverSelectionTimeoutMS: 8000 })
      .catch((err) => {
        connectPromise = null;
        throw err;
      });
  }
  return connectPromise;
}

function createApp() {
  const app = express();

  app.use(helmet());
  app.use(cors());
  app.use(express.json({ limit: '2mb' }));

  const healthHandler = (_req, res) => {
    res.json({
      ok: true,
      dbState:
        mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
      features: ['friends', 'avatar', 'shareScore', 'pet', 'petGroups', 'encouragements'],
    });
  };

  app.get('/health', healthHandler);
  app.get('/api/health', healthHandler);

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

  return app;
}

module.exports = { createApp, connectDb };
