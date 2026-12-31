import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const _keyToken     = 'jwt_token';
  static const _keyExpiresAt = 'jwt_expires_at';
  static const _keyUserId    = 'user_id';
  static const _keyName      = 'user_name';
  static const _keyPhone     = 'user_phone';
  static const _keyEmail     = 'user_email';
  static const _keyRole      = 'user_role';

  /// Extracts the `exp` claim (epoch ms) directly from a JWT token payload.
  static int? _extractJwtExpiryMs(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is Map && payload['exp'] is num) {
        return (payload['exp'] as num).toInt() * 1000;
      }
    } catch (_) {}
    return null;
  }

  /// Saves the JWT session locally so it persists across restarts until its real 30-day expiry.
  static Future<void> saveSession({
    required String token,
    required String userId,
    required String name,
    required String phone,
    required String email,
    required String role,
    int? expiresAtMs,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      throw ArgumentError('Cannot save an empty JWT token');
    }

    final resolvedExpiryMs = _extractJwtExpiryMs(cleanToken) ?? expiresAtMs;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, cleanToken);
    if (resolvedExpiryMs != null && resolvedExpiryMs > 0) {
      await prefs.setInt(_keyExpiresAt, resolvedExpiryMs);
    }
    await prefs.setString(_keyUserId, userId);
    await prefs.setString(_keyName, name);
    await prefs.setString(_keyPhone, phone);
    await prefs.setString(_keyEmail, email);
    await prefs.setString(_keyRole, role);
  }

  /// Returns the saved session only if the stored JWT exists and has not expired.
  /// Automatically clears storage if the token is missing, empty, or expired.
  static Future<Map<String, String>?> getSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = (prefs.getString(_keyToken) ?? '').trim();
    if (token.isEmpty) return null;

    final expiresAtMs = _extractJwtExpiryMs(token) ?? prefs.getInt(_keyExpiresAt);
    if (expiresAtMs != null &&
        DateTime.now().millisecondsSinceEpoch >= expiresAtMs) {
      await clearSession();
      return null;
    }

    return {
      'token': token,
      'expiresAt': (expiresAtMs ?? 0).toString(),
      'userId': prefs.getString(_keyUserId) ?? '',
      'name': prefs.getString(_keyName) ?? '',
      'phone': prefs.getString(_keyPhone) ?? '',
      'email': prefs.getString(_keyEmail) ?? '',
      'role': prefs.getString(_keyRole) ?? '1',
    };
  }

  /// Validates the stored 30-day JWT with the backend when reachable.
  /// Refreshes local user info on 200; clears session on 401; preserves local
  /// valid session when the server is temporarily unreachable.
  static Future<Map<String, String>?> validateSessionWithServer(String baseUrl) async {
    final session = await getSession();
    if (session == null) return null;

    final token = session['token']!;
    try {
      final cleanBase = baseUrl.trim().replaceAll(RegExp(r'\s+'), '').replaceAll(RegExp(r'/+$'), '');
      final res = await http.get(
        Uri.parse('$cleanBase/api/auth/validate-token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map && body['valid'] == true) {
          final updated = <String, String>{
            'token': token,
            'expiresAt': (body['expiresAt'] ?? session['expiresAt'] ?? '0').toString(),
            'userId': (body['userId'] ?? session['userId'] ?? '').toString(),
            'name': (body['name'] ?? session['name'] ?? '').toString(),
            'phone': (body['phone'] ?? session['phone'] ?? '').toString(),
            'email': (body['email'] ?? session['email'] ?? '').toString(),
            'role': (body['role'] ?? session['role'] ?? '1').toString(),
          };
          await saveSession(
            token: token,
            userId: updated['userId']!,
            name: updated['name']!,
            phone: updated['phone']!,
            email: updated['email']!,
            role: updated['role']!,
            expiresAtMs: int.tryParse(updated['expiresAt'] ?? ''),
          );
          return updated;
        }
      } else if (res.statusCode == 401) {
        await clearSession();
        return null;
      }
    } catch (_) {
      // Keep locally valid 30-day session when backend is offline/unreachable.
    }
    return session;
  }

  /// Returns the valid stored JWT token, or null if absent/expired.
  static Future<String?> getToken() async {
    final session = await getSession();
    return session?['token'];
  }

  /// Builds JSON headers including Authorization Bearer token when logged in.
  static Future<Map<String, String>> getAuthHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<String> getSavedName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyName) ?? '';
  }

  static Future<String> getSavedRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRole) ?? '1';
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyExpiresAt);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyName);
    await prefs.remove(_keyPhone);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyRole);
  }
}
