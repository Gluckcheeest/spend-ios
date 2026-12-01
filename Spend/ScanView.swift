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

    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var working = false
    @State private var result: ReceiptParser.Result?
    @State private var failed = false
    @State private var byItems = false
    @State private var picked: Set<UUID> = []
    @State private var importingFile = false

    #if DEBUG
    /// Снимок экрана «по позициям» в CI: `-route scan -scan-items`.
    private func debugSample() {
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
                    if let image {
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

                    if let r = result { resultCard(r) }

                    if failed {
                        Label(String(localized: "Не удалось найти сумму. Попробуйте снять ровнее и ближе или введите вручную."), systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(Palette.amber)
                            .padding(DS.s14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: DS.rXL).fill(Palette.amber.opacity(0.12)))
                    }

                    VStack(spacing: DS.s10) {
                        if cameraAvailable {
                            PrimaryButton(title: image == nil ? String(localized: "Сфотографировать чек") : String(localized: "Переснять")) { showCamera = true }
                        }
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label(String(localized: "Выбрать из фото"), systemImage: "photo.on.rectangle")
                                .font(.headline).frame(maxWidth: .infinity).frame(height: DS.controlL)
                                .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                        }
                        Button { importingFile = true } label: {
                            Label(String(localized: "Файл или PDF"), systemImage: "doc.fill")
                                .font(.headline).frame(maxWidth: .infinity).frame(height: DS.controlL)
                                .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                        }
                        if failed || result != nil {
                            Button(String(localized: "Ввести вручную")) { finish(nil) }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).padding(.top, DS.s4)
                        }
                    }
                }
                .padding(DS.s20)
            }
            .background(Palette.bg)
            .navigationTitle(String(localized: "Скан чека"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } } }
            #if DEBUG
            .onAppear { debugSample() }
            #endif
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { img in
                    showCamera = false
                    if let img { process(img) }
                }
                .ignoresSafeArea()
            }
            .fileImporter(isPresented: $importingFile, allowedContentTypes: [.pdf, .image]) { res in
                guard case .success(let url) = res else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let img = Self.image(from: url) { process(img) } else { failed = true }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        await MainActor.run { process(img) }
                    }
                }
            }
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
        VStack(spacing: DS.s16) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
                    .strokeBorder(Palette.ink.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                VStack(spacing: DS.s12) {
                    Image(systemName: "doc.viewfinder").font(.system(size: DS.fixed(54), weight: .light)).foregroundStyle(Palette.control)
                    Text(String(localized: "Сфотографируйте чек целиком")).font(.headline)
                    Text(String(localized: "Spend найдёт итоговую сумму, магазин и дату. Распознавание идёт на телефоне — фото никуда не отправляется."))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).padding(.horizontal, DS.s20)
                }
            }
            .frame(height: 320)
        }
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
                Picker("", selection: $byItems.animation(.snappy)) {
                    Text(String(localized: "Одной суммой")).tag(false)
                    Text(String(localized: "По позициям")).tag(true)
                }
                .pickerStyle(.segmented)
            }
            if byItems && !r.items.isEmpty {
                itemsList(r, currency: currency)
            } else {
            Text(Money.format(r.total ?? 0, currency)).font(.system(size: DS.fixed(40), weight: .bold, design: .rounded))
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

    private func process(_ img: UIImage) {
        image = img
        result = nil
        failed = false
        working = true
        Task.detached(priority: .userInitiated) {
            let lines = OCR.recognize(img)
            let parsed = ReceiptParser.parse(lines)
            await MainActor.run {
                working = false
                if parsed.total != nil { withAnimation(.snappy) { result = parsed } } else { failed = true }
            }
        }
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

