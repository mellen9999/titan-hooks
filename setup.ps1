# setup.ps1 -- setup.sh for windows: put titan hooks on a unihertz titan 2
# plugged into this pc: install the app, give it its three grants, bind the
# side keys (top key double press = music delete, bottom key press = next track).
#
#   powershell -ExecutionPolicy Bypass -File setup.ps1            the newest release
#   powershell -ExecutionPolicy Bypass -File setup.ps1 my.apk     an apk you built
#
# needs adb (winget install Google.PlatformTools) and the phone with usb
# debugging on (readme: "easy setup"). windows powershell 5.1 and powershell 7.
param([string]$Apk)
$ErrorActionPreference = 'Stop'
$Pkg = 'org.heatsync.titanhooks'
$Url = 'https://github.com/mellen9999/titan-hooks/releases/latest/download/titan-hooks.apk'

function Die($m) { Write-Host "setup: $m" -ForegroundColor Red; exit 1 }
# adb, and stop at the first step that fails -- a native command's failure
# is not an error powershell stops on by itself
function Invoke-Adb {
	$out = & $AdbExe @args 2>&1
	if ($LASTEXITCODE -ne 0) { Die "adb $($args -join ' ') failed: $out" }
	return (($out | Out-String) -replace "`r", '').Trim()
}

# the program itself, never a function or alias of the same name
$AdbExe = Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
if (-not $AdbExe) {
	Die "adb is not installed -- run: winget install Google.PlatformTools  then open a new powershell window and run this again"
}
$list = (& $AdbExe devices) -split "`n" | Select-Object -Skip 1 | ForEach-Object { $_.Trim() } | Where-Object { $_ }
$ready = @($list | Where-Object { $_ -match "`tdevice$" })
if ($ready.Count -ne 1) {
	if ($list -match "`tunauthorized$") { Die "the phone has not allowed this pc yet -- unlock it, tap allow on the usb debugging prompt, then run this again" }
	if ($ready.Count -eq 0) { Die "no phone found -- plug it in with usb debugging on (readme: easy setup), then run this again. still nothing: use wireless debugging (readme)" }
	Die "$($ready.Count) phones are plugged in -- leave only the titan plugged in"
}
$model = Invoke-Adb shell getprop ro.product.model
# compared without case or spaces, however the build spells the name
if (($model -replace ' ', '').ToLower() -notlike '*titan2*') {
	Write-Host "this phone says it is a `"$model`", not a titan 2. the side-key settings are the titan's own."
	if ((Read-Host 'set it up anyway? [y/N]') -notmatch '^[yY]$') { exit 1 }
}

$tmp = $null
try {
	if ($Apk) {
		if (-not (Test-Path -PathType Leaf $Apk)) { Die "no such apk: $Apk" }
	} else {
		Write-Host 'downloading the app'
		[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
		$tmp = Join-Path ([IO.Path]::GetTempPath()) ("titan-hooks-" + [guid]::NewGuid() + ".apk")
		try { Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $tmp } catch { Die "download failed: $Url" }
		$Apk = $tmp
	}

	Write-Host 'installing'
	$null = & $AdbExe install -r $Apk 2>&1
	if ($LASTEXITCODE -ne 0) { Die "install failed -- if an older titan hooks signed by someone else is on the phone, uninstall it first" }
	# notification access lets it see the music player's controls (it never reads
	# notifications); all-files access lets it delete a song it did not create
	$null = Invoke-Adb shell cmd notification allow_listener "$Pkg/.MediaListener"
	$null = Invoke-Adb shell appops set --uid $Pkg MANAGE_EXTERNAL_STORAGE allow
	$null = Invoke-Adb shell pm grant $Pkg android.permission.READ_MEDIA_AUDIO

	# a binding this replaces is printed first, so it can be put back by hand
	Write-Host 'binding the side keys'
	function Bind($key, $press, $activity) {
		$was = Invoke-Adb shell settings get system "${key}_${press}_press_activity"
		if ($was -and $was -ne 'null' -and $was -ne "$Pkg.$activity") { Write-Host "  $key $press press was: $was" }
		$null = Invoke-Adb shell settings put system "${key}_${press}_press_package" $Pkg
		$null = Invoke-Adb shell settings put system "${key}_${press}_press_activity" "$Pkg.$activity"
	}
	Bind func1 double MusicDelete
	Bind func2 short MediaNext
	Bind func2 double MediaNext   # the bottom key can bounce into a double press

	Write-Host 'done.'
	Write-Host '  bottom key, one press: next track, in any music app'
	Write-Host '  top key, double press: deletes the song musicolet is playing, from the Music folder'
	Write-Host '  both work with the screen lit, the lock screen too; not with the screen off'
} finally {
	if ($tmp -and (Test-Path $tmp)) { Remove-Item -Force $tmp }
}
