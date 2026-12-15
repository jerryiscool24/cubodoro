/// The setting holding the apps Focus lock lets through (#64), whose Screen
/// Time tokens only the device they were picked on can read.
const String allowListSettingKey = 'focusLockAllowList';

/// The settings that belong to this device rather than to the user's data:
/// an export leaves them out and an import leaves them as they are.
/// Deleting all data deletes them too.
const Set<String> deviceSettingKeys = {allowListSettingKey};
