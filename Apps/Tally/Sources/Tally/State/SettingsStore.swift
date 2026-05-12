import Foundation
import Observation

@Observable
@MainActor
public final class SettingsStore {
    public var settings: AppSettings {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let storageKey = "tally.appSettings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if
            let data = defaults.data(forKey: "tally.appSettings.v1"),
            let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
    }

    public func persist() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
