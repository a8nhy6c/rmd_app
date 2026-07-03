# RMD - Remove Metadata

RMD is a lightweight macOS menu bar app that removes metadata from your files. You
select files in Finder, right click, choose **Remove metadata**, and RMD strips the
metadata in place. It does not make copies, it modifies the selected files directly.

RMD is built for privacy. It works fully offline, makes no network connections, sends
no data anywhere, and never asks you to create an account or sign in.

Supported file types:

- **Images:** jpeg / jpg, png
- **Documents:** pdf
- **Video:** mp4, m4v, mov, mkv, webm, avi, flv, 3gp, 3g2, ts
- **Audio:** mp3, m4a, flac, wav, aiff, ogg, opus, wv

More types will come in future versions.

## Requirements

- macOS 12 (Monterey) or later
- [Homebrew](https://brew.sh)

## Install

```
brew tap <your-github-username>/rmd
brew install --cask rmd
```

Or in one line (this taps automatically):

```
brew install --cask <your-github-username>/rmd/rmd
```

### First run setup

RMD is distributed without a paid Apple Developer signature, so macOS needs two one
time confirmations the first time:

1. **Gatekeeper.** If macOS refuses to open the app on first launch, open it once with
   a right click on RMD.app then choose **Open**. After that it launches normally.
2. **Enable the Finder service.** If **Remove metadata** does not appear when you right
   click files, turn it on once in **System Settings > Keyboard > Keyboard Shortcuts >
   Services** (look under the Files and Folders section and tick **Remove metadata**).

## How to use

1. Select one or more supported files (see the list above) in Finder.
2. Right click and choose **Services > Remove metadata**.
3. The **R** icon in the menu bar blinks green while RMD works.
4. Click the **R** icon to see the history and status of each file.

You can also drag files straight onto the **R** icon, or click the **R** and choose
**Remove metadata from files...** to pick files.

### Status labels in the history

Click the **R** icon to see recent files. Each file shows one of these labels:

| Label | Meaning |
|-----------|---------|
| `[Queue]` | The file is waiting its turn in the current batch. |
| `[Working]` | RMD is removing metadata from this file right now. |
| `[Done]` | Metadata was removed and RMD verified the file is clean. |
| `[!]` | Metadata was removed, but a check found some data still remained. |
| `[X]` | The file could not be processed (for example an unsupported or unreadable file). |

RMD verifies every file after cleaning by reading it back, so `[Done]` means the file
was checked and confirmed clean, not just that a command ran.

## Start at login

Click the **R** icon and toggle **Start at login** so the menu bar icon comes back
after you restart your Mac. This is a macOS login item (auto start), not an account,
and it involves no network access. It is off until you turn it on.

## Uninstall

Remove the app but keep your settings and history:

```
brew uninstall --cask rmd
```

Remove everything, including settings and history:

```
brew uninstall --cask --zap rmd
```

Uninstalling removes the app, its start at login entry, and the Finder **Remove
metadata** service. It does **not** touch the files you already cleaned, those are your
own documents.

### Manual uninstall

If you installed without Homebrew, or want to remove everything by hand:

```
osascript -e 'quit app "RMD"'
rm -rf /Applications/RMD.app
rm -f  ~/Library/Preferences/com.rmd.app.plist
rm -rf ~/Library/Application\ Support/RMD
rm -rf ~/Library/Caches/com.rmd.app
rm -rf ~/Library/Saved\ Application\ State/com.rmd.app.savedState
/System/Library/CoreServices/pbs -flush
```

## Privacy

RMD makes no network connections, collects no telemetry, and needs no account. All
metadata removal happens locally on your Mac.

## Building from source

For development you can build and run without Homebrew packaging:

```
./build.sh          # compiles and assembles RMD.app
./bundle_tools.sh   # bundles exiftool, ffmpeg, qpdf, pngcrush inside the app
open RMD.app
```

`build.sh` needs Xcode and the Swift toolchain. The metadata removal is done by
exiftool, pngcrush, qpdf and ffmpeg, which `bundle_tools.sh` copies inside the app so
the shipped app is self contained and offline.
