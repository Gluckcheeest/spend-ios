import SwiftUI

/// Языки, на которые переведено приложение. Один список для приложения и для голоса.
enum AppLanguages {
    struct Lang { let code: String; let native: String; let flag: String }
    static let all: [Lang] = [
        Lang(code: "ru", native: "Русский", flag: "🇷🇺"), Lang(code: "en", native: "English", flag: "🇬🇧"), Lang(code: "es", native: "Español", flag: "🇪🇸"),
        Lang(code: "fr", native: "Français", flag: "🇫🇷"), Lang(code: "kk", native: "Қазақ тілі", flag: "🇰🇿"), Lang(code: "uk", native: "Українська", flag: "🇺🇦"),
        Lang(code: "ro", native: "Română", flag: "🇷🇴"), Lang(code: "de", native: "Deutsch", flag: "🇩🇪"), Lang(code: "it", native: "Italiano", flag: "🇮🇹"),
        Lang(code: "pt", native: "Português", flag: "🇧🇷"), Lang(code: "pl", native: "Polski", flag: "🇵🇱"), Lang(code: "tr", native: "Türkçe", flag: "🇹🇷"),
    ]
    /// Язык, выбранный внутри приложения (nil — как в системе).
    static var chosen: String? {
        (UserDefaults.standard.array(forKey: "AppleLanguages") as? [String]).flatMap { list in
            UserDefaults.standard.bool(forKey: "appLanguageChosen") ? list.first.map { String($0.prefix(2)) } : nil
        }
    }
    static func choose(_ code: String?) {
        if let code {
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
            UserDefaults.standard.set(true, forKey: "appLanguageChosen")
        } else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            UserDefaults.standard.set(false, forKey: "appLanguageChosen")
        }
    }
}

/// Выбор языка прямо в приложении, без перехода в настройки iOS.
struct AppLanguageView: View {
    @State private var selected: String? = AppLanguages.chosen
    @State private var askRestart = false
    @State private var query = ""

    var body: some View {
        GlassList {
            Section {
                if query.isEmpty {
                    row(nil, flag: "🌐", title: String(localized: "Как в системе"), subtitle: Locale.current.localizedString(forLanguageCode: Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en")?.capitalizedFirst)
                }
                let found = AppLanguages.all.filter { l in
                    query.isEmpty || l.native.localizedCaseInsensitiveContains(query) || l.code.localizedCaseInsensitiveContains(query)
                        || (AppLocale.locale.localizedString(forLanguageCode: l.code) ?? "").localizedCaseInsensitiveContains(query)
                        || (Locale(identifier: "en").localizedString(forLanguageCode: l.code) ?? "").localizedCaseInsensitiveContains(query)
                }
                if found.isEmpty { Text(String(localized: "Ничего не найдено")).foregroundStyle(Palette.muted) }
                ForEach(found, id: \.code) { l in
                    row(l.code, flag: l.flag, title: l.native, subtitle: AppLocale.locale.localizedString(forLanguageCode: l.code)?.capitalizedFirst)
                }
            } footer: {
                Text(String(localized: "Язык меняется после перезапуска приложения. Стандартные категории переименуются сами."))
            }
        }
        .themedList(Palette.violet)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: "Найти язык"))
        .navigationTitle(String(localized: "Язык приложения"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(String(localized: "Перезапустить Embera?"), isPresented: $askRestart) {
            Button(String(localized: "Закрыть приложение")) { exit(0) }
            Button(String(localized: "Позже"), role: .cancel) {}
        } message: {
            Text(String(localized: "Новый язык включится, когда вы снова откроете приложение."))
        }
    }

    private func row(_ code: String?, flag: String, title: String, subtitle: String?) -> some View {
        Button {
            guard selected != code else { return }
            selected = code
            AppLanguages.choose(code)
            askRestart = true
        } label: {
            HStack(spacing: DS.s12) {
                Text(verbatim: flag).font(.title2).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Palette.ink)
                    if let subtitle, subtitle != title { Text(subtitle).font(.caption).foregroundStyle(Palette.muted) }
                }
                Spacer()
                if selected == code { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Palette.ink) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
