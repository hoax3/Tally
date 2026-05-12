import Foundation
import Observation

@Observable
@MainActor
final class WizardState {
    enum Step: Int, CaseIterable, Identifiable {
        case welcome, permissions, provider, workday, done

        var id: Int { rawValue }
        var title: String {
            switch self {
            case .welcome: "Welcome"
            case .permissions: "Permissions"
            case .provider: "AI Provider"
            case .workday: "Workday"
            case .done: "Ready"
            }
        }
    }

    var step: Step = .welcome
    var calendarsAuthorized: Bool = false
    var accessibilityAuthorized: Bool = false
    var notificationsAuthorized: Bool = false

    func advance() {
        if let next = Step(rawValue: step.rawValue + 1) { step = next }
    }

    func back() {
        if let prev = Step(rawValue: step.rawValue - 1) { step = prev }
    }
}
