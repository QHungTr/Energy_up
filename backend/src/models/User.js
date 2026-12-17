const mongoose = require('mongoose');

const userSchema = new mongoose.Schema(
  {
    name: {
      type: String,
      required: true,
      trim: true,
      maxlength: 80,
    },
    fullName: {
      type: String,
      default: '',
      trim: true,
      maxlength: 80,
    },
    username: {
      type: String,
      default: '',
      trim: true,
      maxlength: 40,
    },
    usernameLower: {
      type: String,
      unique: true,
      sparse: true,
      lowercase: true,
      trim: true,
      index: true,
    },
    firstName: {
      type: String,
      default: '',
      trim: true,
      maxlength: 40,
    },
    role: {
      type: String,
      enum: ['user', 'admin'],
      default: 'user',
      index: true,
    },
    email: {
      type: String,
      unique: true,
      sparse: true,
      lowercase: true,
      trim: true,
      index: true,
    },
    phone: {
      type: String,
      unique: true,
      sparse: true,
      trim: true,
      index: true,
    },
    passwordHash: {
      type: String,
      default: null,
    },
    emailVerified: {
      type: Boolean,
      default: false,
    },
    phoneVerified: {
      type: Boolean,
      default: false,
    },
    lang: {
      type: String,
      enum: ['vi', 'en'],
      default: 'vi',
    },
    avatar: {
      type: String,
      default: '',
    },
    friendCode: {
      type: String,
      uppercase: true,
      trim: true,
      index: true,
    },
    shareScore: {
      type: Boolean,
      default: true,
    },
  },
  { timestamps: true }
);

userSchema.methods.getFriendCode = function getFriendCode() {
  if (this.friendCode && String(this.friendCode).trim()) {
    return String(this.friendCode).trim().toUpperCase();
  }
  return `EU-${this._id.toString().slice(-6).toUpperCase()}`;
};

userSchema.methods.getUsername = function getUsername() {
  if (this.username && String(this.username).trim()) {
    return String(this.username).trim();
  }
  if (this.firstName && String(this.firstName).trim()) {
    return String(this.firstName).trim();
  }
  return String(this.name || '').trim();
};

userSchema.methods.getFullName = function getFullName() {
  if (this.fullName && String(this.fullName).trim()) {
    return String(this.fullName).trim();
  }
  return String(this.name || '').trim();
};

userSchema.methods.toSafeJSON = function toSafeJSON() {
  return {
    id: this._id.toString(),
    name: this.getFullName(),
    fullName: this.getFullName(),
    username: this.getUsername(),
    firstName: this.firstName || '',
    role: this.role === 'admin' ? 'admin' : 'user',
    email: this.email || null,
    phone: this.phone || null,
    emailVerified: Boolean(this.emailVerified),
    phoneVerified: Boolean(this.phoneVerified),
    lang: this.lang,
    avatar: this.avatar || '',
    friendCode: this.getFriendCode(),
    shareScore: this.shareScore !== false,
    createdAt: this.createdAt ? this.createdAt.toISOString() : null,
  };
};

module.exports = mongoose.model('User', userSchema);
