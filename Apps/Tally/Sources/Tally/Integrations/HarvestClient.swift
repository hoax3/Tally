import Foundation
import TallyKit

/// Minimal client for Harvest's REST API v2. Used to push confirmed Tally
/// `TimeEntry` records into the user's Harvest account. Authentication is via
/// Personal Access Token + Account ID (no OAuth dance for MVP).
///
/// API docs: https://help.getharvest.com/api-v2/
/// Project assignment returned by Harvest's
/// `/v2/users/me/project_assignments` endpoint. Each project comes bundled
/// with the tasks the authenticated user is allowed to log against, which
/// is exactly the shape the pre-export review window needs.
struct HarvestProject: Identifiable, Hashable, Sendable {
    let id: Int64
    let name: String
    let clientName: String?
    let tasks: [HarvestTask]
}

struct HarvestTask: Identifiable, Hashable, Sendable {
    let id: Int64
    let name: String
}

struct HarvestClient {
    /// Keychain account key for the Personal Access Token.
    static let patKeychainKey = "harvest-pat"

    enum HarvestError: Error, CustomStringConvertible, Sendable {
        case missingCredentials
        case missingDefaultProject
        case invalidIdentifier(String)
        case http(status: Int, body: String)
        case decoding(String)
        case transport(String)

        var description: String {
            switch self {
            case .missingCredentials:
                return "Harvest PAT and Account ID are not configured."
            case .missingDefaultProject:
                return "Harvest default project ID / task ID are not configured."
            case .invalidIdentifier(let s):
                return "Harvest expected a numeric ID, got '\(s)'."
            case .http(let status, let body):
                return "Harvest HTTP \(status): \(body.prefix(200))"
            case .decoding(let msg):
                return "Harvest decode failed: \(msg)"
            case .transport(let msg):
                return "Harvest transport failed: \(msg)"
            }
        }
    }

    /// Result of pushing a single TimeEntry. `harvestID` is the time_entry id
    /// returned by Harvest on success — useful later for de-dup / re-export.
    struct PushResult: Sendable {
        let entryID: UUID
        let outcome: Outcome
        enum Outcome: Sendable {
            case success(harvestID: Int64)
            case failure(HarvestError)
        }
    }

    private let token: String
    private let accountID: String
    private let userAgent: String
    private let session: URLSession
    private let baseURL: URL

    init(
        token: String,
        accountID: String,
        contactEmail: String,
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://api.harvestapp.com")!
    ) {
        self.token = token
        self.accountID = accountID
        // Harvest requires a User-Agent header that includes contact info.
        let contact = contactEmail.isEmpty ? "no-reply@tally.local" : contactEmail
        self.userAgent = "Tally for macOS (\(contact))"
        self.session = session
        self.baseURL = baseURL
    }

    private var timeEntriesEndpoint: URL {
        baseURL.appendingPathComponent("/v2/time_entries")
    }

    private var projectAssignmentsEndpoint: URL {
        baseURL.appendingPathComponent("/v2/users/me/project_assignments")
    }

