# EnergyUp Backend (Node.js + Express + MongoDB Cloud / Atlas)

Backend REST API phục vụ xác thực người dùng bằng **Email (xác nhận qua đường link)** hoặc **Số điện thoại (mã OTP SMS 6 số)**, cấp JWT token và đồng bộ dữ liệu check-in / nhật ký cuối ngày lên **MongoDB Atlas (Mongo Cloud)**.

## 1. Cấu hình và chạy local

```bash
cd backend
cp .env.example .env
# Điền MONGODB_URI + JWT_SECRET (và tùy chọn SMTP / Twilio để gửi email & SMS thật)
npm install
npm start
```

- **Chế độ Dev (chưa cấu hình SMTP / Twilio)**: Server tự in link xác nhận Email & mã OTP 6 số ra terminal, đồng thời trả về `devVerificationLink` / `devOtp` để test ngay trên Flutter Emulator.
- **Chế độ Production (gửi thật)**:
  - **Email**: Điền `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` (ví dụ Gmail App Password) và `APP_BASE_URL`.
  - **SMS OTP**: Điền `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_FROM_NUMBER`.

## 2. Endpoints chính

| Method | Path | Mô tả |
|---|---|---|
| `GET` | `/health` | Kiểm tra trạng thái server & kết nối MongoDB |
| `POST` | `/api/auth/register` | Đăng ký bằng Email + mật khẩu → gửi đường link xác nhận email |
| `GET` | `/api/auth/verify-email?token=...` | Xác nhận email từ đường link |
| `POST` | `/api/auth/resend-verification` | Gửi lại đường link xác nhận email |
| `POST` | `/api/auth/login` | Đăng nhập bằng Email + mật khẩu (yêu cầu email đã xác nhận) |
| `POST` | `/api/auth/phone/request-otp` | Gửi mã OTP 6 số về SĐT (`mode`: `login` hoặc `register`) |
| `POST` | `/api/auth/phone/verify-otp` | Xác nhận OTP 6 số → đăng ký/đăng nhập & trả về JWT token |
| `GET` | `/api/auth/me` | Lấy thông tin tài khoản hiện tại (Bearer token) |
| `PATCH` | `/api/auth/me` | Cập nhật `name` / `lang` |
| `GET` | `/api/data` | Lấy toàn bộ `checkIns` và `dailyReflections` của user |
| `POST` | `/api/check-ins` | Lưu/cập nhật 1 bản ghi check-in lên MongoDB |
| `PUT` | `/api/daily-reflections/:date` | Lưu chiêm nghiệm cuối ngày (`YYYY-MM-DD`) |
| `POST` | `/api/sync` | Gộp & đồng bộ 2 chiều dữ liệu local ↔ MongoDB Cloud |
