import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DhanAuthService {
  static const _tokenKey = 'dhan_access_token';
  static const _clientIdKey = 'dhan_client_id';
  static const _nameKey = 'dhan_user_name';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static Future<bool> isConnected() async {
    final token = await _storage.read(key: _tokenKey);
    return token != null && token.isNotEmpty;
  }

  static Future<String?> getAccessToken() => _storage.read(key: _tokenKey);
  static Future<String?> getClientId() => _storage.read(key: _clientIdKey);
  static Future<String?> getUserName() => _storage.read(key: _nameKey);

  static Future<void> saveSession({
    required String accessToken,
    String? clientId,
    String? userName,
  }) async {
    await _storage.write(key: _tokenKey, value: accessToken);
    if (clientId != null && clientId.isNotEmpty) {
      await _storage.write(key: _clientIdKey, value: clientId);
    }
    if (userName != null && userName.isNotEmpty) {
      await _storage.write(key: _nameKey, value: userName);
    }
  }

  static Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _clientIdKey);
    await _storage.delete(key: _nameKey);
  }

  // Parse the JSON payload returned by WebView JS injection.
  // Returns {token, clientId, userName} — any may be null.
  static Map<String, String?> parseJsPayload(Map<String, dynamic> payload) {
    String? token = payload['token']?.toString();

    // Try to decode clientId + name from JWT payload section
    String? clientId;
    String? userName;
    if (token != null && token.contains('.')) {
      try {
        final parts = token.split('.');
        if (parts.length == 3) {
          // base64url → base64
          String b64 = parts[1];
          b64 = b64.replaceAll('-', '+').replaceAll('_', '/');
          while (b64.length % 4 != 0) { b64 += '='; }
          final decoded = utf8.decode(base64.decode(b64));
          final jwtBody = json.decode(decoded) as Map<String, dynamic>;
          clientId = (jwtBody['dhanClientId'] ??
                  jwtBody['clientId'] ??
                  jwtBody['sub'] ??
                  jwtBody['uid'])
              ?.toString();
          userName = (jwtBody['name'] ??
                  jwtBody['clientName'] ??
                  jwtBody['dhanClientName'])
              ?.toString();
        }
      } catch (_) {}
    }

    clientId ??= payload['clientId']?.toString();
    userName ??= payload['name']?.toString();

    return {'token': token, 'clientId': clientId, 'userName': userName};
  }
}
