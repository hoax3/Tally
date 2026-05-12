import Foundation
import GRDB

public final class Database: Sendable {
    public let writer: any DatabaseWriter

    private init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    public static func inMemory() throws -> Database {
        let queue = try DatabaseQueue()
        return Database(writer: queue)
    }

    public static func at(url: URL) throws -> Database {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        var config = Configuration()
        config.foreignKeysEnabled = true
        let pool = try DatabasePool(path: url.path, configuration: config)
        return Database(writer: pool)
    }

    public func read<T: Sendable>(_ work: @Sendable @escaping (GRDB.Database) throws -> T) async throws -> T {
        try await writer.read(work)
    }

    public func write<T: Sendable>(_ work: @Sendable @escaping (GRDB.Database) throws -> T) async throws -> T {
        try await writer.write(work)
    }
}
