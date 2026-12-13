const mongoose = require('mongoose');

const chatTurnSchema = new mongoose.Schema(
  {
    id: { type: String, required: true, trim: true },
    role: { type: String, enum: ['user', 'assistant'], required: true },
    content: { type: String, required: true, trim: true },
    emote: { type: String, default: '' },
    modelMode: { type: String, default: '' },
    timestamp: { type: Date, default: Date.now },
  },
  { _id: false }
);

const chatConversationSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    clientId: { type: String, required: true, trim: true },
    mode: { type: String, enum: ['chibi3d', 'assistant'], default: 'chibi3d' },
    title: { type: String, required: true, trim: true, maxlength: 120 },
    doctorName: { type: String, default: 'Bác sĩ của bạn', trim: true, maxlength: 80 },
    lang: { type: String, enum: ['vi', 'en'], default: 'vi' },
    messages: { type: [chatTurnSchema], default: [] },
    lastMessageAt: { type: Date, default: Date.now, index: true },
  },
  { timestamps: true }
);

chatConversationSchema.index({ userId: 1, clientId: 1 }, { unique: true });
chatConversationSchema.index({ userId: 1, lastMessageAt: -1 });

chatConversationSchema.methods.toClientJSON = function toClientJSON() {
  return {
    id: this.clientId,
    mode: this.mode,
    title: this.title,
    doctorName: this.doctorName || '',
    lang: this.lang || 'vi',
    messages: (this.messages || []).map((m) => ({
      id: m.id,
      role: m.role,
      content: m.content,
      emote: m.emote || '',
      modelMode: m.modelMode || '',
      timestamp: m.timestamp ? new Date(m.timestamp).toISOString() : new Date().toISOString(),
    })),
    createdAt: this.createdAt ? this.createdAt.toISOString() : new Date().toISOString(),
    updatedAt: (this.lastMessageAt || this.updatedAt || new Date()).toISOString(),
  };
};

module.exports = mongoose.model('ChatConversation', chatConversationSchema);
