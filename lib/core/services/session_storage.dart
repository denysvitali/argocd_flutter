import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_session.dart';

abstract class SessionStorage {
  Future<AppSession?> loadSession();
  Future<String?> loadLastServerUrl();
  Future<String?> loadLastUsername() async => null;
  Future<void> saveSession(AppSession session);
  Future<void> saveLastServerUrl(String serverUrl);
  Future<void> saveLastUsername(String username) async {}
  Future<void> clearSession();
}

class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _serverUrlKey = 'argocd.server_url';
  static const _lastUsernameKey = 'argocd.last_username';
  static const _sessionKey = 'argocd.session';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<AppSession?> loadSession() async {
    final stored = await _secureStorage.read(key: _sessionKey);
    if (stored == null) {
      // Legacy tokens have no immutable server binding. Require a fresh login.
      await _secureStorage.delete(key: 'argocd.token');
      await _secureStorage.delete(key: 'argocd.username');
      return null;
    }
    try {
      final Object? value = jsonDecode(stored);
      if (value case {
        'server': final String server,
        'username': final String username,
        'token': final String token,
      }) {
        return AppSession(serverUrl: server, username: username, token: token);
      }
    } on FormatException {
      // A corrupt session should not block startup.
    }
    await clearSession();
    return null;
  }

  @override
  Future<String?> loadLastServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverUrlKey);
  }

  @override
  Future<String?> loadLastUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastUsernameKey);
  }

  @override
  Future<void> saveSession(AppSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, session.serverUrl);
    await prefs.setString(_lastUsernameKey, session.username);
    await _secureStorage.write(
      key: _sessionKey,
      value: jsonEncode({
        'server': session.serverUrl,
        'username': session.username,
        'token': session.token,
      }),
    );
  }

  @override
  Future<void> saveLastServerUrl(String serverUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, serverUrl);
  }

  @override
  Future<void> saveLastUsername(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastUsernameKey, username);
  }

  @override
  Future<void> clearSession() async {
    await _secureStorage.delete(key: _sessionKey);
  }
}
