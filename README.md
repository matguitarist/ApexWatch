# ApexWatch

> [Version française](README.fr.md)

A Mac app, and a `CoreBluetooth` command line, for the **Apex Fit PLUS Smart Watch** (East Apex / Zhuhai Jieli JL SoC). It keeps your health data on your own device: no account, no cloud.

- **Health:** daily summary with goal rings, activity, heart rate, sleep stages, blood oxygen, stress, and workouts, by day, week, month, or year. Export as JSON or a spreadsheet.
- **Watch:** goals, all-day monitoring, brightness, vibration, clock, find my watch.
- **Watchfaces:** 24 faces, digital and analog, with days and labels in English or French, a designer, and upload to the watch.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/summary-dark.webp">
  <img src="docs/screenshots/summary-light.webp" alt="ApexWatch daily health summary with goal rings, heart rate, sleep, and activity">
</picture>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/gallery-dark.webp">
    <img src="docs/screenshots/gallery-light.webp" width="49%" alt="ApexWatch watchface gallery">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/designer-dark.webp">
    <img src="docs/screenshots/designer-light.webp" width="49%" alt="ApexWatch watchface designer">
  </picture>
</p>

The Android app in `android/` does the same on a phone and takes over from ApexWear: it stays connected in the background, syncs health records, shows notifications and calls on the watch, rings the phone when the watch looks for it, sets alarms and reminders, has a home screen widget, sends the weather, and can copy records to Health Connect. Both apps read each other's health exports.

These readings are for wellness, not for medical use.

## Download

