import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
  case auto
  case en
  case ja
  case zhHant = "zh-Hant"
  case es
  case fr
  case ko
  case de

  var id: String { rawValue }

  var nativeName: String {
    switch self {
    case .auto: return ""
    case .en: return "English"
    case .ja: return "日本語"
    case .zhHant: return "繁體中文"
    case .es: return "Español"
    case .fr: return "Français"
    case .ko: return "한국어"
    case .de: return "Deutsch"
    }
  }
}

struct L10n {
  var language: String

  var locale: Locale {
    if language.isEmpty || language == AppLanguage.auto.rawValue {
      return .autoupdatingCurrent
    }
    return Locale(identifier: language)
  }

  func callAsFunction(_ key: String) -> String {
    String(
      localized: LocalizedStringResource(
        String.LocalizationValue(stringLiteral: key),
        locale: locale
      )
    )
  }

  func format(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: self(key), locale: locale, arguments: arguments)
  }
}
