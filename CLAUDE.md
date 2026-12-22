# ApexWatch

Health, watch settings and watchfaces for the Apex Fit PLUS smartwatch (East Apex `0x8800`/`0x9900` BLE protocol): a native Mac app, and an Android app that replaces the maker's ApexWear.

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
- `android/` the Android app (Kotlin, Compose; package `io.github.matguitarist.apexwatch`). `core/` is the Kotlin twin of `ApexWatchKit` (no Android imports), `ble/` the connection, `watch/` the service, notifications and calls, `health/` Health Connect, `ui/` the screens.
- `shared/health-cases.json` frames both sides must decode the same, and `shared/insight-cases.json` nights both must score the same. Changing a record, the health JSON, the sleep score or the usual range means changing Swift, Kotlin and these cases together.
- A new watchface goes in `MoreDials.swift`, laid out with `DialCanvas`, plus a `DialStyle` case and a preset.
- `docs/` the brief (`BRIEF.md`) and user stories (`STORIES.md`).

## Checks specific to this app

- Android: `cd android && ./gradlew -q :app:testDebugUnitTest`, then `tools/snap-android.sh [page ...]` for the touched pages. `tools/gen-android-dials.sh` packs the Mac's watchfaces into the app before a release build.
- With the real watch: `APP_STORE=/tmp/ApexWatch-live.json APP_LIVE=1 ApexWatch --livetest` on the Mac, `tools/live-android.sh` on the phone. The watch erases what it uploads: keep the records a live check leaves behind.
- Only save-then-acknowledge: never answer an `8803` frame before it is on disk.
- Never test against real data in `~/Library/Application Support/ApexWatch/`.
- All watchface binaries must stay under `512 KB` with even LVGL sprite dimensions.
