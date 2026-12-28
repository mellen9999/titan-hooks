# titan-hooks

one tiny apk for the unihertz titan 2: things a physical side key should do that no
stock app does. each hook is an exported activity with no ui, so the phone's own
"shortcut keys" setting can launch it. no service, no polling: the one background piece
is a notification listener the system calls into on media state changes.

## easy setup

on a titan 2, with a computer (linux, mac or windows) and a usb cable:

1. on the phone: settings > about phone, tap **build number** 7 times (developer options turn on)
2. settings > system > developer options, turn on **usb debugging**
3. plug the phone into the computer. the computer needs adb: `paru -S android-tools`
   (arch), `sudo apt install adb` (debian/ubuntu), `brew install android-platform-tools` (mac),
   `winget install Google.PlatformTools` in powershell (windows; open a new powershell window after)
4. on the computer, linux or mac:

        curl -fsSLO https://raw.githubusercontent.com/mellen9999/titan-hooks/main/setup.sh
        sh setup.sh

   windows, in powershell:

        curl.exe -fsSLO https://raw.githubusercontent.com/mellen9999/titan-hooks/main/setup.ps1
        powershell -ExecutionPolicy Bypass -File setup.ps1

   (`-ExecutionPolicy Bypass` lets windows run this one downloaded script, this once)
5. the phone asks to allow usb debugging: tap allow (run step 4 again if it stopped there)

that installs the newest [release](https://github.com/mellen9999/titan-hooks/releases),
gives it its grants and binds the keys: bottom key = next track, top key double press =
music delete. a key binding it replaces is printed first. usb debugging can go back off
after.

music delete only works with [musicolet](https://krosbits.in/musicolet/), on songs in
the `Music` folder. the app also writes the wanted list below, a file in `Music`; it sends nothing anywhere.

**phone not found?** (windows may want a usb driver for it) skip the cable: wireless
debugging needs no driver. phone and computer on the same wi-fi, then:

1. developer options > **wireless debugging** on > **pair device with pairing code**
2. on the computer: `adb pair 192.168.1.20:37000` -- the address and port that screen
   shows -- and type the six-digit code
3. `adb connect 192.168.1.20:41000` -- the address and port on the wireless debugging
   screen itself (a different port from the pairing one)
4. run step 4 above

## hooks

**next track** — `org.heatsync.titanhooks.MediaNext`
sends the media-next key to whatever is playing. works for every player.

**music delete** — `org.heatsync.titanhooks.MusicDelete`
deletes the track musicolet is playing from the `Music` folder (musicolet moves on
to the next track by itself, exactly once), which syncthing then removes from every other machine. the file is
found by title + artist (+ album) in the media store, and it refuses when the match
is missing, ambiguous, or outside `Music`. every delete is appended to
`Music/.deleted.log`. a toast says what happened.

## the wanted list

while bound, the listener watches youtube music. a track that was actually heard (80% of
its length spent playing) is appended to `Music/.wanted`:

    2026-09-29T02:41:07Z	youtube-music	Duran Duran	Ordinary World	Duran Duran	340241

syncthing carries that file to a machine running [played](https://github.com/mellen9999/played),
which fetches the track and syncs the file back here. the phone spends no data or battery on
downloading, and never edits the file after appending.

## build

    ./build.sh          # needs android build-tools + platform android.jar, javac, zip

## install by hand (what setup.sh and setup.ps1 do)

    adb install -r build/titan-hooks.apk
    adb shell cmd notification allow_listener org.heatsync.titanhooks/.MediaListener
    adb shell appops set --uid org.heatsync.titanhooks MANAGE_EXTERNAL_STORAGE allow
    adb shell pm grant org.heatsync.titanhooks android.permission.READ_MEDIA_AUDIO

the notification-listener grant is what lets the app see musicolet's media session;
it never reads notifications. all-files access is what lets it delete a file it did
not create.

then bind keys: settings > shortcut keys > pick the key and press type > apps > titan hooks.
or over adb (func1 = top key, func2 = bottom key; the bottom key can bounce into a
double press, so bind its double the same as its short):

    adb shell settings put system func1_double_press_package org.heatsync.titanhooks
    adb shell settings put system func1_double_press_activity org.heatsync.titanhooks.MusicDelete
    adb shell settings put system func2_short_press_package org.heatsync.titanhooks
    adb shell settings put system func2_short_press_activity org.heatsync.titanhooks.MediaNext
    adb shell settings put system func2_double_press_package org.heatsync.titanhooks
    adb shell settings put system func2_double_press_activity org.heatsync.titanhooks.MediaNext

the key handler reads these on every press. the mode radio (shortcut settings vs
programmable key) is only applied when saved from the phone's own settings screen.

both hooks run from the lock screen while it is lit. with the screen off the phone's key
handler refuses to launch any app (hard-coded in its firmware), so neither hook fires;
the only screen-off option is the "programmable key > media" mode, which turns the key
into a plain play/pause button (double press = next, handled by the player) and loses
single-press skip.
