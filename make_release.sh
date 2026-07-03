#!/bin/bash
set -euo pipefail

projectDirectory="$(cd "$(dirname "$0")" && pwd)"
cd "$projectDirectory"

appBundle="$projectDirectory/RMD.app"
distributionDirectory="$projectDirectory/dist"

versionString="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$projectDirectory/Info.plist")"
zipName="RMD-$versionString.zip"

echo "==> Building and bundling RMD $versionString"
./build.sh >/dev/null
./bundle_tools.sh >/dev/null

echo "==> Creating $zipName"
rm -rf "$distributionDirectory"
mkdir -p "$distributionDirectory"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$appBundle" "$distributionDirectory/$zipName"

shaValue="$(shasum -a 256 "$distributionDirectory/$zipName" | awk '{print $1}')"

echo "==> Done"
echo "    zip:    $distributionDirectory/$zipName"
echo "    sha256: $shaValue"
echo
echo "Next steps:"
echo "  1. Create GitHub Release v$versionString and attach the zip above."
echo "  2. In your tap's Casks/rmd.rb set version \"$versionString\" and"
echo "     sha256 \"$shaValue\", then push."

# make_release.sh produces the distributable artifact for a Homebrew cask release.
# It builds the app, bundles the metadata tools inside it, then packs RMD.app into
# a zip with ditto (which preserves the code signature and resource forks). It
# prints the sha256 that must go into the cask. The app is ad-hoc signed by
# build.sh and bundle_tools.sh; there is no notarization step because RMD ships
# without a paid Apple Developer account, and the cask strips quarantine on
# install instead.
