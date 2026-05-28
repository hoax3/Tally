import Foundation

/// Maps a frontmost app name to a Harvest project + task pair.
public struct HarvestMappingRule: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    /// Exact match against `ContextSnapshot.frontApp` (e.g. "Xcode").
    public var frontApp: String
    public var projectID: String
    public var taskID: String
    public var projectName: String
    public var taskName: String

    public init(
        id: UUID = UUID(),
        frontApp: String,
        projectID: String,
        taskID: String,
        projectName: String = "",
        taskName: String = ""
    ) {
        self.id = id
        self.frontApp = frontApp
        self.projectID = projectID
        self.taskID = taskID
        self.projectName = projectName
        self.taskName = taskName
    }
}

public struct HarvestAssignment: Equatable, Sendable {
    public let projectID: Int64
    public let taskID: Int64
    public let projectName: String
    public let taskName: String
    public let matchedRule: Bool

    public init(projectID: Int64, taskID: Int64, projectName: String, taskName: String, matchedRule: Bool) {
        self.projectID = projectID
        self.taskID = taskID
        self.projectName = projectName
        self.taskName = taskName
        self.matchedRule = matchedRule
    }
}

public enum HarvestMappingEngine {
    /// Resolve project/task for an hour. First matching rule wins; else defaults.
    public static func resolve(
        dominantFrontApp: String?,
        rules: [HarvestMappingRule],
        defaultProjectID: String,
        defaultTaskID: String,
        defaultProjectName: String = "",
        defaultTaskName: String = ""
    ) -> HarvestAssignment? {
        if let app = dominantFrontApp {
            for rule in rules where rule.frontApp.caseInsensitiveCompare(app) == .orderedSame {
                guard let pid = Int64(rule.projectID), let tid = Int64(rule.taskID) else { continue }
                return HarvestAssignment(
                    projectID: pid,
                    taskID: tid,
                    projectName: rule.projectName,
                    taskName: rule.taskName,
                    matchedRule: true
                )
            }
        }
        guard let pid = Int64(defaultProjectID), let tid = Int64(defaultTaskID), pid > 0, tid > 0 else {
            return nil
        }
        return HarvestAssignment(
            projectID: pid,
            taskID: tid,
            projectName: defaultProjectName,
            taskName: defaultTaskName,
            matchedRule: false
        )
    }
}
