import Foundation

public enum JSONPersistence {
    public struct LoadResult<T> {
        public let value: T
        public let usedFallback: Bool
        public let error: Error?

        public init(value: T, usedFallback: Bool, error: Error? = nil) {
            self.value = value
            self.usedFallback = usedFallback
            self.error = error
        }
    }

    public static func defaultSupportDirectory() -> URL {
        let baseDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
        return baseDirectory.appendingPathComponent("Chrono", isDirectory: true)
    }

    public static func save<T: Encodable>(_ value: T, to url: URL) throws {
        let parentDirectory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: parentDirectory,
            withIntermediateDirectories: true
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(value)
        try data.write(to: url, options: .atomic)
    }

    public static func load<T: Decodable>(_ type: T.Type, from url: URL, default defaultValue: T) -> T {
        loadResult(type, from: url, default: defaultValue).value
    }

    public static func loadResult<T: Decodable>(_ type: T.Type, from url: URL, default defaultValue: T) -> LoadResult<T> {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return LoadResult(value: defaultValue, usedFallback: true, error: nil)
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode(type, from: data)
            return LoadResult(value: decoded, usedFallback: false, error: nil)
        } catch {
            return LoadResult(value: defaultValue, usedFallback: true, error: error)
        }
    }
}
