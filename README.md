# Known Host Editor

A local macOS SwiftUI utility for reviewing and safely deleting entries from `~/.ssh/known_hosts`.

## Features

- Loads `~/.ssh/known_hosts` directly on macOS.
- Shows normal, hashed, comment, blank, and invalid lines.
- Searches visible host, key, comment, and raw-line metadata.
- Stages deletions before saving.
- Creates `known_hosts.backup-YYYYMMDD-HHMMSS` beside the file before every write.
- Preserves untouched lines exactly, including original line endings.
- Restores the latest backup from the toolbar.

## Run

Open `KnownHostEditor.xcodeproj` in Xcode and run the `KnownHostEditor` scheme.

## Shortcuts

- `Command-S`: save staged deletions.
- `Command-R`: reload `known_hosts`.
- `Shift-click`: select a range of rows.
- `Command-click`: add or remove one row from the selection.
- `Shift-Command-click`: add a range of rows to the selection.
- `Command-Delete`: delete or restore selected entries.
- `Command-A`: select all entries in the current filter/search result.
- `Escape`: clear selection.
- `Command-Z`: restore the latest backup.
- `Command-Shift-B`: reveal the backup folder.
- `Command-F`: focus search.

## Test

```sh
xcodebuild test -scheme KnownHostEditor -destination 'platform=macOS'
```

The app is intentionally unsandboxed so it can read and write `~/.ssh/known_hosts`.

## Releases

Every push to `main` or `master` builds `KnownHostEditor.app`, zips it, creates an automatic tag, and publishes the zip through GitHub Releases.
