import SwiftUI
import UIKit

// MARK: - Theme Mode

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Sistema"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Dynamic Colors (light / dark)

extension UIColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red, green, blue: CGFloat
        switch cleaned.count {
        case 6:
            red = CGFloat((value >> 16) & 0xFF) / 255
            green = CGFloat((value >> 8) & 0xFF) / 255
            blue = CGFloat(value & 0xFF) / 255
        default:
            red = 0; green = 0; blue = 0
        }
        self.init(red: red, green: green, blue: blue, alpha: 1)
    }
}

extension Color {
    static func dynamic(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }

    init(hex: String) {
        self.init(uiColor: UIColor(hex: hex))
    }

    static let appBackground = Color.dynamic(light: "F6F3EE", dark: "121417")
    static let appCard = Color.dynamic(light: "FFFFFF", dark: "1C1F24")
    static let appCardElevated = Color.dynamic(light: "FFFFFF", dark: "242830")
    static let ink = Color.dynamic(light: "1D1D1B", dark: "F2F3F5")
    static let muted = Color.dynamic(light: "6F6A63", dark: "A4A8B0")
    static let line = Color.dynamic(light: "E6E0D7", dark: "2F343C")
    static let accentGreen = Color.dynamic(light: "1F6F5C", dark: "46B89A")
    static let accentSoft = Color.dynamic(light: "E3F1EC", dark: "17332B")
    static let accentBlue = Color.dynamic(light: "2F7DD1", dark: "5DA4F0")
    static let accentSoftBlue = Color.dynamic(light: "E4EFFA", dark: "182A3D")
    static let warn = Color.dynamic(light: "B45309", dark: "F0A24A")
    static let warnSoft = Color.dynamic(light: "FDF2E3", dark: "3A2A16")
    static let bad = Color.dynamic(light: "B3261E", dark: "FF6B63")
    static let badSoft = Color.dynamic(light: "FCE8E6", dark: "3A1B19")
    static let purple = Color.dynamic(light: "7A4F9A", dark: "B58BDB")
    static let purpleSoft = Color.dynamic(light: "F0E7F7", dark: "2E2139")
}

// MARK: - Formatting

extension Double {
    func money(_ currency: String = "EUR") -> String {
        let code = FinanceEngine.normalizedCurrency(currency)
        return self.formatted(.currency(code: code).locale(Locale(identifier: "es_ES")))
    }

    func number(decimals: Int = 2) -> String {
        self.formatted(.number.precision(.fractionLength(decimals)).locale(Locale(identifier: "es_ES")))
    }

    func percent(_ decimals: Int = 1) -> String {
        self.formatted(.percent.precision(.fractionLength(decimals)).locale(Locale(identifier: "es_ES")))
    }

    func signedMoney(_ currency: String = "EUR") -> String {
        let sign = self >= 0 ? "+" : "−"
        return sign + abs(self).money(currency)
    }
}

extension Date {
    var monthTitle: String {
        formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "es_ES"))).capitalizedFirst
    }

    var monthShortTitle: String {
        formatted(.dateTime.month(.abbreviated).year(.twoDigits).locale(Locale(identifier: "es_ES")))
            .replacingOccurrences(of: ".", with: "")
            .capitalizedFirst
    }

    var shortDay: String {
        formatted(.dateTime.day().month(.abbreviated).year(.twoDigits).locale(Locale(identifier: "es_ES")))
            .replacingOccurrences(of: ".", with: "")
    }

    var monthShort: String {
        formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "es_ES")))
            .replacingOccurrences(of: ".", with: "")
            .lowercased()
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first = first else { return self }
        return first.uppercased() + dropFirst()
    }
}

// MARK: - Country / Currency helpers

enum GeoInfo {
    static let countries: [(code: String, name: String, flag: String)] = [
        ("ES", "España", "🇪🇸"),
        ("CL", "Chile", "🇨🇱"),
        ("VE", "Venezuela", "🇻🇪"),
        ("US", "Estados Unidos", "🇺🇸")
    ]
    static let currencies: [(code: String, name: String, symbol: String)] = [
        ("EUR", "Euro", "€"),
        ("USD", "Dólar estadounidense", "$"),
        ("CLP", "Peso chileno", "$"),
        ("VES", "Bolívar venezolano", "Bs")
    ]

    static func countryName(_ code: String) -> String {
        countries.first(where: { $0.code == code })?.name ?? code
    }

    static func flag(_ code: String) -> String {
        countries.first(where: { $0.code == code })?.flag ?? "🏳️"
    }

    static func currencyName(_ code: String) -> String {
        currencies.first(where: { $0.code == code.uppercased() })?.name ?? code.uppercased()
    }
}

enum CategoryCatalog {
    static let all = [
        "Alimentación", "Vivienda", "Suministros", "Transporte", "Salud",
        "Seguros", "Ocio", "Compras", "Educación", "Deudas", "Ingresos", "Otros"
    ]

    static func icon(for category: String) -> String {
        switch category {
        case "Alimentación": return "cart.fill"
        case "Vivienda": return "house.fill"
        case "Suministros": return "bolt.fill"
        case "Transporte": return "car.fill"
        case "Salud": return "cross.case.fill"
        case "Seguros": return "shield.fill"
        case "Ocio": return "cup.and.saucer.fill"
        case "Compras": return "bag.fill"
        case "Educación": return "book.fill"
        case "Deudas": return "creditcard.fill"
        case "Ingresos": return "arrow.down.left"
        default: return "circle.grid.2x2.fill"
        }
    }
}
