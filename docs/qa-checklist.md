# Manual QA checklist

Run before each release on at least one real iPhone (iOS 15+) and one real Android phone
(Android 7.0+). Automated tests cannot judge feel, so these checks are done by hand.

Each milestone adds the checks for what it ships. Leave a section's placeholder in place until
its feature exists.

## Release record

| Field | Value |
| --- | --- |
| Version | |
| Date | |
| Tester | |
| iOS device / OS | |
| Android device / OS | |

## Flip feel

_Checks added in M1 (The cube)._

- [ ] Cube follows the finger while dragging, with no lag or jitter
- [ ] Releasing past the threshold (or a fast fling) flips; a short drag springs back
- [ ] Snap has a slight bounce and lands upright after any sequence of flips
- [ ] Flips stay smooth (no visible dropped frames) on a mid-range device

## Haptics

_Checks added in M1 (The cube) and M2 (The timer)._

- [ ] A light haptic tick on every landing
- [ ] Session finish vibration is felt with the app open
- [ ] No haptics when the device's system haptics are off

## Chime

_Checks added in M2 (The timer)._

- [ ] Chime plays when a session finishes with the app open
- [ ] Chime respects the silent switch / ringer mode
- [ ] Chime does not stop other audio for longer than it plays

## Notifications

_Checks added in M2 (The timer)._

- [ ] Permission is requested on the first session start, not at launch
- [ ] A notification arrives on time when the app is backgrounded or the phone is locked
- [ ] Remaining time is correct (within 1 s) after returning to the app
- [ ] Android 12+: works with and without the exact-alarm permission
- [ ] Stopping a session cancels its pending notification

## Reduce Motion

_Checks added as animations land (M1 onwards)._

- [ ] With Reduce Motion on (iOS) / Remove animations on (Android): no overshoot, squash or hop
- [ ] Flips are simple eased turns (about 250 ms)
- [ ] No pulsing digits or segments

## Screen reader

_Checks added as UI lands (M1 onwards). Test with VoiceOver and TalkBack._

- [ ] Each face reads its label, e.g. "25 minute focus, 24 minutes 13 seconds left"
- [ ] Flip actions are available as custom actions
- [ ] Every interactive element has a label and a tap target of at least 48x48
- [ ] Colour is never the only signal
