const mongoose = require('mongoose');

const friendEncouragementSchema = new mongoose.Schema(
  {
    friendshipId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Friendship',
      required: true,
      index: true,
    },
    senderId: {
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
    kind: {
      type: String,
      enum: ['cheer', 'comfort'],
      default: 'cheer',
    },
    message: {
      type: String,
      required: true,
      trim: true,
      maxlength: 400,
    },
    isAuto: {
      type: Boolean,
      default: false,
    },
    recipientScore: {
      type: Number,
      default: null,
    },
    autoDailyKey: {
      type: String,
      unique: true,
      sparse: true,
    },
  },
  { timestamps: true }
);

friendEncouragementSchema.index({ recipientId: 1, createdAt: -1 });
friendEncouragementSchema.index({ senderId: 1, createdAt: -1 });

module.exports = mongoose.model('FriendEncouragement', friendEncouragementSchema);
