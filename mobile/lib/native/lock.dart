// About you's lock (0.261.0, Tengbo picked 甲 on 2026-12-14): once a weight or a birthday is kept, About you asks for Face ID,
// Touch ID, a fingerprint or the phone's own passcode before it opens. On by default, with a switch inside the sheet.
// The system checks it (local_auth); the app only hears yes or no and keeps nothing.
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

enum Unlock {
  /// The person unlocked.
  yes,

  /// Cancelled or failed: the sheet stays shut (they can try again).
  no,

  /// The phone has no passcode, face or fingerprint set up (or no way to ask): there is nothing to unlock with, so the sheet
  /// opens. Locking someone out of their own data for good would be worse than an open sheet on an unlocked phone.
  none,
}

/// Asks the phone. Tests swap it.
Future<Unlock> Function(String reason) unlock = _system;

Future<Unlock> _system(String reason) async {
  if (kIsWeb) return Unlock.none;
  try {
    final la = LocalAuthentication();
    if (!await la.isDeviceSupported()) return Unlock.none;
    return await la.authenticate(localizedReason: reason, persistAcrossBackgrounding: true) ? Unlock.yes : Unlock.no;
  } on LocalAuthException catch (e) {
    return const [LocalAuthExceptionCode.noCredentialsSet, LocalAuthExceptionCode.noBiometricHardware, LocalAuthExceptionCode.uiUnavailable].contains(e.code)
        ? Unlock.none
        : Unlock.no;
  } catch (_) {
    return Unlock.none; // no plugin (an older build, a test): never lock anyone out
  }
}

/// Unlocked a moment ago: the sheet reopens without asking again for 2 minutes (like a locked note in Apple's Notes).
int unlockedAt = 0;
