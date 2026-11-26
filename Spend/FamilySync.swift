import Foundation
import CloudKit
import UIKit
import SwiftUI

/// Общее пространство семьи: зона «Family» в iCloud владельца, расшаренная целиком (CKShare на зону).
/// Участники видят её в своей shared-базе. Каждая общая трата — запись «Txn».
@MainActor
final class FamilySync {
    static let shared = FamilySync()
    static let containerID = "iCloud.com.gluckcheeest.spend"

    private lazy var container = CKContainer(identifier: Self.containerID)
    private let zoneName = "Family"
    private let defaults = UserDefaults(suiteName: SharedStore.appGroup)

    /// Владелец зоны: у создателя — текущий пользователь, у участника — владелец приглашения.
    private var zoneOwner: String {
        get { defaults?.string(forKey: "familyZoneOwner") ?? CKCurrentUserDefaultName }
        set { defaults?.set(newValue, forKey: "familyZoneOwner") }
    }
    private var zoneID: CKRecordZone.ID { CKRecordZone.ID(zoneName: zoneName, ownerName: zoneOwner) }
    private var isOwner: Bool { zoneOwner == CKCurrentUserDefaultName }
    private var database: CKDatabase { isOwner ? container.privateCloudDatabase : container.sharedCloudDatabase }

    enum Failure: LocalizedError {
        case noAccount
        var errorDescription: String? { String(localized: "Войдите в iCloud в настройках iPhone, чтобы пользоваться семьёй.") }
    }

    func accountAvailable() async -> Bool {
        (try? await container.accountStatus()) == .available
    }

    /// Создаёт зону и приглашение. Возвращает CKShare для экрана «Пригласить».
    func createSpace(name: String) async throws -> CKShare {
        guard await accountAvailable() else { throw Failure.noAccount }
        zoneOwner = CKCurrentUserDefaultName
        let zone = CKRecordZone(zoneName: zoneName)
        _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [zone], deleting: [])
        if let existing = try? await existingShare() { return existing }
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldsKey.title] = name as CKRecordValue
        share.publicPermission = .none
        let result = try await container.privateCloudDatabase.modifyRecords(saving: [share], deleting: [])
        if case .success(let saved)? = result.saveResults[share.recordID], let s = saved as? CKShare { return s }
        return share
    }

    func existingShare() async throws -> CKShare? {
        let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
        return try await database.record(for: id) as? CKShare
    }

    /// Принять приглашение (ссылку открыли на этом iPhone).
    func accept(_ metadata: CKShare.Metadata) async throws {
        _ = try await container.accept(metadata)
        zoneOwner = metadata.share.recordID.zoneID.ownerName
    }

    func push(_ t: Txn, author: String, title: String) async {
        guard await accountAvailable() else { return }
        let rec = CKRecord(recordType: "Txn", recordID: CKRecord.ID(recordName: t.id.uuidString, zoneID: zoneID))
        rec["author"] = author as CKRecordValue
        rec["kind"] = t.kind.rawValue as CKRecordValue
        rec["amount"] = t.amount as CKRecordValue
        rec["currency"] = t.currency as CKRecordValue
        rec["category"] = (t.categoryID ?? "") as CKRecordValue
        rec["title"] = title as CKRecordValue
        rec["date"] = t.date as CKRecordValue
        _ = try? await database.modifyRecords(saving: [rec], deleting: [], savePolicy: .allKeys)
    }

    func remove(_ id: UUID) async {
        _ = try? await database.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: id.uuidString, zoneID: zoneID)])
    }

    /// Все общие операции семьи.
    func fetch() async throws -> [FamilyTxn] {
        guard await accountAvailable() else { throw Failure.noAccount }
        let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: nil)
        return changes.modificationResultsByID.compactMap { _, r in
            guard case .success(let m) = r, m.record.recordType == "Txn",
                  let id = UUID(uuidString: m.record.recordID.recordName) else { return nil }
            let rec = m.record
            return FamilyTxn(id: id, author: rec["author"] as? String ?? "",
                             kind: TxKind(rawValue: rec["kind"] as? String ?? "") ?? .expense,
                             amount: rec["amount"] as? Double ?? 0, currency: rec["currency"] as? String ?? "EUR",
                             categoryID: (rec["category"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                             title: rec["title"] as? String ?? "", date: rec["date"] as? Date ?? Date())
        }
        .sorted { $0.date > $1.date }
    }

    /// Владелец удаляет пространство целиком, участник — выходит.
    func leave() async {
        if isOwner {
            _ = try? await container.privateCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID])
        } else if let share = try? await existingShare() {
            _ = try? await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [share.recordID])
        }
        zoneOwner = CKCurrentUserDefaultName
    }

    func cloudContainer() -> CKContainer { container }
}

/// Системный экран приглашения в семью.
struct CloudShareSheet: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let c = UICloudSharingController(share: share, container: container)
        c.availablePermissions = [.allowReadWrite, .allowPrivate]
        return c
    }
    func updateUIViewController(_ vc: UICloudSharingController, context: Context) {}
}

/// Ловит открытие ссылки-приглашения iCloud.
final class SpendSceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        Task { @MainActor in
            do {
                try await FamilySync.shared.accept(metadata)
                NotificationCenter.default.post(name: .familyJoined, object: metadata.share[CKShare.SystemFieldsKey.title] as? String)
            } catch {}
        }
    }
}

final class SpendAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        c.delegateClass = SpendSceneDelegate.self
        return c
    }
}

extension Notification.Name {
    static let familyJoined = Notification.Name("familyJoined")
}
