import 'package:cubodoro/data/services/channel_focus_lock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/ios_focus_lock.dart';
import 'package:cubodoro/data/services/noop_focus_lock.dart';
import 'package:flutter/foundation.dart';

/// The [FocusLockService] of the platform the app runs on: the one place
/// each platform's lock is plugged in. Until it is, the setting is hidden.
FocusLockService platformFocusLock() => switch (defaultTargetPlatform) {
  TargetPlatform.android => _android(),
  TargetPlatform.iOS => _iOS(),
  _ => const NoopFocusLock(),
};

/// Android pins the app to the screen (#63): `AndroidFocusLock`, in the
/// Kotlin `focuslock` package, answers the channel.
FocusLockService _android() => ChannelFocusLock(pinsApp: true);

/// iOS shields other apps with Screen Time (#64).
FocusLockService _iOS() => IosFocusLock();
