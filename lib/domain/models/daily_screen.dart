/// A screen the app opens on once per local day, before the cube, in the
/// order shown.
///
/// The launch gate shows each one not yet shown today, then the cube.
enum DailyScreen {
  /// The daily quote; left out while it is turned off in Settings.
  quote,

  /// Today's intention: planning the day's tasks.
  intention,
}
