require('dotenv').config();

const { createApp, connectDb } = require('./app');

const PORT = process.env.PORT || 4000;

if (!process.env.MONGODB_URI) {
  console.error('Missing MONGODB_URI in environment (.env)');
  process.exit(1);
}
if (!process.env.JWT_SECRET) {
  console.error('Missing JWT_SECRET in environment (.env)');
  process.exit(1);
}

const app = createApp();

async function start() {
  await connectDb();
  console.log('Connected to MongoDB Cloud (Atlas)');
  app.listen(PORT, () => {
    console.log(`EnergyUp API listening on http://localhost:${PORT}`);
  });
}

start().catch((err) => {
  console.error('Failed to start EnergyUp API:', err);
  process.exit(1);
});
