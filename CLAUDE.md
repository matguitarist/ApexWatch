# ApexWatch

A native macOS companion app and watchface designer for the Apex Fit PLUS smartwatch (East Apex `0x8800`/`0x9900` BLE protocol).

Shared rules for my Mac apps (build and check, design rules, skills, git):
@~/.claude/mac-app-conventions.md

Shared rules for how every project is laid out and named:
@~/.claude/project-layout.md

## Layout

- `Sources/ApexWatch/` the SwiftUI Mac app. `App.swift` has the window, menus, and store location.
- `Sources/ApexWatchKit/` BLE protocol (`0x8800`/`0x9900`), LVGL dial compiler, presets, and editable `DialDocument` model with no SwiftUI. Tests in `Tests/ApexWatchKitTests/`.
- `Sources/ApexWatchCLI/` the `apexwatch` command-line tool.
- `Package.swift` a Swift package. There is no Xcode project.
- `build.sh` builds, signs, and installs `~/Applications/ApexWatch.app`.
- Release: `tools/release.sh <version>` (settings in `release.conf`, version in `Info.plist.in`). Use the `mac-release` skill.
- `docs/` the brief (`BRIEF.md`) and user stories (`STORIES.md`).

## Checks specific to this app

- Never test against real data in `~/Library/Application Support/ApexWatch/`.
- All watchface binaries must stay under `512 KB` with even LVGL sprite dimensions.
