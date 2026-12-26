import MapKit
import SwiftUI

struct TransactionDetailView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.iconStyle) private var iconStyle
    let id: UUID
    /// Открыта листом: своя стеклянная шапка вместо панели навигации, высота по содержимому.
    var sheet = false
    /// Сообщает высоту содержимого, чтобы лист был ровно по нему.
    var onHeight: ((CGFloat) -> Void)? = nil
    /// Закрыть лист. Явное действие надёжнее `dismiss` для листа, открытого из маршрута приложения.
    var onClose: (() -> Void)? = nil
    /// Только что удалённая отсюда операция: на её месте — «Вернуть».
    @State private var deleted: Txn?
    @Environment(\.inGlassSheet) private var inGlass
    @Environment(\.colorScheme) private var scheme
    @State private var editing = false
    @State private var receipt: ShareURL?
    @State private var commenting = false
    @State private var commentText = ""
    @State private var confirmDelete = false
    @State private var pinning = false
    @State private var showRules = false
    @State private var loyaltyOpen: LoyaltyCard?
    @State private var askSaved = false
    @State private var savedDraft = ""
    @State private var receiptDiscount: Double?

    var body: some View {
        let d = store.data
        Group {
            if let t = d.txns.first(where: { $0.id == id }) {
                content(d, t)
            } else {
                VStack(spacing: DS.s16) {
                    EmptyState(symbol: "trash", title: String(localized: "Операция удалена"), subtitle: String(localized: "Её больше нет в списке."))
                    if let t = deleted {
                        Button { store.restore(t); deleted = nil } label: {
                            Label(String(localized: "Вернуть операцию"), systemImage: "arrow.uturn.backward")
                                .font(.headline).foregroundStyle(Palette.onInk)
                                .frame(maxWidth: .infinity).frame(height: DS.controlM)
                                .primaryFill(Palette.ink)
                        }
                        .buttonStyle(PressStyle())
                        .padding(.horizontal, DS.s24)
                    }
                }
                .onAppear { onHeight?(420) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Карта магазина прямо в покупке: показать на кассе и отметить скидку.
    private func loyaltyStrip(_ d: AppData, _ t: Txn, _ card: LoyaltyCard) -> some View {
        HStack(spacing: DS.s12) {
            Button { loyaltyOpen = card } label: {
                LoyaltyCardFace(card: card, saved: nil, currency: d.base, compact: true).frame(width: 92)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(Text(String(localized: "Показать карту «\(card.name)»")))
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(String(localized: "Карта «\(card.name)»")).font(.headline).lineLimit(1)
                if let s = t.loyaltySaved, s > 0 {
                    Text(String(localized: "Сэкономили \(Money.format(s, t.currency))")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
                } else {
                    if let found = receiptDiscount {
                        // Скидку нашли в приложенном чеке — одно нажатие, чтобы учесть.
                        Button(String(localized: "В чеке скидка \(Money.format(found, t.currency)) · учесть")) {
                            store.change { d in if let i = d.txns.firstIndex(where: { $0.id == id }) { d.txns[i].loyaltySaved = found } }
                            Haptic.success()
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
                    } else if let e = card.estimate(t) {
                        Text(String(localized: "≈ \(Money.format(e, t.currency)) по обычной скидке")).font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    Button(String(localized: "Отметить скидку")) { savedDraft = ""; askSaved = true }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                }
            }
            Spacer(minLength: 0)
            Button { loyaltyOpen = card } label: {
                Image(systemName: "barcode.viewfinder").font(.title2).foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text(String(localized: "Показать карту")))
        }
        .padding(DS.s14)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(cardFill))
        .padding(.horizontal)
        .task(id: t.photo) {
            // Чек приложен, а скидка не отмечена — ищем её в чеке.
            guard t.loyaltySaved == nil, let img = ReceiptPhotos.image(t.photo) else { return }
            let r = await Task.detached(priority: .utility) { ReceiptParser.parse(OCR.recognize(img)) }.value
            receiptDiscount = r.discount
        }
    }

    private func content(_ d: AppData, _ t: Txn) -> some View {
        let tint = Color(hex: d.color(of: t))
        return ScrollView {
            VStack(spacing: DS.s20) {
                VStack(spacing: DS.s10) {
                    // Главный значок карточки — сочный, с белым символом: цвет категории читается сразу.
                    // Если в оформлении выбран свой стиль значков, уважаем его.
                    CategoryIcon(symbol: d.symbol(of: t), color: tint, size: 84, badge: t.source.isAutomatic ? t.source.symbol : nil)
                        .environment(\.iconStyle, iconStyle == 0 ? 4 : iconStyle)
                    Text(t.kind == .transfer ? String(localized: "Перевод") : (d.category(t.categoryID)?.name ?? String(localized: "Без категории")))
                        .font(.headline).foregroundStyle(Palette.muted)
                    Text(Money.signed(t.amount, t.currency, kind: t.kind))
                        .font(.system(size: DS.fixed(44), weight: .bold, design: .rounded))
                        .foregroundStyle(t.kind == .income ? Palette.income : Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .moneyPrivacy(store.hide)
                    if t.currency != d.base {
                        Text("≈ " + Money.format(d.baseAmount(t), d.base) + String(localized: " по текущему курсу"))
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    Text(DayFormat.full(t.date)).font(.subheadline).foregroundStyle(Palette.muted)
                    if t.kind == .expense, let h = d.workHours(t.amount, t.currency) {
                        Label(h, systemImage: "clock.fill").font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
                            .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
                            .background(Capsule().fill(Palette.amber.opacity(0.12)))
                    }
                }
                // Сверху запас: свечение значка и бейдж не упираются в край листа.
                .padding(.top, sheet ? DS.s4 : DS.s24)
                .frame(maxWidth: .infinity)

                if let img = ReceiptPhotos.image(t.photo) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(maxWidth: .infinity).frame(height: DS.chart).clipped()
                        .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
                        .padding(.horizontal)
                }
                if let card = d.loyaltyCard(for: t) { loyaltyStrip(d, t, card) }
                // Место на карте: отмеченное через «Изменить место» видно сразу, касание — передвинуть.
                if let la = t.latitude, let lo = t.longitude {
                    let c = CLLocationCoordinate2D(latitude: la, longitude: lo)
                    // Карта сама ловит касания и «съедала» кнопку: делаем её неинтерактивной,
                    // а нажатие ловит прозрачный слой поверх — открывается перенос метки.
                    Map(initialPosition: .region(MKCoordinateRegion(center: c, latitudinalMeters: 600, longitudinalMeters: 600)), interactionModes: []) {
                        Marker(d.title(of: t), coordinate: c).tint(tint)
                    }
                    .allowsHitTesting(false)
                    .frame(height: 130)
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Label(String(localized: "Изменить место"), systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
                            .glassTrack(Capsule())
                            .padding(DS.s10)
                            .allowsHitTesting(false)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                            .fill(Color.white.opacity(0.001))
                            .onTapGesture { pinning = true }
                    }
                    .id("\(la),\(lo)")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(localized: "Изменить место"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { pinning = true }
                }
                VStack(spacing: 0) {
                    if t.excluded == true { row("minus.circle", String(localized: "Статистика"), String(localized: "Не учитывается")) }
                    row("person.crop.circle", String(localized: "Добавлено"), t.source == .manual ? String(localized: "Вы, вручную") : t.source.title)
                    if t.shared == true { row("person.2.fill", String(localized: "Оплачено"), String(localized: "Общее, в семье")) }
                    if t.kind == .expense, d.isPetCategory(t.categoryID) {
                        let pets = d.pets(of: t)
                        row("pawprint.fill", String(localized: "Для кого"), pets.isEmpty ? String(localized: "Общее") : pets.map { "\($0.face) \($0.name)" }.joined(separator: ", "))
                    }
                    if !t.merchant.isEmpty { row("mappin.circle.fill", String(localized: "Где"), t.merchant) }
                    if !t.note.isEmpty { row("text.alignleft", String(localized: "Заметка"), t.note) }
                    if let c = t.comment, !c.isEmpty { row("text.bubble.fill", String(localized: "Комментарий"), c) }
                    if !t.tags.isEmpty {
                        HStack(spacing: DS.s14) {
                            Image(systemName: "tag.fill").foregroundStyle(Palette.muted).frame(width: 24)
                            ScrollView(.horizontal) {
                                HStack {
                                    ForEach(t.tags, id: \.self) { tag in
                                        Text("● \(tag)").font(.subheadline.weight(.medium))
                                            .padding(.horizontal, DS.s12).padding(.vertical, DS.s6)
                                            .background(Capsule().fill(Palette.blue.opacity(0.2)))
                                            .foregroundStyle(Palette.blue)
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                        .padding(.vertical, DS.s12)
                        Divider().opacity(0.3)
                    }
                    // Гарантия, добавленная из меню, — сразу видна в карточке.
                    if let w = d.warranties.first(where: { $0.name == d.title(of: t) && Cal.current.isDate($0.purchased, inSameDayAs: t.date) }) {
                        row("checkmark.seal.fill", String(localized: "Гарантия"), String(localized: "до \(DayFormat.dayMonth(w.expires)) \(Cal.current.component(.year, from: w.expires))"))
                    }
                    row("building.columns.fill", t.kind == .transfer ? String(localized: "Откуда") : String(localized: "Счёт"), d.account(t.accountID)?.name ?? "—")
                    if t.kind == .transfer { row("arrow.right.circle.fill", String(localized: "Куда"), d.account(t.toAccountID)?.name ?? "—") }
                    if t.kind == .transfer, let to = d.account(t.toAccountID), to.currency != t.currency {
                        let got = t.toAmount ?? d.convert(t.amount, from: t.currency, to: to.currency)
                        row("arrow.left.arrow.right.circle.fill", String(localized: "Зачислено"), "\(Money.format(got, to.currency)) · 1 \(t.currency) = \(String(format: "%.4f", got / max(t.amount, 0.0001)).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator)) \(to.currency)")
                    }
                    if let c = d.category(t.categoryID), let p = c.parentID.flatMap({ d.category($0) }) {
                        row("folder.fill", String(localized: "Группа"), p.name)
                    }
                    // Время записи показываем, только если оно отличается от даты операции (дата уже есть в шапке).
                    if abs(t.createdAt.timeIntervalSince(t.date)) > 120 {
                        row("plus.circle.fill", String(localized: "Записано"), DayFormat.full(t.createdAt), last: true)
                    }
                }
                // Разделитель под последней строкой не виден, какой бы она ни была.
                .padding(.bottom, -1).clipped()
                .padding(.horizontal, DS.s16)
                .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(cardFill))

                HStack(spacing: DS.s8) {
                    Image(systemName: t.source.symbol).foregroundStyle(Palette.amber)
                    Text(t.source.title).foregroundStyle(Palette.amber)
                    if t.source.isAutomatic {
                        Text("|").foregroundStyle(Palette.faint)
                        Text(String(localized: "Записано автоматически")).foregroundStyle(Palette.blue)
                    }
                }
                .font(.subheadline.weight(.semibold))

                if !t.merchant.isEmpty, let r = d.rule(for: t.merchant) {
                    Button { showRules = true } label: {
                        HStack(spacing: DS.s6) {
                            Image(systemName: "wand.and.stars")
                            Text(r.ignore ? String(localized: "Правило «\(r.contains)»: не записывать")
                                 : String(localized: "Правило «\(r.contains)» → \(d.category(r.categoryID)?.name ?? String(localized: "Без категории"))"))
                                .lineLimit(1)
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                        }
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                    }
                    .buttonStyle(.plain)
                } else if !t.merchant.isEmpty, t.categoryID != nil {
                    Text(String(localized: "Следующие покупки в «\(t.merchant)» получат ту же категорию."))
                        .font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, sheet ? DS.s16 : DS.s32)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in onHeight?(h + 44 + DS.s16 + DS.s8) }
        }
        .modifier(DetailChrome(sheet: sheet, tint: tint, header: { sheetHeader(t, d) }, menu: { moreMenu(t, d) },
                               edit: { editing = true }, delete: { confirmDelete = true }))
        .confirmationDialog(String(localized: "Удалить операцию?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(String(localized: "Удалить"), role: .destructive) {
                deleted = t
                store.delete(t)
                close()
            }
        }
        .sheet(item: $receipt) { r in ShareSheet(items: [r.url]).presentationDetents([.medium, .large]) }
        .alert(String(localized: "Комментарий"), isPresented: $commenting) {
            TextField(String(localized: "Например, «вернуть Мише половину»"), text: $commentText)
            Button(String(localized: "Сохранить")) {
                var x = t; x.comment = commentText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : commentText
                store.save(x, isNew: false)
            }
            Button(String(localized: "Отмена"), role: .cancel) {}
        }
        .sheet(item: $loyaltyOpen) { c in LoyaltyDetailSheet(id: c.id) { _ in loyaltyOpen = nil }.environment(store) }
        .alert(String(localized: "Скидка по карте"), isPresented: $askSaved) {
            TextField("0", text: $savedDraft).keyboardType(.decimalPad)
            Button(String(localized: "Готово")) {
                let v = Double(savedDraft.replacingOccurrences(of: ",", with: ".")) ?? 0
                store.change { d in if let i = d.txns.firstIndex(where: { $0.id == id }) { d.txns[i].loyaltySaved = v > 0 ? v : nil } }
                Haptic.success()
            }
            Button(String(localized: "Отмена"), role: .cancel) {}
        } message: { Text(String(localized: "Сколько сэкономили в этой покупке")) }
        .sheet(isPresented: $showRules) { NavigationStack { RulesView() }.environment(store).themedSheet(Palette.violet) }
        .sheet(isPresented: $pinning) {
            MapPinSheet(title: d.title(of: t), initial: t.latitude.flatMap { la in t.longitude.map { CLLocationCoordinate2D(latitude: la, longitude: $0) } }) { c in
                var x = t; x.latitude = c.latitude; x.longitude = c.longitude
                store.save(x, isNew: false)
            }
        }
        .sheet(isPresented: $editing) {
            EntrySheet(config: EntryConfig(existing: t)).environment(store)
        }
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private var cardFill: Color { inGlass ? Palette.surfaceOnGlass(scheme) : Palette.card }

    @ViewBuilder
    private func moreMenu(_ t: Txn, _ d: AppData) -> some View {
            Button { store.duplicate(t) } label: { Label(String(localized: "Повторить сегодня"), systemImage: "plus.square.on.square") }
            Button { saveTemplate(t, d) } label: { Label(String(localized: "Сохранить как шаблон"), systemImage: "bookmark") }
            if t.kind == .expense {
                Button { store.addWarranty(for: t) } label: { Label(String(localized: "Добавить гарантию"), systemImage: "checkmark.seal") }
            }
            Button {
                var x = t; x.excluded = t.excluded == true ? nil : true
                store.save(x, isNew: false)
            } label: {
                Label(t.excluded == true ? String(localized: "Учитывать в статистике") : String(localized: "Исключить из статистики"),
                      systemImage: t.excluded == true ? "plus.circle" : "minus.circle")
            }
            Button { UIPasteboard.general.string = shareText(t, d); store.show(String(localized: "Скопировано"), symbol: "doc.on.doc.fill") } label: {
                Label(String(localized: "Копировать"), systemImage: "doc.on.doc")
            }
            Button { if let u = TxnReceipt.make(t, d) { receipt = ShareURL(url: u) } } label: {
                Label(String(localized: "Скачать чек (PDF)"), systemImage: "doc.richtext")
            }
            Button { pinning = true } label: {
                Label(t.latitude == nil ? String(localized: "Отметить на карте") : String(localized: "Изменить место"), systemImage: "mappin.and.ellipse")
            }
            Button { commentText = t.comment ?? ""; commenting = true } label: {
                Label(String(localized: "Комментарий"), systemImage: "text.bubble")
            }
            ShareLink(item: shareText(t, d)) { Label(String(localized: "Поделиться"), systemImage: "square.and.arrow.up") }
    }

    /// Шапка листа: закрыть слева, действия — одной стеклянной капсулой справа.
    private func sheetHeader(_ t: Txn, _ d: AppData) -> some View {
        HStack {
            Button { close() } label: { headerIcon("xmark") }
                .buttonStyle(PressStyle())
                .glass(Circle())
                .accessibilityLabel(Text(String(localized: "Закрыть")))
            Spacer()
            HStack(spacing: 0) {
                Menu { moreMenu(t, d) } label: { headerIcon("ellipsis") }
                    .accessibilityLabel(Text("Ещё"))
                Button { editing = true } label: { headerIcon("pencil") }
                    .accessibilityLabel(Text("Изменить"))
                Button { confirmDelete = true } label: { headerIcon("trash", tint: Palette.coral) }
                    .accessibilityLabel(Text("Удалить"))
            }
            .buttonStyle(PressStyle())
            .padding(.horizontal, DS.s4)
            .glass(Capsule())
        }
        .padding(.horizontal, DS.s16)
        .padding(.top, DS.s16)
        .padding(.bottom, DS.s8)
    }

    private func headerIcon(_ symbol: String, tint: Color = Palette.ink) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func row(_ symbol: String, _ title: String, _ value: String, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: DS.s14) {
                Image(systemName: symbol).foregroundStyle(Palette.muted).frame(width: 24)
                Text(title).foregroundStyle(Palette.muted)
                Spacer()
                Text(value).multilineTextAlignment(.trailing).lineLimit(3)
            }
            .padding(.vertical, DS.s14)
            if !last { Divider().opacity(0.3) }
        }
    }

    private func saveTemplate(_ t: Txn, _ d: AppData) {
        if FreeLimits.blocks(.templates, count: store.data.templates.count) {
            store.show(FreeLimits.reason(.templates), symbol: "lock.fill", tint: 0xFBBF24)
            return
        }
        store.change { data in
            data.templates.append(TxnTemplate(name: d.title(of: t), kind: t.kind, amount: t.amount, currency: t.currency,
                                              categoryID: t.categoryID, accountID: t.accountID, note: t.note))
        }
        store.show(String(localized: "Шаблон сохранён"), symbol: "bookmark.fill")
    }

    private func shareText(_ t: Txn, _ d: AppData) -> String {
        "\(d.title(of: t)) — \(Money.signed(t.amount, t.currency, kind: t.kind)), \(DayFormat.full(t.date))"
    }
}

/// Обвязка экрана операции: в листе — стеклянная шапка и цвет категории поверх стекла,
/// в стеке — панель навигации с кнопками и фон раздела.
private struct DetailChrome<Header: View, MenuItems: View>: ViewModifier {
    var sheet: Bool
    var tint: Color
    @ViewBuilder var header: () -> Header
    @ViewBuilder var menu: () -> MenuItems
    var edit: () -> Void
    var delete: () -> Void
    @Environment(\.inGlassSheet) private var inGlass

    func body(content: Content) -> some View {
        if sheet {
            content
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .top, spacing: 0) { header() }
                .background {
                    Group {
                        if inGlass { GlassSheetTint(tint: tint) } else { ZStack(alignment: .top) { Palette.bg; SheetGlow(tint: tint) } }
                    }
                    .ignoresSafeArea()
                }
        } else {
            content
                .backdrop(tint)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Menu { menu() } label: { Image(systemName: "ellipsis.circle").accessibilityLabel(Text("Ещё")) }
                        Button(action: edit) { Image(systemName: "pencil").accessibilityLabel(Text("Изменить")) }
                        Button(role: .destructive, action: delete) { Image(systemName: "trash").accessibilityLabel(Text("Удалить")).foregroundStyle(Palette.coral) }
                    }
                }
        }
    }
}
