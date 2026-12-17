import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

/// ============================================================
/// AUTH SERVICE — AUTENTIKASI SUPABASE UNTUK MAMPIR APP
/// ============================================================
/// Semua komunikasi dengan Supabase Auth REST API:
/// - Sign Up, Sign In, Lupa Sandi (OTP), Reset Password
/// ============================================================
class AuthResult {
  final bool success;
  final bool requiresEmailConfirmation;
  final bool alreadyRegistered;
  final bool rateLimited;
  final int? retryAfterSeconds;
  final String? errorCode;
  final String? message;
  final String? accessToken;
  final String? userName;
  final String? userEmail;
  final String? otpCode;

  const AuthResult({
    required this.success,
    this.requiresEmailConfirmation = false,
    this.alreadyRegistered = false,
    this.rateLimited = false,
    this.retryAfterSeconds,
    this.errorCode,
    this.message,
    this.accessToken,
    this.userName,
    this.userEmail,
    this.otpCode,
  });
}

class AuthService {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final http.Client _client;

  AuthService({http.Client? client}) : _client = client ?? http.Client();

  static Map<String, dynamic> _parseJsonBody(String rawBody) {
    if (rawBody.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static String? _extractErrorCode(Map<String, dynamic> body) {
    final code = body['error_code'] ?? body['code'];
    return code is String && code.trim().isNotEmpty ? code.trim() : null;
  }

  static String? _extractRawMessage(Map<String, dynamic> body) {
    for (final key in ['msg', 'message', 'error_description', 'error']) {
      final value = body[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static int _parseRetryAfter(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'retry-after') {
        final parsed = int.tryParse(entry.value.trim());
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return 60;
  }

  /// Penerjemah terpusat galat Supabase Auth ke Bahasa Indonesia yang ramah & jelas
  static String translateAuthError(
    String? rawError, {
    int? statusCode,
    String? errorCode,
  }) {
    final code = (errorCode ?? '').trim().toLowerCase();
    final lower = (rawError ?? '').trim().toLowerCase();

    if (statusCode == 429 ||
        code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        lower.contains('over_email_send_rate_limit') ||
        lower.contains('email rate limit') ||
        lower.contains('rate limit') ||
        lower.contains('too many requests') ||
        lower.contains('for security purposes')) {
      return 'Terlalu banyak percobaan dalam waktu singkat. Silakan tunggu beberapa menit lalu coba lagi, atau lanjutkan sebagai tamu.';
    }

    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        lower.contains('user already registered') ||
        lower.contains('already been registered') ||
        lower.contains('already registered')) {
      return 'Email sudah terdaftar, silakan masuk.';
    }

    if (rawError == null || rawError.trim().isEmpty) {
      return 'Terjadi kendala pada sistem. Silakan coba kembali.';
    }

    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_grant')) {
      return 'Email atau kata sandi salah. Silakan periksa kembali.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email kamu belum dikonfirmasi. Silakan buka email kamu dan klik tautan verifikasi sebelum masuk.';
    }
    if (lower.contains('password should be at least 6 characters') ||
        code == 'weak_password') {
      return 'Kata sandi harus terdiri dari minimal 6 karakter.';
    }
    if (lower.contains('signup requires a valid password')) {
      return 'Pendaftaran memerlukan kata sandi yang valid.';
    }
    if (code == 'signup_disabled' || lower.contains('signups not allowed')) {
      return 'Pendaftaran akun baru sementara dinonaktifkan.';
    }
    if (lower.contains('unable to validate email address') ||
        lower.contains('invalid email') ||
        code == 'email_address_invalid') {
      return 'Format alamat email tidak valid.';
    }
    if (lower.contains('user not found')) {
      return 'Akun dengan email ini tidak ditemukan.';
    }
    if (lower.contains('token has expired') ||
        lower.contains('otp_expired') ||
        lower.contains('invalid token')) {
      return 'Kode OTP verifikasi telah kedaluwarsa atau tidak valid.';
    }
    if (lower.contains('network') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('clientexception')) {
      return 'Gagal terhubung ke server. Periksa koneksi internet Anda.';
    }
    if (lower.contains('bad request')) {
      return 'Permintaan tidak valid. Silakan periksa kembali data Anda.';
    }
    if (lower.contains('unauthorized')) {
      return 'Akses tidak diizinkan. Silakan masuk kembali.';
    }
    if (lower.contains('server error') || lower.contains('internal')) {
      return 'Terjadi kesalahan pada server. Silakan coba beberapa saat lagi.';
    }

    // Jika pesan tidak dikenal dan berbahasa Inggris, kembalikan pesan Indonesia
    if (RegExp(r'^[a-zA-Z0-9\s\-_.,:;!?"\(\)]+$').hasMatch(rawError.trim())) {
      return 'Terjadi kendala pada akun atau sistem. Silakan coba beberapa saat lagi.';
    }

    return rawError;
  }

  static String get _baseUrl {
    final raw = ApiConfig.supabaseUrl.trim();
    final clean = raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
    return '$clean/auth/v1';
  }

  static final Map<String, String> _headers = {
    'apikey': ApiConfig.supabaseAnonKey,
    'Content-Type': 'application/json',
  };

  /// Menghasilkan URL autorisasi Google OAuth resmi via Supabase Auth
  static String getGoogleOAuthUrl({required String redirectUrl}) {
    return '$_baseUrl/authorize?provider=google&redirect_to=${Uri.encodeComponent(redirectUrl)}';
  }

  // ==================== SIGN UP ====================
  /// Daftar akun baru dengan email & password.
  /// Mengembalikan [AuthResult] dengan status dan pesan.
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();

    if (cleanName.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'Nama lengkap tidak boleh kosong.',
      );
    }
    if (!_emailRegex.hasMatch(cleanEmail)) {
      return const AuthResult(
        success: false,
        message: 'Format alamat email tidak valid.',
      );
    }
    if (password.length < 6) {
      return const AuthResult(
        success: false,
        message: 'Kata sandi harus terdiri dari minimal 6 karakter.',
      );
    }

    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/signup'),
            headers: _headers,
            body: jsonEncode({
              'email': cleanEmail,
              'password': password,
              'data': {'name': cleanName, 'full_name': cleanName},
            }),
          )
          .timeout(const Duration(seconds: 15));

      final body = _parseJsonBody(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final user =
            (body['user'] as Map<String, dynamic>?) ??
            (body.containsKey('id') ? body : null);
        final session = body['session'] as Map<String, dynamic>?;
        final topToken = body['access_token'] as String?;
        final sessionToken = session?['access_token'] as String?;
        final accessToken = (topToken != null && topToken.isNotEmpty)
            ? topToken
            : sessionToken;
        final hasSession = accessToken != null && accessToken.isNotEmpty;

        // Supabase menyembunyikan email terdaftar di endpoint /signup publik
        // dengan mengembalikan user bertipe identities kosong dan tanpa session.
        final identities = user?['identities'];
        if (!hasSession && identities is List && identities.isEmpty) {
          return AuthResult(
            success: false,
            alreadyRegistered: true,
            errorCode: 'user_already_exists',
            userEmail: cleanEmail,
            message: 'Email sudah terdaftar, silakan masuk.',
          );
        }

        final meta = user?['user_metadata'] as Map<String, dynamic>?;
        final resolvedName =
            meta?['name'] as String? ?? meta?['full_name'] as String? ?? cleanName;

        if (hasSession) {
          return AuthResult(
            success: true,
            requiresEmailConfirmation: false,
            accessToken: accessToken,
            userName: resolvedName,
            userEmail: cleanEmail,
            message: 'Akun berhasil dibuat! Selamat datang, $resolvedName.',
          );
        }

        return AuthResult(
          success: true,
          requiresEmailConfirmation: true,
          message:
              'Pendaftaran berhasil! Kami telah mengirimkan tautan konfirmasi ke $cleanEmail. Silakan periksa kotak masuk atau spam email Anda dan klik konfirmasi sebelum masuk.',
          userName: resolvedName,
          userEmail: cleanEmail,
        );
      } else {
        final errorCode = _extractErrorCode(body);
        final rawMsg = _extractRawMessage(body);
        final lowerCode = (errorCode ?? '').toLowerCase();
        final lowerMsg = (rawMsg ?? '').toLowerCase();

        final isRateLimited =
            response.statusCode == 429 ||
            lowerCode == 'over_email_send_rate_limit' ||
            lowerCode == 'over_request_rate_limit' ||
            lowerMsg.contains('over_email_send_rate_limit') ||
            lowerMsg.contains('rate limit') ||
            lowerMsg.contains('too many requests');

        if (isRateLimited) {
          return AuthResult(
            success: false,
            rateLimited: true,
            retryAfterSeconds: _parseRetryAfter(response.headers),
            errorCode: errorCode,
            userEmail: cleanEmail,
            message: translateAuthError(
              rawMsg,
              statusCode: response.statusCode,
              errorCode: errorCode,
            ),
          );
        }

        final isAlreadyRegistered =
            lowerCode == 'user_already_exists' ||
            lowerCode == 'email_exists' ||
            lowerMsg.contains('already registered') ||
            lowerMsg.contains('already been registered') ||
            lowerMsg.contains('already exists');

        if (isAlreadyRegistered) {
          return AuthResult(
            success: false,
            alreadyRegistered: true,
            errorCode: errorCode,
            userEmail: cleanEmail,
            message: 'Email sudah terdaftar, silakan masuk.',
          );
        }

        return AuthResult(
          success: false,
          errorCode: errorCode,
          userEmail: cleanEmail,
          message: translateAuthError(
            rawMsg,
            statusCode: response.statusCode,
            errorCode: errorCode,
          ),
        );
      }
    } catch (e) {
      return const AuthResult(
        success: false,
        message: 'Koneksi gagal. Periksa sambungan internet kamu.',
      );
    }
  }

  // ==================== SIGN IN ====================
  /// Login dengan email & password ke Supabase.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!_emailRegex.hasMatch(cleanEmail)) {
      return const AuthResult(
        success: false,
        message: 'Format alamat email tidak valid.',
      );
    }
    if (password.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'Kata sandi wajib diisi.',
      );
    }

    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/token?grant_type=password'),
            headers: _headers,
            body: jsonEncode({'email': cleanEmail, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      final body = _parseJsonBody(response.body);

      if (response.statusCode == 200) {
        final user =
            (body['user'] as Map<String, dynamic>?) ??
            (body.containsKey('id') ? body : null);
        final meta = user?['user_metadata'] as Map<String, dynamic>?;
        final resolvedName =
            meta?['name'] as String? ??
            meta?['full_name'] as String? ??
            cleanEmail.split('@').first;
        return AuthResult(
          success: true,
          accessToken: body['access_token'] as String?,
          userName: resolvedName,
          userEmail: cleanEmail,
        );
      } else {
        final errorCode = _extractErrorCode(body);
        final rawMsg = _extractRawMessage(body);
        final isRateLimited =
            response.statusCode == 429 ||
            (errorCode ?? '').toLowerCase() == 'over_email_send_rate_limit' ||
            (errorCode ?? '').toLowerCase() == 'over_request_rate_limit';
        return AuthResult(
          success: false,
          rateLimited: isRateLimited,
          retryAfterSeconds: isRateLimited ? _parseRetryAfter(response.headers) : null,
          errorCode: errorCode,
          userEmail: cleanEmail,
          message: translateAuthError(
            rawMsg,
            statusCode: response.statusCode,
            errorCode: errorCode,
          ),
        );
      }
    } catch (e) {
      return const AuthResult(
        success: false,
        message: 'Koneksi gagal. Periksa sambungan internet kamu.',
      );
    }
  }

  // ==================== LUPA SANDI: KIRIM OTP ====================
  /// Mengirimkan kode OTP reset sandi ke email pengguna via Supabase Auth.
  Future<AuthResult> sendPasswordResetOtp(String email) async {
    final cleanEmail = email.trim().toLowerCase();

    try {
      final response = await _client
          .post(
            Uri.parse('$_baseUrl/recover'),
            headers: _headers,
            body: jsonEncode({'email': cleanEmail}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return AuthResult(
          success: true,
          message:
              'Kode verifikasi telah dikirim ke $email! Silakan periksa kotak masuk atau spam email Anda.',
        );
      } else {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final rawMsg =
            body['msg'] as String? ??
            body['message'] as String? ??
            body['error_description'] as String?;
        return AuthResult(
          success: false,
          message: translateAuthError(rawMsg),
        );
      }
    } catch (_) {
      return const AuthResult(
        success: false,
        message: 'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  // ==================== VERIFIKASI OTP & RESET SANDI ====================
  /// Memverifikasi kode OTP ke Supabase dan mengubah kata sandi baru.
  Future<AuthResult> verifyOtpAndResetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanToken = token.trim();

    try {
      final verifyResponse = await _client
          .post(
            Uri.parse('$_baseUrl/verify'),
            headers: _headers,
            body: jsonEncode({
              'type': 'recovery',
              'email': cleanEmail,
              'token': cleanToken,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (verifyResponse.statusCode == 200) {
        final verifyBody =
            jsonDecode(verifyResponse.body) as Map<String, dynamic>;
        final accessToken = verifyBody['access_token'] as String?;

        if (accessToken != null && accessToken.isNotEmpty) {
          final updateResponse = await _client
              .put(
                Uri.parse('$_baseUrl/user'),
                headers: {
                  'apikey': ApiConfig.supabaseAnonKey,
                  'Authorization': 'Bearer $accessToken',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({'password': newPassword}),
              )
              .timeout(const Duration(seconds: 15));

          if (updateResponse.statusCode == 200) {
            return const AuthResult(
              success: true,
              message:
                  'Kata sandi berhasil diubah! Silakan masuk dengan kata sandi baru.',
            );
          } else {
            final updateBody =
                jsonDecode(updateResponse.body) as Map<String, dynamic>;
            final rawMsg =
                updateBody['msg'] as String? ??
                updateBody['message'] as String? ??
                updateBody['error_description'] as String?;
            return AuthResult(
              success: false,
              message: translateAuthError(rawMsg),
            );
          }
        } else {
          return const AuthResult(
            success: false,
            message: 'Sesi verifikasi tidak valid. Silakan coba kembali.',
          );
        }
      } else {
        final verifyBody =
            jsonDecode(verifyResponse.body) as Map<String, dynamic>;
        final rawMsg =
            verifyBody['msg'] as String? ??
            verifyBody['message'] as String? ??
            verifyBody['error_description'] as String?;
        return AuthResult(
          success: false,
          message: translateAuthError(rawMsg),
        );
      }
    } catch (_) {
      return const AuthResult(
        success: false,
        message:
            'Koneksi gagal saat memverifikasi sandi. Periksa sambungan internet kamu.',
      );
    }
  }
}
