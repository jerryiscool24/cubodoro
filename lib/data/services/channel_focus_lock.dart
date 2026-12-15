import 'dart:async';

import 'package:cubodoro/data/services/focus_lock_channel.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A [FocusLockService] over the [FocusLockChannel]: the Dart side that
/// Android and iOS share. A platform that needs more extends it.
class ChannelFocusLock implements FocusLockService {
  /// Creates the service; the platform registers its side of the channel.
  new({required this.pinsApp});

  @override
  final bool pinsApp;

  static const _methods = MethodChannel(FocusLockChannel.methods);
  static const _events = EventChannel(FocusLockChannel.events);

  @override
  Future<bool> isSupported() async {
    final result = await _ask(FocusLockChannel.isSupported);
    return result is ServiceSuccess<bool> && result.value;
  }

  @override
  Future<ServiceResult<bool>> requestPermission() =>
      _ask(FocusLockChannel.requestPermission);

  @override
  Future<ServiceResult<void>> lock({required DateTime until}) => guardService(
    'ChannelFocusLock',
    () => _methods.invokeMethod<void>(FocusLockChannel.lock, {
      FocusLockChannel.untilMillis: until.millisecondsSinceEpoch,
    }),
  );

  @override
  Future<ServiceResult<void>> unlock() => guardService(
    'ChannelFocusLock',
    () => _methods.invokeMethod<void>(FocusLockChannel.unlock),
  );

  @override
  Stream<FocusLockEvent> get events => _received;

  /// One stream for every listener: each `receiveBroadcastStream` takes the
  /// channel over from the one before.
  late final Stream<FocusLockEvent> _received = _events
      .receiveBroadcastStream()
      .transform(
        StreamTransformer<dynamic, FocusLockEvent>.fromHandlers(
          handleData: (name, sink) {
            switch (name) {
              case FocusLockChannel.unpinned:
                sink.add(FocusLockEvent.unpinned);
              case FocusLockChannel.permissionRevoked:
                sink.add(FocusLockEvent.permissionRevoked);
              default:
                debugPrint('ChannelFocusLock: unknown event $name');
            }
          },
          handleError: (error, _, _) =>
              debugPrint('ChannelFocusLock: event failed ($error)'),
        ),
      )
      .asBroadcastStream();

  /// Calls [method], which answers yes or no; no answer counts as no.
  Future<ServiceResult<bool>> _ask(String method) => guardService(
    'ChannelFocusLock',
    () async => await _methods.invokeMethod<bool>(method) ?? false,
  );
}
