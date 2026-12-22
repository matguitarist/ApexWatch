# ApexWatch Stories

## M1 Core Loop (0.1.0)

### S-001 Scaffold ApexWatch Mac app and ApexWatchKit
As the user, I open ApexWatch on macOS and see a clean sidebar window with Watch, Gallery, Designer, and Log pages, while `ApexWatchKit` holds the shared BLE protocol and LVGL dial compiler.
Screens: watch, gallery, designer, log, settings-general, settings-appearance, settings-updates
Acceptance:
- [unit] `ApexWatchKit` builds and passes unit tests for Protobuf, `EAFrame`, CRC-16/CCITT-FALSE, and `DialBinary`.
- [self] Store opens in `/tmp`, writes a log line, and loads the built-in dial presets.
- [snap] Light and dark snapshots for every sidebar page and Settings tab pass grid checks.
Status: in_progress

### S-002 Connect to Apex Fit PLUS and view live Watch Dashboard
As the user, I click Connect on the Watch page to read live watch info (firmware, serial, MAC, display specs), battery %, clock, profile, goals, and HR alerts over BLE.
Screens: watch
Depends: S-001
UX: Watch page shows a calm connection status card (Disconnected / Scanning / Connected) with a single Connect button, then grouped cards for Device, Battery & Time, Profile & Goals.
Acceptance:
- [unit] `WatchInfo`, `BatteryInfo`, `WatchTime`, `UserProfile`, and `DailyGoals` decode sample Protobuf payloads.
- [live] Connects to a real Apex Fit PLUS over BLE and populates all fields.
- [snap] Seeded Watch page renders cleanly in light and dark mode in English and French.
Status: todo

### S-003 One-click time sync from Watch Dashboard
As the user, I click Sync Time on the Watch page to set the watch's clock and timezone to my Mac's current local time.
Screens: watch
Depends: S-002
UX: Inline button beside the watch clock with a brief confirmation badge when the watch acknowledges `msg_id = 5`.
Acceptance:
- [unit] `WatchTime(date:timeZone:).encodeFrame()` produces a valid `msg_id = 5` frame for positive and negative UTC offsets.
- [live] Syncs Mac local time to a real Apex Fit PLUS and verifies via `msg_id = 5` readback.
Status: todo

### S-004 Watchface Gallery with live previews and one-click BLE push
As the user, I browse built-in Apple Watch–inspired faces (Modular, Ultra, California, Meridian) and my saved custom dials in a grid, and click Push to Watch to upload any dial over `0x9900` with a live progress bar.
Screens: gallery
Depends: S-001
UX: Adaptive card grid with rounded `240 × 280` watch previews, KB size badge, and a Push button that turns into a determinate progress bar during upload.
Acceptance:
- [unit] All 4 built-in presets compile under 512 KB with even sprite dimensions and valid `0x06A00000` headers.
- [snap] Gallery grid renders cleanly in light and dark mode with all 4 presets.
- [live] Uploads a selected dial over `9901`/`9902` and reaches `status = 5`.
Status: todo

### S-005 Import and push any external `.bin` watchface
As the user, I drop or pick an external `.bin` watchface file to inspect its layers, preview it, and push it to the watch.
Screens: gallery
Depends: S-004
Acceptance:
- [unit] Parser reads layer counts, preview bitmap, and size from a compiled `.bin` file.
- [self] Importing a `.bin` validates size ≤ 512 KB and rejects malformed files cleanly.
Status: todo

## M2 Watchface Designer (0.2.0)

### S-006 Interactive 240 × 280 Watchface Designer canvas
As the user, I open the Designer page to edit a `DialDocument` on a live `240 × 280` preview canvas, choose a background (solid OLED, radial gradient, ticks/bezel, or photo), and see the live `KB / 512 KB` flash budget bar.
Screens: designer
Depends: S-004
UX: Split layout—left `240 × 280` watch bezel canvas with simulated time/metrics toggle, right inspector with Background, Layers, and Properties sections, plus Save, Export `.bin`, and Push to Watch toolbar actions.
Acceptance:
- [unit] `DialDocument` round-trips through JSON and compiles via `DialBinary` under 512 KB.
- [self] Creating, editing, and saving a custom `DialDocument` persists in the store and appears in Gallery.
- [snap] Designer page renders cleanly in light and dark mode with no clipped inspector controls.
Status: todo

### S-007 Add, position, and style live complication & hand layers
As the user, I add Digital Time, Analog Hands (solid or hollow), Weekday, Month, Day, Battery icon, Heart Rate, Steps, or Calories layers, drag or nudge their `(x, y)` coordinates, and customize font design, size, and color.
Screens: designer
Depends: S-006
Acceptance:
- [unit] Every layer kind serializes to valid `DialLayer` descriptors with even sprite dimensions.
- [self] Adding, reordering, and deleting layers updates the compiled byte size immediately.
- [live] A designer-created dial uploads and displays live metrics on the Apex Fit PLUS.
Status: todo

### S-008 Duplicate any preset into the Designer
As the user, I click Customize on any Gallery preset (Modular, Ultra, California, Meridian) to open an editable copy in the Designer.
Screens: gallery, designer
Depends: S-007
Acceptance:
- [self] Duplicating a preset creates a new saved `DialDocument` without altering the built-in preset.
Status: todo

