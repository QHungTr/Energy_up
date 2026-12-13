const { createApp, connectDb } = require('../src/app');

const app = createApp();

module.exports = async (req, res) => {
  await connectDb();
  return app(req, res);
};
