import FamilyControls

/// Tells from the Screen Time statuses seen whether the user took the
/// permission back, once each time they did.
struct RevocationWatch {
  /// Whether the permission was last seen given; nil before that is known.
  private var isGiven: Bool?

  /// Whether `status` shows a permission taken back since the last one.
  ///
  /// The system reads as `notDetermined` at launch even with the permission
  /// given, so that only counts after it was seen given.
  mutating func isRevoked(by status: AuthorizationStatus) -> Bool {
    switch status {
    case .denied:
      defer { isGiven = false }
      return isGiven != false
    case .notDetermined:
      guard isGiven == true else { return false }
      isGiven = false
      return true
    default:
      // `approved`, and from iOS 26.4 `approvedWithDataAccess`.
      isGiven = true
      return false
    }
  }
}
