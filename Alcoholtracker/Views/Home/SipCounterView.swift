import SwiftUI

// MARK: - SipCounterView
// Shown on HomeView when session.activeSipDrink != nil.
// The user taps the big + button for each sip; commitSips() adds the aggregate drink.

struct SipCounterView: View {

    @Bindable var session: SessionViewModel
    let profile: UserProfile?

    @State private var adjustingSipVolume = false
    @State private var sipVolumeAtPress = 0

    var body: some View {
        VStack(spacing: 16) {
            header
            counter
            controlRow
            commitButton
        }
        .padding(20)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.appBorder, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    // MARK: Subviews

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Schluck-Zahler")
                    .font(.appBodyBold)
                    .foregroundStyle(Color.appText)
                if let drink = session.activeSipDrink {
                    Text("\(drink.name)  \(drink.abv.deFormatted(1))% vol")
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                        .lineLimit(1)
                }
            }
            Spacer()
            Button { session.cancelSipCounter() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Color.appTextMuted)
            }
            .buttonStyle(.pressableChip)
        }
    }

    private var counter: some View {
        VStack(spacing: 4) {
            Text("\(session.sipCount)")
                .font(.system(size: 72, weight: .ultraLight, design: .serif))
                .foregroundStyle(Color.appText)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.appSnappy, value: session.sipCount)

            Text(session.sipCount == 1 ? "Schluck" : "Schlucke")
                .font(.appCaption)
                .foregroundStyle(Color.appTextMuted)

            let ml  = Int(session.sipTotalML)
            let ppm = session.sipPromille
            Text("\(ml) ml    +\(ppm.deFormatted(2)) Promille")
                .font(.system(size: 12, design: .serif))
                .foregroundStyle(Color.appAccent)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
    }

    private var controlRow: some View {
        HStack(spacing: 20) {
            // Minus
            Button {
                withAnimation(.appSnappy) { session.removeSip() }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 56, height: 56)
                    .background(Color.appBackground)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 1))
            }
            .buttonStyle(.pressableChip)

            // Big tap button
            Button {
                withAnimation(.appSnappy) { session.addSip() }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 90, height: 90)
                    .background(Color.appAccent)
                    .clipShape(Circle())
            }
            .buttonStyle(.pressableChip)

            sipVolumeBadge
        }
    }

    // Sip size: hold, then slide sideways to change it, like the keyboard's accent
    // picker. 1 ml per 6 pt, 1...100 ml; the released value sticks for this count.
    private var sipVolumeBadge: some View {
        let ml = Int(session.currentSipVolume)
        return VStack(spacing: 2) {
            Text("\(ml)")
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(adjustingSipVolume ? Color.appAccent : Color.appTextDim)
                .monospacedDigit()
            Text("ml")
                .font(.system(size: 10))
                .foregroundStyle(Color.appTextMuted)
        }
        .frame(width: 56, height: 56)
        .background(adjustingSipVolume ? Color.appAccent.opacity(0.15) : Color.appBackground)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(adjustingSipVolume ? Color.appAccent : Color.appBorder, lineWidth: 1))
        // Anchored to the badge's trailing edge so it never runs off screen.
        .overlay(alignment: .bottomTrailing) {
            if adjustingSipVolume {
                sipVolumePopup(ml: ml)
                    .fixedSize()
                    .offset(y: -68)
            }
        }
        .gesture(
            LongPressGesture(minimumDuration: 0.35)
                .sequenced(before: DragGesture(minimumDistance: 0))
                .onChanged { value in
                    guard case .second(true, let drag) = value else { return }
                    if !adjustingSipVolume {
                        adjustingSipVolume = true
                        sipVolumeAtPress = Int(session.currentSipVolume)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    guard let drag else { return }
                    let steps = Int((drag.translation.width / 6).rounded())
                    let next = min(100, max(1, sipVolumeAtPress + steps))
                    if next != Int(session.currentSipVolume) {
                        session.setSipVolume(next)
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                }
                .onEnded { _ in adjustingSipVolume = false }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Schluckgröße")
        .accessibilityValue("\(ml) ml")
        .accessibilityHint("Gedrückt halten und zur Seite wischen zum Ändern")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: session.setSipVolume(ml + 1)
            case .decrement: session.setSipVolume(ml - 1)
            @unknown default: break
            }
        }
    }

    private func sipVolumePopup(ml: Int) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appTextMuted)
                Text("\(ml) ml")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(Color.appText)
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.appTextMuted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.appBorder)
                    Capsule().fill(Color.appAccent)
                        .frame(width: geo.size.width * Double(ml - 1) / 99)
                }
            }
            .frame(width: 140, height: 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.appBorder, lineWidth: 0.5))
    }

    private var commitButton: some View {
        Button { session.commitSips() } label: {
            let n = session.sipCount
            Text(n > 0 ? (n == 1 ? "Fertig, 1 Schluck hinzufügen" : "Fertig, \(n) Schlucke hinzufügen") : "Noch keine Schlucke")
                .font(.appBodyBold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(n > 0 ? Color.appAccent : Color.appBackground)
                .foregroundStyle(n > 0 ? Color.white : Color.appTextMuted)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(session.sipCount == 0)
        .buttonStyle(.pressable)
    }
}
