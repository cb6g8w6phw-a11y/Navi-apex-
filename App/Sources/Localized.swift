import Foundation

extension String {
    /// Tłumaczenie klucza z Localizable.strings
    var localized: String { NSLocalizedString(self, comment: "") }
}

enum L {
    static func t(_ pl: String, _ de: String, _ en: String) -> String {
        switch AppSettings.shared.language {
        case "de": return de
        case "en": return en
        default: return pl
        }
    }
}
