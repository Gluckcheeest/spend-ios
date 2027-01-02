import Foundation
import MetricKit
import SwiftUI

/// Отчёты о сбоях — только на устройстве. Ничего не отправляется: пользователь сам делится файлом,
/// если хочет помочь исправить ошибку.
/// Два источника: необработанное исключение Objective-C (причина и стек пишутся сразу)
/// и MetricKit (система отдаёт отчёт о вылете при следующем запуске).
final class CrashReports: NSObject, MXMetricManagerSubscriber {
    static let shared = CrashReports()

    private static var dir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Crashes", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .sorted { ($0.lastPathComponent) > ($1.lastPathComponent) }
    }

    static func start() {
        MXMetricManager.shared.add(shared)
        NSSetUncaughtExceptionHandler { e in
            let text = """
            Embera \(CrashReports.version)
            \(Date())
            \(e.name.rawValue): \(e.reason ?? "")

            \(e.callStackSymbols.joined(separator: "\n"))
            """
            CrashReports.write(text, ext: "txt")
        }
    }

    static var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }

    static func write(_ text: String, ext: String) {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        try? text.data(using: .utf8)?.write(to: dir.appendingPathComponent("crash-\(stamp).\(ext)"))
    }

    static func clear() { files.forEach { try? FileManager.default.removeItem(at: $0) } }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for p in payloads where !(p.crashDiagnostics ?? []).isEmpty {
            if let s = String(data: p.jsonRepresentation(), encoding: .utf8) { CrashReports.write(s, ext: "json") }
        }
    }
}

/// Строка «Отчёты о сбоях» в «О приложении»: видна, только когда отчёты есть.
struct CrashReportsRow: View {
    @State private var files = CrashReports.files

    var body: some View {
        if !files.isEmpty {
            Section {
                ShareLink(items: files) {
                    HStack(spacing: DS.s14) {
                        Image(systemName: "ant").font(.body).foregroundStyle(Palette.coral).frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Отправить отчёт о сбое")).foregroundStyle(Palette.ink)
                            Text(String(localized: "Отчётов: \(files.count)")).font(.footnote).foregroundStyle(Palette.muted)
                        }
                    }
                }
                Button(String(localized: "Удалить отчёты"), role: .destructive) { CrashReports.clear(); files = [] }
            } footer: {
                Text(String(localized: "Отчёт хранится только на iPhone. В нём нет ваших трат — только место в коде, где произошла ошибка."))
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
    }
}
