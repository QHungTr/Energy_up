const mongoose = require('mongoose');

const dailyReflectionSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    date: {
      type: String, // YYYY-MM-DD
      required: true,
    },
    text: {
      type: String,
      required: true,
    },
  },
  { timestamps: true }
);

dailyReflectionSchema.index({ userId: 1, date: 1 }, { unique: true });

module.exports = mongoose.model('DailyReflection', dailyReflectionSchema);
