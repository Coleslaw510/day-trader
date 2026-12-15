import Foundation

enum Fmt {
    private static let moneyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let wholeFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static func decimal(_ value: Double, decimals: Int) -> String {
        let safe = value.isFinite ? value : 0
        if decimals == 2 {
            return moneyFormatter.string(from: NSNumber(value: safe)) ?? String(format: "%.2f", safe)
        }
        if decimals == 0 {
            return wholeFormatter.string(from: NSNumber(value: safe)) ?? String(format: "%.0f", safe)
        }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = decimals
        return formatter.string(from: NSNumber(value: safe)) ?? String(format: "%.\(decimals)f", safe)
    }

    static func money(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        let sign = safe < 0 ? "-" : ""
        return sign + "$" + decimal(abs(safe), decimals: 2)
    }

    static func signedMoney(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        let sign = safe > 0 ? "+" : (safe < 0 ? "-" : "")
        return sign + "$" + decimal(abs(safe), decimals: 2)
    }

    static func compactMoney(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        let magnitude = abs(safe)
        let sign = safe < 0 ? "-" : ""
        if magnitude >= 1_000_000_000_000 {
            return sign + "$" + decimal(magnitude / 1_000_000_000_000, decimals: 2) + "T"
        }
        if magnitude >= 1_000_000_000 {
            return sign + "$" + decimal(magnitude / 1_000_000_000, decimals: 2) + "B"
        }
        if magnitude >= 1_000_000 {
            return sign + "$" + decimal(magnitude / 1_000_000, decimals: 2) + "M"
        }
        if magnitude >= 1_000 {
            return sign + "$" + decimal(magnitude / 1_000, decimals: 1) + "K"
        }
        return sign + "$" + decimal(magnitude, decimals: 2)
    }

    static func percent(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        return String(format: "%.2f%%", safe)
    }

    static func signedPercent(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        let sign = safe > 0 ? "+" : (safe < 0 ? "-" : "")
        return sign + String(format: "%.2f%%", abs(safe))
    }

    static func shares(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        if abs(safe.rounded() - safe) < 0.0001 {
            return decimal(safe, decimals: 0)
        }
        return decimal(safe, decimals: 4)
    }

    static func volume(_ value: Double) -> String {
        let safe = value.isFinite ? value : 0
        let magnitude = abs(safe)
        if magnitude >= 1_000_000_000 {
            return decimal(magnitude / 1_000_000_000, decimals: 2) + "B"
        }
        if magnitude >= 1_000_000 {
            return decimal(magnitude / 1_000_000, decimals: 2) + "M"
        }
        if magnitude >= 1_000 {
            return decimal(magnitude / 1_000, decimals: 1) + "K"
        }
        return decimal(magnitude, decimals: 0)
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }

    static func dayAndTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "MMM d, h:mm a"
        return formatter.string(from: date)
    }

    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
