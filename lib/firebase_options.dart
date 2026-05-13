// Generated from android/app/google-services.json.
// For iOS: add GoogleService-Info.plist and run `flutterfire configure`.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions: web is not configured.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions: iOS is not configured. '
          'Add GoogleService-Info.plist and run flutterfire configure.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions: unsupported platform '
          '"$defaultTargetPlatform".',
        );
    }
  }

  /// Values from android/app/google-services.json (project: duneix)
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBpcgDQmxJszT2016OsUjqNQvZys72tdko',
    appId: '1:685814510604:android:4eabcffbddd116db5eea29',
    messagingSenderId: '685814510604',
    projectId: 'duneix',
    storageBucket: 'duneix.firebasestorage.app',
  );
}
