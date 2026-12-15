import 'package:cubodoro/data/services/channel_focus_lock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/noop_focus_lock.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Focus lock channel contract (#62), as literals: the Swift and
/// Kotlin contract tests check the same names and payloads.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('cubodoro/focus_lock');
  const events = EventChannel('cubodoro/focus_lock/events');
  late ChannelFocusLock service;
  late List<MethodCall> calls;

  /// Has the platform answer every call with [answer].
  void platformAnswers(Object? Function(MethodCall) answer) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  }

  setUp(() {
    calls = [];
    service = ChannelFocusLock(pinsApp: true);
  });
  tearDown(() {
    messenger
      ..setMockMethodCallHandler(channel, null)
      ..setMockStreamHandler(events, null);
  });

  for (final supported in [true, false]) {
    test('isSupported answers $supported as the platform does', () async {
      platformAnswers((_) => supported);

      expect(await service.isSupported(), supported);
      expect(calls.single.method, 'isSupported');
      expect(calls.single.arguments, isNull);
    });

    test('requestPermission answers $supported as the user did', () async {
      platformAnswers((_) => supported);

      final result = await service.requestPermission();

      expect((result as ServiceSuccess<bool>).value, supported);
      expect(calls.single.method, 'requestPermission');
      expect(calls.single.arguments, isNull);
    });
  }

  test('lock sends when to unlock, in milliseconds since the epoch', () async {
    platformAnswers((_) => null);

    final result = await service.lock(
      until: DateTime.utc(2026, 12, 12, 10, 31),
    );

    expect(result.isSuccess, isTrue);
    expect(calls.single.method, 'lock');
    expect(calls.single.arguments, {'untilMillis': 1797071460000});
  });

  test('unlock sends no payload', () async {
    platformAnswers((_) => null);

    expect((await service.unlock()).isSuccess, isTrue);
    expect(calls.single.method, 'unlock');
    expect(calls.single.arguments, isNull);
  });

  test('a platform error comes back as a failure, never thrown', () async {
    platformAnswers((_) => throw PlatformException(code: 'refused'));

    expect(await service.isSupported(), isFalse);
    expect((await service.requestPermission()).isSuccess, isFalse);
    expect((await service.lock(until: DateTime(2026))).isSuccess, isFalse);
    expect((await service.unlock()).isSuccess, isFalse);
  });

  test('with no platform code behind it, it is not supported', () async {
    expect(await service.isSupported(), isFalse);
  });

  test('events are the unpinned and permission-revoked names; others and '
      'errors are left out', () async {
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (_, sink) => sink
          ..success('unpinned')
          ..success('somethingNew')
          ..error(code: 'broken')
          ..success('permissionRevoked')
          ..endOfStream(),
      ),
    );

    expect(await service.events.toList(), [
      FocusLockEvent.unpinned,
      FocusLockEvent.permissionRevoked,
    ]);
  });

  test('every listener gets the events', () async {
    late MockStreamHandlerEventSink platform;
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(onListen: (_, sink) => platform = sink),
    );
    final first = service.events.first;
    final second = service.events.first;
    await pumpEventQueue();

    platform.success('unpinned');

    expect(await first, FocusLockEvent.unpinned);
    expect(await second, FocusLockEvent.unpinned);
  });

  test('NoopFocusLock supports nothing and never grants or locks', () async {
    const noop = NoopFocusLock();

    expect(await noop.isSupported(), isFalse);
    expect(
      (await noop.requestPermission() as ServiceSuccess<bool>).value,
      isFalse,
    );
    expect((await noop.lock(until: DateTime(2026))).isSuccess, isFalse);
    expect((await noop.unlock()).isSuccess, isTrue);
    expect(await noop.events.toList(), isEmpty);
  });
}
