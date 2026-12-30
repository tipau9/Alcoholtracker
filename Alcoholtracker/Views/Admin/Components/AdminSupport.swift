import SwiftUI

// Split out of AdminView.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

enum AdminSection: CaseIterable, Hashable {
    case moderation
    case catalog
    case reports
    case flags
    case security
    case audit
    case debug

    var title: String {
        switch self {
        case .moderation: return "Queue"
        case .catalog:    return "Katalog"
        case .reports:    return "Reports"
        case .flags:      return "Flags"
        case .security:   return "Security"
        case .audit:      return "Audit"
        case .debug:      return "Debug"
        }
    }

    var icon: String {
        switch self {
        case .moderation: return "checkmark.seal"
        case .catalog:    return "tray.full"
        case .reports:    return "exclamationmark.bubble"
        case .flags:      return "switch.2"
        case .security:   return "person.badge.shield.checkmark"
        case .audit:      return "list.bullet.rectangle"
        case .debug:      return "ladybug.fill"
        }
    }
}

func shortID(_ value: String) -> String {
    guard value.count > 12 else { return value }
    return "\(value.prefix(8))...\(value.suffix(4))"
}

extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

func isPlausible(category: String, abv: Double) -> Bool {
    switch category.lowercased() {
    case "beer": return (0...12).contains(abv)
    case "wine": return (8...22).contains(abv)
    case "sparkling": return (5...16).contains(abv)
    case "spirits": return (15...80).contains(abv)
    case "liqueur": return (10...55).contains(abv)
    case "shot": return (15...60).contains(abv)
    case "cider": return (1...12).contains(abv)
    case "fortified": return (8...30).contains(abv)
    case "cocktail": return (0...45).contains(abv)
    case "mixed": return (0...30).contains(abv)
    case "other": return (0...80).contains(abv)
    default: return true
    }
}
