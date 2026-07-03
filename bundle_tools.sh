#!/bin/bash
set -euo pipefail

projectDirectory="$(cd "$(dirname "$0")" && pwd)"
appBundle="$projectDirectory/RMD.app"
resources="$appBundle/Contents/Resources"
binDirectory="$resources/bin"
libDirectory="$resources/lib"
exiftoolDirectory="$resources/exiftool"

if [ ! -d "$appBundle" ]; then
    echo "error: $appBundle not found. Run ./build.sh first." >&2
    exit 1
fi

echo "==> Cleaning previous bundled tools"
rm -rf "$binDirectory" "$libDirectory" "$exiftoolDirectory"
mkdir -p "$binDirectory" "$libDirectory" "$exiftoolDirectory"

echo "==> Bundling exiftool (portable perl layout, uses system /usr/bin/perl)"
exiftoolBinary="$(readlink -f /opt/homebrew/bin/exiftool)"
exiftoolCellar="$(dirname "$(dirname "$exiftoolBinary")")"
cp "$exiftoolCellar/libexec/bin/exiftool" "$exiftoolDirectory/exiftool"
cp -R "$exiftoolCellar/libexec/lib/perl5" "$exiftoolDirectory/lib"
sed -i '' '1s|.*|#!/usr/bin/perl|' "$exiftoolDirectory/exiftool"
chmod +x "$exiftoolDirectory/exiftool"

echo "==> Copying C tool binaries"
for toolName in ffmpeg ffprobe qpdf pngcrush; do
    cp "$(readlink -f /opt/homebrew/bin/$toolName)" "$binDirectory/$toolName"
    chmod +w "$binDirectory/$toolName"
done

echo "==> Relocating dynamic libraries with dylibbundler"
# stdin is closed and a hard timeout is applied so dylibbundler can never block
# on its interactive "please specify path" prompt for an unresolved @rpath lib.
# The -s search paths let it resolve @rpath libraries (libqpdf, ffmpeg libs)
# without prompting in the first place.
perl -e 'alarm 600; exec @ARGV' dylibbundler -of -b -cd \
    -d "$libDirectory" \
    -p "@executable_path/../lib/" \
    -s /opt/homebrew/lib \
    -x "$binDirectory/ffmpeg" \
    -x "$binDirectory/ffprobe" \
    -x "$binDirectory/qpdf" \
    -x "$binDirectory/pngcrush" </dev/null

echo "==> Re-signing app (ad-hoc) after adding binaries"
codesign --force --deep --sign - "$appBundle"

echo "==> Bundled tool inventory"
echo "    exiftool: $exiftoolDirectory/exiftool"
ls "$binDirectory"
echo "    libs: $(ls "$libDirectory" | wc -l | tr -d ' ') dylibs in $libDirectory"
echo "==> Done."

# bundle_tools.sh makes RMD.app self contained so it runs with no Homebrew and
# no network. It runs after build.sh.
#
# exiftool is a Perl program, so it is bundled in its native portable layout: the
# exiftool script sits next to its lib directory of Perl modules, and the shebang
# is rewritten to the system /usr/bin/perl that ships with every macOS. No Perl
# runtime needs bundling.
#
# ffmpeg, ffprobe, qpdf and pngcrush are compiled binaries with many Homebrew
# dylib dependencies. dylibbundler copies every dependency (recursively) into
# Contents/Resources/lib and rewrites the load paths to @executable_path/../lib
# so they resolve relative to the app rather than to /opt/homebrew.
#
# The whole bundle is then re-signed ad-hoc because adding binaries invalidates
# the earlier signature. ToolPaths prefers these bundled copies over any system
# copy, so a shipped RMD.app uses only what is inside it.
#
# Note: the PDF deep object walk uses pikepdf, which needs a Python runtime that
# is not bundled here. When Python is absent the engine falls back to exiftool
# plus qpdf --linearize, which still removes the document info and XMP metadata
# and flattens the incremental history. Bundling Python (or replacing pikepdf
# with a native PDFKit pass) is tracked as follow up work.
