import ApexWatchKit
import Foundation
import Testing

private struct SharedCases: Decodable {
    struct Case: Decodable {
        var name: String
        var frame: String
        var ack: String
        var expect: Expect
    }
    struct Expect: Decodable {
        var activity: [ActivityRecord]?
        var sleep: [SleepMark]?
        var heartRate: [Reading]?
        var oxygen: [Reading]?
        var stress: [Reading]?
        var restingHeartRate: [Reading]?
        var workouts: [Workout]?
    }
    var cases: [Case]

    static func load() throws -> [Case] {
        let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../shared/health-cases.json")
        return try JSONDecoder().decode(SharedCases.self, from: Data(contentsOf: url)).cases
    }
}

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()

private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func t(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Int { Int(at(day, hour, minute).timeIntervalSince1970) }

private func activity(_ t: Int, steps: Int) -> ActivityRecord {
    ActivityRecord(t: t, steps: steps, cal: steps * 40, cm: steps * 70, sec: steps / 2, bpm: 90)
}

private func temporaryStore() -> HealthStore {
    HealthStore(fileURL: FileManager.default.temporaryDirectory.appending(path: "health-\(UUID().uuidString)/health.json"))
}

@Test func sharedCasesDecodeAndAcknowledge() throws {
    for item in try SharedCases.load() {
        var buffer = FrameBuffer()
        let bytes = try #require(Data(hex: item.frame), "\(item.name)")
        let frame = try #require(buffer.append(bytes).first, "\(item.name)")
        var database = HealthDatabase()
        database.merge(try #require(HealthHistory(frame), "\(item.name)"))
        #expect(database.activity == item.expect.activity ?? [], "\(item.name)")
        #expect(database.sleep == item.expect.sleep ?? [], "\(item.name)")
        #expect(database.heartRate == item.expect.heartRate ?? [], "\(item.name)")
        #expect(database.oxygen == item.expect.oxygen ?? [], "\(item.name)")
        #expect(database.stress == item.expect.stress ?? [], "\(item.name)")
        #expect(database.restingHeartRate == item.expect.restingHeartRate ?? [], "\(item.name)")
        #expect(database.workouts == item.expect.workouts ?? [], "\(item.name)")
        #expect(HealthHistory.acknowledgement(for: frame).encode() == Data(hex: item.ack), "\(item.name)")
    }
}

@Test func frameBufferJoinsPiecesAndSkipsNoise() {
    let a = EAFrame.getRequest(targetMsgId: 3), b = EAFrame.getRequest(targetMsgId: 9)
    let bytes = Data([0x00, 0x11]) + a.encode() + b.encode()
    var buffer = FrameBuffer()
    #expect(buffer.append(bytes.prefix(6)).isEmpty)
    #expect(buffer.append(Data(bytes.dropFirst(6))) == [a, b])
    var broken = a.encode()
    broken[broken.count - 1] = 0x00
    #expect(buffer.append(broken + b.encode()) == [b])
}

@Test func protobufSurvivesGarbageLengths() {
    #expect(Protobuf.decode(Data([0x12, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x01])).isEmpty)
    #expect(ProtoValue.varint(.max).int == .max)
}

@Test func todayTotalsReadARealReply() {
    let total = DayTotal(day: "2026-12-21", protobuf: Data(hex: "086510c01318c528")!)
    #expect(total == DayTotal(day: "2026-12-21", steps: 101, cal: 2496, cm: 5189, sec: 0))
}

@Test func mergingTwiceAddsNothing() {
    var database = HealthDatabase()
    let batch = HealthHistory.heartRate([Reading(t: 30, v: 70), Reading(t: 10, v: 60), Reading(t: 20, v: 65)])
    database.merge(batch)
    database.merge(batch)
    database.merge(.heartRate([Reading(t: 15, v: 62)]))
    #expect(database.heartRate.map(\.t) == [10, 15, 20, 30])
}

@Test func dayTotalsOnlyGrow() {
    var database = HealthDatabase()
    database.merge(DayTotal(day: "2026-12-21", steps: 500, cal: 1, cm: 1, sec: 1))
    database.merge(DayTotal(day: "2026-12-20", steps: 900, cal: 1, cm: 1, sec: 1))
    database.merge(DayTotal(day: "2026-12-21", steps: 300, cal: 9, cm: 1, sec: 1))
    #expect(database.totals.map(\.day) == ["2026-12-20", "2026-12-21"])
    #expect(database.totals[1].steps == 500 && database.totals[1].cal == 9)
}

@Test func journalRebuildsLostRecords() throws {
    let store = temporaryStore()
    let frame = EAFrame(msgId: 3006, payload: Data(hex: "120808a89caed8061061")!)
    try store.record(frame)
    #expect(HealthStore.frames(in: store.journalURL) == [frame])
    // No save happened, as after a crash.
    let expected = [Reading(t: 1_795_919_400, v: 97)]
    #expect(store.load().oxygen == expected)
    // Saving moves the frame to the archive, which still brings everything back without the file.
    try store.save(store.load())
    #expect(HealthStore.frames(in: store.journalURL).isEmpty)
    try FileManager.default.removeItem(at: store.fileURL)
    #expect(store.load().oxygen == expected)
}

@Test func damagedFileIsKeptAside() throws {
    let store = temporaryStore()
    try store.save(HealthDatabase())
    try Data("{broken".utf8).write(to: store.fileURL)
    #expect(store.load().isEmpty)
    let files = try FileManager.default.contentsOfDirectory(atPath: store.fileURL.deletingLastPathComponent().path)
    #expect(files.contains { $0.contains("damaged") })
}

@Test func databaseRoundTrips() throws {
    var database = HealthDatabase()
    database.merge(.activity([activity(100, steps: 10)]))
    database.goals = DailyGoals(steps: 7000, calories: 500_000, distanceMeters: 5000, sportSeconds: 1800, sleepSeconds: 28_800)
    let store = temporaryStore()
    try store.save(database)
    #expect(store.load() == database)
}

@Test func dayTotalWinsWhileRecordsAreMissing() {
    var database = HealthDatabase()
    database.merge(.activity([activity(t(21, 9), steps: 1000), activity(t(21, 23, 59), steps: 500), activity(t(22), steps: 7)]))
    database.merge(DayTotal(day: "2026-12-21", steps: 4000, cal: 0, cm: 0, sec: 0))
    let health = HealthAnalytics(database, calendar: utc)
    #expect(health.value(.steps, on: at(21, 12)) == 4000)
    #expect(health.value(.energy, on: at(21, 12)) == 60)
    #expect(health.value(.steps, on: at(22)) == 7)
    #expect(health.value(.steps, on: at(20)) == nil)
}

@Test func bucketsFollowTheRange() {
    var database = HealthDatabase()
    database.merge(.heartRate([Reading(t: t(21, 9), v: 60), Reading(t: t(21, 9, 30), v: 80), Reading(t: t(22, 9), v: 100)]))
    let health = HealthAnalytics(database, calendar: utc)
    let day = health.buckets(.heartRate, .day, containing: at(21, 12))
    #expect(day.count == 1 && day[0].low == 60 && day[0].high == 80 && day[0].value == 70)
    // A week is the seven days that end with the date.
    #expect(health.buckets(.heartRate, .week, containing: at(22)).map(\.value) == [70, 100])
    #expect(health.buckets(.heartRate, .week, containing: at(21)).map(\.value) == [70])
    #expect(health.interval(.month, containing: at(21, 15)) == DateInterval(start: utc.date(byAdding: .day, value: -29, to: at(21))!, end: at(22)))
    #expect(health.buckets(.heartRate, .year, containing: at(21)).map(\.value) == [85])
}

@Test func nightsAreFiledUnderTheMorning() {
    var database = HealthDatabase()
    database.merge(.sleep([
        SleepMark(t: t(20, 23), node: 1), SleepMark(t: t(20, 23, 10), node: 4), SleepMark(t: t(21, 1), node: 5),
        SleepMark(t: t(21, 2), node: 2), SleepMark(t: t(21, 2, 10), node: 3), SleepMark(t: t(21, 3), node: 6),
        // The mark that ends this one is lost: 20 hours of light sleep are not believable.
        SleepMark(t: t(21, 23), node: 4), SleepMark(t: t(22, 19), node: 1),
    ]))
    let health = HealthAnalytics(database, calendar: utc)
    #expect(health.sessions.count == 1)
    let night = health.mainSleep(on: at(21, 12))
    #expect(night?.seconds(in: .light) == 6600)
    #expect(night?.seconds(in: .awake) == 600)
    #expect(health.value(.sleep, on: at(21)) == 13_200)
    #expect(health.value(.sleep, on: at(20)) == nil)
}

@Test func streakToleratesAnUnfinishedToday() {
    var database = HealthDatabase()
    for day in 17...20 { database.merge(.activity([activity(t(day, 10), steps: day == 17 ? 10 : 8000)])) }
    database.merge(.activity([activity(t(21, 8), steps: 300)]))
    let health = HealthAnalytics(database, calendar: utc)
    #expect(health.streak(.steps, goal: 7000, today: at(21, 9)) == 3)
}

@Test func trendNeedsTwoWeeks() {
    var database = HealthDatabase()
    for day in 7...20 { database.merge(.activity([activity(t(day, 10), steps: day < 14 ? 1000 : 1500)])) }
    #expect(HealthAnalytics(database, calendar: utc).trend(.steps, today: at(21))?.change == 0.5)
    #expect(HealthAnalytics(database, calendar: utc).trend(.steps, today: at(12)) == nil)
}

@Test func monitoringRoundTrips() {
    let on = HealthMonitoring(heartRateMinutes: 10, sleepOxygen: true, stress: true)
    var read = HealthMonitoring()
    on.encodeFrames().forEach { read.read($0) }
    #expect(read == on)
    HealthMonitoring().encodeFrames().forEach { read.read($0) }
    #expect(read == HealthMonitoring())
}

@Test func spotCheckReadsRealReplies() {
    func reply(_ hex: String) -> EAFrame { EAFrame(msgId: 2009, payload: Data(hex: hex)!) }
    #expect(SpotCheck.heartRate.startFrame.encode() == Data(hex: "ea0600300008011001ef"))
    #expect(SpotCheck.heartRate.result(reply("08011802")) == .started)
    #expect(SpotCheck.heartRate.result(reply("0801")) == .failed)
    #expect(SpotCheck.heartRate.result(reply("080110481801")) == .value(72))
    #expect(SpotCheck.heartRate.result(reply("08031802")) == nil)
}

@Test func vibrationUsesTheWatchValues() {
    #expect(VibrationStrength(protobuf: Data(hex: "0801")!) == .medium)
    #expect(VibrationStrength.light.encodeFrame().payload.isEmpty)
    #expect(VibrationStrength.off.encodeFrame().payload == Data([0x08, 0x03]))
}

private struct InsightCases: Decodable {
    struct Case: Decodable {
        var name: String
        var day: String
        var database: HealthDatabase
        var expect: Expect
    }
    struct Expect: Decodable {
        struct Night: Decodable { var kind: String; var value: Double; var low: Double?; var high: Double?; var status: String? }
        struct Best: Decodable { var day: String; var value: Double }
        var duration: Int
        var bedtime: Int?
        var usualBedtime: Double?
        var interruptions: Int
        var total: Int
        var level: String
        var vitals: [Night]
        var bestSteps: Best
    }
    var cases: [Case]
}

@Test func insightsMatchTheSharedCases() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../shared/insight-cases.json")
    for item in try JSONDecoder().decode(InsightCases.self, from: Data(contentsOf: url)).cases {
        let health = HealthAnalytics(item.database, calendar: utc), want = item.expect
        let date = at(try #require(Int(item.day.suffix(2))), 12)
        let score = try #require(health.sleepScore(on: date))
        #expect(score == SleepScore(duration: want.duration, bedtime: want.bedtime, interruptions: want.interruptions), "\(item.name)")
        #expect(score.total == want.total && score.level.rawValue == want.level, "\(item.name)")
        #expect(health.usualBedtime(before: date) == want.usualBedtime, "\(item.name)")
        let vitals = health.vitals(on: date)
        #expect(vitals.map(\.kind.rawValue) == want.vitals.map(\.kind), "\(item.name)")
        for (got, night) in zip(vitals, want.vitals) {
            #expect(abs(got.value - night.value) < 0.001 && got.status?.rawValue == night.status, "\(item.name) \(night.kind)")
            #expect(abs((got.range?.lowerBound ?? 0) - (night.low ?? 0)) < 0.001 && abs((got.range?.upperBound ?? 0) - (night.high ?? 0)) < 0.001, "\(item.name) \(night.kind)")
        }
        let best = try #require(health.best(.steps))
        #expect(HealthAnalytics.dayKey(best.date, calendar: utc) == want.bestSteps.day && best.value == want.bestSteps.value, "\(item.name)")
    }
    #expect(HealthAnalytics(HealthDatabase(), calendar: utc).best(.steps) == nil)
    #expect(HealthAnalytics(HealthDatabase(), calendar: utc).vitals(on: at(1)).isEmpty)
}

@Test func alarmsRoundTrip() {
    var alarm = Alarm(id: 3, hour: 6, days: WatchDays.weekdays, label: "Travail")
    alarm.snoozeMinutes = 5
    #expect(Alarm.list(alarm.editFrame().payload) == [alarm])
    #expect(alarm.deleteFrame().payload == Data([0x08, 2, 0x10, 3]))
    #expect(Alarm.list(Data()).isEmpty)
    alarm.label = String(repeating: "é", count: 40)
    #expect(Alarm.list(alarm.addFrame().payload).first?.label == String(repeating: "é", count: 30))
}

@Test func oneTimeAlarmsGetTheNextDay() {
    let now = utc.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 8))!
    #expect(Alarm(hour: 9).scheduled(now: now, calendar: utc).date == DateComponents(year: 2026, month: 12, day: 31))
    #expect(Alarm(hour: 7).scheduled(now: now, calendar: utc).date == DateComponents(year: 2027, month: 1, day: 1))
    #expect(Alarm(hour: 8).scheduled(now: now, calendar: utc).date == DateComponents(year: 2027, month: 1, day: 1))
    #expect(Alarm(hour: 9, days: 1).scheduled(now: now, calendar: utc).date == nil)
}

@Test func remindersKeepWhatTheyDontShow() {
    var move = MoveReminder()
    (move.isOn, move.minutes, move.days, move.steps) = (true, 45, 62, 30)
    move.window = TimeWindow(from: 510, to: 0)
    move.noon = [1, 12, 0, 13, 0]
    #expect(MoveReminder(protobuf: move.encodeFrame().payload) == move)
    #expect(MoveReminder(protobuf: Data()) == MoveReminder())
    var water = WaterReminder()
    (water.isOn, water.minutes, water.cups, water.window) = (true, 90, 2, TimeWindow(from: 0, to: 1335))
    #expect(WaterReminder(protobuf: water.encodeFrame().payload) == water)
    #expect(WaterReminder(protobuf: Data([0x08, 1])) == nil)
    var quiet = DoNotDisturb()
    (quiet.isScheduled, quiet.window) = (true, TimeWindow(from: 1380, to: 390))
    #expect(DoNotDisturb(protobuf: quiet.encodeFrame().payload) == quiet)
    #expect(RaiseToWake(protobuf: RaiseToWake(isOn: true).encodeFrame().payload).isOn)
}
