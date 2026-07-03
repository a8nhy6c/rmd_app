#!/bin/bash
set -euo pipefail

projectDirectory="$(cd "$(dirname "$0")" && pwd)"
cd "$projectDirectory"

buildConfiguration="release"
appName="RMD"
appBundle="$projectDirectory/$appName.app"

echo "==> Building Swift executable ($buildConfiguration)"
swift build -c "$buildConfiguration"
builtExecutable="$(swift build -c "$buildConfiguration" --show-bin-path)/$appName"

echo "==> Assembling $appName.app"
rm -rf "$appBundle"
mkdir -p "$appBundle/Contents/MacOS"
mkdir -p "$appBundle/Contents/Resources"

cp "$builtExecutable" "$appBundle/Contents/MacOS/$appName"
cp "$projectDirectory/Info.plist" "$appBundle/Contents/Info.plist"
cp "$projectDirectory/Sources/RMD/Resources/pdf_clean.py" "$appBundle/Contents/Resources/pdf_clean.py"

echo "==> Ad-hoc signing"
codesign --force --deep --sign - "$appBundle"

echo "==> Registering Finder service"
lsregisterPath="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$lsregisterPath" -f "$appBundle" || true
/System/Library/CoreServices/pbs -flush || true

echo "==> Done: $appBundle"
echo "    Launch with: open \"$appBundle\""

# build.sh compiles the SwiftPM executable and assembles it into a runnable
# RMD.app bundle by hand. It copies the built binary into Contents/MacOS, the
# Info.plist (which declares the NSServices "Remove metadata" item) into
# Contents, and the pikepdf helper script into Contents/Resources where
# Bundle.main can find it.
#
# The app is ad-hoc signed (codesign --sign -) which is free and lets it run on
# Apple Silicon. Because the bundle is built locally it carries no quarantine
# flag, so it launches without a Gatekeeper block during development.
#
# Finally it registers the bundle with Launch Services and flushes the pasteboard
# services cache so the "Remove metadata" item shows up in Finder's right click
# Services submenu without needing a logout. The first time, it may still need to
# be enabled once in System Settings > Keyboard > Keyboard Shortcuts > Services.
