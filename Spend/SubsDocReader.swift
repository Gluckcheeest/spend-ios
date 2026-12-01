import Foundation
import Compression
import PDFKit
import UIKit
import UniformTypeIdentifiers

/// Текст из документа для импорта подписок. Таблицы превращаются в строки,
/// где ячейки разделены табуляцией: дальше их разбирает SubImportParser.table.
enum SubDocReader {
    static var types: [UTType] {
        var t: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .text, .utf8PlainText, .rtf, .pdf, .spreadsheet]
        for ext in ["odt", "ods", "docx", "xlsx"] { if let u = UTType(filenameExtension: ext) { t.append(u) } }
        return t
    }

    static func read(_ url: URL) -> String? {
        let ext = url.pathExtension.lowercased()
        guard let data = try? Data(contentsOf: url) else { return nil }
        switch ext {
        case "rtf", "rtfd":
            return (try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil))?.string
        case "pdf":
            return PDFDocument(data: data)?.string
        case "odt", "ods":
            guard let xml = ZipLite.entry("content.xml", in: data) else { return nil }
            return TableXML.text(xml, row: "table:table-row", cell: "table:table-cell", para: "text:p", textTag: nil)
        case "docx":
            guard let xml = ZipLite.entry("word/document.xml", in: data) else { return nil }
            return TableXML.text(xml, row: "w:tr", cell: "w:tc", para: "w:p", textTag: "w:t")
        case "xlsx":
            return XLSXText.text(data)
        default:
            return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251)
        }
    }
}

// MARK: - Мини-чтение zip: найти один файл по имени и распаковать

enum ZipLite {
    private static func u16(_ b: [UInt8], _ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
    private static func u32(_ b: [UInt8], _ i: Int) -> Int { u16(b, i) | u16(b, i + 2) << 16 }

    static func entry(_ name: String, in data: Data) -> Data? {
        let b = [UInt8](data)
        guard b.count > 22 else { return nil }
        // Конец центрального каталога ищем с конца файла.
        var eocd = -1
        var i = b.count - 22
        let floor = max(0, b.count - 65_557)
        while i >= floor { if u32(b, i) == 0x0605_4b50 { eocd = i; break }; i -= 1 }
        guard eocd >= 0 else { return nil }
        let count = u16(b, eocd + 10)
        var p = u32(b, eocd + 16)
        for _ in 0..<count {
            guard p + 46 <= b.count, u32(b, p) == 0x0201_4b50 else { return nil }
            let method = u16(b, p + 10), csize = u32(b, p + 20), usize = u32(b, p + 24)
            let nlen = u16(b, p + 28), elen = u16(b, p + 30), clen = u16(b, p + 32), off = u32(b, p + 42)
            guard p + 46 + nlen <= b.count else { return nil }
            let n = String(decoding: b[(p + 46)..<(p + 46 + nlen)], as: UTF8.self)
            if n == name {
                guard off + 30 <= b.count else { return nil }
                let start = off + 30 + u16(b, off + 26) + u16(b, off + 28)
                guard start + csize <= b.count else { return nil }
                let comp = Data(b[start..<(start + csize)])
                if method == 0 { return comp }
                if method == 8 { return inflate(comp, size: usize) }
                return nil
            }
            p += 46 + nlen + elen + clen
        }
        return nil
    }

    private static func inflate(_ d: Data, size: Int) -> Data? {
        guard size > 0, size < 50_000_000 else { return nil }
        var out = Data(count: size)
        let n = out.withUnsafeMutableBytes { o in
            d.withUnsafeBytes { i in
                compression_decode_buffer(o.bindMemory(to: UInt8.self).baseAddress!, size,
                                          i.bindMemory(to: UInt8.self).baseAddress!, d.count, nil, COMPRESSION_ZLIB)
            }
        }
        return n > 0 ? out.prefix(n) : nil
    }
}

// MARK: - Таблицы из ODT / ODS / DOCX

private final class TableXML: NSObject, XMLParserDelegate {
    let row: String, cell: String, para: String, textTag: String?
    var lines: [String] = []
    var cells: [String] = []
    var cellText = ""
    var paraText = ""
    var inCell = false, inRow = false, inText = false

