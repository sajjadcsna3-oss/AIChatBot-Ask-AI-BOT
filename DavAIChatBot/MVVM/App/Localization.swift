import SwiftUI

/// Languages supported by the app UI and the assistant response preference.
/// Each language has its own Localizable.strings file under Resources/<locale>.lproj.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "English"
    case urdu = "Urdu"
    case arabic = "Arabic"
    case hindi = "Hindi"
    case spanish = "Spanish"
    case french = "French"
    case german = "German"
    case italian = "Italian"
    case portuguese = "Portuguese"
    case turkish = "Turkish"
    case chineseSimplified = "Chinese (Simplified)"
    case chineseTraditional = "Chinese (Traditional)"
    case japanese = "Japanese"
    case korean = "Korean"
    case russian = "Russian"
    case bengali = "Bengali"
    case punjabi = "Punjabi"
    case persian = "Persian"
    case indonesian = "Indonesian"
    case malay = "Malay"
    case vietnamese = "Vietnamese"
    case thai = "Thai"
    case tamil = "Tamil"
    case telugu = "Telugu"
    case marathi = "Marathi"
    case gujarati = "Gujarati"
    case kannada = "Kannada"
    case malayalam = "Malayalam"
    case nepali = "Nepali"
    case sinhala = "Sinhala"
    case pashto = "Pashto"
    case dari = "Dari"
    case hebrew = "Hebrew"
    case dutch = "Dutch"
    case polish = "Polish"

    var id: String { rawValue }

    var localeIdentifier: String {
        switch self {
        case .english: return "en"
        case .urdu: return "ur"
        case .arabic: return "ar"
        case .hindi: return "hi"
        case .spanish: return "es"
        case .french: return "fr"
        case .german: return "de"
        case .italian: return "it"
        case .portuguese: return "pt-BR"
        case .turkish: return "tr"
        case .chineseSimplified: return "zh-Hans"
        case .chineseTraditional: return "zh-Hant"
        case .japanese: return "ja"
        case .korean: return "ko"
        case .russian: return "ru"
        case .bengali: return "bn"
        case .punjabi: return "pa"
        case .persian: return "fa"
        case .indonesian: return "id"
        case .malay: return "ms"
        case .vietnamese: return "vi"
        case .thai: return "th"
        case .tamil: return "ta"
        case .telugu: return "te"
        case .marathi: return "mr"
        case .gujarati: return "gu"
        case .kannada: return "kn"
        case .malayalam: return "ml"
        case .nepali: return "ne"
        case .sinhala: return "si"
        case .pashto: return "ps"
        case .dari: return "prs"
        case .hebrew: return "he"
        case .dutch: return "nl"
        case .polish: return "pl"
        }
    }

    var locale: Locale { Locale(identifier: localeIdentifier) }

    var isRightToLeft: Bool {
        switch self {
        case .arabic, .persian, .pashto, .dari, .hebrew, .urdu:
            return true
        default:
            return false
        }
    }
}

enum AppLocalization {
    static func language(for value: String) -> AppLanguage {
        AppLanguage(rawValue: value) ?? .english
    }

    static func localizedString(_ key: String, locale: Locale, arguments: CVarArg...) -> String {
        let identifiers = [locale.identifier, locale.languageCode ?? "en"]
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { result, identifier in
                if !result.contains(identifier) { result.append(identifier) }
            }
        let localizedBundle = identifiers
            .compactMap { Bundle.main.path(forResource: $0, ofType: "lproj") }
            .compactMap(Bundle.init(path:))
            .first
        let englishBundle = Bundle.main.path(forResource: "en", ofType: "lproj")
            .flatMap(Bundle.init(path:))
        let localized = localizedBundle?.localizedString(forKey: key, value: key, table: nil) ?? key
        // Fall back to the English source string when a newly added key has
        // not been translated in the selected language yet.
        let template = localized == key
            ? (englishBundle?.localizedString(forKey: key, value: key, table: nil) ?? key)
            : localized
        return String(format: template, locale: locale, arguments: arguments)
    }
}
