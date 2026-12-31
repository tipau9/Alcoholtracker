import Foundation
import SwiftUI
import UIKit

// MARK: - AppTheme
//
// Observable singleton bridging UserProfile accessibility flags and accent color
// into SwiftUI environment. ContentView syncs from UserProfile on load and on change.

@Observable
final class AppTheme {
    static let shared = AppTheme()

    var highContrast: Bool  = false
    /// Settings > "Bewegungen reduzieren" in the app.
    var userReducedMotion: Bool = false
    /// iOS Settings > Accessibility > Motion > Reduce Motion.
    var systemReducedMotion: Bool = false

    /// Either switch turns motion down; every motion token and gate reads this.
    var reducedMotion: Bool { userReducedMotion || systemReducedMotion }

    // FIX FEATURE10: dynamic accent color driven by user preference
    var accentColorHex: String = "C9802F" {
        didSet { UserDefaults.standard.set(accentColorHex, forKey: "accentColorHex") }
    }

    var accentColor: Color { Color(hex: accentColorHex) }

    private init() {
        if let saved = UserDefaults.standard.string(forKey: "accentColorHex") {
            accentColorHex = saved
        }
        systemReducedMotion = UIAccessibility.isReduceMotionEnabled
        NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                AppTheme.shared.systemReducedMotion = UIAccessibility.isReduceMotionEnabled
            }
        }
    }

    func sync(from profile: UserProfile?) {
        guard let p = profile else { return }
        highContrast   = p.highContrast
        userReducedMotion = p.reducedMotion
        accentColorHex = p.accentColorHex
    }
}
