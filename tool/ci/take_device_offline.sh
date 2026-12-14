#!/bin/sh
# Turns off every network on the one attached Android device or emulator
# (API 30+), then fails unless it really can no longer reach the internet.
#
# CI runs it before the integration tests, so they prove the app works
# with no network (#60). The probe is a plain HTTP request from the device
# to 1.1.1.1, by IP so DNS plays no part. It must succeed first, so a
# probe that could never succeed (no nc, no network yet) cannot pass for
# an offline device.
set -eu

probe() {
  adb shell "printf 'HEAD / HTTP/1.0\r\n\r\n' | nc -w 5 1.1.1.1 80" \
    >/dev/null 2>&1
}

# The emulator's network can take a while to come up after boot.
online=false
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  if probe; then
    online=true
    break
  fi
  sleep 5
done
if [ "$online" != true ]; then
  echo 'The device never reached the internet, so going offline proves nothing.' >&2
  exit 1
fi
echo 'Device online; turning its networks off.'

adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
adb shell svc data disable
sleep 5

if probe; then
  echo 'The device still reaches the internet with its networks off.' >&2
  exit 1
fi
adb shell dumpsys connectivity | grep -i 'active default network' || true
echo 'Device offline.'