    init(row: String, cell: String, para: String, textTag: String?) {
        self.row = row; self.cell = cell; self.para = para; self.textTag = textTag
    }

    static func text(_ xml: Data, row: String, cell: String, para: String, textTag: String?) -> String {
        let d = TableXML(row: row, cell: cell, para: para, textTag: textTag)
        let p = XMLParser(data: xml)
        p.delegate = d
        p.parse()
        return d.lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n")
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        if name == row { inRow = true; cells = [] }
        else if name == cell { inCell = true; cellText = "" }
        else if name == para { paraText = "" }
        else if name == textTag { inText = true }
        else if name == "text:s" { paraText += " " }
        else if name == "text:tab" || name == "w:tab" { paraText += " " }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if textTag == nil || inText { paraText += string }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == textTag { inText = false }
        else if name == para {
            let t = paraText.trimmingCharacters(in: .whitespacesAndNewlines)
            if inCell { cellText += (cellText.isEmpty ? "" : " ") + t }
            else if !t.isEmpty { lines.append(t) }
            paraText = ""
        } else if name == cell {
            cells.append(cellText.replacingOccurrences(of: "\t", with: " "))
            inCell = false
        } else if name == row {
            // Пустые хвосты (ODS тянет сотни пустых ячеек) отрезаем.
            while let last = cells.last, last.isEmpty { cells.removeLast() }
            if !cells.isEmpty { lines.append(cells.joined(separator: "\t")) }
            inRow = false
        }
    }
}

// MARK: - Excel: первый лист + общие строки

private final class XLSXText: NSObject, XMLParserDelegate {
    var shared: [String] = []
    var lines: [String] = []
    var cells: [String] = []
    var buf = ""
    var cellType: String?
    var mode = 0 // 0 — общие строки, 1 — лист

