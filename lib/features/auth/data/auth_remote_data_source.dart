import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/api_utils.dart';
import '../../../core/constants/app_constants.dart';

/// Thin wrapper over the Better Auth endpoints (/api/auth/*).
/// Captures the `set-auth-token` header (bearer plugin) into secure storage.
class AuthRemoteDataSource {
  final ApiClient _api;
  AuthRemoteDataSource(this._api);

  Dio get _dio => _api.dio;

  Future<Map<String, dynamic>> signUpEmail({
    required String name,
    required String email,
    required String password,
    String role = 'VENDOR',
    String? phone,
    String? firstName,
    String? lastName,
    String? dateOfBirth,
  }) async {
    final res = await _dio.post('/api/auth/sign-up/email', data: {
      'name': name,
      'email': email,
      'password': password,
      'role': role,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (firstName != null && firstName.isNotEmpty) 'firstName': firstName,
      if (lastName != null && lastName.isNotEmpty) 'lastName': lastName,
      if (dateOfBirth != null && dateOfBirth.isNotEmpty)
        'dateOfBirth': dateOfBirth,
    });
    _ensureOk(res);
    await _captureToken(res);
    return _asMap(res.data);
  }

  Future<Map<String, dynamic>> signInEmail({
    required String email,
    required String password,
  }) async {
    final res = await _dio
        .post('/api/auth/sign-in/email', data: {'email': email, 'password': password});
    _ensureOk(res);
    final data = _asMap(res.data);
    // Accounts with 2FA enabled get a challenge instead of a session — the
    // caller must complete /two-factor/verify-totp before a token is issued.
    if (data['twoFactorRedirect'] == true) return data;
    await _captureTokenOrThrow(res);
    return data;
  }

  /// Begin enabling 2FA — returns { totpURI, backupCodes }. 2FA is not active
  /// until a TOTP code is confirmed via [verifyTotp].
  Future<Map<String, dynamic>> enableTwoFactor(String password) async {
    final res = await _dio
        .post('/api/auth/two-factor/enable', data: {'password': password});
    _ensureOk(res);
    return _asMap(res.data);
  }

  /// Verify a TOTP code — completes enabling 2FA (when authenticated) or the
  /// sign-in challenge (issuing a session token, captured best-effort).
  Future<void> verifyTotp(String code) async {
    final res = await _dio
        .post('/api/auth/two-factor/verify-totp', data: {'code': code});
    _ensureOk(res);
    await _captureToken(res);
  }

  Future<void> disableTwoFactor(String password) async {
    final res = await _dio
        .post('/api/auth/two-factor/disable', data: {'password': password});
    _ensureOk(res);
  }

  Future<bool> isTwoFactorEnabled() async {
    final res = await _dio.get('/users/me');
    _ensureOk(res);
    final data = _asMap(res.data);
    return data['twoFactorEnabled'] == true;
  }

  /// Starts the Google OAuth flow (redirects the browser to Google).
  Future<void> signInWithGoogle() => _startOAuth('google');

  /// Starts the Sign in with Apple flow (redirects the browser to Apple).
  Future<void> signInWithApple() => _startOAuth('apple');

  /// Launches a social sign-in via the API's web-relay flow.
  ///
  /// Initiated as a top-level navigation to /oauth/start (NOT an XHR) so Better
  /// Auth's OAuth state cookie is set first-party — otherwise the callback fails
  /// with state_mismatch. After consent, the token relay returns to [redirect]
  /// with a bearer token: the web app origin, or the vendor app's deep link on
  /// native.
  Future<void> _startOAuth(String provider) async {
    final appTarget =
        kIsWeb ? Uri.base.origin : '${AppConstants.oauthScheme}://auth';
    final startUrl =
        '${AppConstants.apiBaseUrl}/oauth/start?provider=$provider&intent=vendor&redirect=${Uri.encodeComponent(appTarget)}';
    await launchUrl(
      Uri.parse(startUrl),
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: '_self',
    );
  }

  Future<Map<String, dynamic>?> getSession() async {
    final res = await _dio.get('/api/auth/get-session');
    // Bearer plugin returns a fresh token on any authenticated response —
    // capture it so an OAuth/cookie session upgrades to a stored bearer token.
    await _captureToken(res);
    if (res.statusCode == 200 && res.data is Map) return _asMap(res.data);
    return null;
  }

  /// Full profile (role + vendorProfile + clientProfile) for role-separation
  /// gating. Also refreshes the bearer token via the plugin's response header.
  Future<Map<String, dynamic>?> me() async {
    final res = await _dio.get('/users/me');
    await _captureToken(res);
    if (res.statusCode == 200 && res.data is Map) return _asMap(res.data);
    return null;
  }

