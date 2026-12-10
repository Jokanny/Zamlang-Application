import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'audio.dart';
import 'models.dart';

/// Who is logged in, plus their XP and streak. The login token is kept on
/// the device so learners stay logged in between launches.
class AppState extends ChangeNotifier {
  AppState(this.api, {Speaker? speaker}) : speaker = speaker ?? AudioSpeaker(api.baseUrl);

  final ApiClient api;
  final Speaker speaker;
  static const _tokenKey = 'auth_token';

  bool ready = false;
  String? startupError;
  User? user;
  int xp = 0;
  int streak = 0;

  bool get loggedIn => user != null;

  /// Restore a saved login at app start.
  Future<void> restore() async {
    startupError = null;
    final prefs = await SharedPreferences.getInstance();
    api.token = prefs.getString(_tokenKey);
    if (api.token != null) {
      try {
        await refresh();
      } on ApiException catch (e) {
        if (e.unauthorized) {
          await _forget();
        } else {
          startupError = e.message;
        }
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> login(String username, String password) async => _start(await api.login(username, password));

  Future<void> signup(String username, String displayName, String password) async =>
      _start(await api.signup(username, displayName, password));

  Future<void> refresh() async {
    final me = await api.me();
    user = me.user;
    xp = me.xp;
    streak = me.streak;
    notifyListeners();
  }

  void applyLessonResult(LessonResult result) {
    xp = result.totalXp;
    streak = result.streak;
    notifyListeners();
  }

  Future<void> logout() async {
    await _forget();
    notifyListeners();
  }

  Future<void> _start(Session session) async {
    api.token = session.token;
    (await SharedPreferences.getInstance()).setString(_tokenKey, session.token);
    user = session.user;
    await refresh();
  }

  Future<void> _forget() async {
    api.token = null;
    user = null;
    xp = 0;
    streak = 0;
    (await SharedPreferences.getInstance()).remove(_tokenKey);
  }
}