    static func text(_ data: Data) -> String? {
        let x = XLSXText()
        if let s = ZipLite.entry("xl/sharedStrings.xml", in: data) {
            let p = XMLParser(data: s); p.delegate = x; p.parse()
        }
        guard let sheet = ZipLite.entry("xl/worksheets/sheet1.xml", in: data) else { return nil }
        x.mode = 1
        let p = XMLParser(data: sheet); p.delegate = x; p.parse()
        return x.lines.joined(separator: "\n")
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        if mode == 0 { if name == "si" { buf = "" } }
        else {
            if name == "row" { cells = [] }
            if name == "c" { cellType = attributes["t"]; buf = "" }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { buf += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if mode == 0 {
            if name == "si" { shared.append(buf) }
        } else if name == "c" {
            let v = buf.trimmingCharacters(in: .whitespacesAndNewlines)
            cells.append(cellType == "s" ? (Int(v).flatMap { $0 < shared.count ? shared[$0] : nil } ?? "") : v)
        } else if name == "row" {
            while let last = cells.last, last.isEmpty { cells.removeLast() }
            if !cells.isEmpty { lines.append(cells.joined(separator: "\t")) }
        }
    }
}

// MARK: - Notion: опубликованная страница с базой данных

enum NotionPublic {
    enum Failure: Error { case badLink, closed, noTable, network }

    /// ID страницы — последние 32 шестнадцатеричных символа ссылки.
    static func pageID(_ link: String) -> String? {
        guard let u = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = u.host, host.contains("notion") else { return nil }
        let hex = u.path.replacingOccurrences(of: "-", with: "").filter(\.isHexDigit)
        guard hex.count >= 32 else { return nil }
        let id = String(hex.suffix(32)).lowercased()
        let parts = [8, 4, 4, 4, 12]
        var out: [String] = []
        var i = id.startIndex
        for n in parts { let j = id.index(i, offsetBy: n); out.append(String(id[i..<j])); i = j }
        return out.joined(separator: "-")
    }

    /// Notion то оборачивает записи в {"value": {"value": …}}, то нет.
    private static func unwrap(_ x: Any?) -> [String: Any]? {
        var cur = x as? [String: Any]
        while let c = cur, c["type"] == nil, c["schema"] == nil, let inner = c["value"] as? [String: Any] { cur = inner }
        return cur
    }

    private static func post(_ path: String, _ body: [String: Any]) async throws -> [String: Any] {
        var req = URLRequest(url: URL(string: "https://www.notion.so/api/v3/" + path)!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.closed }
        return (try JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    /// Текст ячейки Notion: [[текст, [оформление]]] — склеиваем куски, дату берём из оформления.
    private static func plain(_ v: Any?) -> String {
        guard let arr = v as? [[Any]] else { return "" }
        var out = ""
        for piece in arr {
            if let marks = piece.count > 1 ? piece[1] as? [[Any]] : nil,
               let date = marks.first(where: { ($0.first as? String) == "d" }), date.count > 1,
               let info = date[1] as? [String: Any], let start = info["start_date"] as? String {
                out += start
            } else if let s = piece.first as? String {
                out += s
            }
        }
        return out
    }

    static func load(_ link: String) async throws -> String {
        guard let id = pageID(link) else { throw Failure.badLink }
        let chunk: [String: Any]
        do {
            chunk = try await post("loadCachedPageChunk", ["page": ["id": id], "limit": 100, "cursor": ["stack": []], "chunkNumber": 0, "verticalColumns": false])
        } catch Failure.closed { throw Failure.closed } catch { throw Failure.network }
        let blocks = (chunk["recordMap"] as? [String: Any])?["block"] as? [String: Any] ?? [:]
        // Сама страница-база или первая встроенная база на странице.
        let candidates: [Any?] = [blocks[id]] + blocks.values.map { Optional($0) }
        guard let table = candidates.compactMap(unwrap).first(where: { ($0["type"] as? String)?.hasPrefix("collection_view") == true }),
              let cid = table["collection_id"] as? String, let vid = (table["view_ids"] as? [String])?.first else { throw Failure.noTable }
        let res: [String: Any]
        do {
            res = try await post("queryCollection", [
                "collection": ["id": cid], "collectionView": ["id": vid],
                "loader": ["type": "reducer", "reducers": ["collection_group_results": ["type": "results", "limit": 300]],
                           "searchQuery": "", "userTimeZone": TimeZone.current.identifier],
            ])
        } catch Failure.closed { throw Failure.closed } catch { throw Failure.network }
        let map = res["recordMap"] as? [String: Any] ?? [:]
        guard let coll = unwrap((map["collection"] as? [String: Any])?[cid]),
              let schema = coll["schema"] as? [String: [String: Any]] else { throw Failure.noTable }
        // Название первым, остальные столбцы — как есть.
        let keys = ["title"] + schema.keys.filter { $0 != "title" }.sorted()
        var lines = [keys.map { (schema[$0]?["name"] as? String) ?? $0 }.joined(separator: "\t")]
        let ids = (((res["result"] as? [String: Any])?["reducerResults"] as? [String: Any])?["collection_group_results"] as? [String: Any])?["blockIds"] as? [String] ?? []
        let rowBlocks = map["block"] as? [String: Any] ?? [:]
        for rid in ids {
            guard let b = unwrap(rowBlocks[rid]), let props = b["properties"] as? [String: Any] else { continue }
            lines.append(keys.map { plain(props[$0]).replacingOccurrences(of: "\t", with: " ") }.joined(separator: "\t"))
        }
        guard lines.count > 1 else { throw Failure.noTable }
        return lines.joined(separator: "\n")
    }
}
