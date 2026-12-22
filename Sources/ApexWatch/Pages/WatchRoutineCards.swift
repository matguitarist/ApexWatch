import ApexWatchKit
import SwiftUI

private func clock(_ minutes: Int) -> Date {
    Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
}

/// A time of day kept as minutes after midnight.
private struct TimeField: View {
    let title: String
    @Binding var minutes: Int

    var body: some View {
        DatePicker(title, selection: Binding(get: { clock(minutes) }, set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }), displayedComponents: .hourAndMinute)
        .datePickerStyle(.field)
    }
}

private enum Days {
    static var calendar: Calendar {
        var calendar = Calendar.current
        calendar.locale = .app
        return calendar
    }

    /// Bits from the first day of the week, 0 for Sunday.
    static var ordered: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 } }

    static func text(_ days: Int) -> String {
        switch days {
        case 0: String(localized: "Once")
        case WatchDays.every: String(localized: "Every day")
        case WatchDays.weekdays: String(localized: "Weekdays")
        default: ordered.filter { days & (1 << $0) != 0 }.map { calendar.shortWeekdaySymbols[$0] }.joined(separator: ", ")
        }
    }
}

/// The alarms on the watch. A switch acts at once; the rest is in the editor.
struct AlarmsCard: View {
    @Environment(AppModel.self) private var model
    let alarms: [Alarm]

    var body: some View {
        @Bindable var model = model
        Card {
            HStack {
                Label(String(localized: "Alarms"), systemImage: "alarm").font(.headline)
                Spacer()
                Button(String(localized: "Add Alarm…")) { model.editingAlarm = AlarmDraft(alarm: Alarm(), isNew: true) }
                    .controlSize(.small)
                    .disabled(model.isBusy)
            }
            if alarms.isEmpty {
                Text("No alarms. The watch wakes you with a long vibration.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(alarms) { alarm in row(alarm) }
        }
        .sheet(item: $model.editingAlarm) { AlarmEditor(draft: $0) }
    }

    private func row(_ alarm: Alarm) -> some View {
        let time = clock(alarm.hour * 60 + alarm.minute).formatted(.dateTime.hour().minute().locale(.app))
        return HStack {
            Button { model.editingAlarm = AlarmDraft(alarm: alarm, isNew: false) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(time).font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(alarm.isOn ? .primary : .secondary)
                    Text([alarm.label, Days.text(alarm.days)].filter { !$0.isEmpty }.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Edit this alarm"))
            Toggle(time, isOn: Binding(get: { alarm.isOn }, set: { on in
                var changed = alarm
                changed.isOn = on
                model.save(changed, isNew: false)
            }))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
        .disabled(model.isBusy)
        .contextMenu {
            Button(String(localized: "Edit…")) { model.editingAlarm = AlarmDraft(alarm: alarm, isNew: false) }
            Button(String(localized: "Delete"), role: .destructive) { model.delete(alarm) }
        }
    }
}

private struct AlarmEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let isNew: Bool
    @State private var alarm: Alarm
    @State private var minutes: Int

    init(draft: AlarmDraft) {
        isNew = draft.isNew
        _alarm = State(initialValue: draft.alarm)
        _minutes = State(initialValue: draft.alarm.hour * 60 + draft.alarm.minute)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            Text(isNew ? String(localized: "Add Alarm") : String(localized: "Edit Alarm")).font(.headline)
            HStack(spacing: Space.lg) {
                TimeField(title: String(localized: "Time"), minutes: $minutes).fixedSize()
                TextField(String(localized: "Label"), text: $alarm.label, prompt: Text("Label"))
                    .labelsHidden()
            }
            VStack(alignment: .leading, spacing: Space.sm) {
                HStack(spacing: Space.xs) {
                    ForEach(Days.ordered, id: \.self) { day in
                        Toggle(isOn: Binding(get: { alarm.days & (1 << day) != 0 }, set: { _ in alarm.days ^= 1 << day })) {
                            Text(Days.calendar.shortWeekdaySymbols[day]).frame(maxWidth: .infinity)
                        }
                        .toggleStyle(.button)
                    }
                }
                Text(Days.text(alarm.days)).font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                if !isNew {
                    Button(String(localized: "Delete"), role: .destructive) {
                        model.delete(alarm)
                        dismiss()
                    }
                }
                Spacer()
                Button(String(localized: "Cancel"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(String(localized: "Save")) {
                    (alarm.hour, alarm.minute, alarm.isOn) = (minutes / 60, minutes % 60, true)
                    model.save(alarm, isNew: isNew)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Space.margin)
        .frame(width: 480)
        .noInitialFocus()
        .fitsContent()
    }
}

/// Nudges through the day, and the hours without any.
struct RemindersCard: View {
    @Environment(AppModel.self) private var model
    let reminders: Reminders
    @State private var draft: Reminders

    init(reminders: Reminders) {
        self.reminders = reminders
        _draft = State(initialValue: reminders)
    }

    var body: some View {
        Card {
            ApplyHeader(title: String(localized: "Reminders"), symbol: "bell", changed: draft != reminders) { model.apply(draft) }
            Toggle(String(localized: "Move after sitting too long"), isOn: $draft.move.isOn)
            if draft.move.isOn { details($draft.move.window, $draft.move.minutes) }
            Toggle(String(localized: "Drink water"), isOn: $draft.water.isOn)
            if draft.water.isOn { details($draft.water.window, $draft.water.minutes) }
            Toggle(String(localized: "Do Not Disturb on a schedule"), isOn: $draft.quiet.isScheduled)
            if draft.quiet.isScheduled { details($draft.quiet.window, nil) }
        }
    }

    private func details(_ window: Binding<TimeWindow>, _ minutes: Binding<Int>?) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if let minutes {
                Picker(String(localized: "Interval"), selection: minutes) {
                    ForEach(Set([30, 60, 90, 120, minutes.wrappedValue]).sorted(), id: \.self) { Text("Every \($0) min").tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            HStack(spacing: Space.md) {
                TimeField(title: String(localized: "From"), minutes: window.from).fixedSize()
                TimeField(title: String(localized: "To"), minutes: window.to).fixedSize()
            }
        }
        .font(.callout)
        .padding(.leading, Space.xl)
    }
}
