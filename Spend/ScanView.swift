import SwiftUI
import PDFKit
import PhotosUI
import UniformTypeIdentifiers
import Vision
import UIKit

// MARK: - Скан чека: камера или фото → Vision OCR → сумма, место, дата

struct ScanView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var onResult: (EntryConfig) -> Void
    /// Откуда начать сразу: camera, photos, file (из меню «+»).
    var start: String? = nil

    @State private var showCamera = false
    @State private var showPhotos = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var image: UIImage?
    /// Всё, что выбрали за раз: несколько фото, страницы PDF.
    @State private var images: [UIImage] = []
    /// Найденные операции выписки или нескольких чеков.
    @State private var rows: [ScanRow] = []
    @State private var didStart = false
    @State private var working = false
    @State private var result: ReceiptParser.Result?
    @State private var failed = false
    @State private var byItems = false
    @State private var picked: Set<UUID> = []
    @State private var importingFile = false

    #if DEBUG
    /// Снимок экрана «по позициям» в CI: `-route scan -scan-items`.
    private func debugSample() {
        if DebugFlags.args.contains("-scan-processing") { working = true; images = [] ; return }
        if DebugFlags.args.contains("-scan-statement") {
            let lines = ["Вчера −129,40 €", "Pingo Doce", "Карта ·· 4417 · Продукты", "45,90 €", "Bolt", "Такси", "−12,50 €",
                         "Majestic Café 23,00 €", "Зарплата +3 200,00 €", "22 декабря", "Zara −59,99 €", "Netflix −15,99 €"]
            rows = ScanRows.make(StatementParser.parse(lines, categories: store.data.categories.map(\.name)), store.data)
            images = [UIImage(), UIImage()]
            return
        }
        guard DebugFlags.args.contains("-scan-items"), result == nil else { return }
        result = ReceiptParser.parse(["S.C. LIDL ROMANIA S.R.L.", "Lapte 6,49", "Paine 3,20", "Mere 8,90", "Vitamine C 9,90", "TOTAL 28,49", "24.11.2026 21:48"])
        byItems = true
    }
    #endif

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s20) {
                    if working {
                        ScanProcessing(image: images.first ?? image, count: images.count)
                    } else if !rows.isEmpty {
                        ScanRowsView(rows: $rows, sources: images.count) { saveRows() }
                    } else if let image {
                        Image(uiImage: image)
                            .resizable().scaledToFill()
                            .frame(height: result == nil ? 360 : 180)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
                            .overlay {
                                if working {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(.black.opacity(0.45))
                                        VStack(spacing: DS.s10) {
                                            ProgressView().tint(.white)
                                            Text(String(localized: "Читаю чек…")).font(.subheadline.weight(.semibold))
                                        }
                                    }
                                }
                            }
                            .animation(.snappy, value: result == nil)
                    } else {
                        intro
                    }

                    if let r = result, !working { resultCard(r) }

                    if failed {
                        Label(String(localized: "Не удалось найти сумму. Попробуйте снять ровнее и ближе или введите вручную."), systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(Palette.amber)
                            .padding(DS.s14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: DS.rXL).fill(Palette.amber.opacity(0.12)))
                    }

                    if !working && rows.isEmpty {
                    VStack(spacing: DS.s10) {
                        if cameraAvailable {
                            PrimaryButton(title: image == nil ? String(localized: "Сфотографировать чек") : String(localized: "Переснять")) { showCamera = true }
                        }
                        // Фото и файл — две аккуратные плитки рядом, а не ещё две огромные кнопки.
                        HStack(spacing: DS.s10) {
                            Button { showPhotos = true } label: { sourceTile("photo.on.rectangle", String(localized: "Из фото")) }
                            Button { importingFile = true } label: { sourceTile("doc.fill", String(localized: "Файл или PDF")) }
                        }
                        .buttonStyle(PressStyle())
                        if failed || result != nil || !rows.isEmpty {
                            Button(String(localized: "Ввести вручную")) { finish(nil) }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).padding(.top, DS.s4)
                        }
                    }
                    }
                }
                .padding(DS.s20)
            }
            .backdrop(Palette.income)
            .navigationTitle(rows.isEmpty ? String(localized: "Скан чека") : String(localized: "Найденные операции"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } } }
            #if DEBUG
            .onAppear { debugSample() }
            #endif
            .onAppear {
                guard !didStart else { return }
                didStart = true
                switch start {
                case "camera": if cameraAvailable { showCamera = true } else { showPhotos = true }
                case "photos": showPhotos = true
                case "file": importingFile = true
                default: break
                }
            }
            .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 10, matching: .images)
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { img in
                    showCamera = false
                    if let img { process(img) }
                }
                .ignoresSafeArea()
            }
            .fileImporter(isPresented: $importingFile, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { res in
                guard case .success(let urls) = res else { return }
                var all: [UIImage] = []
                for url in urls.prefix(10) {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    all += Self.images(from: url)
                }
                if all.isEmpty { failed = true } else { process(Array(all.prefix(12))) }
            }
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    var all: [UIImage] = []
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) { all.append(img) }
                    }
                    await MainActor.run { photoItems = []; if !all.isEmpty { process(all) } }
                }
            }
        }
    }

    /// Все страницы PDF (до 10) или картинка — выписка обычно на нескольких страницах.
    static func images(from url: URL) -> [UIImage] {
        if url.pathExtension.lowercased() == "pdf", let doc = PDFDocument(url: url) {
            return (0..<min(doc.pageCount, 10)).compactMap { render(doc.page(at: $0)) }
        }
        return image(from: url).map { [$0] } ?? []
    }

    private static func render(_ page: PDFPage?) -> UIImage? {
        guard let page else { return nil }
        let box = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2.5
        let size = CGSize(width: box.width * scale, height: box.height * scale)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            ctx.cgContext.translateBy(x: -box.minX, y: -box.minY)
            page.draw(with: .mediaBox, to: ctx.cgContext)
        }
    }

    /// Картинка из файла: первая страница PDF или изображение.
    static func image(from url: URL) -> UIImage? {
        if url.pathExtension.lowercased() == "pdf" {
            guard let doc = PDFDocument(url: url), let page = doc.page(at: 0) else { return nil }
            let box = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2.5
            let size = CGSize(width: box.width * scale, height: box.height * scale)
            return UIGraphicsImageRenderer(size: size).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                ctx.cgContext.translateBy(x: 0, y: size.height)
                ctx.cgContext.scaleBy(x: scale, y: -scale)
                ctx.cgContext.translateBy(x: -box.minX, y: -box.minY)
                page.draw(with: .mediaBox, to: ctx.cgContext)
            }
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    private var intro: some View {
        VStack(spacing: DS.s12) {
            // Чек в рамке видоискателя: уголки вместо сплошного пунктира.
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.surface)
                    .frame(width: 74, height: 96)
                    .overlay(VStack(alignment: .leading, spacing: 6) {
                        ForEach([0.8, 0.55, 0.7, 0.4], id: \.self) { w in Capsule().fill(Palette.ink.opacity(0.15)).frame(width: 52 * w, height: 4) }
                        Spacer(minLength: 0)
                        Capsule().fill(Palette.income).frame(width: 34, height: 6)
                    }.padding(12), alignment: .topLeading)
                    .rotationEffect(.degrees(-4))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
                ViewfinderCorners().stroke(Palette.ink.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 118, height: 132)
            }
            .frame(height: 140)
            .padding(.top, DS.s4)
            Text(String(localized: "Сфотографируйте чек целиком")).font(.headline)
            Text(String(localized: "Embera найдёт итоговую сумму, магазин и дату. Распознавание идёт на телефоне — фото никуда не отправляется."))
                .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).padding(.horizontal, DS.s8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func sourceTile(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold))
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity).frame(height: 46)
        .glass(Capsule())
    }

    private func resultCard(_ r: ReceiptParser.Result) -> some View {
        let d = store.data
        let currency = r.currency ?? d.defaultAccount?.currency ?? d.base
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(Palette.control)
                Text(String(localized: "Нашёл в чеке")).font(.headline)
            }
            if !r.items.isEmpty {
                Segments(selection: $byItems.animation(.snappy), items: [(false, String(localized: "Одной суммой")), (true, String(localized: "По позициям"))])
            }
            if byItems && !r.items.isEmpty {
                itemsList(r, currency: currency)
            } else {
            BigAmount(value: r.total ?? 0, currency: currency, size: 40)
            VStack(alignment: .leading, spacing: DS.s6) {
                if let m = r.merchant { Label(m, systemImage: "storefront").font(.subheadline) }
                if let date = r.date { Label(DayFormat.dayMonth(date), systemImage: "calendar").font(.subheadline) }
            }
            .foregroundStyle(Palette.muted)
            if r.candidates.count > 1 {
                Text(String(localized: "Не та сумма? Выберите:")).font(.caption).foregroundStyle(Palette.muted)
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s8) {
                        ForEach(r.candidates, id: \.self) { v in
                            Button { result?.total = v } label: {
                                Chip(title: Money.format(v, currency), active: r.total == v)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            PrimaryButton(title: String(localized: "Продолжить")) { finish(r) }
            }
        }
        .card()
    }

    /// Каждая позиция чека — отдельная трата со своей категорией.
    private func itemsList(_ r: ReceiptParser.Result, currency: String) -> some View {
        let d = store.data
        let chosen = r.items.filter { picked.contains($0.id) }
        let sum = chosen.reduce(0) { $0 + $1.amount }
        return VStack(alignment: .leading, spacing: DS.s10) {
            ForEach(r.items) { it in
                let on = picked.contains(it.id)
                let cat = d.rule(for: it.name).flatMap { d.category($0.categoryID) } ?? d.matchCategory(it.name)
                    ?? r.merchant.flatMap { m in d.rule(for: m).flatMap { d.category($0.categoryID) } ?? d.matchCategory(m) }
                Button {
                    if on { picked.remove(it.id) } else { picked.insert(it.id) }
                } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3)
                            .foregroundStyle(on ? Palette.control : Palette.faint)
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(it.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                            Text(cat?.name ?? String(localized: "Без категории")).font(.caption).foregroundStyle(Color(hex: cat?.colorHex ?? 0x94A3B8))
                        }
                        Spacer()
                        Text(Money.format(it.amount, currency)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink)
                    }
                }
                .buttonStyle(.plain)
            }
            if let t = r.total, abs(t - r.items.reduce(0) { $0 + $1.amount }) > 0.009 {
                Text(String(localized: "Сумма позиций отличается от итога \(Money.format(t, currency)) — проверьте скидки.")).font(.caption).foregroundStyle(Palette.amber)
            }
            PrimaryButton(title: String(localized: "Записать \(chosen.count) · \(Money.format(sum, currency))")) { saveItems(chosen, r, currency: currency) }
                .disabled(chosen.isEmpty)
                .opacity(chosen.isEmpty ? 0.5 : 1)
        }
        .onAppear { if picked.isEmpty { picked = Set(r.items.map(\.id)) } }
    }

    private func saveItems(_ items: [ReceiptParser.LineItem], _ r: ReceiptParser.Result, currency: String) {
        let d = store.data
        store.change { $0.logPrices(r.items.map { ($0.name, $0.amount) }, merchant: r.merchant ?? "", currency: currency, date: r.date ?? Date()) }
        for (n, it) in items.enumerated() {
            var t = Txn(kind: .expense, amount: it.amount, currency: currency, accountID: d.defaultAccount?.id)
            t.note = it.name
            t.merchant = r.merchant ?? ""
            t.date = r.date ?? Date()
            t.source = .scan
            // Скидка — один раз на чек, к первой позиции.
            if n == 0 { t.loyaltySaved = r.discount }
            t.categoryID = d.rule(for: it.name)?.categoryID ?? d.matchCategory(it.name)?.id
                ?? r.merchant.flatMap { d.rule(for: $0)?.categoryID ?? d.matchCategory($0)?.id }
            store.save(t, isNew: true)
        }
        store.show(String(localized: "Записано \(items.count) \(plural(items.count, String(localized: "трата"), String(localized: "траты"), String(localized: "трат")))"))
        dismiss()
    }

    private func process(_ img: UIImage) { process([img]) }

    /// Одно фото чека — как раньше: сумма или позиции. Выписка, снимок банка, несколько фото — список операций.
    private func process(_ list: [UIImage]) {
        images = list
        image = list.first
        result = nil
        rows = []
        failed = false
        withAnimation(.snappy) { working = true }
        let d = store.data
        Task.detached(priority: .userInitiated) {
            let started = Date()
            var receipt: ReceiptParser.Result?
            var found: [ScanRow] = []
            for img in list {
                let lines = OCR.recognize(img)
                let st = StatementParser.parse(lines, categories: d.categories.map(\.name))
                if StatementParser.looksLikeStatement(lines, rows: st) {
                    found += ScanRows.make(st, d)
                } else {
                    let r = ReceiptParser.parse(lines)
                    if list.count == 1 { receipt = r } else if let row = ScanRows.make(receipt: r, d) { found.append(row) }
                }
            }
            // Чтобы анимация успела показать, что происходит, — не меньше полутора секунд.
            let wait = 1.5 - Date().timeIntervalSince(started)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            await MainActor.run {
                withAnimation(.snappy) {
                    working = false
                    if !found.isEmpty { rows = found }
                    else if let receipt, receipt.total != nil { result = receipt }
                    else { failed = true }
                }
            }
        }
    }

    private func saveRows() {
        let d = store.data
        let list = rows.filter(\.on)
        guard !list.isEmpty else { return }
        for r in list {
            var t = Txn(kind: r.income ? .income : .expense, amount: r.amount, currency: r.currency, accountID: d.defaultAccount?.id)
            t.merchant = r.merchant
            t.categoryID = r.categoryID
            t.date = r.date.map { Cal.current.date(bySettingHour: 12, minute: 0, second: 0, of: $0) ?? $0 } ?? Date()
            t.source = .scan
            if let disc = r.discount { t.loyaltySaved = disc }
            store.save(t, isNew: true)
        }
        Haptic.success()
        store.show(String(localized: "Записано \(list.count) \(plural(list.count, String(localized: "операция"), String(localized: "операции"), String(localized: "операций")))"))
        dismiss()
    }

    private func finish(_ r: ReceiptParser.Result?) {
        if let r, !r.items.isEmpty {
            store.change { $0.logPrices(r.items.map { ($0.name, $0.amount) }, merchant: r.merchant ?? "", currency: r.currency ?? store.data.base, date: r.date ?? Date()) }
        }
        let d = store.data
        var c = EntryConfig(source: .scan)
        if let r {
            c.amount = r.total
            c.currency = r.currency
            c.merchant = r.merchant ?? ""
            c.date = r.date
            c.loyaltySaved = r.discount
            if let m = r.merchant { c.categoryID = d.rule(for: m)?.categoryID ?? d.matchCategory(m)?.id }
        }
        onResult(c)
    }
}

// MARK: - Камера

struct CameraPicker: UIViewControllerRepresentable {
    var onDone: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onDone: (UIImage?) -> Void
        init(onDone: @escaping (UIImage?) -> Void) { self.onDone = onDone }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onDone(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onDone(nil) }
    }
}



/// Уголки видоискателя вокруг чека.
struct ViewfinderCorners: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let l: CGFloat = 22
        p.move(to: CGPoint(x: r.minX, y: r.minY + l)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + l, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - l, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + l))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - l)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - l, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + l, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - l))
        return p
    }
}
