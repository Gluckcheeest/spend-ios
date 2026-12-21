import UIKit
import Vision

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
        /// Позиции чека: «Молоко 1,29», «Хлеб 0,89».
        var items: [LineItem] = []
        /// Скидка по чеку: карта магазина, акции.
        var discount: Double? = nil
    }

    struct LineItem: Equatable, Hashable, Identifiable {
        var id = UUID()
        var name: String
        var amount: Double
    }

    static let totalWords = ["итого", "итог", "к оплате", "всего", "сумма", "total", "amount due", "to pay", "balance due",
                             "total de plata", "total plata", "suma", "summe", "gesamt", "totale", "montant", "importe", "razem", "do zapłaty"]
    static let skipWords = ["сдача", "наличн", "change", "cash", "rest", "tva", "vat", "ндс", "mwst", "iva", "subtotal", "подытог", "bonus", "скидк", "discount", "reducere", "rabat", "знижк", "remise", "descuento", "economisit", "lidl plus", "сэкономили"]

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

        return Result(total: total, currency: currency, merchant: merchant, date: date(in: lines), candidates: candidates,
                      items: items(in: lines, total: total), discount: discount(in: lines, total: total))
    }

    /// Итог выгоды, если чек его печатает: «Ai economisit 4,20», «Вы сэкономили».
    static let savedWords = ["economisit", "economie totala", "total reducer", "total discount", "you saved", "your savings", "total savings",
                             "вы сэкономили", "ваша выгода", "итого скидка", "сумма скидки", "ви заощадили", "сума знижки",
                             "ahorrado", "ahorro total", "économisé", "economie", "eingespart", "gespart", "risparmiato"]
    /// Отдельные строки скидок: их складываем.
    static let discountWords = ["reducere", "discount", "скидк", "знижк", "rabat", "descuento", "desconto", "remise", "réduction",
                                "sconto", "korting", "lidl plus", "kaufland card", "card fidelitate", "promo", "акция", "акція", "coupon", "cupon", "купон"]

    /// Скидка по чеку. Сначала ищем строку с итогом выгоды, иначе складываем строки со скидками.
    static func discount(in lines: [String], total: Double?) -> Double? {
        let lower = lines.map { $0.lowercased() }
        func ok(_ v: Double) -> Bool { v > 0 && (total.map { v < $0 } ?? true) }
        for i in lower.indices.reversed() where savedWords.contains(where: { lower[i].contains($0) }) {
            if let v = amounts(in: lines[i]).last, ok(v) { return v }
            if i + 1 < lines.count, let v = amounts(in: lines[i + 1]).first, ok(v) { return v }
        }
        var sum = 0.0
        for i in lower.indices where discountWords.contains(where: { lower[i].contains($0) }) {
            if let v = amounts(in: lines[i]).last { sum += v }
            else if i + 1 < lines.count, lines[i + 1].trimmingCharacters(in: .whitespaces).hasPrefix("-"), let v = amounts(in: lines[i + 1]).first { sum += v }
        }
        let v = (sum * 100).rounded() / 100
        return ok(v) ? v : nil
    }

    /// Строки «название … цена» выше итога. Количество «2 x 0,99» и цены за кг не считаются позициями.
    static func items(in lines: [String], total: Double?) -> [LineItem] {
        let lower = lines.map { $0.lowercased() }
        let end = lower.firstIndex { l in totalWords.contains { l.contains($0) } } ?? lines.count
        var out: [LineItem] = []
        for i in 0..<end {
            let l = lower[i]
            if skipWords.contains(where: { l.contains($0) }) { continue }
            guard let price = amounts(in: lines[i]).last else { continue }
            var name = lines[i].replacingOccurrences(of: #"[\d.,\s]+[a-zA-Zа-яА-Я€$£₴₸₽]{0,3}\s*$"#, with: "", options: .regularExpression)
            name = name.replacingOccurrences(of: #"^\d+\s*[xх×*]\s*"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            if name.filter(\.isLetter).count < 2 {
                // Цена на отдельной строке — берём название из строки выше.
                guard i > 0, amounts(in: lines[i - 1]).isEmpty else { continue }
                name = lines[i - 1].trimmingCharacters(in: .whitespacesAndNewlines)
                if name.filter(\.isLetter).count < 2 { continue }
            }
            if let t = total, price >= t { continue }
            // «LAPTE 1,5%» → «Lapte 1,5%», «Vitamine C» оставляем как есть.
            let first = String(name.prefix(1)).uppercased()
            let rest = String(name.dropFirst())
            let pretty = first + (name == name.uppercased() ? rest.lowercased() : rest)
            out.append(LineItem(name: pretty, amount: price))
        }
        // Если сумма позиций далека от итога — это не позиции, а мусор.
        if let t = total, !out.isEmpty {
            let sum = out.reduce(0) { $0 + $1.amount }
            if abs(sum - t) > t * 0.25 { return [] }
        }
        return out.count >= 2 ? out : []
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
