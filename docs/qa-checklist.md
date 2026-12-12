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

## Flip performance

_Checks added in M1 (The cube), ticket #13. Use a Pixel 6a / iPhone 11 class device or older._

1. Run in profile mode on the device: `flutter run --profile` (debug mode is too slow to judge).
2. Open DevTools from the link it prints, go to **Performance**, and clear the timeline.
3. Do 20 consecutive flips, mixing slow drags, fast flings and spring-backs, in all four
   directions.
4. Read the frame chart: count janky (red) frames and note the slowest UI and raster frame.
5. Screen-record the 20 flips and link the recording below.

- [ ] Android: 0 janky frames over 20 flips; no UI or raster frame over 16 ms
- [ ] iPhone: 0 janky frames over 20 flips; no UI or raster frame over 16 ms
- [ ] Face text stays sharp mid-turn (each face is its own layer, so check for blur)
- [ ] Flip feel signed off

| Device | Janky frames / 20 flips | Slowest UI / raster frame | Recording | Signed off by |
| --- | --- | --- | --- | --- |
| Android: | | | | |
| iPhone: | | | | |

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
