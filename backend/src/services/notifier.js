const nodemailer = require('nodemailer');

/**
 * Normalizes a phone number into E.164 format.
 * Vietnamese local numbers starting with 0 (e.g. 0912345678) become +84912345678.
 */
function normalizePhone(raw) {
  const cleaned = String(raw || '').replace(/[\s\-().]/g, '');
  if (!cleaned) return '';
  if (cleaned.startsWith('+')) {
    return /^\+\d{9,15}$/.test(cleaned) ? cleaned : '';
  }
  if (cleaned.startsWith('0') && /^0\d{9,10}$/.test(cleaned)) {
    return `+84${cleaned.slice(1)}`;
  }
  if (/^84\d{9,10}$/.test(cleaned)) {
    return `+${cleaned}`;
  }
  return '';
}

function hasSmtpConfig() {
  return Boolean(
    process.env.SMTP_HOST &&
      process.env.SMTP_USER &&
      process.env.SMTP_PASS
  );
}

function hasTwilioConfig() {
  return Boolean(
    process.env.TWILIO_ACCOUNT_SID &&
      process.env.TWILIO_AUTH_TOKEN &&
      process.env.TWILIO_FROM_NUMBER
  );
}

async function sendEmailVerificationLink({ to, name, verifyUrl, lang = 'vi' }) {
  const vi = lang !== 'en';
  const subject = vi
    ? 'Xác nhận địa chỉ email — EnergyUp'
    : 'Verify your email — EnergyUp';

  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background:#FAF1E5; padding:32px; color:#3E322A;">
      <div style="max-width:480px; margin:0 auto; background:#FFFBF4; border-radius:20px; padding:28px; border:1px solid #E6BE93;">
        <h2 style="margin:0 0 12px; color:#3E322A;">EnergyUp</h2>
        <p style="font-size:15px; line-height:1.6;">
          ${vi ? `Xin chào <strong>${name}</strong>,` : `Hello <strong>${name}</strong>,`}
        </p>
        <p style="font-size:15px; line-height:1.6;">
          ${
            vi
              ? 'Nhấn vào nút bên dưới để xác nhận email và kích hoạt tài khoản EnergyUp của bạn:'
              : 'Click the button below to verify your email address and activate your EnergyUp account:'
          }
        </p>
        <p style="margin:24px 0; text-align:center;">
          <a href="${verifyUrl}" style="display:inline-block; background:#C2895C; color:#ffffff; text-decoration:none; padding:13px 26px; border-radius:14px; font-weight:600; font-size:15px;">
            ${vi ? 'Xác nhận Email' : 'Verify Email'}
          </a>
        </p>
        <p style="font-size:12.5px; color:#94806B; word-break:break-all;">
          ${vi ? 'Hoặc mở đường dẫn sau:' : 'Or open this link:'}<br/>
          <a href="${verifyUrl}" style="color:#C2895C;">${verifyUrl}</a>
        </p>
        <p style="font-size:12px; color:#94806B; margin-top:20px;">
          ${vi ? 'Đường link có hiệu lực trong 24 giờ.' : 'This link expires in 24 hours.'}
        </p>
      </div>
    </div>
  `;

  if (hasSmtpConfig()) {
    const transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: Number(process.env.SMTP_PORT || 587),
      secure: String(process.env.SMTP_SECURE || 'false') === 'true',
      auth: {
        user: process.env.SMTP_USER,
        pass: process.env.SMTP_PASS,
      },
    });

    await transporter.sendMail({
      from: process.env.SMTP_FROM || process.env.SMTP_USER,
      to,
      subject,
      html,
    });

    return { delivery: 'smtp' };
  }

  console.log('\n================ [EnergyUp EMAIL VERIFICATION] ================');
  console.log(`To:   ${to}`);
  console.log(`Link: ${verifyUrl}`);
  console.log('===============================================================\n');

  return {
    delivery: 'console',
    devVerificationLink: verifyUrl,
  };
}

async function sendSmsOtp({ to, otp, lang = 'vi' }) {
  const vi = lang !== 'en';
  const bodyText = vi
    ? `Ma OTP xac thuc EnergyUp cua ban la: ${otp}. Ma co hieu luc trong 5 phut.`
    : `Your EnergyUp verification code is: ${otp}. It expires in 5 minutes.`;

  if (hasTwilioConfig()) {
    const sid = process.env.TWILIO_ACCOUNT_SID;
    const authToken = process.env.TWILIO_AUTH_TOKEN;
    const from = process.env.TWILIO_FROM_NUMBER;

    const params = new URLSearchParams({
      To: to,
      From: from,
      Body: bodyText,
    });

    const authHeader = Buffer.from(`${sid}:${authToken}`).toString('base64');
    const resp = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`,
      {
        method: 'POST',
        headers: {
          Authorization: `Basic ${authHeader}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: params.toString(),
      }
    );

    if (!resp.ok) {
      const errText = await resp.text();
      throw new Error(`Twilio SMS failed (${resp.status}): ${errText}`);
    }

    return { delivery: 'sms' };
  }

  console.log('\n==================== [EnergyUp SMS OTP] =======================');
  console.log(`To:  ${to}`);
  console.log(`OTP: ${otp} (expires in 5 minutes)`);
  console.log('===============================================================\n');

  return {
    delivery: 'console',
    devOtp: otp,
  };
}

module.exports = {
  normalizePhone,
  sendEmailVerificationLink,
  sendSmsOtp,
};
