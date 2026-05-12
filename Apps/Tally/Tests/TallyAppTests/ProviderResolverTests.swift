import Testing
import Foundation
import SuggestionEngine
import TallyStore
@testable import Tally

@Suite("ProviderResolver", .serialized)
struct ProviderResolverTests {
    @Test("foundationModels selection returns only FoundationModelsProvider")
    func foundationModelsOnly() {
        var settings = AppSettings()
        settings.provider = .foundationModels
        let resolver = ProviderResolver(keychain: KeychainStore(service: "test-\(UUID().uuidString)"))
        let providers = resolver.resolve(settings)
        #expect(providers.count == 1)
        #expect(providers.first?.providerID == "foundation-models")
    }

    @Test("claude selection falls back to FoundationModels when no key stored")
    func claudeFallsBackWithoutKey() {
        var settings = AppSettings()
        settings.provider = .claude
        let resolver = ProviderResolver(keychain: KeychainStore(service: "test-\(UUID().uuidString)"))
        let providers = resolver.resolve(settings)
        #expect(providers.map(\.providerID) == ["foundation-models"])
    }

    @Test("claude with stored key returns [Claude, FoundationModels]")
    func claudeWithKey() throws {
        let service = "test-\(UUID().uuidString)"
        let keychain = KeychainStore(service: service)
        try keychain.set("sk-test", forKey: ProviderResolver.claudeKeyName)
        defer { try? keychain.delete(ProviderResolver.claudeKeyName) }

        var settings = AppSettings()
        settings.provider = .claude
        let resolver = ProviderResolver(keychain: keychain)
        let providers = resolver.resolve(settings)
        #expect(providers.map(\.providerID) == ["claude", "foundation-models"])
    }
}
