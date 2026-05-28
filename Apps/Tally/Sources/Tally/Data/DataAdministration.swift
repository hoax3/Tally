import AppKit
import Foundation
import TallyStore

enum DataAdministration {
    static var dataDirectoryURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return support.appendingPathComponent("Tally", isDirectory: true)
    }

    static var databaseURL: URL {
        dataDirectoryURL.appendingPathComponent("tally.sqlite")
    }

    static func revealInFinder() {
        let url = dataDirectoryURL
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.selectFile(databaseURL.path, inFileViewerRootedAtPath: url.path)
    }

    static func exportAllData() throws -> URL {
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("Tally-export-\(ISO8601DateFormatter().string(from: Date())).sqlite")
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: databaseURL, to: dest)
        return dest
    }

    static func deleteAllData() throws {
        let fm = FileManager.default
        let dir = dataDirectoryURL
        if fm.fileExists(atPath: databaseURL.path) {
            try fm.removeItem(at: databaseURL)
        }
        let wal = databaseURL.appendingPathExtension("-wal")
        let shm = databaseURL.appendingPathExtension("-shm")
        if fm.fileExists(atPath: wal.path) { try? fm.removeItem(at: wal) }
        if fm.fileExists(atPath: shm.path) { try? fm.removeItem(at: shm) }
        _ = dir
    }
}
