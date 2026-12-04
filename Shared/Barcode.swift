import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

// MARK: - Штрихкоды

enum Barcode {
    static let formats: [(id: String, title: String)] = [
        ("ean13", "EAN-13"), ("code128", "Code 128"), ("qr", "QR"), ("pdf417", "PDF417"), ("aztec", "Aztec"),
    ]

    /// Угадываем формат по самому коду: 12–13 цифр — EAN-13.
    static func guess(_ code: String) -> String {
        let digits = code.allSatisfy(\.isNumber)
        if digits && (code.count == 13 || code.count == 12) { return "ean13" }
        if code.count > 40 { return "qr" }
        return "code128"
    }

    static func image(_ code: String, format: String) -> UIImage? {
        let data = Data(code.utf8)
        let raw: CIImage?
        switch format {
        case "qr": let q = CIFilter.qrCodeGenerator(); q.message = data; q.correctionLevel = "M"; raw = q.outputImage
        case "pdf417": let p = CIFilter.pdf417BarcodeGenerator(); p.message = data; raw = p.outputImage
        case "aztec": let a = CIFilter.aztecCodeGenerator(); a.message = data; raw = a.outputImage
        default: let c = CIFilter.code128BarcodeGenerator(); c.message = data; c.quietSpace = 0; raw = c.outputImage
        }
        guard let out = raw?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// EAN-13 рисуем сами: в Core Image его нет, а на картах магазинов он самый частый.
    static func ean13Bits(_ raw: String) -> String? {
        var d = raw.compactMap { $0.wholeNumberValue }
        if d.count == 12 {
            let sum = d.enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 1 : 3) }
            d.append((10 - sum % 10) % 10)
        }
        guard d.count == 13 else { return nil }
        let L = ["0001101", "0011001", "0010011", "0111101", "0100011", "0110001", "0101111", "0111011", "0110111", "0001011"]
        let G = ["0100111", "0110011", "0011011", "0100001", "0011101", "0111001", "0000101", "0010001", "0001001", "0010111"]
        let R = ["1110010", "1100110", "1101100", "1000010", "1011100", "1001110", "1010000", "1000100", "1001000", "1110100"]
        let parity = ["LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG", "LGGLLG", "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL"][d[0]]
        var bits = "101"
        for (i, p) in parity.enumerated() { bits += p == "L" ? L[d[i + 1]] : G[d[i + 1]] }
        bits += "01010"
        for i in 7..<13 { bits += R[d[i]] }
        return bits + "101"
    }
}

struct BarcodeView: View {
    var code: String
    var format: String

    var body: some View {
        if format == "ean13", let bits = Barcode.ean13Bits(code) {
            Canvas { ctx, size in
                let w = size.width / CGFloat(bits.count)
                for (i, b) in bits.enumerated() where b == "1" {
                    ctx.fill(Path(CGRect(x: CGFloat(i) * w, y: 0, width: w + 0.3, height: size.height)), with: .color(.black))
                }
            }
            .frame(height: 110)
        } else if let img = Barcode.image(code, format: format) {
            Image(uiImage: img).interpolation(.none).resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxHeight: format == "qr" || format == "aztec" ? 210 : 120)
        } else {
            Text(code).font(.title3.monospaced())
        }
    }
}


extension Barcode {
    /// Картинка кода для виджета и часов (EAN-13 рисуем сами).
    static func uiImage(_ code: String, format: String) -> UIImage? {
        guard format == "ean13", let bits = ean13Bits(code) else { return image(code, format: format) }
        let unit: CGFloat = 4
        let size = CGSize(width: CGFloat(bits.count) * unit, height: 120)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setFill()
            for (i, b) in bits.enumerated() where b == "1" { ctx.fill(CGRect(x: CGFloat(i) * unit, y: 0, width: unit, height: size.height)) }
        }
    }
}
