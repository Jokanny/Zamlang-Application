import 'package:flutter/foundation.dart';

/// Where the backend API lives.
///
/// Override at build time with `--dart-define=API_URL=http://192.168.1.20:5000`
/// (needed for a real phone, which can't see your PC's "localhost").
String apiBaseUrl() {
  const fromEnv = String.fromEnvironment('API_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  // The web build is served by the backend itself, so the API is same-origin.
  if (kIsWeb) return Uri.base.origin;
  // The Android emulator reaches the host PC through 10.0.2.2.
  if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:5000';
  return 'http://localhost:5000';
}
