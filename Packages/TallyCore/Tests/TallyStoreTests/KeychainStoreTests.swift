import Testing
import Foundation
@testable import TallyStore

@Suite("KeychainStore", .serialized)
struct KeychainStoreTests {
    private let service = "Tally.Tests.\(UUID().uuidString)"

    @Test("store + read round-trips a value")
    func storeAndRead() throws {
        let store = KeychainStore(service: service)
        try store.set("sk-test-value", forKey: "claude-key")
        let value = try store.get("claude-key")
        #expect(value == "sk-test-value")
        try? store.delete("claude-key")
    }

    @Test("read returns nil for missing keys")
    func readReturnsNilForMissing() throws {
        let store = KeychainStore(service: service)
        let value = try store.get("does-not-exist")
        #expect(value == nil)
    }

    @Test("set overwrites existing value")
    func setOverwritesExisting() throws {
        let store = KeychainStore(service: service)
        try store.set("original", forKey: "key")
        try store.set("updated", forKey: "key")
        #expect(try store.get("key") == "updated")
        try? store.delete("key")
    }

    @Test("delete removes the value")
    func deleteRemoves() throws {
        let store = KeychainStore(service: service)
        try store.set("temp", forKey: "key")
        try store.delete("key")
        #expect(try store.get("key") == nil)
    }
}
