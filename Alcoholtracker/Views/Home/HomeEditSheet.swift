import SwiftUI
import SwiftData

// MARK: - HomeEditSheet
// "Darstellung": Home style and warning threshold. Which widgets show, and in
// which order, is set in the widget editor on Home (HomeWidgetEditor).
// Changes are staged and saved on every dismissal, swipe included.

struct HomeEditSheet: View {

    let profile: UserProfile

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var homeStyle: HomeStyle
    @State private var warningThreshold: Double

    init(profile: UserProfile) {
        self.profile = profile
        _homeStyle         = State(initialValue: profile.homeStyle)
        _warningThreshold  = State(initialValue: profile.warningThreshold)
    }

    // Runs on every dismissal ("Fertig", the close button and a swipe down).
    private func commit() {
        guard profile.homeStyle != homeStyle || profile.warningThreshold != warningThreshold else { return }
        profile.homeStyle        = homeStyle
        profile.warningThreshold = warningThreshold
        context.saveLogged()
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                HEHandle()

                HEHeader(title: "Darstellung") { dismiss() }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 12)

                Divider().background(Color.appBorder)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        styleSection
                        thresholdSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 12)
                }
                .safeAreaInset(edge: .bottom) {
                    PrimaryButton(title: "Fertig") { dismiss() }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.appBackground)
                }
            }
        }
        .onDisappear(perform: commit)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }

    // MARK: Style section

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "ANSICHT")
            HStack(spacing: 12) {
                HEStyleCard(
                    style: .detailed,
                    isSelected: homeStyle == .detailed
                ) { homeStyle = .detailed }
                HEStyleCard(
                    style: .minimal,
                    isSelected: homeStyle == .minimal
                ) { homeStyle = .minimal }
            }
        }
    }

    // MARK: Warning threshold section

    private var thresholdSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "WARNSCHWELLE")
                Spacer()
                Text(warningThreshold.permilleString)
                    .font(.appCaptionBold)
                    .foregroundStyle(Color.appAccent)
                    .animation(.easeInOut(duration: 0.15), value: warningThreshold)
            }
            Slider(value: $warningThreshold, in: 0.2...1.5, step: 0.05)
                .tint(Color.appAccent)
                .sensoryFeedback(.selection, trigger: warningThreshold)
            HStack {
                Text("Entspannt (0,2)")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
                Spacer()
                Text("Streng (1,5)")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextDim)
            }
        }
    }
}

// MARK: - Private Components

private struct HEHandle: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(Color.appBorder)
            .frame(width: 36, height: 5)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }
}

private struct HEHeader: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(.appHeadline)
                .foregroundStyle(Color.appText)
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.appTextDim)
                    .frame(width: 32, height: 32)
                    .background(Color.appCard)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
        }
    }
}

private struct HEStyleCard: View {
    let style: HomeStyle
    let isSelected: Bool
    let action: () -> Void

    private var icon: String {
        style == .detailed ? "square.grid.2x2.fill" : "square.fill"
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(isSelected ? Color.appAccent : Color.appTextDim)
                    .frame(height: 32)

                Text(style.localizedName)
                    .font(.appBodyBold)
                    .foregroundStyle(isSelected ? Color.appText : Color.appTextDim)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        isSelected ? Color.appAccent : Color.appBorder,
                        lineWidth: isSelected ? 1.5 : 0.5
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(.appSnappy, value: isSelected)
    }
}

#Preview {
    let controller = PersistenceController.preview
    let profile = (try? controller.container.mainContext.fetch(FetchDescriptor<UserProfile>()))?.first
    return HomeEditSheet(profile: profile ?? UserProfile())
        .modelContainer(controller.container)
        .preferredColorScheme(.dark)
}
