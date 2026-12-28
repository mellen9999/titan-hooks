#!/bin/sh
# setup.sh -- put titan hooks on a unihertz titan 2 plugged into this computer:
# install the app, give it its three grants, bind the side keys
# (top key double press = music delete, bottom key press = next track).
#
#   sh setup.sh               the newest release, downloaded
#   sh setup.sh my.apk        an apk you built yourself (./build.sh)
#
# needs adb, and the phone with usb debugging on (readme: "easy setup").
set -eu
PKG=org.heatsync.titanhooks
URL=https://github.com/mellen9999/titan-hooks/releases/latest/download/titan-hooks.apk

say() { printf '%s\n' "$*"; }
die() { printf 'setup: %s\n' "$*" >&2; exit 1; }

command -v adb >/dev/null 2>&1 || die "adb is not installed -- arch: paru -S android-tools, debian/ubuntu: apt install adb, mac: brew install android-platform-tools"
n=$(adb devices | sed 1d | grep -c '	device$' || :)
[ "$n" = 1 ] || {
	adb devices | sed 1d | grep -q 'unauthorized' && die "the phone has not allowed this computer yet -- unlock it, tap allow on the usb debugging prompt, then run this again"
	[ "$n" = 0 ] && die "no phone found -- plug it in with usb debugging on (readme: easy setup), then run this again"
	die "$n phones are plugged in -- leave only the titan plugged in"
}
model=$(adb shell getprop ro.product.model | tr -d '\r')
# compared without case or spaces, however the build spells the name
case "$(printf '%s' "$model" | tr -d ' ' | tr '[:upper:]' '[:lower:]')" in
*titan2*) ;;
*)	say "this phone says it is a \"$model\", not a titan 2. the side-key settings are the titan's own."
	printf 'set it up anyway? [y/N] '; read -r a; case "$a" in y|Y) ;; *) exit 1 ;; esac ;;
esac

t=$(mktemp -d "${TMPDIR:-/tmp}/titan-hooks.XXXXXX") || die "no temp dir"
trap 'rm -rf "$t"' EXIT
if [ $# -gt 0 ]; then
	[ -f "$1" ] || die "no such apk: $1"
	apk=$1
else
	say "downloading the app"
	command -v curl >/dev/null 2>&1 || die "curl is not installed"
	curl -fsSL -o "$t/titan-hooks.apk" "$URL" || die "download failed: $URL"
	apk=$t/titan-hooks.apk
fi

say "installing"
adb install -r "$apk" >/dev/null || die "install failed -- if an older titan hooks signed by someone else is on the phone, uninstall it first"
# notification access lets it see the music player's controls (it never reads
# notifications); all-files access lets it delete a song it did not create
adb shell cmd notification allow_listener "$PKG/.MediaListener"
adb shell appops set --uid "$PKG" MANAGE_EXTERNAL_STORAGE allow
adb shell pm grant "$PKG" android.permission.READ_MEDIA_AUDIO

# a binding this replaces is printed first, so it can be put back by hand
say "binding the side keys"
bind() {   # KEY PRESS ACTIVITY
	was=$(adb shell settings get system "${1}_${2}_press_activity" | tr -d '\r')
	case "$was" in null|''|"$PKG.$3") ;; *) say "  ${1} ${2} press was: $was" ;; esac
	adb shell settings put system "${1}_${2}_press_package" "$PKG"
	adb shell settings put system "${1}_${2}_press_activity" "$PKG.$3"
}
bind func1 double MusicDelete
bind func2 short MediaNext
bind func2 double MediaNext   # the bottom key can bounce into a double press

say "done."
say "  bottom key, one press: next track, in any music app"
say "  top key, double press: deletes the song musicolet is playing, from the Music folder"
say "  both work with the screen lit, the lock screen too; not with the screen off"
