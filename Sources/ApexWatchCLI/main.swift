import ApexWatchKit
import Foundation

func printUsage() {
    print("""
    apexwatch — macOS BLE CLI for the Apex Fit PLUS Smart Watch (East Apex 0x8800 protocol)

    Usage:
      apexwatch info          Show watch info, battery, time, profile, goals, and dial index
      apexwatch battery       Show battery percentage and charging status
      apexwatch time          Show the watch's current clock
      apexwatch sync-time     Sync this Mac's current local time & timezone to the watch
      apexwatch build-dials   Generate all Apple Watch-inspired .bin dials & PNG previews
      apexwatch build-presets <dir>  Write the app's built-in watchfaces as .bin and .png
      apexwatch push-dial <f> Upload a custom watchface .bin over 0x9900 (9901/9902)
      apexwatch query <id>    Send a read-only msg_id=2 query and decode its Protobuf response
      apexwatch monitor       Stay connected and print live packets from 8801/8802/8803/9901
    """)
}

let args = Array(CommandLine.arguments.dropFirst())
guard let cmd = args.first else {
    printUsage()
    exit(0)
}

let client = ApexBLEClient()

func finish(_ code: Int32 = 0) {
    client.disconnect()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
        exit(code)
    }
}

switch cmd {
case "info":
    let queries: [UInt64] = [3, 9, 5, 4, 15, 26, 53]
    var index = 0
    var results: [UInt16: Data] = [:]

    func sendNext() {
        if index >= queries.count {
            if let d = results[3] {
                let w = WatchInfo(protobuf: d)
                print("Watch:      \(w.watchType)")
                print("Serial:     \(w.watchId)")
                print("Firmware:   \(w.firmwareVersion)")
                print("BLE MAC:    \(w.bleMac)")
                print("Display:    \(w.lcdWidth)x\(w.lcdHeight) (preview \(w.previewWidth)x\(w.previewHeight) r=\(w.previewRadius), max dial \(w.maxWatchSizeKB) KB)")
            }
            if let d = results[9] {
                let b = BatteryInfo(protobuf: d)
                print("Battery:    \(b.level)%\(b.charging ? " (charging)" : "")")
            }
            if let d = results[5] {
                let t = WatchTime(protobuf: d)
                print("Watch Time: \(t.formatted)")
            }
            if let d = results[4] {
                let u = UserProfile(protobuf: d)
                let kg = Double(u.weightGrams) / 1000.0
                print(String(format: "Profile:    age %d, %d cm, %.1f kg", u.age, u.heightCm, kg))
            }
            if let d = results[15] {
                let g = DailyGoals(protobuf: d)
                print("Goals:      \(g.steps) steps, \(g.calories / 1000) kcal, \(g.distanceMeters / 1000) km, \(g.sportSeconds / 60) min sport, \(g.sleepSeconds / 3600)h sleep")
            }
            if let d = results[26] {
                let f = Protobuf.decode(d)
                let hi = f.first(where: { $0.number == 2 })?.value.int ?? 0
                let lo = f.first(where: { $0.number == 3 })?.value.int ?? 0
                print("HR Alerts:  low \(lo) bpm / high \(hi) bpm")
            }
            if let d = results[53] {
                let dial = Protobuf.decode(d).first(where: { $0.number == 1 })?.value.int ?? 0
                print("Dial Index: \(dial)")
            }
            finish(0)
            return
        }
        client.send(.getRequest(targetMsgId: queries[index]))
        index += 1
    }

    client.connect(
        onReady: { sendNext() },
        onFrame: { channel, frame in
            guard channel == "8801" else { return }
            results[frame.msgId] = frame.payload
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { sendNext() }
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "battery":
    client.connect(
        onReady: { client.send(.getRequest(targetMsgId: 9)) },
        onFrame: { channel, frame in
            guard channel == "8801", frame.msgId == 9 else { return }
            let b = BatteryInfo(protobuf: frame.payload)
            print("\(b.level)%\(b.charging ? " (charging)" : "")")
            finish(0)
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "time":
    client.connect(
        onReady: { client.send(.getRequest(targetMsgId: 5)) },
        onFrame: { channel, frame in
            guard channel == "8801", frame.msgId == 5 else { return }
            print(WatchTime(protobuf: frame.payload).formatted)
            finish(0)
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "sync-time":
    let now = WatchTime(date: Date())
    client.connect(
        onReady: {
            print("Syncing time: \(now.formatted)")
            client.send(now.encodeFrame())
        },
        onFrame: { channel, frame in
            guard channel == "8801" else { return }
            print("Watch replied msg_id=\(frame.msgId): \(frame.payload.hexString)")
            finish(0)
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "build-dials":
    let outDir = args.count >= 2 ? URL(fileURLWithPath: args[1]) : URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("dials")
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    for dial in AppleDials.buildAll() {
        let binURL = outDir.appendingPathComponent("\(dial.name).bin")
        let pngURL = outDir.appendingPathComponent("\(dial.name)_preview.png")
        do {
            try dial.binary.write(to: binURL)
            try DialGFX.savePNG(dial.preview, to: pngURL)
            let kb = Double(dial.binary.count) / 1024.0
            let ok = dial.binary.count <= DialBinary.maxFlashBytes ? "OK" : "EXCEEDS 512KB!"
            let padded = dial.name.padding(toLength: 18, withPad: " ", startingAt: 0)
            print(String(format: "Built %@ %6.1f KB [%@] -> %@", padded, kb, ok, binURL.path))
        } catch {
            fputs("Error writing \(dial.name): \(error)\n", stderr)
            exit(1)
        }
    }
    exit(0)

case "build-presets":
    // The app's gallery, for the Android app's assets.
    guard args.count >= 2 else { printUsage(); exit(2) }
    let presetDir = URL(fileURLWithPath: args[1])
    do {
        try FileManager.default.createDirectory(at: presetDir, withIntermediateDirectories: true)
        // One folder per language, and an index in the gallery's order.
        for (language, isFrench) in [("en", false), ("fr", true)] {
            let folder = presetDir.appendingPathComponent(language)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for preset in DialDocument.presets {
                let made = AppleDials.$isFrench.withValue(isFrench) { preset.compile() }
                try made.binary.write(to: folder.appendingPathComponent("\(preset.name).bin"))
                try DialGFX.savePNG(made.preview, to: folder.appendingPathComponent("\(preset.name).png"))
            }
        }
        let index = DialDocument.presets.map { "\($0.style.isAnalog ? "analog" : "digital")\t\($0.name)" }.joined(separator: "\n")
        try Data(index.utf8).write(to: presetDir.appendingPathComponent("index.txt"))
        print("Built \(DialDocument.presets.count) watchfaces in \(presetDir.path)")
    } catch {
        fputs("Error: \(error)\n", stderr)
        exit(1)
    }
    exit(0)

case "push-dial":
    guard args.count >= 2 else {
        fputs("Usage: apexwatch push-dial <path/to/dial.bin>\n", stderr)
        exit(2)
    }
    let dialURL = URL(fileURLWithPath: args[1])
    guard let fileData = try? Data(contentsOf: dialURL),
          let upload = DialUploadRequest(dialFileData: fileData) else {
        fputs("Error: could not read valid dial binary at \(dialURL.path)\n", stderr)
        exit(1)
    }
    let total = upload.payload.count
    let blockSize = Int(upload.waitBytes)
    print(String(format: "Loaded %@ (%d bytes, res_addr=0x%08X, crc16=0x%04X)", dialURL.lastPathComponent, total, upload.resAddr, upload.crc16))

    var nextOffset = 0
    var activeBlock = false

    func sendBlock(from offset: Int) {
        guard offset < total else { return }
        activeBlock = true
        let blockEnd = min(offset + blockSize, total)
        let chunkLen = client.maxWriteLength
        var pos = offset
        var step = 0
        while pos < blockEnd {
            let end = min(pos + chunkLen, blockEnd)
            let slice = upload.payload.subdata(in: pos..<end)
            let delay = Double(step) * 0.012
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                client.writeRaw9902(slice)
            }
            pos = end
            step += 1
        }
    }

    client.connect(
        onReady: {
            print("Connected (MTU chunk=\(client.maxWriteLength)B). Sending OTA start request on 9901...")
            client.send(upload.encodeStartFrame(), channel: "9901")
        },
        onFrame: { channel, frame in
            guard channel == "9901", frame.msgId == 9000 else { return }
            let resp = OTAResponse(protobuf: frame.payload)
            switch resp.status {
            case 0:
                print("Watch ready! Streaming \(total) bytes in \(blockSize)-byte blocks...")
                nextOffset = 0
                sendBlock(from: 0)
            case 3:
                let pct = min(100, (resp.receivedBytes * 100) / max(1, total))
                if pct % 10 == 0 || resp.receivedBytes == blockSize || resp.receivedBytes >= total {
                    print("Progress: \(pct)% (\(resp.receivedBytes) / \(total) bytes)")
                }
                nextOffset = resp.receivedBytes
                if nextOffset < total {
                    sendBlock(from: nextOffset)
                }
            case 5:
                print("Upload complete! (status=5, received=\(resp.receivedBytes)) — waiting for watch to apply...")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    finish(0)
                }
            default:
                fputs("Watch returned OTA status \(resp.status) at offset \(resp.receivedBytes) (active=\(activeBlock))\n", stderr)
                finish(1)
            }
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "query":
    guard args.count >= 2, let targetId = UInt64(args[1]) else {
        fputs("Usage: apexwatch query <msg_id>\n", stderr)
        exit(2)
    }
    client.connect(
        onReady: {
            client.send(.getRequest(targetMsgId: targetId))
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                fputs("Timed out waiting for reply to msg_id=\(targetId)\n", stderr)
                finish(1)
            }
        },
        onFrame: { channel, frame in
            guard channel == "8801" else { return }
            print("msg_id=\(frame.msgId) (\(frame.payload.count) bytes)")
            print("  hex: \(frame.payload.hexString)")
            print(Protobuf.prettyPrint(frame.payload))
            finish(0)
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

case "monitor":
    print("Connecting to Apex Fit PLUS (Ctrl-C to quit)...")
    client.connect(
        onReady: { print("Connected and listening on 8801/8802/8803/9901...") },
        onFrame: { channel, frame in
            print("[\(channel)] msg_id=\(frame.msgId) (\(frame.payload.count)B): \(frame.payload.hexString)")
            if !frame.payload.isEmpty {
                print(Protobuf.prettyPrint(frame.payload))
            }
        },
        onRawPacket: { channel, data in
            if data.first != 0xEA {
                print("[\(channel) raw] (\(data.count)B): \(data.hexString)")
            }
        },
        onError: { err in fputs("Error: \(err)\n", stderr); exit(1) }
    )

default:
    printUsage()
    exit(2)
}

RunLoop.main.run()
