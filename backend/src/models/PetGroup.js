const mongoose = require('mongoose');

const petGroupSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      default: 'Mầm Nắng',
      trim: true,
      maxlength: 36,
    },
    creatorId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    memberIds: {
      type: [
        {
          type: mongoose.Schema.Types.ObjectId,
          ref: 'User',
        },
      ],
      required: true,
      validate: {
        validator: (arr) => Array.isArray(arr) && arr.length >= 2 && arr.length <= 10,
        message: 'Pet group must have between 2 and 10 members',
      },
      index: true,
    },
    xp: { type: Number, default: 0, min: 0 },
    lastDualFedDate: { type: String, default: '' }, // YYYY-MM-DD
    dualFedDays: { type: Number, default: 0, min: 0 },
    streakDays: { type: Number, default: 0, min: 0 },
    bestStreak: { type: Number, default: 0, min: 0 },
    totalFeedCount: { type: Number, default: 0, min: 0 },
  },
  { timestamps: true }
);

module.exports = mongoose.model('PetGroup', petGroupSchema);
