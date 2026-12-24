import Foundation

enum AppLanguage: String, Sendable {
    case en, ru
    static var current: AppLanguage {
        Bundle.main.preferredLocalizations.first?.hasPrefix("ru") == true ? .ru : .en
    }
}

enum L10n {
    static func text(_ key: String, _ values: [String: String] = [:], language: AppLanguage = .current) -> String {
        let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj")
        let bundle = path.flatMap(Bundle.init(path:)) ?? .main
        var result = bundle.localizedString(forKey: key, value: nil, table: "Localizable")
        for (name, value) in values { result = result.replacingOccurrences(of: "{\(name)}", with: value) }
        return result
    }
}