- **Mac:** [ApexWatch.dmg](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.dmg), for macOS 26 or later.
- **Android:** [ApexWatch.apk](https://github.com/matguitarist/ApexWatch/releases/latest/download/ApexWatch.apk), for Android 14 or later.

The watch talks to one device at a time: disconnect it from ApexWear, or from the other app, before you connect.

## Build

```zsh
./build.sh                                                            # the app
swift build --scratch-path ~/Library/Developer/ApexWatch/build        # the command line
tools/gen-android-dials.sh && (cd android && ./gradlew :app:assembleDebug)   # the Android app
```

## Usage

Make sure your phone's Bluetooth is temporarily disconnected so the watch advertises, then run:

```zsh
~/Library/Developer/ApexWatch/build/debug/apexwatch info
~/Library/Developer/ApexWatch/build/debug/apexwatch battery
~/Library/Developer/ApexWatch/build/debug/apexwatch time
~/Library/Developer/ApexWatch/build/debug/apexwatch sync-time
~/Library/Developer/ApexWatch/build/debug/apexwatch query 44
~/Library/Developer/ApexWatch/build/debug/apexwatch monitor
```

## Reverse-Engineered Protocol Notes

- **Chipset:** Zhuhai Jieli (JL) Bluetooth 5.3 SoC (`ManufacturerId: 0x05D6`)
- **Display:** `240 × 280` rectangular LCD (`preview 160 × 186 r=24`, max dial `512 KB`)
- **Service `0x8800`** (`8801` command/reply, `8802` watch events, `8803` health sync):
  - Framing: `[0xEA] [uint16_le length] [uint16_le msg_id] [Protobuf payload] [0xEF]`
  - `msg_id = 2`: generic read request (`field 1 = target_msg_id`)
  - `msg_id = 3`: WatchInfo
  - `msg_id = 4`: UserProfile (age, height cm, weight g)
  - `msg_id = 5`: WatchTime (read & sync)
  - `msg_id = 7`: Brightness
  - `msg_id = 8`: Screen timeout (s)
  - `msg_id = 9`: BatteryInfo (`f1`: charging, `f2`: level %)
  - `msg_id = 10`: Language & supported language list
  - `msg_id = 15`: DailyGoals (steps, cal, distance m, sport s, sleep s)
  - `msg_id = 19`: Notification or call (`f1` id, `f2` 0 add, 2 remove, `f3` app, `f4` title, `f5` text, `f6` date)
  - `msg_id = 20`: Weather (`f2` now, `f3` place, `f4` one message per day)
  - `msg_id = 26`: HeartRateAlert (high/low bpm)
  - `msg_id = 44`: DeviceCapabilities (feature flags)
  - `msg_id = 13`: Do Not Disturb (`f1` schedule on, `f2`-`f5` from and to, `f6` the watch's own switch, which wins)
  - `msg_id = 18`: Move reminder (`f1` minutes, `f2` days, `f3`-`f6` from and to, `f7` steps, `f8` 11 on, 10 off)
  - `msg_id = 22`: Alarms (`f1` 0 add, 1 edit, 2 delete, `f2` id, `f3` the alarms; days are bits from Sunday); the answer is `23` (`f1` 0 taken)
  - `msg_id = 28`: Raise to wake (`f1` on)
  - `msg_id = 45`: Reminders by type (`f1` 0 drink water, 1 wash hands, 2 medicine)
  - `msg_id = 12`: Device operation (`10` ring the watch, `11` stop)
  - `msg_id = 17`: All-day heart rate interval (minutes, `0` off)
  - `msg_id = 29`: Ask for a kind of health history (1 to 10); the records come on `8803`
  - `msg_id = 40`: Today's totals (steps, cal, cm, s)
  - `msg_id = 48`: Start a reading (`f1`: 1 heart rate, 2 stress, 3 blood oxygen); the result is `2009` on `8802`
  - `msg_id = 50`, `51`: Blood oxygen during sleep, stress (`f1` on, `f2` interval)
  - `msg_id = 53`: Vibration (0 light, 1 medium, 2 strong, 3 off)
  - `msg_id = 2001` (`8802`): Request from the watch (`0` find phone, `8` upload finished)
  - `msg_id = 2006` (`8802`): Negotiated MTU payload size
  - `8803` history: `3001` activity, `3002` sleep, `3003` heart rate, `3005` workouts, `3006` blood oxygen, `3007` stress, `3010` resting heart rate. Answering with `3000` makes the watch erase what it sent, so ApexWatch writes the frame to disk first.
- **Service `0x9900`** (`9901` control/notify, `9902` bulk write):
  - Dial upload protocol: `msg_id = 9001` start frame on `9901` (`f1=7` `user_wf`, `f3/f4=size`, `f5=CRC-16/CCITT-FALSE` as signed int16, `f6=0x06A00000`, `f7=2048` block size, `f8=1`, `f9=1`), followed by 2048-byte blocks on `9902` ACKed by `msg_id = 9000` (`f2=0` ready, `f2=3` block ACK + offset, `f2=5` complete).

## Watchface `.bin` Format (`0x20B8` Header + LVGL Assets)

- **`0x0000..0x0003`:** Flash address `0x06A00000` (`uint32_le`, stripped before `9902` streaming)
- **`0x000C..0x001F`:** Version string (`"00100"`)
- **`0x006C..0x008F`:** Dial ID string (stamped by companion app before CRC)
- **`0x0090..0x00B7`:** Ordered list of layer types (`uint8[]`, zero-terminated)
- **`0x00B8..0x20B7`:** Packed layer descriptors (offsets relative to `0x20B8`):
  - **Type `1` — Background (`12 B`):** `[type, sub=0, x:u16, y:u16, pad:u16, img_off:u32]`
  - **Type `2` — Analog Hand (`24 B`):** `[type, sub, x:u16, y:u16, pad:u16, img_off:u32, h:u16, w:u16, start_angle:u16, end_angle:u16, pivot_x:u16, pivot_y:u16]`
    - `sub`: `1` = Hour, `2` = Minute, `3` = Second
  - **Type `6` — Indexed Slot (`132 B`):** `[type, sub, x:u16, y:u16, pad:u16, img_offs[31]:u32]`
    - `sub`: `1/2` Hour tens/ones, `3/4` Minute tens/ones, `7` Month name (12 imgs), `8/9` Month tens/ones, `10/11` Day tens/ones, `23` Battery icon (6 levels), `24` AM/PM (2 imgs), `31` Weekday (7 imgs)
  - **Type `11` — Live Counter (`136 B`):** `[type, sub, box_w:u16, box_h:u16, x:u16, y:u16, digits:u8, align:u8, spacing:u16, pad:u16, img_offs[30]:u32]`
    - `sub`: `3` = Heart Rate (3 digits), `4` = Steps (5 digits), `5` = Calories (4 digits)
- **`0x20B8..`:** Raw LVGL `lv_img_header_t` images (`cf=4` Big-Endian RGB565, `cf=5` Big-Endian RGB565 + 8-bit Alpha), starting with the `160×186` menu preview at offset `0`.

## Thanks

The health messages were worked out with the help of [blerivo](https://github.com/Vestcodes/blerivo) (Apache-2.0) and East Apex's public SDK headers. No code was copied from either.

## License

MIT — see [LICENSE](LICENSE).
