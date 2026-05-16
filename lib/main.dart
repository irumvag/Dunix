import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'app.dart';
import 'core/services/fcm_service.dart';
import 'core/services/firebase_seed.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Disable Google Fonts network fetching — use system / cached fonts only.
  // Prevents "Failed to load font" errors when running without internet.
  GoogleFonts.config.allowRuntimeFetching = false;

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await GoogleSignIn.instance.initialize();

  await FcmService.init();

  // Seed Firestore with initial data if empty (debug builds only)
  if (const bool.fromEnvironment('dart.vm.product') == false) {
    await FirebaseSeed.seedIfEmpty();
  }

  runApp(const ProviderScope(child: DineIXApp()));
}
