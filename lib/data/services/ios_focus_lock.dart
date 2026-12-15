import 'package:cubodoro/data/services/allow_list_focus_lock.dart';
import 'package:cubodoro/data/services/channel_focus_lock.dart';
import 'package:cubodoro/data/services/focus_lock_channel.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:flutter/services.dart';

/// Focus lock on iOS 16+ (#64): Screen Time shields every app but Cubodoro
/// and the user's allow list. The Swift side is in `ios/Runner/FocusLock`.
final class IosFocusLock extends ChannelFocusLock
    implements AllowListFocusLock {
  /// Creates the service over the Focus lock channel.
  new() : super(pinsApp: false);

  static const _methods = MethodChannel(FocusLockChannel.methods);

  @override
  Future<ServiceResult<AllowList?>> pickAllowedApps(AllowList? current) =>
      guardService('IosFocusLock', () async {
        final picked = await _methods.invokeMapMethod<String, Object?>(
          FocusLockChannel.pickAllowedApps,
          {FocusLockChannel.selection: current?.selection},
        );
        return switch (picked) {
          null => null,
          {
            FocusLockChannel.selection: final String selection,
            FocusLockChannel.count: final int count,
          } =>
            AllowList(selection: selection, count: count),
          _ => throw const FormatException('Not an allow list'),
        };
      });

  @override
  Future<ServiceResult<void>> allowApps(AllowList? list) => guardService(
    'IosFocusLock',
    () => _methods.invokeMethod<void>(FocusLockChannel.allowApps, {
      FocusLockChannel.selection: list?.selection,
    }),
  );
}
