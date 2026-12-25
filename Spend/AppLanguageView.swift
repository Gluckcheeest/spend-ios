import SwiftUI

/// Языки, на которые переведено приложение. Один список для приложения и для голоса.
enum AppLanguages {
    struct Lang { let code: String; let native: String }
    static let all: [Lang] = [
        Lang(code: "ru", native: "Русский"), Lang(code: "en", native: "English"), Lang(code: "es", native: "Español"),
        Lang(code: "fr", native: "Français"), Lang(code: "kk", native: "Қазақ тілі"), Lang(code: "uk", native: "Українська"),
        Lang(code: "ro", native: "Română"),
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

    var body: some View {
        GlassList {
            Section {
                row(nil, title: String(localized: "Как в системе"), subtitle: Locale.current.localizedString(forLanguageCode: Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en")?.capitalizedFirst)
                ForEach(AppLanguages.all, id: \.code) { l in
                    row(l.code, title: l.native, subtitle: AppLocale.locale.localizedString(forLanguageCode: l.code)?.capitalizedFirst)
                }
            } footer: {
                Text(String(localized: "Язык меняется после перезапуска приложения. Стандартные категории переименуются сами."))
            }
        }
        .themedList(Palette.violet)
        .navigationTitle(String(localized: "Язык приложения"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(String(localized: "Перезапустить Embera?"), isPresented: $askRestart) {
            Button(String(localized: "Закрыть приложение")) { exit(0) }
            Button(String(localized: "Позже"), role: .cancel) {}
        } message: {
            Text(String(localized: "Новый язык включится, когда вы снова откроете приложение."))
        }
    }

    private func row(_ code: String?, title: String, subtitle: String?) -> some View {
        Button {
            guard selected != code else { return }
            selected = code
            AppLanguages.choose(code)
            askRestart = true
        } label: {
            HStack {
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
