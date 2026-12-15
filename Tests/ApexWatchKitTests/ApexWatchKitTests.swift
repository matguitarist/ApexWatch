import ApexWatchKit
import Foundation
import Testing

@Test func eaFrameRoundTrip() {
    let req = EAFrame.getRequest(targetMsgId: 3)
    let encoded = req.encode()
    #expect(encoded == Data([0xEA, 0x04, 0x00, 0x02, 0x00, 0x08, 0x03, 0xEF]))
    let decoded = EAFrame.decode(from: encoded)
    #expect(decoded?.frame == req)
    #expect(decoded?.consumed == encoded.count)
}

@Test func watchTimeRoundTrip() {
    let tz = TimeZone(secondsFromGMT: -5 * 3600)!
    let date = Date(timeIntervalSince1970: 1797280000)
    let wt = WatchTime(date: date, timeZone: tz)
    let frame = wt.encodeFrame()
    #expect(frame.msgId == 5)
    let decoded = WatchTime(protobuf: frame.payload)
    #expect(decoded == wt)
}

@Test func crc16CCITTFalseMatchesStandardVector() {
    let data = Data("123456789".utf8)
    #expect(crc16CCITTFalse(data) == 0x29B1)
}

@Test func allBuiltInDialsCompileValidUnder512KB() {
    let dials = AppleDials.buildAll()
    #expect(dials.count == 12)
    for d in dials {
        #expect(d.binary.count <= DialBinary.maxFlashBytes)
        #expect(d.binary.count > DialBinary.headerSize)
        // Verify flash address prefix 0x06A00000
        #expect(d.binary[0] == 0x00 && d.binary[1] == 0x00 && d.binary[2] == 0xA0 && d.binary[3] == 0x06)
        // Verify DialUploadRequest builds cleanly
        let req = DialUploadRequest(dialFileData: d.binary)
        #expect(req != nil)
        #expect(req?.resAddr == 0x06A00000)
    }
}

@Test func dialDocumentJSONRoundTrip() throws {
    let doc = DialDocument.presets[0]
    let data = try JSONEncoder().encode(doc)
    let decoded = try JSONDecoder().decode(DialDocument.self, from: data)
    #expect(decoded == doc)
}

@Test func togglingComplicationsUpdatesCompiledDial() {
    let full = DialDocument.presets[0] // Meridian with all complications on
    var minimal = full
    minimal.showBattery = false
    minimal.showWeekday = false
    minimal.showDate = false
    minimal.showHeartRate = false
    minimal.showSteps = false
    minimal.showCalories = false

    let fullBin = full.compile().binary
    let minBin = minimal.compile().binary
    #expect(minBin.count < fullBin.count)
    #expect(minBin.count <= DialBinary.maxFlashBytes)
}

@Test func dialBinaryInspectRoundTripsAndRejectsBadData() throws {
    let compiled = DialDocument.presets[0].compile().binary
    let inspected = try DialBinary.inspect(compiled)
    #expect(inspected.totalBytes == compiled.count)
    #expect(inspected.previewWidth == 160)
    #expect(inspected.previewHeight == 186)
    #expect(inspected.previewImage != nil)
    #expect(!inspected.layerTypes.isEmpty)

    #expect(throws: DialBinary.InspectError.self) {
        _ = try DialBinary.inspect(Data([0x01, 0x02, 0x03]))
    }
    #expect(throws: DialBinary.InspectError.self) {
        _ = try DialBinary.inspect(Data(count: DialBinary.maxFlashBytes + 16))
    }
}

@Test func watchSettingsFramesRoundTrip() {
    let b = ScreenBrightness(level: 85)
    let bf = b.encodeFrame()
    #expect(bf.msgId == 7)
    #expect(ScreenBrightness(protobuf: bf.payload) == b)

    let t = ScreenTimeout(seconds: 15)
    let tf = t.encodeFrame()
    #expect(tf.msgId == 8)
    #expect(ScreenTimeout(protobuf: tf.payload) == t)

    let hr = HeartRateAlert(enabled: true, maxBpm: 170, minBpm: 45)
    let hrf = hr.encodeFrame()
    #expect(hrf.msgId == 26)
    #expect(HeartRateAlert(protobuf: hrf.payload) == hr)

    let slot = DialSlot(index: 3)
    let sf = slot.encodeFrame()
    #expect(sf.msgId == 53)
    #expect(DialSlot(protobuf: sf.payload) == slot)

    let goals = DailyGoals(steps: 10000, calories: 600000, distanceMeters: 8000, sportSeconds: 2400, sleepSeconds: 28800)
    let gf = goals.encodeFrame()
    #expect(gf.msgId == 15)
    #expect(DailyGoals(protobuf: gf.payload) == goals)
}
