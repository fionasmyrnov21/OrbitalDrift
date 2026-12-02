import Foundation
import SwiftData

@available(iOS 17, *)
@Model
final class PilotRecord {
    @Attribute(.unique) var key: String
    var payload: Data
    init(payload: Data) {
        key = "pilot"
        self.payload = payload
    }
}

final class PersistenceService {
    private let file: URL
    private var retainedContainer: AnyObject?
    private let useDatabase: Bool
    private let memoryOnly: Bool
    init(file: URL? = nil, useDatabase: Bool = true, memoryOnly: Bool = false) {
        self.useDatabase = useDatabase
        self.memoryOnly = memoryOnly
        self.file =
            file
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("pilot-v1.json")
    }
    @available(iOS 17, *)
    private func container() throws -> ModelContainer {
        if let c = retainedContainer as? ModelContainer { return c }
        let c = try ModelContainer(
            for: PilotRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: memoryOnly))
        retainedContainer = c
        return c
    }
    func load() -> Profile {
        if let data = try? Data(contentsOf: file), let p = try? JSONDecoder().decode(Profile.self, from: data) {
            if #available(iOS 17, *), useDatabase { try? migrate(data) }
            return p
        }
        if #available(iOS 17, *), useDatabase, let c = try? container() {
            let context = ModelContext(c)
            if let row = try? context.fetch(FetchDescriptor<PilotRecord>()).first,
                let p = try? JSONDecoder().decode(Profile.self, from: row.payload)
            {
                return p
            }
        }
        return Profile()
    }
    @available(iOS 17, *)
    private func migrate(_ data: Data) throws {
        let context = ModelContext(try container())
        if let row = try context.fetch(FetchDescriptor<PilotRecord>()).first {
            row.payload = data
        } else {
            context.insert(PilotRecord(payload: data))
        }
        try context.save()
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }
    func save(_ p: Profile) throws {
        let data = try JSONEncoder().encode(p)
        if #available(iOS 17, *), useDatabase {
            do {
                try migrate(data)
                return
            } catch {}
        }
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
