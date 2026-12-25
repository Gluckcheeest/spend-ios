import SwiftUI
import UIKit

// MARK: - Выписка по счёту в PDF

enum StatementPDF {
    static func make(_ a: Account, _ d: AppData, interval: DateInterval) -> URL? {
        let items = d.txns.filter { ($0.accountID == a.id || $0.toAccountID == a.id) && interval.contains($0.date) }.sorted { $0.date < $1.date }
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Embera-\(a.name)-\(DayFormat.month(interval.start)).pdf".replacingOccurrences(of: "/", with: "-"))
        let r = UIGraphicsPDFRenderer(bounds: page)
        let title: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 20, weight: .bold)]
        let small: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.darkGray]
        let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11)]
        do {
            try r.writePDF(to: url) { ctx in
                ctx.beginPage()
                var y: CGFloat = 40
                (a.name as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: title); y += 28
                let period = "\(DayFormat.dayMonth(interval.start)) – \(DayFormat.dayMonth(interval.end.addingTimeInterval(-1)))"
                (String(localized: "Выписка") + " · " + period + " · " + a.currency as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: small); y += 26
                var inSum = 0.0, outSum = 0.0
                for t in items {
                    if y > page.height - 70 { ctx.beginPage(); y = 40 }
                    let v: Double
                    if t.toAccountID == a.id, let to = t.toAmount { v = to } else { v = d.convert(t.amount, from: t.currency, to: a.currency) }
                    let incoming = t.kind == .income || t.toAccountID == a.id
                    if incoming { inSum += v } else { outSum += v }
                    (DayFormat.dayMonth(t.date) as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: body)
                    (String(d.title(of: t).prefix(48)) as NSString).draw(at: CGPoint(x: 120, y: y), withAttributes: body)
                    let s = (incoming ? "+" : "−") + Money.format(v, a.currency)
                    let w = (s as NSString).size(withAttributes: body).width
                    (s as NSString).draw(at: CGPoint(x: page.width - 40 - w, y: y), withAttributes: body)
                    y += 18
                }
                y += 14
                if y > page.height - 80 { ctx.beginPage(); y = 40 }
                for line in [String(localized: "Поступления") + ": " + Money.format(inSum, a.currency),
                             String(localized: "Списания") + ": " + Money.format(outSum, a.currency),
                             String(localized: "Остаток") + ": " + Money.format(d.balance(of: a), a.currency)] {
                    (line as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: 12, weight: .semibold)]); y += 18
                }
            }
            return url
        } catch { return nil }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct ShareURL: Identifiable { let url: URL; var id: String { url.path } }

// MARK: - Мини-карта счёта

struct CardFace: View {
    let account: Account
    var body: some View {
        let c = Color(hex: account.colorHex)
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: DS.rS, style: .continuous)
                .fill(LinearGradient(colors: [c, c.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: CardSystem.label(account.cardSystem)).font(.system(size: 8, weight: .heavy)).foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                Text(verbatim: "••" + (account.last4 ?? "")).font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 5).padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // Карта всегда в своих размерах: текст ужимается, а не раздвигает её за края плашки.
        .frame(width: 40, height: 26)
        .clipShape(RoundedRectangle(cornerRadius: DS.rS, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }
}

enum CardSystem {
    static let all = ["visa", "mastercard", "amex", "unionpay", "mir", "maestro"]
    static func label(_ s: String?) -> String {
        switch s {
        case "visa": return "VISA"
        case "mastercard": return "MC"
        case "amex": return "AMEX"
        case "unionpay": return "UP"
        case "mir": return "МИР"
        case "maestro": return "MAESTRO"
        default: return ""
        }
    }
    static func title(_ s: String) -> String {
        switch s {
        case "mastercard": return "Mastercard"
        case "amex": return "American Express"
        case "unionpay": return "UnionPay"
        case "mir": return "Мир"
        case "maestro": return "Maestro"
        default: return "Visa"
        }
    }
}
