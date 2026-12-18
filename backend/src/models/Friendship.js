const mongoose = require('mongoose');

const friendshipSchema = new mongoose.Schema(
  {
    pairKey: {
      type: String,
      required: true,
      unique: true,
      index: true,
    },
    requesterId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    recipientId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    status: {
      type: String,
      enum: ['pending', 'accepted'],
      default: 'pending',
      index: true,
    },
    pet: {
      name: { type: String, default: 'Mầm Nắng', trim: true, maxlength: 36 },
      xp: { type: Number, default: 0, min: 0 },
      lastDualFedDate: { type: String, default: '' }, // YYYY-MM-DD
      dualFedDays: { type: Number, default: 0, min: 0 },
      streakDays: { type: Number, default: 0, min: 0 },
      bestStreak: { type: Number, default: 0, min: 0 },
      totalFeedCount: { type: Number, default: 0, min: 0 },
    },
  },
  { timestamps: true }
);

friendshipSchema.statics.makePairKey = function makePairKey(a, b) {
  return [String(a), String(b)].sort().join('_');
};

module.exports = mongoose.model('Friendship', friendshipSchema);
