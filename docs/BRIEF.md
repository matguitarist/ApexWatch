# ApexWatch

A native macOS companion app and watchface designer for the Apex Fit PLUS smartwatch (East Apex `0x8800`/`0x9900` BLE protocol).

## Replaces
- East Apex's closed mobile-only **ApexWear** app for watchface management, clock sync, and device inspection on the Mac.

## Main jobs
0. **Health:** Keep the watch's records (activity, heart rate, sleep, blood oxygen, stress, workouts) on the person's own device and show them by day, week, month and year, with goals and trends.
1. **Watch Dashboard:** Connect over BLE, inspect watch info/battery/clock/profile/goals, sync Mac time, and monitor live `0x8800` events.
2. **Watchface Gallery:** Browse built-in Apple Watch–inspired presets (Modular, Ultra, California, Meridian) and saved custom dials with live `240 × 280` previews and one-click BLE upload.
3. **Watchface Designer:** Visually design `240 × 280` watchfaces on a live canvas—pick backgrounds, bezels, analog hands, digital time, and live complications (weekday, month, day, battery, heart rate, steps, calories), track the `512 KB` flash budget, export `.bin`, and push straight to the watch.

## Data
- `DialDocument`: id, name, background style/image, ordered `DialLayerSpec` array, modified date (saved as JSON in `~/Library/Application Support/ApexWatch/dials/`).
- `WatchSnapshot`: watchId, watchType, firmwareVersion, bleMac, lcd size, battery level/charging, watch time, user profile, daily goals, last seen timestamp.
- `UploadJob`: dial name, byte size, CRC-16, progress (0..1), state (`idle`, `connecting`, `uploading`, `done`, `failed`).

## Platforms
- **Android** — Kotlin, Compose, Material 3 in `android/`: replaces the ApexWear phone app (health sync, notifications, find phone, weather, watch settings). Both sides read and write the same health file; `shared/health-cases.json` holds the test vectors.
- **Mac first** — Swift 6, SwiftUI, CoreBluetooth, CoreGraphics (`ApexWatch` app + `ApexWatchKit` library + `apexwatch` CLI).

## Shape
- Single sidebar window (Health: `Summary`, `Activity`, `Heart`, `Sleep`, `Vitals`, `Workouts`; Watch: `Watch`, `Gallery`, `Designer`, `Log`), local JSON files, works offline, no accounts, no cloud.

## System hooks
- CoreBluetooth (`CBCentralManager` / `CBPeripheral`, unbonded BLE on services `0x8800` and `0x9900`).

## Reference
- Apple Watch Faces gallery (Modular, Ultra, California, Meridian) for dial design; UnbloatMyMac for the house macOS 26 SwiftUI shell.

## Look
- Native macOS 26 Liquid Glass, customizable accent color (`ThemeStore`), light and dark mode follow the Mac. English and French.

## Not in version one
- Cloud sync, user accounts, or downloading dials from East Apex's servers.
- Firmware (`.ufw` / RTOS) flashing or Jieli RCSP bootloader modifications.
- Phone call audio (Classic Bluetooth HFP/A2DP).
