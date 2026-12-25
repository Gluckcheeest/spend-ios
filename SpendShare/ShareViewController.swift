import PDFKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// «Поделиться → Spend»: фото чека, PDF или текст («кофе 4,50 и такси 12») → трата без открытия приложения.
#if SHARE_EXT || DEBUG
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let model = ShareModel(context: extensionContext)
        let host = UIHostingController(rootView: ShareView(model: model).dismissKeyboardOnTapOutside().preferredColorScheme(.dark).tint(Palette.accent))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await model.load() }
    }
}

struct ShareItem: Identifiable, Hashable {
    var id = UUID()
    var amount: Double
    var currency: String
    var title: String
    var merchant: String
    var categoryID: String?
    var date: Date
    var saved: Double? = nil
}

@Observable
@MainActor
final class ShareModel {
    weak var context: NSExtensionContext?
    var image: UIImage?
    var items: [ShareItem] = []
    var loading = true
    var failed = false
    var data = SharedStore.load()

    init(context: NSExtensionContext?) { self.context = context }

    func load() async {
        defer { loading = false }
        let providers = (context?.inputItems as? [NSExtensionItem])?.flatMap { $0.attachments ?? [] } ?? []
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.image.identifier), let img = await loadImage(p) {
                image = img
                await recognize(img)
                return
            }
            if p.hasItemConformingToTypeIdentifier(UTType.pdf.identifier), let img = await loadPDF(p) {
                image = img
                await recognize(img)
                return
            }
            if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
               let text = try? await p.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                parsePhrase(text)
                return
            }
        }
        failed = true
    }

    private func loadImage(_ p: NSItemProvider) async -> UIImage? {
        guard let item = try? await p.loadItem(forTypeIdentifier: UTType.image.identifier) else { return nil }
        if let img = item as? UIImage { return img }
        if let url = item as? URL, let d = try? Data(contentsOf: url) { return UIImage(data: d) }
        if let d = item as? Data { return UIImage(data: d) }
        return nil
    }

    private func loadPDF(_ p: NSItemProvider) async -> UIImage? {
        guard let item = try? await p.loadItem(forTypeIdentifier: UTType.pdf.identifier) else { return nil }
        var doc: PDFDocument?
        if let url = item as? URL { doc = PDFDocument(url: url) } else if let d = item as? Data { doc = PDFDocument(data: d) }
        guard let page = doc?.page(at: 0) else { return nil }
        let box = page.bounds(for: .mediaBox)
        let scale = 2000 / max(box.width, 1)
        return page.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .mediaBox)
    }

    private func recognize(_ img: UIImage) async {
        let r = await Task.detached(priority: .userInitiated) { ReceiptParser.parse(OCR.recognize(img)) }.value
        guard let total = r.total else { failed = true; return }
        let merchant = r.merchant ?? ""
        let cur = r.currency ?? data.defaultAccount?.currency ?? data.base
        let cat = data.rule(for: merchant)?.categoryID ?? data.matchCategory(merchant)?.id
        items = [ShareItem(amount: total, currency: cur, title: merchant.isEmpty ? String(localized: "Покупка") : merchant, merchant: merchant, categoryID: cat, date: r.date ?? Date(), saved: r.discount)]
    }

    private func parsePhrase(_ text: String) {
        let parsed = PhraseParser.parse(text)
        guard !parsed.isEmpty else { failed = true; return }
        items = parsed.map { p in
            ShareItem(amount: p.amount, currency: p.currency ?? data.defaultAccount?.currency ?? data.base,
                      title: p.text.isEmpty ? String(localized: "Трата") : p.text.capitalizedFirst, merchant: "", categoryID: data.matchCategory(p.text)?.id, date: Date())
        }
    }

    func save() {
        let list = items
        let fromImage = image != nil
        SharedStore.mutate { d in
            for it in list where it.amount > 0 {
                var t = Txn(kind: .expense, amount: it.amount, currency: it.currency, accountID: d.defaultAccount?.id, categoryID: it.categoryID,
                            note: it.merchant.isEmpty ? it.title : "", merchant: it.merchant, date: it.date, source: fromImage ? .scan : .text)
                t.loyaltySaved = it.saved
                d.add(t)
            }
        }
        context?.completeRequest(returningItems: nil)
    }

    func cancel() {
        context?.cancelRequest(withError: NSError(domain: "Embera", code: 0))
    }
}

struct ShareView: View {
    @Bindable var model: ShareModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    if let img = model.image {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(height: 160).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                    }
                    if model.loading {
                        ProgressView(String(localized: "Читаю…")).padding(.top, DS.s32)
                    } else if model.failed {
                        VStack(spacing: DS.s10) {
                            Image(systemName: "questionmark.circle").font(.system(size: DS.fixed(40))).foregroundStyle(Palette.amber)
                            Text(String(localized: "Не нашёл сумму")).font(.headline)
                            Text(String(localized: "Откройте Embera и введите трату вручную.")).font(.subheadline).foregroundStyle(Palette.muted)
                        }
                        .padding(.top, DS.s20)
                    } else {
                        ForEach($model.items) { $it in row($it) }
                    }
                    Label(String(localized: "Распознавание прошло на iPhone — ничего не отправлялось."), systemImage: "lock.fill")
                        .font(.caption).foregroundStyle(Palette.faint)
                }
                .padding(DS.s20)
            }
            .background(Palette.bg)
            .navigationTitle(String(localized: "Записать в Embera"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { model.cancel() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Записать")) { model.save() }.bold().disabled(model.items.isEmpty)
                }
            }
        }
    }

    private func row(_ it: Binding<ShareItem>) -> some View {
        let c = model.data.category(it.wrappedValue.categoryID)
        return HStack(spacing: DS.s12) {
            Image(systemName: c?.symbol ?? "questionmark")
                .font(.system(size: DS.fixed(18), weight: .semibold)).foregroundStyle(Color(hex: c?.colorHex ?? 0x6B7280))
                .frame(width: 44, height: 44).background(Circle().fill(Color(hex: c?.colorHex ?? 0x6B7280).opacity(0.18)))
            VStack(alignment: .leading, spacing: DS.s2) {
                TextField(String(localized: "Название"), text: it.title).font(.body.weight(.semibold))
                Menu {
                    ForEach(model.data.topCategories(.expense)) { cat in
                        Button { it.wrappedValue.categoryID = cat.id } label: { Label(cat.name, systemImage: cat.symbol) }
                    }
                } label: {
                    Text(c?.name ?? String(localized: "Выбрать категорию")).font(.caption).foregroundStyle(Palette.accent)
                }
            }
            Spacer()
            TextField("0", value: it.amount, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .frame(width: 100)
            Text(Money.symbol(it.wrappedValue.currency)).foregroundStyle(Palette.muted)
        }
        .padding(DS.s14)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.card))
    }
}

#if DEBUG && !SHARE_EXT
extension ShareModel {
    /// Чек для снимка листа «Поделиться».
    static var demo: ShareModel {
        let m = ShareModel(context: nil)
        m.loading = false
        m.items = [ShareItem(amount: 35.08, currency: "EUR", title: "Lidl", merchant: "Lidl", categoryID: "food", date: Date())]
        return m
    }
}
#endif
#endif
