import Foundation

/// Синхронизация между своими устройствами через iCloud Drive.
/// Один файл с данными; побеждает последнее изменение (по времени сохранения).
enum CloudSync {
    private struct Envelope: Codable {
        var savedAt: Date
        var device: String
        var data: AppData
    }

    private static let localKey = "cloudLocalSavedAt"
    private static var pending: DispatchWorkItem?
    static var device: String {
        let d = UserDefaults.standard
        if let id = d.string(forKey: "cloudDeviceID") { return id }
        let id = UUID().uuidString
        d.set(id, forKey: "cloudDeviceID")
        return id
    }

    private static var fileURL: URL? {
        guard let c = FileManager.default.url(forUbiquityContainerIdentifier: nil) else { return nil }
        let dir = c.appendingPathComponent("Documents/.sync", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("spend-data.json")
    }

    static var available: Bool { FileManager.default.ubiquityIdentityToken != nil }

    /// Отправить в iCloud через 3 секунды тишины.
    static func push(_ data: AppData) {
        guard data.settings.iCloudSync else { return }
        pending?.cancel()
        let now = Date()
        UserDefaults.standard.set(now, forKey: localKey)
        let work = DispatchWorkItem {
            guard let url = fileURL else { return }
            let enc = JSONEncoder()
            enc.dateEncodingStrategy = .iso8601
            guard let bytes = try? enc.encode(Envelope(savedAt: now, device: device, data: data)) else { return }
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in try? bytes.write(to: u, options: .atomic) }
        }
        pending = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3, execute: work)
    }

    /// Если в iCloud есть более свежие данные с другого устройства — вернуть их.
    static func pull(completion: @escaping (AppData?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            guard let url = fileURL else { return DispatchQueue.main.async { completion(nil) } }
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            var result: AppData?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in
                let dec = JSONDecoder()
                dec.dateDecodingStrategy = .iso8601
                guard let bytes = try? Data(contentsOf: u), let env = try? dec.decode(Envelope.self, from: bytes) else { return }
                let local = UserDefaults.standard.object(forKey: localKey) as? Date ?? .distantPast
                if env.device != device && env.savedAt > local {
                    UserDefaults.standard.set(env.savedAt, forKey: localKey)
                    result = env.data
                }
            }
            DispatchQueue.main.async { completion(result) }
        }
    }
}
