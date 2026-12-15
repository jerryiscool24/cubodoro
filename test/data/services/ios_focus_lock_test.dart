import 'package:cubodoro/data/services/ios_focus_lock.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// What iOS adds to the Focus lock channel contract (#64), as literals:
/// `ios/RunnerTests/FocusLockContractTests.swift` checks the same ones.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('cubodoro/focus_lock');
  const picked = AllowList(selection: 'b64', count: 3);
  final service = IosFocusLock();
  late List<MethodCall> calls;

  void platformAnswers(Object? Function(MethodCall) answer) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  }

  setUp(() => calls = []);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('pickAllowedApps sends the selection to start from and answers the '
      'one picked', () async {
    platformAnswers((_) => {'selection': 'b64', 'count': 3});

    final result = await service.pickAllowedApps(
      const AllowList(selection: 'old', count: 1),
    );

    expect((result as ServiceSuccess<AllowList?>).value, picked);
    expect(calls.single.method, 'pickAllowedApps');
    expect(calls.single.arguments, {'selection': 'old'});
  });

  test('a first pick starts from no selection, and a cancelled one answers '
      'none', () async {
    platformAnswers((_) => null);

    final result = await service.pickAllowedApps(null);

    expect((result as ServiceSuccess<AllowList?>).value, isNull);
    expect(calls.single.arguments, {'selection': null});
  });

  for (final (list, selection) in [(picked, 'b64'), (null, null)]) {
    test('allowApps sends the selection $selection', () async {
      platformAnswers((_) => null);

      expect((await service.allowApps(list)).isSuccess, isTrue);
      expect(calls.single.method, 'allowApps');
      expect(calls.single.arguments, {'selection': selection});
    });
  }

  test('a platform error or a malformed answer is a failure', () async {
    platformAnswers((_) => throw PlatformException(code: 'unreadable'));
    expect((await service.allowApps(picked)).isSuccess, isFalse);
    expect((await service.pickAllowedApps(null)).isSuccess, isFalse);

    platformAnswers((_) => {'selection': 'b64'});
    expect((await service.pickAllowedApps(null)).isSuccess, isFalse);
  });
}
