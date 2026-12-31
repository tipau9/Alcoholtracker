import SwiftUI
import SwiftData

struct ContentView: View {

    @Query private var profiles: [UserProfile]

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        Group {
            if profile?.hasCompletedOnboarding == true {
                MainTabView()
                    .withAccessibility(profile: profile)
            } else {
                OnboardingView()
            }
        }
        .background(
            Group {
                if #available(iOS 26, *) { Color.clear }
                else { Color.promille.background }
            }.ignoresSafeArea()
        )
        .onChange(of: profile?.highContrast)    { _, _ in AppTheme.shared.sync(from: profile) }
        .onChange(of: profile?.reducedMotion)  { _, _ in AppTheme.shared.sync(from: profile) }
        .onChange(of: profile?.accentColorHex) { _, _ in AppTheme.shared.sync(from: profile) }
        .onAppear { AppTheme.shared.sync(from: profile) }
    }
}

// MARK: - MainTabView

extension Notification.Name {
    /// Switches the main tab bar; the object is the tab tag ("crew", ...).
    static let openMainTab = Notification.Name("openMainTab")
}

struct MainTabView: View {
    @SceneStorage("mainTabSelection") private var selectedTab = "home"
    @Environment(SupabaseService.self) private var supabase

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag("home")

            HistoryView()
                .tabItem { Label("Verlauf", systemImage: "calendar") }
                .tag("history")

            CrewView()
                .tabItem { Label("Freunde", systemImage: "person.3.fill") }
                .tag("crew")

            SafetyView()
                .tabItem { Label("Sicher", systemImage: "shield.fill") }
                .tag("safety")

            SettingsView()
                .tabItem { Label("Profil", systemImage: "person.fill") }
                .tag("settings")

            if supabase.isAdmin {
                AdminView()
                    .tabItem { Label("Admin", systemImage: "lock.shield.fill") }
                    .tag("admin")
            }
        }
        .tint(Color.appAccent)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .onReceive(NotificationCenter.default.publisher(for: .openMainTab)) { note in
            if let tab = note.object as? String { selectedTab = tab }
        }
        .task {
            try? await supabase.refreshAdminStatus()
        }
        .onChange(of: supabase.isSignedIn) { _, _ in
            Task { try? await supabase.refreshAdminStatus() }
        }
    }
}

// MARK: - Accessibility Modifier
//
// Applied at ContentView level so every screen inherits:
//   - Dynamic Type scaling (largeText)
//   - Increased visual contrast (highContrast)
//   - Animation suppression (reducedMotion)

private struct AccessibilityModifier: ViewModifier {
    let profile: UserProfile?

    private var largeText:     Bool { profile?.largeText     ?? false }
    private var highContrast:  Bool { profile?.highContrast  ?? false }

    func body(content: Content) -> some View {
        content
            // The app follows the iOS text size (Settings > Display), capped at
            // xxxLarge where the fixed-size cards still fit; "Größer Text" in
            // Settings fixes it at accessibility2.
            .dynamicTypeSize(largeText
                ? DynamicTypeSize.accessibility2...DynamicTypeSize.accessibility2
                : DynamicTypeSize.xSmall...DynamicTypeSize.xxxLarge)
            .contrast(highContrast ? 1.6 : 1.0)
            // The in-app switch turns motion off entirely, explicit withAnimation
            // curves included. The iOS Reduce Motion setting goes through the
            // motion tokens instead, so sheets and navigation keep the system's
            // own reduced transitions rather than jumping.
            .transaction { tx in
                if AppTheme.shared.userReducedMotion {
                    tx.disablesAnimations = true
                    tx.animation = nil
                }
            }
            .background(highContrast ? Color.black : Color.promille.background)
    }
}

extension View {
    func withAccessibility(profile: UserProfile?) -> some View {
        modifier(AccessibilityModifier(profile: profile))
    }
}