  Future<void> sendOtp({required String email, String type = 'email-verification'}) async {
    final res = await _dio.post('/api/auth/email-otp/send-verification-otp',
        data: {'email': email, 'type': type});
    _ensureOk(res);
  }

  Future<Map<String, dynamic>> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final res = await _dio
        .post('/api/auth/email-otp/verify-email', data: {'email': email, 'otp': otp});
    _ensureOk(res);
    // verify-email only confirms the address; the session + bearer token were
    // already established at sign-up (autoSignIn). Capture best-effort — don't
    // demand a token here, or a verify with no fresh token wrongly errors with
    // "couldn't establish a secure session".
    await _captureToken(res);
    return _asMap(res.data);
  }

  Future<void> resetPasswordOtp({
    required String email,
    required String otp,
    required String password,
  }) async {
    final res = await _dio.post('/api/auth/email-otp/reset-password',
        data: {'email': email, 'otp': otp, 'password': password});
    _ensureOk(res);
  }

  /// Change the signed-in user's password via Better Auth. Requires the current
  /// password; revokes other sessions on success.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final res = await _dio.post('/api/auth/change-password', data: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      'revokeOtherSessions': true,
    });
    _ensureOk(res);
  }

  /// Permanently delete (anonymize) the account server-side, then clear the
  /// local session so the app returns to a signed-out state.
  Future<void> deleteAccount() async {
    final res = await _dio.delete('/users/me');
    _ensureOk(res);
    await _api.tokenStore.clear();
  }

  /// Reversibly deactivate the account (paused + signed out; reactivates on the
  /// next sign-in). Clears the local session.
  Future<void> deactivateAccount() async {
    final res = await _dio.post('/users/me/deactivate');
    _ensureOk(res);
    await _api.tokenStore.clear();
  }

  /// Current notification preferences (free-form JSON stored on the user).
  Future<Map<String, dynamic>> getNotificationPrefs() async {
    final res = await _dio.get('/users/me');
    _ensureOk(res);
    final data = res.data;
    final prefs = data is Map ? data['notificationPrefs'] : null;
    return prefs is Map ? Map<String, dynamic>.from(prefs) : <String, dynamic>{};
  }

  Future<void> updateNotificationPrefs(Map<String, dynamic> prefs) async {
    final res = await _dio.patch('/users/me/notification-prefs', data: prefs);
    _ensureOk(res);
  }

  Future<void> signOut() async {
    try {
      await _dio.post('/api/auth/sign-out');
    } catch (_) {
      // ignore — clear the local token regardless
    }
    await _api.tokenStore.clear();
  }

  /// Update the account/user record (phone, dateOfBirth, name, …) via PATCH /users/me.
  Future<Map<String, dynamic>> updateUser(Map<String, dynamic> data) async {
    final res = await _dio.patch('/users/me', data: data);
    _ensureOk(res);
    return _asMap(res.data);
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  /// Saves the bearer token from the `set-auth-token` header if present.
  /// Returns true when a token was captured. Best-effort (never throws) — used
  /// on sign-up, where the session is established later at OTP verification.
  Future<bool> _captureToken(Response res) async {
    final token = res.headers.value('set-auth-token');
    if (token != null && token.isNotEmpty) {
      await _api.tokenStore.save(token);
      return true;
    }
    return false;
  }

  /// Like [_captureToken] but REQUIRES a token — the app authenticates purely by
  /// bearer token, so a sign-in/verify that yields no token leaves every
  /// subsequent request unauthenticated ("Unauthorised" everywhere). This most
  /// often means the `set-auth-token` response header wasn't readable (a web
  /// CORS `Access-Control-Expose-Headers` / trusted-origin misconfiguration).
  /// Failing loudly here beats a silent "logged-in but tokenless" session.
  Future<void> _captureTokenOrThrow(Response res) async {
    if (await _captureToken(res)) return;
    await _api.tokenStore.clear();
    throw Exception(
      "Signed in, but we couldn't establish a secure session. "
      'Please try again, and if it persists contact support.',
    );
  }

  Map<String, dynamic> _asMap(dynamic data) =>
      data is Map<String, dynamic> ? data : <String, dynamic>{};

  void _ensureOk(Response res) {
    final code = res.statusCode ?? 0;
    if (code >= 200 && code < 300) return;
    final data = res.data;
    final msg = (data is Map && data['message'] != null)
        ? data['message'].toString()
        : 'Request failed ($code)';
    throw ApiException(friendlyApiMessage(msg, code), statusCode: code);
  }
}
