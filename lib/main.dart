import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (kIsWeb) {
    // The reCAPTCHA site key is public; the Firebase App Check configuration
    // restricts attestation to the ClubOS Hosting domains.
    const siteKey = String.fromEnvironment('CLUBOS_RECAPTCHA_SITE_KEY',
        defaultValue: '6LfSj1QuAAAAAJAV6JLh0wht6AvQDV3xO2Lzyyhz');
    try {
      await FirebaseAppCheck.instance.activate(
        webProvider: ReCaptchaEnterpriseProvider(siteKey),
      );
    } catch (error) {
      // Authentication and the public site remain available if attestation
      // fails. Protected callable functions still enforce App Check.
      debugPrint('ClubOS App Check initialization failed.');
    }
  }
  runApp(const ProviderScope(child: ClubOsApp()));
}
