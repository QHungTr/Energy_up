const mongoose = require('mongoose');

const verificationTokenSchema = new mongoose.Schema(
  {
    type: {
      type: String,
      enum: ['email_link', 'phone_otp'],
      required: true,
    },
    target: {
      type: String, // normalized email or E.164 phone number
      required: true,
      index: true,
    },
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    tokenHash: {
      type: String,
      required: true,
      index: true,
    },
    pendingName: {
      type: String,
      default: null,
    },
    pendingLang: {
      type: String,
      enum: ['vi', 'en'],
      default: 'vi',
    },
    attempts: {
      type: Number,
      default: 0,
    },
    expiresAt: {
      type: Date,
      required: true,
      index: { expireAfterSeconds: 0 }, // MongoDB TTL auto-cleanup
    },
  },
  { timestamps: true }
);

verificationTokenSchema.index({ type: 1, target: 1 });

module.exports = mongoose.model('VerificationToken', verificationTokenSchema);
