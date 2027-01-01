import 'package:flutter/foundation.dart';

/// Describes whether Firebase has been configured for this build.
enum FirebaseBackendMode {
  localDemoMode,
  configured,
}

/// Safe Firebase initialization boundary.
///
/// While the Firebase project is being created (`firebase_options.dart` not yet
/// generated via `flutterfire configure`), this cleanly activates
/// [FirebaseBackendMode.localDemoMode] without crashing or faking cloud sync.
class FirebaseBootstrap {
  FirebaseBackendMode _mode = FirebaseBackendMode.localDemoMode;
  String? _statusMessage;

  FirebaseBackendMode get mode => _mode;
  bool get isConfigured => _mode == FirebaseBackendMode.configured;
  String get statusLabel => switch (_mode) {
        FirebaseBackendMode.localDemoMode => 'Local Demo Mode',
        FirebaseBackendMode.configured => 'Firebase Connected',
      };
  String get statusDetail =>
      _statusMessage ??
      'Firebase project not linked yet. Local storage and offline architecture are active.';

  Future<void> initialize() async {
    // Once `flutterfire configure` generates `lib/firebase_options.dart`:
    // 1. Initialize Firebase with DefaultFirebaseOptions.currentPlatform.
    // 2. Activate FirebaseAppCheck (AndroidDebugProvider in debug, Play Integrity in release).
    // 3. Sign in anonymously via FirebaseAuth.
    // 4. Set `_mode = FirebaseBackendMode.configured`.
    _mode = FirebaseBackendMode.localDemoMode;
    _statusMessage =
        'Waiting for firebase_options.dart (run flutterfire configure once the Firebase project is ready).';
    if (kDebugMode) {
      debugPrint('CoverCue: Running in Local Demo Mode.');
    }
  }
}
