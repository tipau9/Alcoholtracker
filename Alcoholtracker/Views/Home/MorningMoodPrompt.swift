import SwiftUI

// MARK: - MorningMoodPrompt
//
// Shown on the home screen the morning after a drinking evening, once per day.
// First "Wie geht's dir heute?" (the hangover answer the forecast learns from,
// HangoverLog), then the evening's mood for the history calendar.

struct MorningMoodPrompt: View {
    let askFeeling: Bool
    let onFeeling: (MorningFeeling) -> Void
    let onSelect: (DayMood) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(askFeeling ? "Wie geht's dir heute?" : "Wie war gestern Abend?")
                        .font(.appCaptionBold)
                        .foregroundStyle(Color.appText)
                    Text(askFeeling ? "Daraus lernt deine Kater-Prognose." : "Deine Einschätzung landet im Verlauf.")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.appTextDim)
                        .frame(width: 26, height: 26)
                        .background(Color.appBackground.opacity(0.6))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }

            if askFeeling {
                MorningFeelingRow(selected: nil, onSelect: onFeeling)
            } else {
            HStack(spacing: 8) {
                ForEach(DayMood.allCases.filter { $0 != .neutral }, id: \.self) { mood in
                    Button {
                        onSelect(mood)
                    } label: {
                        VStack(spacing: 3) {
                            Text(mood.emoji)
                                .scaledFont(size: 24)
                            Text(mood.label)
                                .scaledFont(size: 9, weight: .medium)
                                .foregroundStyle(Color.appTextDim)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.appBackground.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.appBorder, lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            }
        }
        .padding(14)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.appBorder, lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
        .padding(.horizontal, 20)
    }
}

// MARK: - MorningFeelingRow

/// The four morning answers; also used in the day detail to answer later.
struct MorningFeelingRow: View {
    let selected: MorningFeeling?
    let onSelect: (MorningFeeling) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(MorningFeeling.allCases, id: \.self) { feeling in
                let isSelected = feeling == selected
                Button {
                    onSelect(feeling)
                } label: {
                    VStack(spacing: 3) {
                        Text(feeling.emoji)
                            .scaledFont(size: 24)
                        Text(feeling.label)
                            .scaledFont(size: 9, weight: .medium)
                            .foregroundStyle(isSelected ? Color.appText : Color.appTextDim)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSelected ? Color.appAccent.opacity(0.18) : Color.appBackground.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isSelected ? Color.appAccent : Color.appBorder, lineWidth: isSelected ? 1 : 0.5)
                    )
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(feeling.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
