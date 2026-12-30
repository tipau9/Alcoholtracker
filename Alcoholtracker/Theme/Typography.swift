import SwiftUI

// MARK: - Typography
//
// BAC display numbers use fixed artistic sizes (they must stay large regardless
// of text scale). All other tokens map to semantic Dynamic Type styles so the
// system can scale them properly when largeText / Dynamic Type is active.

extension Font {
    enum promille {

        // MARK: BAC display (fixed – intentional artistic size)
        static let bacDisplay = Font.system(size: 96, weight: .light, design: .serif)
        static let bacMedium  = Font.system(size: 48, weight: .light, design: .serif)
        static let bacSmall   = Font.system(size: 28, weight: .regular, design: .serif)

        // MARK: Headings
        static let screenTitle  = Font.title.weight(.semibold).width(.standard)
        static let sectionTitle = Font.title3.weight(.semibold)
    }
}

// MARK: - Flat Font.app* aliases (semantic, scale with Dynamic Type)

extension Font {
    /// 96pt serif light: main HomeView BAC number (always fixed).
    static let appDisplay      = Font.system(size: 96, weight: .light,  design: .serif)

    /// 80pt serif light: BAC readout in cards and widgets (always fixed).
    static let appLargeNumber  = Font.system(size: 80, weight: .light,  design: .serif)

    /// 52pt serif semibold: onboarding wordmark "promille." (always fixed).
    static let appSerifLogo    = Font.system(size: 52, weight: .semibold, design: .serif)

    /// 30pt serif semibold: onboarding question titles (always fixed).
    static let appSerifTitle   = Font.system(size: 30, weight: .semibold, design: .serif)

    /// 64pt serif medium: large picker value readout, e.g. weight (always fixed).
    static let appSerifValue   = Font.system(size: 64, weight: .medium, design: .serif)

    /// Screen titles and top headlines (~28pt at default size).
    static let appHeadline    = Font.title.weight(.semibold)

    /// Card titles and sheet headers (~22pt at default size).
    static let appTitle       = Font.title2.weight(.semibold)

    /// Standard body text (~17pt at default size).
    static let appBody        = Font.body

    /// Emphasised body text and button labels (~17pt semibold).
    static let appBodyBold    = Font.body.weight(.semibold)

    /// Secondary descriptors and timestamps (~13pt at default size).
    static let appCaption     = Font.footnote

    /// Section sub-labels and small badges (~13pt semibold).
    static let appCaptionBold = Font.footnote.weight(.semibold)

    /// Fine print, disclaimers, widget micro-labels (~11pt at default size).
    static let appMicro       = Font.caption2
}

// MARK: - Large-text modifier
//
// Apply at root (ContentView/MainTabView). Off, the app follows the iOS text
// size (Settings > Display), capped at xxxLarge where fixed-size cards still
// fit; it used to pin .large and ignore the system setting. On, it forces the
// accessibility range.

struct LargeTextEnvironment: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.dynamicTypeSize(.accessibility2)
        } else {
            content.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }
}

// MARK: - Scaled fixed-size text
//
// Small text that used .font(.system(size:)) kept its size at every text
// setting. This keeps the design size at the default setting and scales it
// like body text. BAC display numbers stay on fixed fonts on purpose.

private struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design))
    }
}

extension View {
    func largeTextIfNeeded(_ enabled: Bool) -> some View {
        modifier(LargeTextEnvironment(enabled: enabled))
    }
}

// MARK: - Number formatting
//
// All user-facing decimals use a German decimal comma ("0,52" statt "0.52").
// Plain String(format:) renders a point regardless of device locale, so every
// visible number goes through deFormatted / bacFormatted instead.

let germanLocale = Locale(identifier: "de_DE")

extension Double {
    /// German-locale decimal string with the given fraction digits ("1,5").
    func deFormatted(_ fractionDigits: Int = 1) -> String {
        String(format: "%.\(fractionDigits)f", locale: germanLocale, self)
    }

    var bacFormatted: String { String(format: "%.2f", locale: germanLocale, self) }

    var asHoursMinutes: String {
        let h = Int(self)
        let m = Int((self - Double(h)) * 60)
        if h == 0 { return "\(m) min" }
        if m == 0 { return "\(h) h" }
        return "\(h) h \(m) min"
    }
}
