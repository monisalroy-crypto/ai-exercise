# AI Exercise on the Pixel Watch

The watch app shows today's session from the phone app and walks you through it: each set, a "Set done" button,
a countdown for holds, and a rest timer that buzzes when rest is over. When you finish, the session is sent back
to the phone and saved in your history. Pain checks and everything else stay on the phone.

- The phone app must be installed and opened once that day: it sends today's session to the watch.
- Nothing goes over the internet; the phone and watch talk over their own connection.
- The watch app is not on the Play Store, so it has to be put on the watch from a computer, once. Updates need
  the same steps.

## Putting it on the watch (free, needs a computer once)

You need a Windows, Mac or Linux computer on the same Wi-Fi as the watch, and Google's free "SDK Platform
Tools" (it contains `adb`): https://developer.android.com/tools/releases/platform-tools

1. Download `ai-exercise-watch.apk` from the latest release on the computer.
2. On the watch, turn on developer options: Settings, then System, then About, then tap Build number seven times.
3. On the watch: Settings > Developer options > turn on ADB debugging, then Wireless debugging (choose Allow).
4. On the watch: Wireless debugging > Pair new device. Note the pairing code, IP address and port.
5. On the computer, in a terminal in the platform-tools folder: `adb pair IP:PORT` and type the pairing code.
6. Back on the watch's Wireless debugging screen, note the IP address and port shown there (a different port),
   then on the computer: `adb connect IP:PORT`
7. `adb install ai-exercise-watch.apk` (give the full path to the file).
8. Turn Wireless debugging off again to save battery.

Google's own guide for steps 3 to 6: https://developer.android.com/training/wearables/get-started/debug-wifi

Paid watch apps can install APKs without a computer; we haven't tested any of them.

## Not tested yet

This app was built and tested in a simulator only, not on a real Pixel Watch. Things to check: the session
arrives after opening the phone app, buttons fit the round screen, the rest buzz is strong enough, and finished
sessions show in the phone's history.
