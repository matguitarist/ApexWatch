# ApexWatch

A macOS Swift CLI (`CoreBluetooth`) for communicating with the **Apex Fit PLUS Smart Watch** (East Apex / Zhuhai Jieli JL SoC).

## Build

```zsh
swift build --scratch-path ~/Library/Developer/ApexWatch/build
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
  - `msg_id = 26`: HeartRateAlert (high/low bpm)
  - `msg_id = 44`: DeviceCapabilities (feature flags)
  - `msg_id = 45`: SedentaryReminder
  - `msg_id = 53`: Current dial index
  - `msg_id = 2001` (`8802`): Big-data sync complete
  - `msg_id = 2006` (`8802`): Negotiated MTU payload size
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
