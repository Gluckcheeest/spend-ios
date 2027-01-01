import SwiftUI
import PhotosUI

// MARK: - Данные: сколько уходит на каждого питомца

extension AppData {
    /// Трата относится к питомцам: категория «Питомцы» или её подкатегория.
    func isPetCategory(_ id: String?) -> Bool {
        guard let id else { return false }
        return id == "pets" || category(id)?.parentID == "pets"
    }

    var activePets: [Pet] { pets.filter { !$0.isArchived } }

    func pet(_ id: UUID?) -> Pet? { id.flatMap { id in pets.first { $0.id == id } } }

    /// Питомцы траты, которые ещё есть в списке (удалённые не считаются — их траты становятся «Общее»).
    func pets(of t: Txn) -> [Pet] { (t.petIDs ?? []).compactMap { pet($0) } }

    func petTxns(in range: DateInterval) -> [Txn] {
        txns.filter { $0.kind == .expense && $0.excluded != true && range.contains($0.date) && isPetCategory($0.categoryID) }
    }

    /// Доля траты в основной валюте. Несколько питомцев — поровну; nil — «Общее» (трата ни на кого конкретно).
    func petShare(_ t: Txn, _ petID: UUID?) -> Double {
        let ids = pets(of: t).map(\.id)
        let amount = baseAmount(t)
        guard let petID else { return ids.isEmpty ? amount : 0 }
        return ids.contains(petID) ? amount / Double(ids.count) : 0
    }

    func petSpend(_ petID: UUID?, in range: DateInterval) -> Double {
        petTxns(in: range).reduce(0) { $0 + petShare($1, petID) }
    }

    /// Средний расход в месяц за последние 12 месяцев — с месяца первой траты, чтобы новый питомец не «размазывался».
    func petMonthlyAverage(_ petID: UUID?) -> Double? {
        let cal = Cal.current, now = Date()
        guard let from = cal.date(byAdding: .month, value: -12, to: now) else { return nil }
        let list = petTxns(in: DateInterval(start: from, end: now)).filter { petShare($0, petID) > 0 }
        guard let first = list.map(\.date).min() else { return nil }
        let months = max(1, (cal.dateComponents([.month], from: cal.startOfMonth(first), to: now).month ?? 0) + 1)
        return list.reduce(0) { $0 + petShare($1, petID) } / Double(months)
    }
}

extension Calendar {
    func startOfMonth(_ d: Date) -> Date { dateInterval(of: .month, for: d)?.start ?? d }
}

/// Цвет раздела «Питомцы» — тёплый песочный, как у категории.
enum PetStyle {
    static let tint = Color(hex: 0xD6A36A)
    /// Свет шапки: песочный на чёрном становится бурым, поэтому для него берём сочный тёплый.
    static func glow(_ hex: UInt32?) -> Color {
        guard let hex, hex != 0xD6A36A else { return Palette.coral }
        return Color(hex: hex)
    }
    static let swatches: [UInt32] = [0xD6A36A, 0xF59E0B, 0xF97316, 0xFB7185, 0xA78BFA, 0x60A5FA, 0x22D3EE, 0x34D399, 0x94A3B8]
    static let emojis = ["🐶", "🐕", "🦮", "🐩", "🐱", "🐈", "🐈‍⬛", "🦜", "🐦", "🐹", "🐰", "🐭", "🐠", "🐢", "🦎", "🐍", "🐴", "🐷", "🦔", "🐾"]
}

// MARK: - Ссылка из другого приложения

enum PetLink {
    /// `spend://category/pets` → `.some(nil)` (все питомцы); `?pet=Имя` → `.some(id)`, если питомец с таким именем есть,
    /// иначе тоже без фильтра. Другие категории → nil.
    static func resolve(_ url: URL, pets: [Pet]) -> UUID?? {
        guard url.scheme == "spend", url.host == "category", url.pathComponents.dropFirst().first?.lowercased() == "pets" else { return nil }
        let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "pet" }?.value ?? ""
        return .some(match(name, in: pets)?.id)
    }

    /// Имя без учёта регистра, ё/е и пробелов по краям; живые питомцы важнее архивных.
    static func match(_ name: String, in pets: [Pet]) -> Pet? {
        func norm(_ s: String) -> String {
            s.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                .replacingOccurrences(of: "ё", with: "е")
        }
        let key = norm(name)
        guard !key.isEmpty else { return nil }
        return pets.filter { norm($0.name) == key }.min { !$0.isArchived && $1.isArchived }
    }
}

