import SwiftUI

// MARK: - StartTimePicker
// "START" section of the add, bottle, mix and edit sheets: one tap for the usual
// "forgot to log it" cases, plus a wheel for an exact time. The wheel only knows
// a clock time, so Calendar.placing puts it on the right date.

struct StartTimePicker: View {
    @Binding var startTime: Date
    /// Editing a logged drink: the picked time stays within 12 h of its old time.
    /// Adding (nil): the time lands in the last 23 hours, a small overshoot past
    /// now snaps back to now.
    var anchor: Date? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "START")
            // "vor 15 min" means nothing for a drink from last week.
            if anchor.map({ Date().timeIntervalSince($0) < 24 * 3600 }) ?? true {
                StartTimeChipRow(startTime: $startTime)
            }
            DatePicker("", selection: wheelBinding, displayedComponents: [.hourAndMinute])
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                )
        }
    }

    private var wheelBinding: Binding<Date> {
        Binding(
            get: { startTime },
            set: { picked in
                let now = Date()
                let cal = Calendar.current
                if let anchor {
                    startTime = cal.placing(timeOf: picked, near: anchor,
                                            back: 12 * 3600, ahead: 12 * 3600, now: now)
                } else {
                    startTime = cal.placing(timeOf: picked, near: now,
                                            back: 23 * 3600, ahead: 3600, now: now)
                }
            }
        )
    }
}

// MARK: - Start time chips

struct StartTimeChipRow: View {
    @Binding var startTime: Date

    private let options: [(String, Int)] = [
        ("Jetzt", 0), ("vor 15 min", 15), ("vor 30 min", 30), ("vor 1 Std", 60),
    ]

    var body: some View {
        let minutesAgo = Int((Date().timeIntervalSince(startTime) / 60).rounded())
        HStack(spacing: 8) {
            ForEach(options, id: \.1) { option in
                let isSelected = minutesAgo == option.1
                Button {
                    startTime = Date().addingTimeInterval(-Double(option.1) * 60)
                } label: {
                    Text(option.0)
                        .font(.appCaption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isSelected ? Color.appBackground : Color.appTextDim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(isSelected ? Color.appAccent : Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(isSelected ? Color.appAccent : Color.appBorder, lineWidth: 0.5)
                        )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .animation(.appSnappy, value: isSelected)
            }
        }
    }
}
