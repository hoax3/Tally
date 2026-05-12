import Testing
import Foundation
@testable import Tally

@Suite("SettingsStore")
struct SettingsStoreTests {
    @Test("loads defaults when no data persisted")
    @MainActor
    func loadsDefaults() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let store = SettingsStore(defaults: defaults)
        #expect(store.settings.provider == .foundationModels)
    }

    @Test("save then load round-trips")
    @MainActor
    func saveLoadRoundTrip() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let s1 = SettingsStore(defaults: defaults)
        s1.settings.provider = .claude
        s1.settings.suggestionCount = 2

        let s2 = SettingsStore(defaults: defaults)
        #expect(s2.settings.provider == .claude)
        #expect(s2.settings.suggestionCount == 2)
    }
}