// MARK: - Аватар

struct PetAvatar: View {
    var pet: Pet
    var size: CGFloat = 44
    var selected = false

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: pet.tint).opacity(0.24))
            if pet.hasPhoto == true, let img = SubPhoto.image(pet.id) {
                Image(uiImage: img).resizable().scaledToFill().clipShape(Circle())
            } else {
                Text(pet.face).font(.system(size: size * 0.54))
            }
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color(hex: pet.tint).opacity(0.55), lineWidth: max(1, size / 36)))
        .overlay(Circle().stroke(Palette.ink, lineWidth: selected ? 2.5 : 0).padding(-4))
        .opacity(pet.isArchived ? 0.55 : 1)
        .accessibilityHidden(true)
    }
}

/// Маленькие аватары в строке операции: кто из питомцев в трате.
struct PetFaces: View {
    var pets: [Pet]
    var size: CGFloat = 18
    var body: some View {
        HStack(spacing: -size * 0.3) {
            ForEach(pets.prefix(3)) { p in
                PetAvatar(pet: p, size: size)
                    .background(Circle().fill(Palette.bg).padding(-1.5))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(pets.map(\.name).joined(separator: ", ")))
    }
}

// MARK: - «Для кого» в форме траты

struct PetPickerRow: View {
    @Environment(SpendStore.self) private var store
    @Binding var selection: [UUID]
    var onAdd: () -> Void
    @State private var tick = 0

