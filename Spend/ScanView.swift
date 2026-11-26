import SwiftUI
import PhotosUI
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

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let image {
                        Image(uiImage: image)
                            .resizable().scaledToFill()
                            .frame(height: result == nil ? 360 : 180)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .overlay {
                                if working {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.black.opacity(0.45))
                                        VStack(spacing: 10) {
                                            ProgressView().tint(.white)
                                            Text("Читаю чек…").font(.subheadline.weight(.semibold))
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
                        Label("Не удалось найти сумму. Попробуйте снять ровнее и ближе или введите вручную.", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(Palette.amber)
                            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 18).fill(Palette.amber.opacity(0.12)))
                    }

                    VStack(spacing: 10) {
                        if cameraAvailable {
                            PrimaryButton(title: image == nil ? "Сфотографировать чек" : "Переснять") { showCamera = true }
                        }
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Выбрать из фото", systemImage: "photo.on.rectangle")
                                .font(.headline).frame(maxWidth: .infinity).frame(height: 54)
                                .background(Capsule().fill(Color.white.opacity(0.08))).foregroundStyle(.white)
                        }
                        if failed || result != nil {
                            Button("Ввести вручную") { finish(nil) }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).padding(.top, 4)
                        }
                    }
                }
                .padding(20)
            }
            .background(Palette.bg)
            .navigationTitle("Скан чека")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") } } }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { img in
                    showCamera = false
                    if let img { process(img) }
                }
                .ignoresSafeArea()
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

    private var intro: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Palette.accent.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
                VStack(spacing: 12) {
                    Image(systemName: "doc.viewfinder").font(.system(size: 54, weight: .light)).foregroundStyle(Palette.accent)
                    Text("Сфотографируйте чек целиком").font(.headline)
                    Text("Spend найдёт итоговую сумму, магазин и дату. Распознавание идёт на телефоне — фото никуда не отправляется.")
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).padding(.horizontal, 20)
                }
            }
            .frame(height: 320)
        }
    }

    private func resultCard(_ r: ReceiptParser.Result) -> some View {
        let d = store.data
        let currency = r.currency ?? d.defaultAccount?.currency ?? d.base
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(Palette.accent)
                Text("Нашёл в чеке").font(.headline)
            }
            Text(Money.format(r.total ?? 0, currency)).font(.system(size: 40, weight: .bold, design: .rounded))
            VStack(alignment: .leading, spacing: 6) {
                if let m = r.merchant { Label(m, systemImage: "storefront").font(.subheadline) }
                if let date = r.date { Label(DayFormat.dayMonth(date), systemImage: "calendar").font(.subheadline) }
            }
            .foregroundStyle(Palette.muted)
            if r.candidates.count > 1 {
                Text("Не та сумма? Выберите:").font(.caption).foregroundStyle(Palette.muted)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(r.candidates, id: \.self) { v in
                            Button { result?.total = v } label: {
                                Chip(title: Money.format(v, currency), active: r.total == v)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            PrimaryButton(title: "Продолжить") { finish(r) }
        }
        .card()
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
        let d = store.data
        var c = EntryConfig(source: .scan)
        if let r {
            c.amount = r.total
            c.currency = r.currency
            c.merchant = r.merchant ?? ""
            c.date = r.date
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

// MARK: - Распознавание текста

enum OCR {
    /// Строки текста сверху вниз.
    static func recognize(_ image: UIImage) -> [String] {
        guard let cg = image.cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["ru-RU", "en-US", "ro-RO", "de-DE", "fr-FR", "es-ES", "it-IT", "pl-PL"]
        let handler = VNImageRequestHandler(cgImage: cg, orientation: image.cgOrientation)
        try? handler.perform([request])
        let obs = request.results ?? []
        // Склеиваем фрагменты в строки по вертикали: «ИТОГО ........ 45,90».
        let items = obs.compactMap { o -> (String, CGRect)? in
            guard let s = o.topCandidates(1).first?.string else { return nil }
            return (s, o.boundingBox)
        }
        .sorted { $0.1.midY > $1.1.midY }
        var lines: [String] = []
        var current: [(String, CGRect)] = []
        for it in items {
            if let last = current.last, abs(last.1.midY - it.1.midY) < max(last.1.height, it.1.height) * 0.6 {
                current.append(it)
            } else {
                if !current.isEmpty { lines.append(current.sorted { $0.1.minX < $1.1.minX }.map { $0.0 }.joined(separator: " ")) }
                current = [it]
            }
        }
        if !current.isEmpty { lines.append(current.sorted { $0.1.minX < $1.1.minX }.map { $0.0 }.joined(separator: " ")) }
        return lines
    }
}

extension UIImage {
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

// MARK: - Разбор чека

enum ReceiptParser {
    struct Result: Equatable {
        var total: Double?
        var currency: String?
        var merchant: String?
        var date: Date?
        var candidates: [Double]
    }

    static let totalWords = ["итого", "итог", "к оплате", "всего", "сумма", "total", "amount due", "to pay", "balance due",
                             "total de plata", "total plata", "suma", "summe", "gesamt", "totale", "montant", "importe", "razem", "do zapłaty"]
    static let skipWords = ["сдача", "наличн", "change", "cash", "rest", "tva", "vat", "ндс", "mwst", "iva", "subtotal", "подытог", "bonus", "скидк", "discount"]

    static func amounts(in raw: String) -> [Double] {
        // Даты и время («24.11.2026», «21:48») — не суммы.
        let line = raw.replacingOccurrences(of: #"\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{1,2}:\d{2}(:\d{2})?"#, with: " ", options: .regularExpression)
        let pattern = #"(?<!\d)(\d{1,3}(?:[ . ]\d{3})*(?:[.,]\d{2})|\d+[.,]\d{2})(?!\d)"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = line as NSString
        return re.matches(in: line, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            let raw = ns.substring(with: m.range).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
            return AmountParser.parse(raw)
        }
        .filter { $0 > 0 && $0 < 1_000_000 }
    }

    static func parse(_ lines: [String]) -> Result {
        let lower = lines.map { $0.lowercased() }
        var total: Double?
        // 1) строка с «итого» (или следующая за ней), снизу вверх — итог обычно ниже подытога
        for i in lower.indices.reversed() {
            let l = lower[i]
            guard totalWords.contains(where: { l.contains($0) }), !skipWords.contains(where: { l.contains($0) }) else { continue }
            if let v = amounts(in: lines[i]).last { total = v; break }
            if i + 1 < lines.count, let v = amounts(in: lines[i + 1]).first { total = v; break }
        }
        // 2) иначе — самая большая сумма, не похожая на сдачу/наличные
        let all = lines.indices.filter { i in !skipWords.contains(where: { lower[i].contains($0) }) }.flatMap { amounts(in: lines[$0]) }
        if total == nil { total = all.max() }
        let candidates = Array(all.sorted(by: >).uniqued().prefix(6))

        let currency = AmountParser.currency(in: lines.joined(separator: " "))

        // Место: первая «словесная» строка в шапке.
        let merchant = lines.prefix(6).first { l in
            let letters = l.filter(\.isLetter).count
            let digits = l.filter(\.isNumber).count
            return letters >= 3 && digits <= letters / 3 && !l.lowercased().contains("чек") && !l.lowercased().contains("receipt") && !l.lowercased().contains("bon fiscal")
        }
        .map(cleanMerchant)

        return Result(total: total, currency: currency, merchant: merchant, date: date(in: lines), candidates: candidates)
    }

    /// «S.C. LIDL ROMANIA S.R.L.» → «Lidl Romania», «ООО Ромашка» → «Ромашка».
    static func cleanMerchant(_ raw: String) -> String {
        var s = " " + raw.lowercased() + " "
        for legal in ["s.c.", "s.r.l.", " srl ", " sa ", " s.a. ", "ооо", "оао", "зао", " ип ", " llc ", " ltd ", " gmbh ", " inc "] {
            s = s.replacingOccurrences(of: legal, with: " ")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            .split(separator: " ").joined(separator: " ").capitalized
    }

    static func date(in lines: [String]) -> Date? {
        let pattern = #"(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        for l in lines {
            let ns = l as NSString
            guard let m = re.firstMatch(in: l, range: NSRange(location: 0, length: ns.length)) else { continue }
            let d = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let mo = Int(ns.substring(with: m.range(at: 2))) ?? 0
            var y = Int(ns.substring(with: m.range(at: 3))) ?? 0
            if y < 100 { y += 2000 }
            guard (1...31).contains(d), (1...12).contains(mo), (2000...2100).contains(y) else { continue }
            var comps = DateComponents(year: y, month: mo, day: d, hour: 12)
            comps.calendar = Calendar.current
            if let date = comps.date, date <= Date().addingTimeInterval(86_400) { return date }
        }
        return nil
    }
}