    private func makeRequest(url: URL, method: String) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(accountID, forHTTPHeaderField: "Harvest-Account-Id")
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return req
    }

    /// Fetch the authenticated user's project assignments. Each project is
    /// returned with the tasks the user is allowed to log against.
    /// Paginates through Harvest's per_page=100 default until done.
    func listProjects() async throws -> [HarvestProject] {
        guard !token.isEmpty, !accountID.isEmpty else {
            throw HarvestError.missingCredentials
        }
        var results: [HarvestProject] = []
        var page = 1
        while true {
            var comps = URLComponents(url: projectAssignmentsEndpoint, resolvingAgainstBaseURL: false)!
            comps.queryItems = [
                URLQueryItem(name: "page", value: String(page)),
                URLQueryItem(name: "per_page", value: "100"),
            ]
            let req = makeRequest(url: comps.url!, method: "GET")
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                throw HarvestError.transport("non-HTTP response")
            }
            guard (200..<300).contains(http.statusCode) else {
                let bodyStr = String(data: data, encoding: .utf8) ?? ""
                throw HarvestError.http(status: http.statusCode, body: bodyStr)
            }
            let decoded: AssignmentsPage
            do {
                decoded = try JSONDecoder().decode(AssignmentsPage.self, from: data)
            } catch {
                throw HarvestError.decoding(String(describing: error))
            }
            for assignment in decoded.project_assignments {
                let tasks = assignment.task_assignments.map {
                    HarvestTask(id: $0.task.id, name: $0.task.name)
                }
                results.append(HarvestProject(
                    id: assignment.project.id,
                    name: assignment.project.name,
                    clientName: assignment.client?.name,
                    tasks: tasks
                ))
            }
            if decoded.next_page == nil { break }
            page = decoded.next_page!
        }
        return results
    }

    private struct AssignmentsPage: Decodable {
        let project_assignments: [Assignment]
        let next_page: Int?
        struct Assignment: Decodable {
            let project: ProjectInfo
            let client: ClientInfo?
            let task_assignments: [TaskAssignment]
        }
        struct ProjectInfo: Decodable { let id: Int64; let name: String }
        struct ClientInfo: Decodable { let name: String? }
        struct TaskAssignment: Decodable { let task: TaskInfo }
        struct TaskInfo: Decodable { let id: Int64; let name: String }
    }

    /// Push a single time entry using the caller-supplied project + task IDs.
    func push(
        _ entry: TimeEntry,
        projectID: Int64,
        taskID: Int64
    ) async -> PushResult {
        guard !token.isEmpty, !accountID.isEmpty else {
            return PushResult(entryID: entry.id, outcome: .failure(.missingCredentials))
        }

        var req = makeRequest(url: timeEntriesEndpoint, method: "POST")

        let durationHours = entry.hourEnd.timeIntervalSince(entry.hourStart) / 3600.0
        let spentDate = Self.dateFormatter.string(from: entry.hourStart)
        let body: [String: Any] = [
            "project_id": projectID,
            "task_id": taskID,
            "spent_date": spentDate,
            "hours": durationHours,
            "notes": entry.description,
        ]
        do {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            return PushResult(entryID: entry.id, outcome: .failure(.transport(String(describing: error))))
        }

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return PushResult(entryID: entry.id, outcome: .failure(.transport("non-HTTP response")))
            }
            guard (200..<300).contains(http.statusCode) else {
                let bodyStr = String(data: data, encoding: .utf8) ?? ""
                return PushResult(entryID: entry.id, outcome: .failure(.http(status: http.statusCode, body: bodyStr)))
            }
            // Harvest returns the created time_entry; we only need its id.
            struct TimeEntryResponse: Decodable { let id: Int64 }
            do {
                let decoded = try JSONDecoder().decode(TimeEntryResponse.self, from: data)
                return PushResult(entryID: entry.id, outcome: .success(harvestID: decoded.id))
            } catch {
                return PushResult(entryID: entry.id, outcome: .failure(.decoding(String(describing: error))))
            }
        } catch {
            return PushResult(entryID: entry.id, outcome: .failure(.transport(String(describing: error))))
        }
    }

    /// One-row export plan: which entry + which Harvest project/task to use.
    /// Names are captured at export time so the History view can render them
    /// without re-fetching from Harvest later.
    struct PushPlan: Sendable {
        let entry: TimeEntry
        let projectID: Int64
        let taskID: Int64
        let projectName: String
        let taskName: String
    }

    /// Push a batch of pre-resolved (entry, project, task) plans sequentially.
    /// Sequential (not parallel) to stay friendly to Harvest's rate limits.
    func pushBatch(_ plans: [PushPlan]) async -> [PushResult] {
        var results: [PushResult] = []
        for plan in plans {
            let r = await push(plan.entry, projectID: plan.projectID, taskID: plan.taskID)
            results.append(r)
        }
        return results
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone.current
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
}