    var body: some View {
        let pets = store.data.activePets
        ScrollView(.horizontal) {
            HStack(spacing: DS.s8) {
                Text(String(localized: "Для кого"))
                    .font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                    .padding(.trailing, DS.s2)
                if pets.isEmpty {
                    Button(action: onAdd) { Chip(title: String(localized: "Добавить питомца"), symbol: "plus") }
                } else {
                    Button { pick(nil) } label: {
                        Chip(title: String(localized: "Общее"), symbol: "pawprint.fill", active: selection.isEmpty)
                    }
                    .accessibilityAddTraits(selection.isEmpty ? .isSelected : [])
                    ForEach(pets) { p in
                        let on = selection.contains(p.id)
                        Button { pick(p.id) } label: {
                            HStack(spacing: DS.s6) {
                                PetAvatar(pet: p, size: 26)
                                Text(p.name).font(.system(.subheadline, design: .rounded).weight(.medium)).lineLimit(1)
                            }
                            .padding(.leading, DS.s6).padding(.trailing, DS.s14)
                            .frame(height: 38)
                            .foregroundStyle(on ? Palette.onInk : Palette.ink.opacity(0.85))
                            .background(Capsule().fill(on ? Palette.ink : Palette.ink.opacity(0.08)))
                            .scaleEffect(on ? 1 : 0.97)
                            .animation(.spring(duration: 0.3, bounce: 0.35), value: on)
                        }
                        .accessibilityLabel(Text(p.name))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .padding(.horizontal, DS.s2)
        }
        .scrollIndicators(.hidden)
        .buttonStyle(PressStyle())
        .haptic(.selection, trigger: tick)
    }

    /// nil — «Общее». Питомцев можно выбрать несколько.
    private func pick(_ id: UUID?) {
        tick += 1
        guard let id else { selection = []; return }
        if let i = selection.firstIndex(of: id) { selection.remove(at: i) } else { selection.append(id) }
    }
}

// MARK: - Мои питомцы

struct PetsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: Pet?
    @State private var isNew = false
    @State private var showArchive = false
    @State private var askDelete: Pet?

    var body: some View {
        let d = store.data
        let month = Period.month.interval(containing: Date())
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if d.pets.isEmpty {
                    EmptyState(symbol: "pawprint.fill", title: String(localized: "Мои питомцы"),
                               subtitle: String(localized: "Добавьте питомца, чтобы видеть расходы по каждому."),
                               tint: PetStyle.tint, button: String(localized: "Добавить питомца")) { new() }
                        .padding(.top, DS.s24)
                } else {
                    hero(d, month: month).entrance(0)
                    VStack(spacing: DS.s10) {
                        ForEach(Array(d.activePets.enumerated()), id: \.element.id) { i, p in
                            row(d, p, month: month).entrance(i + 1)
                        }
                    }
                    let archived = d.pets.filter(\.isArchived)
                    if !archived.isEmpty { archive(d, archived, month: month) }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s16)
        }
        .backdrop(PetStyle.glow(nil))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !d.pets.isEmpty {
                FloatBar {
                    Button { new() } label: {
                        Label(String(localized: "Добавить питомца"), systemImage: "plus")
                            .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onControl)
                            .padding(.horizontal, DS.s24).frame(minHeight: DS.controlL)
                            .background(Palette.control, in: Capsule())
                            .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .navigationTitle(String(localized: "Мои питомцы"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { p in PetEditor(pet: p, isNew: isNew).environment(store) }
        .confirmationDialog(String(localized: "Удалить «\(askDelete?.name ?? "")»?"), isPresented: Binding(get: { askDelete != nil }, set: { if !$0 { askDelete = nil } }),
                            titleVisibility: .visible, presenting: askDelete) { p in
            Button(String(localized: "В архив")) { store.setPetArchived(p, true) }
            Button(String(localized: "Удалить"), role: .destructive) { store.deletePet(p) }
        } message: { _ in
            Text(String(localized: "Траты останутся, но станут «Общее». Архив сохранит разбивку и уберёт питомца из ввода."))
        }
        .task {
            #if DEBUG
            switch DebugFlags.value("-pets") {
            case "edit": try? await Task.sleep(for: .milliseconds(700)); isNew = false; editing = d.activePets.first
            case "new": try? await Task.sleep(for: .milliseconds(700)); new()
            default: break
            }
            #endif
        }
    }

    private func new() {
        isNew = true
        let used = Set(store.data.pets.compactMap(\.colorHex))
        editing = Pet(name: "", species: .dog, colorHex: PetStyle.swatches.first { !used.contains($0) } ?? PetStyle.swatches[0])
    }

    // MARK: Герой: сколько и на кого

    private func hero(_ d: AppData, month: DateInterval) -> some View {
        let total = d.petTxns(in: month).reduce(0) { $0 + d.baseAmount($1) }
        let parts: [(name: String, value: Double, color: Color)] =
            d.activePets.map { ($0.name, d.petSpend($0.id, in: month), Color(hex: $0.tint)) } + [(String(localized: "Общее"), d.petSpend(nil, in: month), Palette.muted)]
        let shown = parts.filter { $0.value > 0.005 }
        return VStack(alignment: .leading, spacing: DS.s12) {
            CardHeader(symbol: "pawprint.fill", title: String(localized: "В этом месяце"), tint: PetStyle.tint) {
                StatusPill(text: String(localized: "Питомцев: \(d.activePets.count)"), tint: PetStyle.tint)
            }
            BigAmount(value: total, currency: d.base, size: 40).moneyPrivacy(store.hide)
            if total > 0.005 {
                // Полоса долей: каждый питомец своим цветом, «Общее» — серым.
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(shown.indices, id: \.self) { i in
                            Capsule().fill(shown[i].color.opacity(i == shown.count - 1 && shown[i].name == String(localized: "Общее") ? 0.45 : 1))
                                .frame(width: max(6, (geo.size.width - CGFloat(shown.count - 1) * 2) * shown[i].value / total))
                        }
                    }
                }
                .frame(height: 8)
                FlowLayout(spacing: DS.s12) {
                    ForEach(shown.indices, id: \.self) { i in
                        HStack(spacing: DS.s6) {
                            Circle().fill(shown[i].color).frame(width: 8, height: 8)
                            Text(shown[i].name).font(.caption).foregroundStyle(Palette.muted)
                            Text(Money.format(shown[i].value, d.base)).font(.caption.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
                        }
                    }
                }
            } else {
                Text(String(localized: "Выберите категорию «Питомцы» при вводе траты — и укажите, для кого она."))
                    .font(.footnote).foregroundStyle(Palette.muted)
            }
            NavigationLink { PetsStatsView() } label: {
                HStack {
                    Text(String(localized: "Аналитика по питомцам")).font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.bold))
                }
                .foregroundStyle(Palette.ink)
                .padding(.top, DS.s4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: PetStyle.tint)
    }

    // MARK: Строка питомца

    private func row(_ d: AppData, _ p: Pet, month: DateInterval) -> some View {
        let spent = d.petSpend(p.id, in: month)
        let avg = d.petMonthlyAverage(p.id)
        return NavigationLink { PetsStatsView(petID: p.id) } label: {
            HStack(spacing: DS.s14) {
                PetAvatar(pet: p, size: 52)
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(p.name).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).lineLimit(1)
                    Text(p.species.title).font(.footnote).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: DS.s8)
                VStack(alignment: .trailing, spacing: DS.s4) {
                    Text(Money.format(spent, d.base))
                        .font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink)
                        .moneyPrivacy(store.hide)
                    if let avg {
                        Text(String(localized: "≈ \(Money.short(avg, d.base)) в месяц"))
                            .font(.caption).monospacedDigit().foregroundStyle(Palette.muted)
                            .moneyPrivacy(store.hide)
                    } else {
                        Text(String(localized: "Трат пока нет")).font(.caption).foregroundStyle(Palette.muted)
                    }
                }
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
            }
            .card(padding: DS.s14)
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            Button { isNew = false; editing = p } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
            Button { store.setPetArchived(p, true) } label: { Label(String(localized: "В архив"), systemImage: "archivebox") }
            Button(role: .destructive) { askDelete = p } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Архив

    private func archive(_ d: AppData, _ list: [Pet], month: DateInterval) -> some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Button { withAnimation(DS.Motion.move) { showArchive.toggle() } } label: {
                HStack {
                    Text(String(localized: "В архиве · \(list.count)")).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                        .rotationEffect(.degrees(showArchive ? 180 : 0))
                }
                .padding(.horizontal, DS.s4).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showArchive {
                ForEach(list) { p in
                    HStack(spacing: DS.s14) {
                        PetAvatar(pet: p, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).font(.subheadline.weight(.semibold))
                            Text(p.species.title).font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Button(String(localized: "Вернуть")) { store.setPetArchived(p, false) }
                            .font(.caption.weight(.bold)).buttonStyle(.bordered).controlSize(.small).tint(Palette.control)
                    }
                    .card(padding: DS.s12)
                    .contextMenu {
                        Button(role: .destructive) { askDelete = p } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .padding(.top, DS.s8)
    }
}

// MARK: - Действия

extension SpendStore {
    func savePet(_ p: Pet, isNew: Bool) {
        change { d in
            if let i = d.pets.firstIndex(where: { $0.id == p.id }) { d.pets[i] = p } else { d.pets.append(p) }
            if isNew { d.log(.added, type: String(localized: "Питомец"), title: p.name, symbol: "pawprint.fill", color: p.tint) }
        }
    }

    func setPetArchived(_ p: Pet, _ on: Bool) {
        change { d in
            guard let i = d.pets.firstIndex(where: { $0.id == p.id }) else { return }
            d.pets[i].archived = on ? true : nil
            if on { d.settings.lastPetIDs?.removeAll { $0 == p.id } }
        }
        show(on ? String(localized: "«\(p.name)» в архиве") : String(localized: "«\(p.name)» снова в списке"), symbol: on ? "archivebox.fill" : "pawprint.fill", tint: 0xD6A36A)
    }

    /// Удаление: траты остаются и становятся «Общее». Тост «Вернуть» восстанавливает и питомца, и привязку.
    func deletePet(_ p: Pet) {
        var linked: [UUID] = []
        change { d in
            d.pets.removeAll { $0.id == p.id }
            for i in d.txns.indices where d.txns[i].petIDs?.contains(p.id) == true {
                linked.append(d.txns[i].id)
                d.txns[i].petIDs?.removeAll { $0 == p.id }
                if d.txns[i].petIDs?.isEmpty == true { d.txns[i].petIDs = nil }
            }
            d.settings.lastPetIDs?.removeAll { $0 == p.id }
            d.log(.deleted, type: String(localized: "Питомец"), title: p.name, symbol: "pawprint.fill", color: p.tint)
        }
        let photo = p.hasPhoto == true ? SubPhoto.image(p.id) : nil
        if photo != nil { SubPhoto.remove(p.id) }
        show(String(localized: "«\(p.name)» удалён"), symbol: "trash.fill", tint: 0xFB7185, actionTitle: String(localized: "Вернуть")) { [weak self] in
            guard let self else { return }
            if let photo { SubPhoto.save(photo, for: p.id) }
            self.change { d in
                if !d.pets.contains(where: { $0.id == p.id }) { d.pets.append(p) }
                for i in d.txns.indices where linked.contains(d.txns[i].id) {
                    var ids = d.txns[i].petIDs ?? []
                    if !ids.contains(p.id) { ids.append(p.id) }
                    d.txns[i].petIDs = ids
                }
            }
        }
    }
}

// MARK: - Редактор питомца

struct PetEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var pet: Pet
    var isNew: Bool
    var onSave: (Pet) -> Void = { _ in }
    @State private var photoPick: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var photoRemoved = false
    @State private var confirmDelete = false
    @State private var bump = 0

    init(pet: Pet, isNew: Bool, onSave: @escaping (Pet) -> Void = { _ in }) {
        _pet = State(initialValue: pet)
        self.isNew = isNew
        self.onSave = onSave
    }

    private var preview: Pet {
        var p = pet
        if p.name.trimmingCharacters(in: .whitespaces).isEmpty { p.name = String(localized: "Питомец") }
        return p
    }

    var body: some View {
        NavigationStack {
            SpendForm {
                // Баннер питомца: цвет во всю ширину, аватар слева, кличка и вид рядом.
                Section {
                    HStack(spacing: DS.s16) {
                        avatarPreview.frame(width: 84, height: 84)
                            .shadow(color: Color(hex: pet.tint).opacity(0.5), radius: 14, y: 6)
                            .scaleEffect(bump % 2 == 0 ? 1 : 1.06)
                            .animation(.spring(duration: 0.35, bounce: 0.45), value: bump)
                        VStack(alignment: .leading, spacing: DS.s4) {
                            Text(preview.name).font(.system(.title2, design: .rounded).weight(.bold)).lineLimit(1)
                            Text("\(pet.species.emoji) \(pet.species.title)").font(.subheadline).foregroundStyle(Palette.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(DS.s16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        let c = Color(hex: pet.tint)
                        ZStack(alignment: .trailing) {
                            LinearGradient(colors: [c.opacity(0.38), c.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            Image(systemName: "pawprint.fill").font(.system(size: 120, weight: .bold)).foregroundStyle(c.opacity(0.14))
                                .rotationEffect(.degrees(-18)).offset(x: 30, y: 14)
                        }
                        .background(.surface)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Color(hex: pet.tint).opacity(0.3)))
                    .animation(.snappy, value: pet.tint)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: DS.s4, leading: 0, bottom: DS.s4, trailing: 0))

                Section {
                    IconField(symbol: "pawprint.fill") { TextField(String(localized: "Кличка"), text: $pet.name) }
                        .textInputAutocapitalization(.words)
                } header: { Text(String(localized: "Имя")) }

                Section {
                    // Виды — плитками: крупный эмодзи и подпись.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 4), spacing: DS.s8) {
                        ForEach(PetSpecies.allCases, id: \.self) { s in
                            let on = pet.species == s
                            Button {
                                if pet.emoji == nil || pet.emoji == pet.species.emoji { pet.emoji = nil }
                                pet.species = s; bump += 1
                            } label: {
                                VStack(spacing: DS.s4) {
                                    Text(s.emoji).font(.system(size: 28))
                                    Text(s.title).font(.caption2.weight(.medium)).foregroundStyle(on ? Palette.ink : Palette.muted).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .frame(maxWidth: .infinity, minHeight: 68)
                                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(on ? Color(hex: pet.tint).opacity(0.25) : Palette.ink.opacity(0.05)))
                                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(Color(hex: pet.tint), lineWidth: on ? 1.5 : 0))
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, DS.s6)
                } header: { Text(String(localized: "Вид")) }

                Section {
                    HStack(spacing: DS.s12) {
                        PhotosPicker(selection: $photoPick, matching: .images) {
                            Label(hasPhoto ? String(localized: "Другое фото") : String(localized: "Выбрать фото"), systemImage: "photo.on.rectangle")
                        }
                        if hasPhoto {
                            Spacer()
                            Button(role: .destructive) { photo = nil; photoRemoved = true; bump += 1 } label: { Text(String(localized: "Убрать")) }
                                .buttonStyle(.borderless)
                        }
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s6), count: 6), spacing: DS.s8) {
                        ForEach(PetStyle.emojis, id: \.self) { e in
                            let on = !hasPhoto && pet.face == e
                            Button { pet.emoji = e; photo = nil; photoRemoved = true; bump += 1 } label: {
                                Text(e).font(.system(size: 24)).frame(width: 44, height: 44)
                                    .background(Circle().fill(on ? Color(hex: pet.tint).opacity(0.3) : Palette.ink.opacity(0.05)))
                                    .overlay(Circle().stroke(Color(hex: pet.tint), lineWidth: on ? 2 : 0))
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel(Text(e))
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, DS.s6)
                } header: { Text(String(localized: "Аватар")) } footer: {
                    Text(String(localized: "Фото или эмодзи — необязательно. Без них будет значок вида."))
                }

                Section(String(localized: "Цвет")) {
                    HStack(spacing: DS.s10) {
                        ForEach(PetStyle.swatches, id: \.self) { h in
                            Circle().fill(Color(hex: h)).frame(width: 30, height: 30)
                                .overlay(Circle().stroke(Palette.ink, lineWidth: pet.tint == h ? 2.5 : 0).padding(-4))
                                .onTapGesture { pet.colorHex = h; bump += 1 }
                                .accessibilityLabel(Text(String(localized: "Цвет")))
                                .accessibilityAddTraits(pet.tint == h ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, DS.s4)
                }

                if !isNew {
                    Section {
                        Button(pet.isArchived ? String(localized: "Вернуть из архива") : String(localized: "В архив")) {
                            store.setPetArchived(pet, !pet.isArchived); dismiss()
                        }
                        Button(String(localized: "Удалить питомца"), role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text(String(localized: "В архиве питомец не предлагается при вводе, а его траты и разбивка сохраняются."))
                    }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новый питомец") : pet.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.fontWeight(.semibold)
                        .disabled(pet.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: photoPick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                        await MainActor.run { photo = ui; photoRemoved = false; bump += 1 }
                    }
                }
            }
            .onAppear { if pet.hasPhoto == true { photo = SubPhoto.image(pet.id) } }
            .confirmationDialog(String(localized: "Удалить «\(pet.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "В архив")) { store.setPetArchived(pet, true); dismiss() }
                Button(String(localized: "Удалить"), role: .destructive) { store.deletePet(pet); dismiss() }
            } message: {
                Text(String(localized: "Траты останутся, но станут «Общее». Архив сохранит разбивку и уберёт питомца из ввода."))
            }
        }
    }

    private var hasPhoto: Bool { photo != nil }

    /// Превью без фото: эмодзи или значок вида.
    private var emojiPreview: Pet {
        var p = preview
        p.hasPhoto = nil
        return p
    }

    @ViewBuilder private var avatarPreview: some View {
        if let photo {
            Image(uiImage: photo).resizable().scaledToFill().clipShape(Circle())
                .overlay(Circle().strokeBorder(Color(hex: pet.tint).opacity(0.6), lineWidth: 3))
        } else {
            PetAvatar(pet: emojiPreview, size: 104)
        }
    }

    private func save() {
        var p = pet
        p.name = p.name.trimmingCharacters(in: .whitespaces)
        if p.createdAt == nil { p.createdAt = Date() }
        if let photo { SubPhoto.save(photo, for: p.id); p.hasPhoto = true }
        else if photoRemoved || p.hasPhoto == true { SubPhoto.remove(p.id); p.hasPhoto = nil }
        store.savePet(p, isNew: isNew)
        Haptic.success()
        onSave(p)
        dismiss()
    }
}
