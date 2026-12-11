import 'package:cubodoro/data/services/clock.dart';
import 'package:mocktail/mocktail.dart';

// Shared mocktail mocks for services. Add one per platform service as it
// lands (notifications, alerts, prefs) so every test stubs the same type.

/// A mocktail [Clock], for tests that need to verify how time is read.
///
/// Prefer `FakeClock` when a test only needs to control time.
class MockClock extends Mock implements Clock;
