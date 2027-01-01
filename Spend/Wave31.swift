import Combine
import SwiftUI
import StoreKit
import UserNotifications

// MARK: - Волна 31: язык голоса, порядок категорий

/// Язык голосового ввода: все языки, которые распознаёт iPhone. Языки приложения — сверху, остальные по алфавиту, с поиском.
struct VoiceLanguageView: View {
    @Environment(SpendStore.self) private var store
    @State private var query = ""

    static func flag(_ id: String) -> String? {
        guard let r = Locale(identifier: id).region?.identifier, r.count == 2, r.allSatisfy(\.isLetter) else { return nil }
        return String(r.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }.map(Character.init))
    }

    static func title(_ id: String?) -> String {
        guard let id, !id.isEmpty else { return String(localized: "Как в приложении") }
        return VoiceInput.languages.first { $0.id == id }?.title
            ?? (AppLocale.locale.localizedString(forIdentifier: id) ?? id).capitalizedFirst
    }

    var body: some View {
        let current = store.settings.voiceLanguage ?? ""
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let all = VoiceInput.languages.filter { q.isEmpty || $0.title.lowercased().contains(q) || $0.id.lowercased().contains(q) }
        let topIDs = Set(AppLanguages.all.map { VoiceInput.locale(for: $0.code) })
        let top = all.filter { topIDs.contains($0.id) }
        let rest = all.filter { !topIDs.contains($0.id) }
        GlassList {
            if q.isEmpty {
                Section {
                    row(id: "", title: String(localized: "Как в приложении"), current: current)
                }
                .listRowBackground(Rectangle().fill(.surface))
            }
            if !top.isEmpty {
                Section(String(localized: "Языки приложения")) {
                    ForEach(top, id: \.id) { l in row(id: l.id, title: l.title, current: current) }
                }
                .listRowBackground(Rectangle().fill(.surface))
            }
            if !rest.isEmpty {
                Section(String(localized: "Все языки")) {
                    ForEach(rest, id: \.id) { l in row(id: l.id, title: l.title, current: current) }
                }
                .listRowBackground(Rectangle().fill(.surface))
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(String(localized: "Поиск языка")))
        .navigationTitle(String(localized: "Язык голоса"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(id: String, title: String, current: String) -> some View {
        let on = id == current
        return Button {
            store.updateSettings { $0.voiceLanguage = id.isEmpty ? nil : id }
        } label: {
            HStack(spacing: DS.s12) {
                Group {
                    if id.isEmpty {
                        Image(systemName: "sparkles").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    } else if let f = Self.flag(id) {
                        Text(verbatim: f).font(.title3)
                    } else {
                        Image(systemName: "globe").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                    }
                }
                .frame(width: 28)
                Text(title).foregroundStyle(Palette.ink).frame(maxWidth: .infinity, alignment: .leading)
                if on {
                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(Palette.ink)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
    }
}

/// Порядок списка: строки с ручками, перетаскиваются сразу, без режима правки.
struct ReorderItem: Identifiable {
    var id: String
    var title: String
    var symbol: String
    var color: UInt32
    var trailing: String? = nil
}

struct ReorderSheet: View {
    var title: String
    @State var items: [ReorderItem]
    var onSave: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { i in
                    HStack(spacing: DS.s12) {
                        CategoryIcon(symbol: i.symbol, color: Color(hex: i.color), size: 36)
                        Text(i.title).foregroundStyle(Palette.ink).lineLimit(1)
                        Spacer(minLength: DS.s8)
                        if let t = i.trailing {
                            Text(t).font(.subheadline.monospacedDigit()).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                    }
                    .listRowBackground(Rectangle().fill(.surface))
                }
                .onMove { items.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .sensoryFeedback(.selection, trigger: items.map(\.id))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(String(localized: "Отмена"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { onSave(items.map(\.id)); dismiss() } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel(String(localized: "Готово"))
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// Карточка Pro в настройках: статус, кнопка и сколько уже занято в бесплатной версии.
/// Каждый лимит — свой отрезок шкалы; полный отрезок становится янтарным. Касание по шкале раскрывает подробности.
struct ProLimitsCard: View {
    var open: () -> Void
    @Environment(SpendStore.self) private var store
    @State private var expanded = false

    private var isPro: Bool { UserDefaults.standard.bool(forKey: "isPro") }

    private var limits: [(String, String, Int, Int)] {
        let d = store.data
        return [
            ("creditcard", String(localized: "Счета"), d.accounts.count, FreeLimits.limit(.accounts)),
            ("target", String(localized: "Цели"), d.goals.count, FreeLimits.limit(.goals)),
            ("arrow.clockwise", String(localized: "Регулярные платежи"), d.recurring.count, FreeLimits.limit(.recurring)),
            ("square.on.square", String(localized: "Шаблоны"), d.templates.count, FreeLimits.limit(.templates)),
            ("gift", String(localized: "Хотелки"), d.wishes.count, FreeLimits.limit(.wishes)),
            ("checklist", String(localized: "Трекеры"), d.trackers.count, FreeLimits.limit(.trackers)),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s14) {
            HStack(spacing: DS.s12) {
                Image(systemName: "sparkles").font(.system(.title3, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LinearGradient(colors: ProView.ember, startPoint: .topLeading, endPoint: .bottomTrailing)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "Embera Pro").font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                    Text(isPro ? String(localized: "Полный доступ") : String(localized: "Бесплатная версия"))
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: DS.s8)
                Button(action: open) {
                    Text(isPro ? String(localized: "Подробнее") : String(localized: "Открыть Pro"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(isPro ? Palette.ink : Palette.onInk)
                        .padding(.horizontal, DS.s14).frame(height: 36)
                        .background(Capsule().fill(isPro ? Palette.ink.opacity(0.07) : Palette.ink))
                }
                .buttonStyle(PressStyle())
            }
            if isPro {
                Label(String(localized: "Без лимитов, семейный доступ, все виджеты"), systemImage: "checkmark.seal")
                    .font(.footnote).foregroundStyle(Palette.muted)
            } else {
                let full = limits.filter { $0.2 >= $0.3 }.count
                Button { withAnimation(DS.Motion.snappy) { expanded.toggle() } } label: {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        HStack {
                            Text(String(localized: "Лимиты")).font(.footnote.weight(.semibold))
                                .foregroundStyle(full > 0 ? Palette.amber : Palette.muted)
                            if full > 0 {
                                Text(String(localized: "заполнено: \(full)")).font(.footnote).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                                .rotationEffect(.degrees(expanded ? 180 : 0))
                        }
                        HStack(spacing: DS.s4) {
                            ForEach(limits, id: \.1) { l in
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Palette.ink.opacity(0.08))
                                        Capsule().fill(l.2 >= l.3 ? Palette.amber : Palette.ink)
                                            .frame(width: g.size.width * min(1, Double(l.2) / Double(max(l.3, 1))))
                                    }
                                }
                                .frame(height: 6)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Лимиты"))
                if expanded {
                    VStack(spacing: DS.s8) {
                        ForEach(limits, id: \.1) { l in
                            HStack(spacing: DS.s10) {
                                Image(systemName: l.0).font(.footnote).foregroundStyle(Palette.muted).frame(width: 20)
                                Text(l.1).font(.subheadline).foregroundStyle(Palette.ink)
                                Spacer()
                                Text(verbatim: "\(min(l.2, l.3)) / \(l.3)").font(.subheadline.monospacedDigit())
                                    .foregroundStyle(l.2 >= l.3 ? Palette.amber : Palette.muted)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .padding(DS.s16)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
    }
}

/// Нижняя часть профиля: тариф, статистика, данные и «опасная зона».
struct ProfileAccountSection: View {
    @Environment(SpendStore.self) private var store
    @State private var showPro = false
    @State private var manage = false
    @State private var confirmWipe = false

    var body: some View {
        let d = store.data
        let isPro = UserDefaults.standard.bool(forKey: "isPro")
        let first = d.txns.map(\.date).min()
        let days = first.map { max(1, (Cal.current.dateComponents([.day], from: $0, to: Date()).day ?? 0) + 1) } ?? 0
        VStack(spacing: DS.s16) {
            // Счётчики: сколько уже записано.
            HStack(spacing: DS.s8) {
                stat("\(d.txns.count)", String(localized: "Операции"))
                stat("\(d.accounts.count)", String(localized: "Счета"))
                stat("\(days)", String(localized: "Дни"))
            }

            group {
                line("sparkles", String(localized: "Подписка"), value: isPro ? "Pro" : "Free")
                divider
                Button { if isPro { manage = true } else { showPro = true } } label: {
                    line(isPro ? "creditcard" : "arrow.up.circle", isPro ? String(localized: "Управлять подпиской") : String(localized: "Перейти на Pro"), chevron: true)
                }
                .buttonStyle(.plain)
                divider
                Button { Task { try? await AppStore.sync() } } label: {
                    line("arrow.clockwise", String(localized: "Восстановить покупки"), chevron: false)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: DS.s8) {
                Text(String(localized: "Опасная зона")).font(.footnote).foregroundStyle(Palette.muted).padding(.leading, DS.s4)
                group {
                    Button { confirmWipe = true } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "trash").frame(width: 24)
                            Text(String(localized: "Удалить все данные"))
                            Spacer()
                        }
                        .foregroundStyle(Palette.coral)
                        .padding(.vertical, DS.s12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .fullScreenCover(isPresented: $showPro) { ProView() }
        .manageSubscriptionsSheet(isPresented: $manage)
        .confirmationDialog(String(localized: "Удалить все данные?"), isPresented: $confirmWipe, titleVisibility: .visible) {
            Button(String(localized: "Удалить всё безвозвратно"), role: .destructive) {
                store.change { $0 = AppData() }
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                SpotlightIndex.removeAll()
            }
        } message: {
            Text(String(localized: "Операции, счета, цели и настройки будут удалены. Сначала сохраните резервную копию."))
        }
    }

    private var divider: some View { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 36) }

    private func group<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 0) { c() }
            .padding(.horizontal, DS.s16)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
    }

    private func line(_ symbol: String, _ title: String, value: String? = nil, chevron: Bool = false) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: symbol).foregroundStyle(Palette.ink).frame(width: 24)
            Text(title).foregroundStyle(Palette.ink)
            Spacer()
            if let value { Text(verbatim: value).foregroundStyle(Palette.muted) }
            if chevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint) }
        }
        .padding(.vertical, DS.s12)
        .contentShape(Rectangle())
    }

    private func stat(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.system(.headline, design: .rounded)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.s12).padding(.vertical, DS.s10)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(.surface))
    }
}

/// Колесо категорий в окне ввода: лента листается пальцем и сама встаёт так, что одна категория — по центру.
/// Центральная крупнее, под ней имя и засечка, как на наших шкалах; каждая смена — лёгкий щелчок.
/// Касание по значку сразу подкатывает его в центр. В конце — «Все категории».
struct CategoryDial: View {
    var categories: [SpendCategory]
    @Binding var selection: String?
    var onMore: () -> Void
    @State private var centered: String?
    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let item: CGFloat = 46
    private static let moreID = "__more"

    var body: some View {
        let current = categories.first { $0.id == (centered ?? selection) }
        VStack(spacing: 3) {
            GeometryReader { g in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: DS.s4) {
                        ForEach(categories) { c in
                            Button {
                                withAnimation(reduceMotion ? nil : .snappy) { centered = c.id }
                                selection = c.id
                            } label: {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: 36)
                                    .frame(width: item, height: 52)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(c.name)
                            .accessibilityAddTraits(selection == c.id ? .isSelected : [])
                            .modifier(DialLens(width: g.size.width, reduceMotion: reduceMotion))
                            .id(c.id)
                        }
                        Button(action: onMore) {
                            Image(systemName: "ellipsis").font(.body.weight(.bold)).foregroundStyle(Palette.ink)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Palette.ink.opacity(0.07)))
                                .frame(width: item, height: 52)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: "Все категории"))
                        .modifier(DialLens(width: g.size.width, reduceMotion: reduceMotion))
                        .id(Self.moreID)
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, max(0, (g.size.width - item) / 2), for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                             .init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
            }
            .frame(height: 54)
            // Название — в цвет категории, засечка центра над ним того же цвета.
            let tint = centered == Self.moreID || current == nil ? Palette.ink : Color(hex: current?.colorHex ?? 0)
            Capsule().fill(tint).frame(width: 14, height: 3)
                .animation(.snappy, value: centered)
            Text(centered == Self.moreID ? String(localized: "Все категории") : (current?.name ?? String(localized: "Категория")))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(selection == nil && centered != Self.moreID ? Palette.muted : tint)
                .lineLimit(1)
                .contentTransition(.opacity)
                .animation(.snappy, value: centered)
        }
        .sensoryFeedback(.selection, trigger: centered)
        .onAppear {
            centered = selection ?? categories.first?.id
            // Первая установка позиции — не выбор пользователя.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { ready = true }
        }
        .onChange(of: centered) { _, id in
            guard ready, let id, id != Self.moreID, id != selection else { return }
            selection = id
        }
        .onChange(of: selection) { _, id in
            guard let id, id != centered, categories.contains(where: { $0.id == id }) else { return }
            withAnimation(reduceMotion ? nil : .snappy) { centered = id }
        }
    }
}

/// Линза колеса: чем ближе значок к центру, тем он крупнее и ярче.
private struct DialLens: ViewModifier {
    var width: CGFloat
    var reduceMotion: Bool
    func body(content: Content) -> some View {
        content.visualEffect { v, proxy in
            let mid = proxy.frame(in: .scrollView(axis: .horizontal)).midX
            let d: CGFloat = min(1, abs(mid - width / 2) / 120)
            let scale: CGFloat = reduceMotion ? 1 : 1.28 - d * 0.42
            let alpha: Double = 1 - Double(d) * 0.45
            return v.scaleEffect(scale).opacity(alpha)
        }
    }
}

/// Капсула «Все счета» на главной: веер из цветов первых трёх счетов и капитал в основной валюте.
struct WalletPill: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let accounts = Array(d.visibleAccounts.prefix(3))
        HStack(spacing: DS.s10) {
            ZStack {
                if accounts.isEmpty {
                    Circle().fill(Palette.ink.opacity(0.08)).frame(width: 30, height: 30)
                        .overlay(Image(systemName: "wallet.bifold").font(.caption.weight(.semibold)).foregroundStyle(Palette.ink))
                }
                ForEach(Array(accounts.enumerated()), id: \.offset) { i, a in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(hex: a.colorHex))
                        .frame(width: 22, height: 15)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.cutout, lineWidth: 1.5))
                        .rotationEffect(.degrees(Double(i - (accounts.count - 1)) * 12))
                        .offset(x: CGFloat(i) * 3, y: CGFloat(accounts.count - 1 - i) * -2)
                }
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(String(localized: "Все счета")).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                Text(Money.format(d.netWorth, d.base))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
                    .moneyPrivacy(store.hide)
            }
        }
        .padding(.leading, DS.s8).padding(.trailing, DS.s14)
        .frame(height: 48)
        .contentShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// Возможности Pro для карусели: значок, цвет, заголовок карточки и строка под ней.
struct ProFeature {
    var symbol: String
    var color: UInt32
    var title: String
    var text: String

    /// Номер карточки всегда в пределах списка: при листании назад он не уходит в минус.
    static func wrap(_ i: Int) -> Int { let n = all.count; return ((i % n) + n) % n }
    static func at(_ i: Int) -> ProFeature { all[wrap(i)] }

    static var all: [ProFeature] {
        [
            ProFeature(symbol: "apple.logo", color: 0x60A5FA, title: String(localized: "Apple Pay автоимпорт"),
                       text: String(localized: "Оплатили телефоном — трата записалась сама, с местом и категорией.")),
            ProFeature(symbol: "square.grid.2x2.fill", color: 0xA78BFA, title: String(localized: "Все виджеты"),
                       text: String(localized: "Остаток бюджета на экране «Домой», блокировки и в часах.")),
            ProFeature(symbol: "person.2.fill", color: 0x34D399, title: String(localized: "Семейный доступ"),
                       text: String(localized: "Общий бюджет с семьёй и честная доля у каждого.")),
            ProFeature(symbol: "chart.bar.xaxis", color: 0xFB923C, title: String(localized: "Глубокая аналитика"),
                       text: String(localized: "Тренды, прогноз до конца месяца и ответы на вопросы о деньгах.")),
            ProFeature(symbol: "infinity", color: 0xF472B6, title: String(localized: "Без лимитов"),
                       text: String(localized: "Сколько угодно счетов, целей, платежей и шаблонов.")),
        ]
    }
}

/// Карусель Pro: стеклянные карточки веером. Передняя листается сама каждые 3 секунды или пальцем;
/// соседние выглядывают по бокам, свет фона берёт цвет передней. Каждая смена — лёгкий щелчок.
struct ProCarousel: View {
    @Binding var page: Int
    @State private var drag: CGFloat = 0
    @State private var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let features = ProFeature.all
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        let n = features.count
        let current = ((page % n) + n) % n
        ZStack {
            ForEach(features.indices, id: \.self) { i in
                // Положение карточки относительно передней: −2…2.
                let rel = Self.relative(i, current, n)
                card(features[i], front: rel == 0)
                    .scaleEffect(rel == 0 ? 1 : 0.82)
                    .rotationEffect(.degrees(Double(rel) * 7))
                    .offset(x: CGFloat(rel) * 92 + (rel == 0 ? drag : drag * 0.4), y: rel == 0 ? 0 : 14)
                    .opacity(abs(rel) > 1 ? 0 : (rel == 0 ? 1 : 0.6))
                    .blur(radius: rel == 0 ? 0 : 2.5)
                    .zIndex(Double(10 - abs(rel)))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .contentShape(Rectangle())
        .gesture(DragGesture()
            .onChanged { v in paused = true; drag = v.translation.width }
            .onEnded { v in
                let step = v.translation.width < -50 ? 1 : (v.translation.width > 50 ? -1 : 0)
                withAnimation(.spring(duration: 0.45, bounce: 0.2)) { page = ProFeature.wrap(page + step); drag = 0 }
            })
        .onReceive(timer) { _ in
            guard !paused, !reduceMotion else { return }
            withAnimation(.spring(duration: 0.6, bounce: 0.15)) { page = ProFeature.wrap(page + 1) }
        }
        .sensoryFeedback(.selection, trigger: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(features[current].title)
        .accessibilityAdjustableAction { d in
            withAnimation { page = ProFeature.wrap(page + (d == .increment ? 1 : -1)) }
        }
    }

    static func relative(_ i: Int, _ current: Int, _ n: Int) -> Int {
        var r = i - current
        if r > n / 2 { r -= n } else if r < -n / 2 { r += n }
        return r
    }

    private func card(_ f: ProFeature, front: Bool) -> some View {
        let c = Color(hex: f.color)
        return VStack(alignment: .leading, spacing: DS.s10) {
            Image(systemName: f.symbol).font(.system(size: 30, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(c.gradient))
                .shadow(color: c.opacity(0.5), radius: 12, y: 6)
            Spacer(minLength: 0)
            Text(f.title).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                .lineLimit(2).minimumScaleFactor(0.8)
        }
        .padding(DS.s16)
        .frame(width: 168, height: 190, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [c.opacity(0.38), c.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
            .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
        .shadow(color: .black.opacity(front ? 0.22 : 0.1), radius: 20, y: 10)
    }
}

extension String {
    /// Контурная версия значка SF Symbols, если она есть: «mic.fill» → «mic».
    var outlineSymbol: String {
        guard contains(".fill") else { return self }
        let o = replacingOccurrences(of: ".fill", with: "")
        return UIImage(systemName: o) != nil ? o : self
    }
}

/// Строка настроек с тонким контурным значком — единый вид списков.
struct ThinLabel: View {
    var title: String
    var symbol: String
    init(_ title: String, _ symbol: String) { self.title = title; self.symbol = symbol }
    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol.outlineSymbol).fontWeight(.regular).foregroundStyle(Palette.ink)
        }
    }
}

/// Карточка участника Embera: сверху вы (аватар, имя, стаж и записи), снизу — тариф.
/// Лимиты бесплатной версии — маленькие кольца со значком внутри: видно, что занято, без чтения цифр.
/// Касание по верхней части — профиль, по нижней — Pro.
struct MemberCard: View {
    var openProfile: () -> Void
    var openPro: () -> Void
    @Environment(SpendStore.self) private var store

    private var isPro: Bool { UserDefaults.standard.bool(forKey: "isPro") }

    var body: some View {
        let d = store.data
        let name = d.settings.userName.trimmingCharacters(in: .whitespaces)
        let first = d.txns.map(\.date).min()
        let limits: [(String, Int, Int)] = [
            ("creditcard", d.accounts.count, FreeLimits.limit(.accounts)),
            ("target", d.goals.count, FreeLimits.limit(.goals)),
            ("arrow.clockwise", d.recurring.count, FreeLimits.limit(.recurring)),
            ("square.on.square", d.templates.count, FreeLimits.limit(.templates)),
            ("gift", d.wishes.count, FreeLimits.limit(.wishes)),
            ("checklist", d.trackers.count, FreeLimits.limit(.trackers)),
        ]
        let full = limits.filter { $0.1 >= $0.2 }.count
        VStack(spacing: 0) {
            Button(action: openProfile) {
                HStack(spacing: DS.s14) {
                    AvatarView(size: 60)
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(name.isEmpty ? String(localized: "Ваше имя") : name)
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .foregroundStyle(name.isEmpty ? Palette.muted : Palette.ink).lineLimit(1)
                        Text(first.map { String(localized: "Ведёте учёт с \(DayFormat.dayMonth($0))") } ?? String(localized: "Первая запись ещё впереди"))
                            .font(.footnote).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
                        HStack(spacing: DS.s10) {
                            stat("list.bullet", d.txns.count)
                            stat("creditcard", d.accounts.count)
                            stat("target", d.goals.count)
                        }
                    }
                    Spacer(minLength: DS.s8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                }
                .padding(DS.s16)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())


            // Тариф — отдельный тёмный «уголёк» внутри карточки: сразу видно, что это кнопка и куда она ведёт.
            Button(action: openPro) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    HStack(spacing: DS.s12) {
                        Image(systemName: isPro ? "checkmark.seal.fill" : "crown.fill").font(.headline).foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(LinearGradient(colors: ProView.ember, startPoint: .topLeading, endPoint: .bottomTrailing)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "Embera Pro").font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                            Text(isPro ? String(localized: "Активна — спасибо, что с нами")
                                 : full > 0 ? String(localized: "Упёрлись в лимит: \(full) из \(limits.count) — снимите все ограничения")
                                 : String(localized: "Без лимитов на счета, цели, шаблоны и не только"))
                                .font(.caption).foregroundStyle(.white.opacity(0.72)).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    if !isPro {
                        // Счётчики бесплатной версии: что уже заполнено.
                        HStack(spacing: DS.s6) {
                            ForEach(limits, id: \.0) { l in
                                let over = l.1 >= l.2
                                HStack(spacing: 3) {
                                    Image(systemName: l.0).font(.system(size: 10, weight: .bold))
                                    Text(verbatim: "\(min(l.1, l.2))/\(l.2)").font(.system(size: 11, weight: .bold)).monospacedDigit()
                                }
                                .foregroundStyle(over ? Color(hex: 0xFFB36B) : .white.opacity(0.7))
                                .padding(.horizontal, 6).frame(height: 22)
                                .background(Capsule().fill(.white.opacity(over ? 0.16 : 0.08)))
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .accessibilityHidden(true)
                        HStack(spacing: DS.s6) {
                            Text(full > 0 ? String(localized: "Открыть Pro") : String(localized: "Что даёт Pro"))
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.bold)).foregroundStyle(Color(hex: 0x1A1410))
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(Capsule().fill(.white))
                    }
                }
                .padding(DS.s14)
                .background(
                    RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x2A1D18), Color(hex: 0x16121A)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().fill(RadialGradient(colors: [Color(hex: 0xFF7A59).opacity(0.45), .clear], center: .center, startRadius: 0, endRadius: 110))
                            .frame(width: 220, height: 220).offset(x: 110, y: -70).allowsHitTesting(false))
                        .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
                )
                .padding(.horizontal, DS.s10).padding(.bottom, DS.s10)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
        }
        .background {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface)
                // Тлеющий уголёк в углу — фирменный тёплый свет Embera.
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFF7A59).opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: 120))
                    .frame(width: 240, height: 240).offset(x: 80, y: -90)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Palette.ink.opacity(0.06)))
    }

    private func stat(_ symbol: String, _ n: Int) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.caption2.weight(.semibold))
            Text(verbatim: "\(n)").font(.caption.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(Palette.muted)
    }
}

private struct TicketLine: Shape {
    func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

/// «Добавлено в хотелки»: наклейка падает на экран, чуть пружинит и ложится с наклоном; под ней — название и цена.
struct WishAddedView: View {
    var image: UIImage
    var name: String
    var price: String
    var done: () -> Void
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            RadialGradient(colors: [Palette.coral.opacity(0.22), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
            VStack(spacing: DS.s16) {
                Spacer()
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: 260, maxHeight: 320)
                    .rotationEffect(.degrees(landed ? -4 : -18))
                    .scaleEffect(landed ? 1 : 1.35)
                    .offset(y: landed ? 0 : -40)
                    .opacity(landed ? 1 : 0)
                    .shadow(color: .black.opacity(0.35), radius: landed ? 16 : 30, y: landed ? 10 : 24)
                Text(name).font(.system(.largeTitle, design: .rounded).weight(.heavy))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                    .padding(.horizontal, DS.s24)
                    .opacity(landed ? 1 : 0)
                Text(String(localized: "В хотелках · \(price)")).font(.body).foregroundStyle(Palette.muted)
                    .opacity(landed ? 1 : 0)
                Spacer()
                Button(action: done) {
                    Text(String(localized: "Отлично")).font(.headline).foregroundStyle(Palette.onInk)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .background(Capsule().fill(Palette.ink))
                }
                .buttonStyle(PressStyle())
                .padding(.horizontal, DS.s20).padding(.bottom, DS.s16)
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: landed)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.35).delay(0.05)) { landed = true }
        }
    }
}