## M3 Watch Control & Polish (0.3.0)

### S-009 Edit watch settings (brightness, timeout, HR alerts, goals)
As the user, I adjust screen brightness (`msg_id = 7`), screen timeout (`msg_id = 8`), HR alert thresholds (`msg_id = 26`), and daily goals (`msg_id = 15`) from the Watch page.
Screens: watch
Depends: S-002
Acceptance:
- [unit] Encoders for `msg_id = 7, 8, 15, 26` round-trip with their decoders.
- [live] Writing a setting updates the watch and reads back identically.
Status: todo

### S-010 Live BLE protocol monitor in Log / Watch inspector
As the user, I toggle live packet monitoring to watch real-time `0x8800`/`0x9900` frames and decoded Protobuf fields directly in the app.
Screens: log
Depends: S-002
Acceptance:
- [self] BLE TX/RX frames log into `LogStore` and appear in the Log viewer.
Status: todo

### S-011 App icon and French localization pass
As the user, I see a Liquid Glass app icon in the Dock and complete, natural French across every screen, button, and setting.
Screens: watch, gallery, designer, log, settings-general, settings-appearance, settings-updates
Depends: S-006
Acceptance:
- [self] `tools/l10n-check.sh` passes with zero missing French translations.
- [snap] French light and dark snapshots show no clipped labels.
Status: todo

## M4 Health (0.4.0)

### S-012 Sync health records without losing any
As the user, I sync the watch and its records are kept on my Mac, even if the app quits halfway.
Screens: summary
Acceptance:
- [unit] Every record kind decodes from `shared/health-cases.json`, and records merge by time without duplicates.
- [unit] A frame is on disk before the watch is told to forget it, and is replayed after a crash.
- [live] A sync with a real Apex Fit PLUS ends cleanly and saves today's totals. History records are still to be seen from a real watch.
Status: in_progress

### S-013 See my day and my trends
As the user, I open Summary for today's rings, latest readings, last night and the last 7 days, and open each measure by day, week, month or year.
Screens: summary, activity, heart, sleep, vitals, workouts
Acceptance:
- [self] Sample data fills every page.
- [snap] Every page in light and dark, English and French.
Status: done

### S-014 Choose what the watch records
As the user, I set all-day heart rate, stress, sleep oxygen and my goals from the Watch page.
Screens: watch
Acceptance:
- [live] Monitoring written to a real watch reads back the same.
Status: done

### S-015 Take my data with me
As the user, I export my health data as JSON or a spreadsheet, and import it on another device.
Acceptance:
- [self] An export imports back; a file that isn't one is refused.
Status: done

## M5 Android (0.5.0)

### S-016 Replace ApexWear on the phone
As the user, I use ApexWatch on Android for health, notifications, calls, find phone, weather and watch settings, so I can remove ApexWear.
Acceptance:
- [unit] `shared/health-cases.json` passes in Kotlin.
- [live] The phone stays connected in the background and forwards a notification to the watch.
Status: in_progress (built, unit test passes; the live check with the watch is still to do: `tools/live-android.sh`)

### S-017 Set alarms and reminders from the phone
As the user, I add, edit and delete the watch's alarms, and choose move and water reminders, heart rate alerts, a Do Not Disturb schedule, raise to wake and how long the screen stays on.
Acceptance:
- [unit] Each message reads back as it was written, and keeps the fields the app doesn't show.
- [snap] Alarms and Reminders in light and dark, English and French.
- [live] An alarm set on the phone rings on the watch, and each setting reads back the same.
Status: in_progress (the live check is still to do)

### S-018 See my day on the home screen
As the user, I put a widget on the home screen with today's steps, my last heart rate and last night's sleep.
Acceptance:
- [snap] The widget in light and dark.
- [live] It follows a sync.
Status: in_progress (the live check is still to do)

## M6 Insights and more faces (0.6.0)

### S-019 Know how I slept, and whether last night was usual for me
As the user, I see a sleep score out of 100 with what it is made of, last night's measures against my usual range, and my best day ever for each activity measure, on the Mac and the phone.
UX:
- Score: time asleep 50 (against the goal), steady bedtime 30 (against the last 13 nights), few interruptions 20.
- Usual range: the 28 days before, once there are seven; words as well as the dot's place say "Above usual" or "Below usual".
- States: fewer than three nights, the score leaves bedtime out and says so; fewer than seven, "Wear your watch to bed for a week to see your usual range."
Acceptance:
- [unit] `shared/insight-cases.json` passes in Swift and Kotlin.
- [snap] Summary and Sleep in light and dark, English and French.
Status: in_progress (Mac done; the phone's screens are still to look at)

### S-020 Set alarms and reminders from the Mac
As the user, I set on the Mac what the phone already sets: alarms, move and water reminders, a Do Not Disturb schedule, raise to wake, and the limits of the heart rate alert.
Acceptance:
- [unit] Each message reads back as it was written.
- [self] A new alarm is listed and dated; a deleted one is gone.
- [live] Each setting written to a real watch reads back the same.
Status: in_progress (the live check is still to do)

### S-021 More watchfaces
As the user, I choose among 24 faces: 15 digital and 9 analog, in the app's language.
Acceptance:
- [unit] Every face compiles under 512 KB with its own id.
- [live] A new face shows the right time, date and numbers on the watch.
Status: in_progress (the live check is still to do)
