# Manual QA checklist

Run before each release on at least one real iPhone (iOS 15+) and one real Android phone
(Android 7.0+). Automated tests cannot judge feel, so these checks are done by hand.

Each milestone adds the checks for what it ships. Leave a section's placeholder in place until
its feature exists.

## Before you start

- [ ] Integration tests pass on iOS and Android (`flutter test integration_test -d <device-id>`;
  see "Integration tests" in CONTRIBUTING.md)
- [ ] The `integration-offline` CI job passed on the release commit (the whole day on an
  emulator with networking off)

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
- [ ] Focus-over (three long buzzes) and break-over (two quick taps) are easy to tell apart by feel
- [ ] No haptics when the device's system haptics are off

## Chime

_Checks added in M2 (The timer)._

- [ ] Chime plays when a session finishes with the app open
- [ ] Chime respects the silent switch / ringer mode
- [ ] Chime does not stop other audio for longer than it plays

## Notifications

_Checks added in M2 (The timer), ticket #18. Start from a fresh install (uninstall first) so the
permission prompts appear. Tip: edit nothing; use the 5-minute face to keep runs short._

1. Launch the app and wait on the Clock face: no permission prompt appears.
2. Flip to the 5-minute face and let it arm: the notification prompt appears as the countdown
   starts. Allow it. On Android 12+ without exact-alarm access, the "Alarms & reminders" settings
   page opens once; allow it for the exact run, deny it for the inexact run below.
3. Lock the phone and wait for the end: the "Break over" notification arrives at the end,
   with the phone still locked.
4. Repeat with the app in the background (home screen, another app open) instead of locked.
5. Start a session, unlock and return before the end: remaining time matches (within 1 s).
6. Start a session, pause it by tapping, lock the phone past its original end: no notification.
   Resume it, lock again: the notification arrives at the new end.
7. Start a session and flip to the Clock face, then wait past its end: no notification.
8. Start a session, swipe the app away (kill it), relaunch before the end: no notification fires
   at the old end (it is cancelled on launch).
9. Relaunch and start a session: no permission prompt appears again.
10. Flip to a face and lock the phone within 1.5 s, while it is still arming: the notification
    still arrives at the end.
11. Android 12+: start a first session with exact alarms denied, allow them in Settings, return to
    the app: the notification now arrives on time.
12. Start a session, then restart the phone: no notification arrives for that session.

- [ ] Permission is requested on the first session start, not at launch, and only once
- [ ] iOS: notification arrives on time with the phone locked
- [ ] Android: notification arrives on time with the phone locked
- [ ] Notification arrives on time with the app backgrounded (iOS and Android)
- [ ] Remaining time is correct (within 1 s) after returning to the app
- [ ] Android 12+: on time with the exact-alarm permission; arrives (possibly a little late)
      without it
- [ ] Pausing cancels the pending notification; resuming reschedules it at the new end
- [ ] Stopping a session cancels its pending notification
- [ ] A notification scheduled before the app was killed is cancelled on the next launch
- [ ] A session ending with the app open chimes and vibrates, with no duplicate notification sound
- [ ] iOS: a session ending with the app open shows no banner
- [ ] Locking the phone while a face is still arming still delivers the end notification
- [ ] Android 12+: allowing exact alarms after the first start makes the running session exact on return
- [ ] Restarting the phone mid-session leaves no notification for that session

## Reduce Motion

_Checks added as animations land (M1 onwards)._

- [ ] With Reduce Motion on (iOS) / Remove animations on (Android): no overshoot, squash or hop
- [ ] Flips are simple eased turns (about 250 ms), swiped and auto-rolled alike
- [ ] No pulsing digits or segments
- [ ] Long-pressing a duration face fades its editor in, with no flip; saving fades back
- [ ] Turning the setting on or off while the app is open takes effect on the next flip

## Screen reader

_Checks added as UI lands (M1 onwards); custom actions in M4, ticket #25. Run each check with
VoiceOver on the iPhone and TalkBack on the Android phone. VoiceOver lists custom actions on
swipe up or down (or the rotor's Actions); TalkBack lists them under Actions in its menu
(three-finger tap, or swipe down then right)._

- [ ] The cube is one stop: focusing it reads the front face only, never the faces turning past
- [ ] The Clock face reads "Clock, 0 of 8 focus rounds today" (with today's rounds and goal)
- [ ] A duration face reads its kind and length, then its state: "25 minute focus, starting",
      "25 minute focus, 24 minutes 13 seconds left", "..., paused, ...", "..., finished"
- [ ] A face with its own label reads it first, e.g. "Deep work, 25 minute focus"
- [ ] Flip up, Flip down, Flip left and Flip right each turn the cube as the matching swipe does,
      and the new face is read out after landing
- [ ] While a session runs, "Pause timer" is offered and a double-tap pauses; while paused,
      "Resume timer" is offered and a double-tap resumes
- [ ] On the Clock face, "Open settings" (action or long-press) opens the settings sheet
- [ ] On an idle duration face, "Edit face" (action or long-press) opens its editor
- [ ] Every interactive element has a label and a tap target of at least 48x48
- [ ] Colour is never the only signal

| Device / screen reader | All checks pass | Notes | Signed off by |
| --- | --- | --- | --- |
| iPhone / VoiceOver: | | | |
| Android / TalkBack: | | | |

## Offline

_Checks added in P2-M3 (Recap and history), ticket #60. CI proves the day on an emulator; these
prove it on real phones. Turn on airplane mode and turn Wi-Fi off (check that Control Centre or
Quick Settings shows both off) before step 1, and keep them off to the end._

1. Uninstall the app, install the release build while online, then go offline.
2. Launch: the daily quote shows, then Today's intention. Plan two tasks.
3. Run a focus session to the end, answer the check-in **Done**, and let the break run out.
4. Finish the second task the same way: the recap opens on its own.
5. Close the app from the app switcher, relaunch, and open **Recap** on the Clock face.
6. In Settings, choose **Export** and save the file on the phone.

- [ ] No screen shows an error, a spinner that never ends, or a missing font or image
- [ ] The text is in Space Grotesk and Inter, as online (the fonts are bundled)
- [ ] The recap shows 2 of 2 tasks done, 2 Pomodoros and 50 focus minutes, before and after
      the relaunch
- [ ] The session-end chime and vibration still play
- [ ] Export writes the backup file with no network
- [ ] iOS: Settings > Cellular lists the app's data use as zero (or the app is absent)
- [ ] Android: Settings > Apps > Cubodoro > Mobile data & Wi-Fi shows no data used

| Device | All checks pass | Notes | Signed off by |
| --- | --- | --- | --- |
| iPhone: | | | |
| Android: | | | |
