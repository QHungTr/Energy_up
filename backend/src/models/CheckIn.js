const mongoose = require('mongoose');

const checkInSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    clientId: {
      type: String,
      required: true,
      trim: true,
    },
    date: {
      type: String, // YYYY-MM-DD
      required: true,
    },
    time: {
      type: String, // HH:MM
      required: true,
    },
    timeOfDay: {
      type: String, // Morning | Afternoon | Evening | Night
      required: true,
    },
    emotion: {
      type: String,
      required: true,
    },
    emotionEmoji: {
      type: String,
      default: '',
    },
    score: {
      type: Number,
      required: true,
      min: 0,
      max: 1000,
    },
    triggers: {
      type: [String],
      default: [],
    },
    reflection: {
      type: String,
      default: '',
    },
  },
  { timestamps: true }
);

checkInSchema.index({ userId: 1, clientId: 1 }, { unique: true });

checkInSchema.methods.toClientJSON = function toClientJSON() {
  return {
    id: this.clientId,
    date: this.date,
    time: this.time,
    timeOfDay: this.timeOfDay,
    emotion: this.emotion,
    emotionEmoji: this.emotionEmoji,
    score: this.score,
    triggers: this.triggers,
    reflection: this.reflection,
  };
};

module.exports = mongoose.model('CheckIn', checkInSchema);
