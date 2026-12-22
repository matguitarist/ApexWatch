import ApexWatchKit
import Foundation

/// The reminders that share one Apply button.
struct Reminders: Hashable {
    var move: MoveReminder
    var water: WaterReminder
    var quiet: DoNotDisturb
}

/// An alarm open in the editor.
struct AlarmDraft: Identifiable {
    var alarm: Alarm
    var isNew: Bool
    let id = UUID()
}

/// Alarms, reminders and quiet time on the watch.
extension AppModel {
    /// nil until the watch has told all three.
    var reminders: Reminders? {
        guard let moveReminder, let waterReminder, let doNotDisturb else { return nil }
        return Reminders(move: moveReminder, water: waterReminder, quiet: doNotDisturb)
    }

    func receiveRoutine(_ frame: EAFrame) {
        switch frame.msgId {
        case 13: doNotDisturb = DoNotDisturb(protobuf: frame.payload)
        case 18: moveReminder = MoveReminder(protobuf: frame.payload)
        case 22: alarms = Alarm.list(frame.payload)
        case 28: raiseToWake = RaiseToWake(protobuf: frame.payload)
        case 45: if let water = WaterReminder(protobuf: frame.payload) { waterReminder = water }
        default: break
        }
    }

    func save(_ alarm: Alarm, isNew: Bool) {
        let ready = alarm.scheduled(now: Date())
        if Store.isSimulated {
            alarms = ((alarms ?? []).filter { isNew || $0.id != alarm.id } + [ready]).sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        }
        send([isNew ? ready.addFrame() : ready.editFrame()], thenRead: [22], done: nil)
    }

    func delete(_ alarm: Alarm) {
        if Store.isSimulated { alarms?.removeAll { $0.id == alarm.id } }
        send([alarm.deleteFrame()], thenRead: [22], done: nil)
    }

    func apply(_ new: Reminders) {
        var quiet = new.quiet
        // The schedule only counts while the watch's own switch is off.
        if quiet.isScheduled, doNotDisturb?.isScheduled == false { quiet.now = false }
        if Store.isSimulated { (moveReminder, waterReminder, doNotDisturb) = (new.move, new.water, quiet) }
        send([new.move.encodeFrame(), new.water.encodeFrame(), quiet.encodeFrame()], thenRead: [18, 45, 13],
             done: String(localized: "Reminders updated on the watch."))
    }
}
