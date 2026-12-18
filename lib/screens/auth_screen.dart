import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/gradient_button.dart';
import '../widgets/paper_background.dart';
import '../widgets/paper_card.dart';

enum _AuthMethod { email, phone }

/// Mandatory Login / Registration screen supporting:
/// 1. Email + Password with email verification link.
/// 2. Phone number with 6-digit SMS OTP.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _isRegister = false;
  _AuthMethod _method = _AuthMethod.email;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  bool _rememberMe = false;

  String? _error;
  String? _infoMessage;
  String? _unverifiedEmail;

  // Email verification pending state
  EmailRegisterResult? _pendingEmailVerification;

  // Phone OTP step state
  PhoneOtpRequestResult? _pendingPhoneOtp;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phoneRe = RegExp(r'^(\+?\d{9,15}|0\d{9,10})$');

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _rememberMe = app.rememberMe;
    if (app.rememberMe) {
      if (app.rememberedMethod == 'phone') {
        _method = _AuthMethod.phone;
      }
      if (app.rememberedIdentifier.isNotEmpty) {
        _emailCtrl.text = app.rememberedIdentifier;
      }
      if (app.rememberedPassword.isNotEmpty) {
        _passwordCtrl.text = app.rememberedPassword;
      }
      if (app.rememberedPhone.isNotEmpty) {
        _phoneCtrl.text = app.rememberedPhone;
      }
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _nameCtrl.dispose();
    _firstNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  void _switchMode(bool register) {
    if (_isRegister == register || _submitting) return;
    setState(() {
      _isRegister = register;
      _error = null;
      _infoMessage = null;
      _unverifiedEmail = null;
      _pendingEmailVerification = null;
      _pendingPhoneOtp = null;
      _otpCtrl.clear();
    });
  }

  void _switchMethod(_AuthMethod method) {
    if (_method == method || _submitting) return;
    setState(() {
      _method = method;
      _error = null;
      _infoMessage = null;
      _unverifiedEmail = null;
      _pendingEmailVerification = null;
      _pendingPhoneOtp = null;
      _otpCtrl.clear();
    });
  }

  String _localizeError(Object err, bool vi) {
    final msg = err is ApiException ? err.message : err.toString();
    final lower = msg.toLowerCase();
    if (err is ApiException && err.code == 'EMAIL_NOT_VERIFIED') {
      return vi
          ? 'Email chưa được xác nhận. Vui lòng mở đường link xác nhận trong hộp thư của bạn.'
          : 'Email not verified yet. Please click the verification link in your inbox.';
    }
    if (lower.contains('invalid email or password') ||
        lower.contains('invalid username/email or password')) {
      return vi
          ? 'Tên người dùng / Email hoặc mật khẩu không đúng.'
          : 'Invalid username/email or password.';
    }
    if (lower.contains('username is already taken')) {
      return vi
          ? 'Tên người dùng (Username) này đã có người sử dụng.'
          : 'This username is already taken.';
    }
    if (lower.contains('email is already registered')) {
      return vi ? 'Email này đã được đăng ký.' : 'This email is already registered.';
    }
    if (lower.contains('phone number is already registered')) {
      return vi
          ? 'Số điện thoại này đã được đăng ký. Vui lòng chuyển sang Đăng nhập.'
          : 'This phone number is already registered. Please sign in instead.';
    }
    if (lower.contains('no account found with this phone')) {
      return vi
          ? 'Chưa có tài khoản với số điện thoại này. Vui lòng chuyển sang Đăng ký.'
          : 'No account found for this phone number. Please register first.';
    }
    if (lower.contains('incorrect otp')) {
      return vi ? 'Mã OTP không chính xác.' : 'Incorrect OTP code.';
    }
    if (lower.contains('otp is invalid or has expired')) {
      return vi
          ? 'Mã OTP không hợp lệ hoặc đã hết hạn. Vui lòng gửi mã mới.'
          : 'OTP is invalid or expired. Please request a new code.';
    }
    if (lower.contains('too many failed attempts')) {
      return vi
          ? 'Nhập sai quá số lần cho phép. Vui lòng yêu cầu mã OTP mới.'
          : 'Too many failed attempts. Please request a new OTP.';
    }
    if (lower.contains('unable to reach server') || lower.contains('timed out')) {
      return vi
          ? 'Chưa thể kết nối máy chủ. Bạn có thể bấm "Vào trải nghiệm nhanh (Khách)" bên dưới để dùng ngay.'
          : 'Unable to reach the server right now. Tap "Continue as Guest" below to try the app immediately.';
    }
    return msg;
  }

  Future<void> _submitEmail() async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;

    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
      _infoMessage = null;
      _unverifiedEmail = null;
    });

    try {
      if (_isRegister) {
        final fullName = _nameCtrl.text.trim();
        final username = _firstNameCtrl.text.trim();
        final result = await app.register(
          name: fullName,
          fullName: fullName,
          username: username,
          firstName: username,
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
        if (!mounted) return;
        if (result.requiresEmailVerification) {
          setState(() {
            _pendingEmailVerification = result;
            _submitting = false;
          });
        }
      } else {
        final identifier = _emailCtrl.text.trim();
        final password = _passwordCtrl.text;
        await app.login(
          email: identifier,
          password: password,
        );
        await app.saveRememberedLogin(
          remember: _rememberMe,
          method: 'email',
          identifier: identifier,
          password: password,
        );
        if (_rememberMe) {
          TextInput.finishAutofillContext();
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _localizeError(e, vi);
        if (e is ApiException && e.code == 'EMAIL_NOT_VERIFIED') {
          _unverifiedEmail = e.email ?? _emailCtrl.text.trim();
        }
        _submitting = false;
      });
    }
  }

  Future<void> _resendEmailLink(String email) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() {
      _submitting = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      final res = await app.resendVerificationEmail(email);
      if (!mounted) return;
      setState(() {
        _pendingEmailVerification = res;
        _unverifiedEmail = null;
        _infoMessage = vi
            ? 'Đã gửi lại đường link xác nhận tới ${res.email}.'
            : 'Verification link resent to ${res.email}.';
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _localizeError(e, vi);
        _submitting = false;
      });
    }
  }

  Future<void> _verifyEmailNowDev(String url) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() {
      _submitting = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      await app.verifyEmailByUrl(url);
      if (!mounted) return;
      final verifiedEmail = _pendingEmailVerification?.email ?? _emailCtrl.text.trim();
      setState(() {
        _pendingEmailVerification = null;
        _isRegister = false;
        _emailCtrl.text = verifiedEmail;
        _infoMessage = vi
            ? 'Email $verifiedEmail đã xác nhận thành công! Nhập mật khẩu để đăng nhập.'
            : 'Email $verifiedEmail verified! Enter your password to sign in.';
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _localizeError(e, vi);
        _submitting = false;
      });
    }
  }

  Future<void> _requestPhoneOtp() async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;

    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      final res = await app.requestPhoneOtp(
        phone: _phoneCtrl.text.trim(),
        isRegister: _isRegister,
        name: _isRegister ? _nameCtrl.text.trim() : null,
      );
      if (!mounted) return;
      setState(() {
        _pendingPhoneOtp = res;
        _otpCtrl.clear();
        _submitting = false;
      });
      _startResendCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _localizeError(e, vi);
        _submitting = false;
      });
    }
  }

  Future<void> _verifyPhoneOtp() async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    final otp = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _error = vi ? 'Vui lòng nhập đủ 6 chữ số mã OTP.' : 'Please enter the 6-digit OTP code.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      await app.verifyPhoneOtp(
        phone: _pendingPhoneOtp!.phone,
        otp: otp,
      );
      await app.saveRememberedLogin(
        remember: _rememberMe,
        method: 'phone',
        phone: _pendingPhoneOtp!.phone,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _localizeError(e, vi);
        _submitting = false;
      });
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppText.sans(size: 14, color: AppColors.muted2),
      prefixIcon: Icon(icon, size: 19, color: AppColors.muted),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.canvas.withValues(alpha: 0.55),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.lavender.withValues(alpha: 0.18)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.lavender.withValues(alpha: 0.2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.lavender, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.pink, width: 1.3),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.pink, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;

    return Scaffold(
      body: PaperBackground(
        tint: const Color(0xFFF4E6D2),
        blob: AppColors.tealSoft,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    const Center(child: BrandLogo(height: 118)),
                    const SizedBox(height: 6),
                    Text(
                      _isRegister
                          ? (vi ? 'Bắt đầu hành trình của bạn' : 'Begin your journey')
                          : (vi ? 'Chào mừng trở lại' : 'Welcome back'),
                      textAlign: TextAlign.center,
                      style: AppText.serif(size: 25, color: AppColors.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vi
                          ? 'Đăng nhập bằng Email hoặc Số điện thoại'
                          : 'Sign in with Email or Phone',
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                        size: 13,
                        color: AppColors.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Top Mode toggle (Login / Register)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.lavender.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Row(
                        children: [
                          _ModeTab(
                            label: vi ? 'Đăng nhập' : 'Sign In',
                            active: !_isRegister,
                            onTap: () => _switchMode(false),
                          ),
                          _ModeTab(
                            label: vi ? 'Đăng ký' : 'Create Account',
                            active: _isRegister,
                            onTap: () => _switchMode(true),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Method selector: Email vs Phone OTP
                    Row(
                      children: [
                        _MethodChip(
                          icon: Icons.mail_outline_rounded,
                          label: vi ? 'Email' : 'Email',
                          active: _method == _AuthMethod.email,
                          onTap: () => _switchMethod(_AuthMethod.email),
                        ),
                        const SizedBox(width: 10),
                        _MethodChip(
                          icon: Icons.phone_android_rounded,
                          label: vi ? 'Số điện thoại (OTP)' : 'Phone (OTP)',
                          active: _method == _AuthMethod.phone,
                          onTap: () => _switchMethod(_AuthMethod.phone),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    PaperCard(
                      padding: const EdgeInsets.all(20),
                      child: _pendingEmailVerification != null
                          ? _buildEmailVerificationPending(vi)
                          : _method == _AuthMethod.email
                              ? _buildEmailForm(vi)
                              : _buildPhoneForm(vi),
                    ),
                    const SizedBox(height: 12),

                    // 1-tap Guest Mode for instant testing on any browser / phone
                    OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => context.read<AppState>().continueAsGuest(),
                      icon: const Icon(
                        Icons.flash_on_rounded,
                        size: 18,
                        color: AppColors.teal,
                      ),
                      label: Text(
                        vi
                            ? 'Vào trải nghiệm nhanh (Khách)'
                            : 'Continue as Guest (Quick Try)',
                        style: AppText.sans(
                          size: 13.5,
                          weight: FontWeight.w600,
                          color: AppColors.teal,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.paper.withValues(alpha: 0.92),
                        side: BorderSide(
                          color: AppColors.teal.withValues(alpha: 0.42),
                          width: 1.3,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailVerificationPending(bool vi) {
    final pending = _pendingEmailVerification!;
    final devLink = pending.devVerificationLink;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.tealSoft.withValues(alpha: 0.35),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.teal.withValues(alpha: 0.45)),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 28,
              color: AppColors.teal,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          vi ? 'Kiểm tra email của bạn' : 'Check your inbox',
          textAlign: TextAlign.center,
          style: AppText.serif(size: 21, color: AppColors.text),
        ),
        const SizedBox(height: 8),
        Text(
          vi
              ? 'Chúng tôi đã gửi đường link xác nhận tới:\n${pending.email}\n\nHãy nhấn vào đường link trong email để kích hoạt tài khoản, sau đó quay lại đăng nhập.'
              : 'We sent a verification link to:\n${pending.email}\n\nClick the link in your email to activate your account, then return here to sign in.',
          textAlign: TextAlign.center,
          style: AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.55),
        ),

        if (devLink != null && devLink.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.goldLight.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vi
                      ? 'Kích hoạt nhanh ngay trên trình duyệt:'
                      : 'Instant in-app email confirmation:',
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  devLink,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(size: 11.5, color: AppColors.textSoft),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _submitting ? null : () => _verifyEmailNowDev(devLink),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.teal,
                      side: const BorderSide(color: AppColors.teal),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.verified_outlined, size: 17),
                    label: Text(
                      vi ? 'Xác nhận Email ngay' : 'Verify Email Now',
                      style: AppText.sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: AppColors.teal,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_infoMessage != null) ...[
          const SizedBox(height: 12),
          _buildInfoBanner(_infoMessage!),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          _buildErrorBanner(_error!, vi),
        ],

        const SizedBox(height: 18),
        GradientButton(
          enabled: !_submitting,
          colors: const [AppColors.lavender, AppColors.lavenderLight],
          onTap: () {
            setState(() {
              _emailCtrl.text = pending.email;
              _pendingEmailVerification = null;
              _isRegister = false;
              _error = null;
              _infoMessage = null;
            });
          },
          child: Center(
            child: Text(
              vi ? 'Đã xác nhận — Đăng nhập ngay' : 'Verified — Sign In Now',
              style: AppText.sans(
                size: 15,
                weight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting ? null : () => _resendEmailLink(pending.email),
          child: Text(
            vi ? 'Gửi lại đường link xác nhận' : 'Resend verification link',
            style: AppText.sans(
              size: 13,
              weight: FontWeight.w600,
              color: AppColors.lavender,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRememberMeRow(bool vi) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _submitting
            ? null
            : () => setState(() => _rememberMe = !_rememberMe),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  key: const Key('remember_account_checkbox'),
                  value: _rememberMe,
                  activeColor: AppColors.lavender,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  side: BorderSide(
                    color: AppColors.muted.withValues(alpha: 0.7),
                    width: 1.5,
                  ),
                  onChanged: _submitting
                      ? null
                      : (val) => setState(() => _rememberMe = val ?? false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  vi
                      ? 'Ghi nhớ tài khoản cho lần đăng nhập sau'
                      : 'Remember account for next sign-in',
                  style: AppText.sans(
                    size: 13,
                    weight: FontWeight.w500,
                    color: AppColors.textSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmailForm(bool vi) {
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          if (_isRegister) ...[
            _fieldLabel(vi ? 'Tên người dùng (Username)' : 'Username'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _firstNameCtrl,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              maxLength: 40,
              style: AppText.sans(size: 15, color: AppColors.text),
              decoration: _fieldDecoration(
                hint: vi
                    ? 'VD: hung (dùng để đăng nhập & hiển thị khi cổ vũ, an ủi)'
                    : 'e.g. alex (used for sign-in & cheer/comfort)',
                icon: Icons.alternate_email_rounded,
              ).copyWith(counterText: ''),
              validator: (val) {
                if (!_isRegister) return null;
                if (val == null || val.trim().length < 2) {
                  return vi
                      ? 'Vui lòng nhập Tên người dùng tối thiểu 2 ký tự.'
                      : 'Please enter a username (min 2 characters).';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _fieldLabel(vi ? 'Họ và tên (Full name)' : 'Full name'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: AppText.sans(size: 15, color: AppColors.text),
              decoration: _fieldDecoration(
                hint: vi ? 'VD: Trần Quang Hưng' : 'e.g. Alex Rivera',
                icon: Icons.person_outline_rounded,
              ),
              validator: (val) {
                if (!_isRegister) return null;
                if (val == null || val.trim().length < 2) {
                  return vi
                      ? 'Vui lòng nhập Họ và tên tối thiểu 2 ký tự.'
                      : 'Please enter your full name (min 2 characters).';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
          ],

          _fieldLabel(
            _isRegister
                ? 'Email'
                : (vi
                    ? 'Tên người dùng (Username) hoặc Email'
                    : 'Username or Email'),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: _isRegister
                ? TextInputType.emailAddress
                : TextInputType.text,
            autocorrect: false,
            autofillHints: _isRegister
                ? const [AutofillHints.email]
                : const [AutofillHints.username, AutofillHints.email],
            textInputAction: TextInputAction.next,
            style: AppText.sans(size: 15, color: AppColors.text),
            decoration: _fieldDecoration(
              hint: _isRegister
                  ? 'you@example.com'
                  : (vi
                      ? 'VD: hung, admin hoặc you@example.com'
                      : 'e.g. alex, admin or you@example.com'),
              icon: _isRegister
                  ? Icons.mail_outline_rounded
                  : Icons.person_outline_rounded,
            ),
            validator: (val) {
              final v = (val ?? '').trim();
              if (_isRegister) {
                if (!_emailRe.hasMatch(v)) {
                  return vi
                      ? 'Vui lòng nhập địa chỉ email hợp lệ.'
                      : 'Please enter a valid email address.';
                }
              } else {
                if (v.length < 2) {
                  return vi
                      ? 'Vui lòng nhập Tên người dùng hoặc Email.'
                      : 'Please enter your Username or Email.';
                }
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          _fieldLabel(vi ? 'Mật khẩu' : 'Password'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            autofillHints: _isRegister
                ? const [AutofillHints.newPassword]
                : const [AutofillHints.password],
            textInputAction:
                _isRegister ? TextInputAction.next : TextInputAction.done,
            onFieldSubmitted: (_) {
              if (!_isRegister && !_submitting) _submitEmail();
            },
            style: AppText.sans(size: 15, color: AppColors.text),
            decoration: _fieldDecoration(
              hint: vi ? 'Ít nhất 6 ký tự' : 'At least 6 characters',
              icon: Icons.lock_outline_rounded,
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                  color: AppColors.muted,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (val) {
              if (val == null || val.length < 6) {
                return vi
                    ? 'Mật khẩu cần ít nhất 6 ký tự.'
                    : 'Password must be at least 6 characters.';
              }
              return null;
            },
          ),

          if (_isRegister) ...[
            const SizedBox(height: 14),
            _fieldLabel(vi ? 'Nhập lại mật khẩu' : 'Confirm password'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!_submitting) _submitEmail();
              },
              style: AppText.sans(size: 15, color: AppColors.text),
              decoration: _fieldDecoration(
                hint: vi ? 'Nhập lại mật khẩu' : 'Re-enter password',
                icon: Icons.lock_reset_rounded,
                suffix: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                    color: AppColors.muted,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (val) {
                if (!_isRegister) return null;
                if (val != _passwordCtrl.text) {
                  return vi
                      ? 'Mật khẩu xác nhận chưa khớp.'
                      : 'Passwords do not match.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            Text(
              vi
                  ? 'Sau khi đăng ký, hệ thống sẽ gửi đường link xác nhận về email của bạn.'
                  : 'After signing up, we will email you a verification link.',
              style: AppText.sans(size: 12, color: AppColors.muted, height: 1.45),
            ),
          ] else
            _buildRememberMeRow(vi),

          if (_infoMessage != null) ...[
            const SizedBox(height: 12),
            _buildInfoBanner(_infoMessage!),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _buildErrorBanner(_error!, vi),
          ],

          const SizedBox(height: 18),
          GradientButton(
            enabled: !_submitting,
            colors: const [AppColors.lavender, AppColors.lavenderLight],
            shadow: [
              BoxShadow(
                color: AppColors.lavender.withValues(alpha: 0.32),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
            onTap: _submitting ? null : _submitEmail,
            child: _submitButtonContent(
              label: _isRegister
                  ? (vi ? 'Đăng ký & Gửi link xác nhận' : 'Register & Send Link')
                  : (vi ? 'Đăng nhập' : 'Sign In'),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildPhoneForm(bool vi) {
    final otpRequested = _pendingPhoneOtp != null;

    if (!otpRequested) {
      return Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isRegister) ...[
              _fieldLabel(vi ? 'Tên người dùng (Username)' : 'Username'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _firstNameCtrl,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                maxLength: 40,
                style: AppText.sans(size: 15, color: AppColors.text),
                decoration: _fieldDecoration(
                  hint: vi ? 'VD: hung' : 'e.g. alex',
                  icon: Icons.alternate_email_rounded,
                ).copyWith(counterText: ''),
                validator: (val) {
                  if (!_isRegister) return null;
                  if (val == null || val.trim().length < 2) {
                    return vi
                        ? 'Vui lòng nhập Tên người dùng tối thiểu 2 ký tự.'
                        : 'Please enter a username (min 2 characters).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _fieldLabel(vi ? 'Họ và tên (Full name)' : 'Full name'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: AppText.sans(size: 15, color: AppColors.text),
                decoration: _fieldDecoration(
                  hint: vi ? 'VD: Trần Quang Hưng' : 'e.g. Alex Rivera',
                  icon: Icons.person_outline_rounded,
                ),
                validator: (val) {
                  if (!_isRegister) return null;
                  if (val == null || val.trim().length < 2) {
                    return vi
                        ? 'Vui lòng nhập Họ và tên tối thiểu 2 ký tự.'
                        : 'Please enter your full name (min 2 characters).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
            ],

            _fieldLabel(vi ? 'Số điện thoại' : 'Phone number'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!_submitting) _requestPhoneOtp();
              },
              style: AppText.sans(size: 15, color: AppColors.text),
              decoration: _fieldDecoration(
                hint: vi ? 'Ví dụ: 0912345678 hoặc +84912345678' : 'e.g. 0912345678 or +84...',
                icon: Icons.phone_outlined,
              ),
              validator: (val) {
                final cleaned = (val ?? '').replaceAll(RegExp(r'[\s\-().]'), '');
                if (!_phoneRe.hasMatch(cleaned)) {
                  return vi
                      ? 'Vui lòng nhập số điện thoại hợp lệ (VD: 0912345678).'
                      : 'Please enter a valid phone number.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            Text(
              vi
                  ? 'Hệ thống sẽ gửi mã OTP gồm 6 chữ số đến số điện thoại của bạn để xác thực.'
                  : 'We will send a 6-digit SMS OTP code to verify your phone number.',
              style: AppText.sans(size: 12, color: AppColors.muted, height: 1.45),
            ),
            if (!_isRegister) _buildRememberMeRow(vi),

            if (_error != null) ...[
              const SizedBox(height: 12),
              _buildErrorBanner(_error!, vi),
            ],

            const SizedBox(height: 18),
            GradientButton(
              enabled: !_submitting,
              colors: const [AppColors.lavender, AppColors.lavenderLight],
              shadow: [
                BoxShadow(
                  color: AppColors.lavender.withValues(alpha: 0.32),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
              onTap: _submitting ? null : _requestPhoneOtp,
              child: _submitButtonContent(
                label: vi ? 'Gửi mã OTP qua SMS' : 'Send SMS OTP',
              ),
            ),
          ],
        ),
      );
    }

    // Step 2: Enter 6-digit OTP
    final pendingOtp = _pendingPhoneOtp!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.tealSoft.withValues(alpha: 0.32),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.sms_outlined, size: 20, color: AppColors.teal),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vi ? 'Nhập mã OTP 6 số' : 'Enter 6-digit OTP',
                    style: AppText.serif(size: 18, color: AppColors.text),
                  ),
                  Text(
                    vi ? 'Đã gửi tới ${pendingOtp.phone}' : 'Sent to ${pendingOtp.phone}',
                    style: AppText.sans(size: 12.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TextField(
          controller: _otpCtrl,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (_) {
            if (!_submitting) _verifyPhoneOtp();
          },
          style: AppText.sans(
            size: 24,
            weight: FontWeight.w700,
            color: AppColors.text,
            letterSpacing: 10,
          ),
          decoration: _fieldDecoration(
            hint: '000000',
            icon: Icons.pin_outlined,
          ).copyWith(counterText: ''),
        ),

        if (pendingOtp.devOtp != null && pendingOtp.devOtp!.isNotEmpty) ...[
          const SizedBox(height: 12),
          InkWell(
            onTap: () => setState(() => _otpCtrl.text = pendingOtp.devOtp!),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.goldLight.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.developer_mode_rounded, size: 17, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      vi
                          ? 'Mã OTP của bạn: ${pendingOtp.devOtp} (chạm để điền nhanh)'
                          : 'Your OTP code: ${pendingOtp.devOtp} (tap to auto-fill)',
                      style: AppText.sans(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (_error != null) ...[
          const SizedBox(height: 12),
          _buildErrorBanner(_error!, vi),
        ],

        const SizedBox(height: 18),
        GradientButton(
          enabled: !_submitting,
          colors: const [AppColors.lavender, AppColors.lavenderLight],
          shadow: [
            BoxShadow(
              color: AppColors.lavender.withValues(alpha: 0.32),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
          onTap: _submitting ? null : _verifyPhoneOtp,
          child: _submitButtonContent(
            label: vi ? 'Xác nhận OTP & Tiếp tục' : 'Verify OTP & Continue',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: _submitting
                  ? null
                  : () => setState(() {
                        _pendingPhoneOtp = null;
                        _otpCtrl.clear();
                        _error = null;
                      }),
              child: Text(
                vi ? 'Đổi số điện thoại' : 'Change phone',
                style: AppText.sans(size: 12.5, color: AppColors.muted),
              ),
            ),
            TextButton(
              onPressed: (_submitting || _resendSeconds > 0)
                  ? null
                  : () async {
                      final app = context.read<AppState>();
                      setState(() {
                        _submitting = true;
                        _error = null;
                      });
                      try {
                        final res = await app.requestPhoneOtp(
                          phone: pendingOtp.phone,
                          isRegister: _isRegister,
                          name: _isRegister ? _nameCtrl.text.trim() : null,
                        );
                        if (!mounted) return;
                        setState(() {
                          _pendingPhoneOtp = res;
                          _submitting = false;
                        });
                        _startResendCooldown();
                      } catch (e) {
                        if (!mounted) return;
                        setState(() {
                          _error = _localizeError(e, vi);
                          _submitting = false;
                        });
                      }
                    },
              child: Text(
                _resendSeconds > 0
                    ? (vi ? 'Gửi lại sau ${_resendSeconds}s' : 'Resend in ${_resendSeconds}s')
                    : (vi ? 'Gửi lại OTP' : 'Resend OTP'),
                style: AppText.sans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: _resendSeconds > 0 ? AppColors.muted2 : AppColors.lavender,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _fieldLabel(String text) => Text(
        text,
        style: AppText.sans(
          size: 12.5,
          weight: FontWeight.w600,
          color: AppColors.textSoft,
        ),
      );

  Widget _submitButtonContent({required String label}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_submitting)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation(Colors.white),
            ),
          )
        else ...[
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(
                size: 15.5,
                weight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
        ],
      ],
    );
  }

  Widget _buildInfoBanner(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tealSoft.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.teal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppText.sans(size: 13, color: AppColors.text, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String text, bool vi) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pinkLight.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.pink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: AppText.sans(size: 13, color: AppColors.text, height: 1.45),
                ),
              ),
            ],
          ),
          if (_unverifiedEmail != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _submitting ? null : () => _resendEmailLink(_unverifiedEmail!),
                child: Text(
                  vi ? 'Gửi lại link xác nhận →' : 'Resend verification link →',
                  style: AppText.sans(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: AppColors.pink,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [AppColors.lavender, AppColors.lavenderLight],
                  )
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.sans(
              size: 14,
              weight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _MethodChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MethodChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.tealSoft.withValues(alpha: 0.34)
                : AppColors.paper.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active
                  ? AppColors.teal.withValues(alpha: 0.6)
                  : AppColors.lavender.withValues(alpha: 0.16),
              width: active ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: active ? AppColors.teal : AppColors.muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 13,
                    weight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active ? AppColors.text : AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
