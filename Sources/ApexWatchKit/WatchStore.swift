import Foundation
import LogKit

public struct WatchStoreData: Codable, Sendable {
    public var customDials: [DialDocument]
    public init(customDials: [DialDocument] = []) {
        self.customDials = customDials
    }
}

public final class WatchStore: @unchecked Sendable {
    public let fileURL: URL
    public let log: LogStore

    public init(fileURL: URL, log: LogStore) {
        self.fileURL = fileURL
        self.log = log
    }

    public func load() -> WatchStoreData {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(WatchStoreData.self, from: data) else {
            return WatchStoreData()
        }
        return decoded
    }

    public func save(_ storeData: WatchStoreData) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(storeData)
        try data.write(to: fileURL, options: .atomic)
    }
}
