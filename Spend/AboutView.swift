import SwiftUI
import StoreKit

/// «О приложении»: значок, версия, короткое обещание, ссылки и другие приложения разработчика.
struct AboutView: View {
    @Environment(\.requestReview) private var requestReview
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }

    var body: some View {
        GlassList {
            Section {
                VStack(spacing: DS.s8) {
                    Image("IconPreview-Default").resizable().scaledToFit()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                        .shadow(color: Palette.accent.opacity(0.3), radius: 14, y: 6)
                    Text(verbatim: "Embera").font(.system(.title2, design: .rounded).weight(.bold))
                    Text(String(localized: "Версия \(version)")).font(.footnote).foregroundStyle(Palette.muted)
                }
                // Запас сверху — под тень значка: строка списка обрезает всё, что за её краем.
                .frame(maxWidth: .infinity).padding(.top, DS.s20).padding(.bottom, DS.s4)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                Text(String(localized: "Ваши данные остаются на устройстве: без аккаунта, аналитики и слежки. Embera делает один разработчик — если приложение нравится, оставьте отзыв или расскажите другу. Спасибо!"))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Button { requestReview() } label: { line("star", String(localized: "Оценить")) }
                ShareLink(item: String(localized: "Embera — учёт трат без лишнего")) { line("square.and.arrow.up", String(localized: "Поделиться приложением")) }
                NavigationLink { HelpView() } label: { line("questionmark.circle", String(localized: "Справочник")) }
                NavigationLink(value: HubPage.history) { line("clock.arrow.circlepath", String(localized: "История изменений")) }
            }
            .listRowBackground(Rectangle().fill(.surface))
            CrashReportsRow()
            Section {
                NavigationLink { PrivacyView() } label: { line("hand.raised", String(localized: "Конфиденциальность")) }
                Link(destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!) {
                    HStack { line("doc.text", String(localized: "Условия использования")); Spacer(); Image(systemName: "arrow.up.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint) }
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                devApp("Daleko", String(localized: "Дневник поездок, гид и бюджет путешествия"), symbol: "airplane", colors: [Color(hex: 0x38BDF8), Color(hex: 0x6366F1)])
                devApp("Aurova", String(localized: "Личное пространство: задачи, цели, привычки"), symbol: "sparkles", colors: [Color(hex: 0xA78BFA), Color(hex: 0xF472B6)])
            } header: { Text(String(localized: "Ещё от разработчика")) }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Text(String(localized: "Сделано с заботой о ваших деньгах")).font(.caption).foregroundStyle(Palette.faint)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                Text(String(localized: "Логотипы сервисов: Simple Icons, Font Awesome (CC BY 4.0), selfh.st (CC BY 4.0), SVGL, theSVG, Lobe Icons, CoreUI, Dashboard Icons, WebHostingHub Glyphs, gilbarbara/logos, cryptocurrency-icons. Товарные знаки принадлежат их владельцам."))
                    .font(.caption2).foregroundStyle(Palette.faint).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        // Меньше пустоты над значком: содержимое начинается сразу под навбаром.
        .contentMargins(.top, 0, for: .scrollContent)
        .listSectionSpacing(.compact)
        .themedList(Palette.accent)
        .navigationTitle(String(localized: "О приложении"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func line(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: DS.s14) {
            Image(systemName: symbol).font(.body).foregroundStyle(Palette.ink).frame(width: 26)
            Text(title).foregroundStyle(Palette.ink)
        }
    }

    private func devApp(_ name: String, _ subtitle: String, symbol: String, colors: [Color]) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: symbol).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).font(.body.weight(.semibold))
                Text(subtitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(2)
            }
            Spacer(minLength: 0)
            Text(String(localized: "Скоро")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                .padding(.horizontal, DS.s10).padding(.vertical, DS.s4)
                .background(Capsule().fill(Palette.ink.opacity(0.07)))
        }
        .padding(.vertical, DS.s4)
    }
}
