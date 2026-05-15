import Foundation
import TallyKit

/// Minimal client for Harvest's REST API v2. Used to push confirmed Tally
/// `TimeEntry` records into the user's Harvest account. Authentication is via
/// Personal Access Token + Account ID (no OAuth dance for MVP).
///
/// API docs: https://help.getharvest.com/api-v2/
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
    private let endpoint: URL

    init(
        token: String,
        accountID: String,
        contactEmail: String,
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://api.harvestapp.com/v2/time_entries")!
    ) {
        self.token = token
        self.accountID = accountID
        // Harvest requires a User-Agent header that includes contact info.
        let contact = contactEmail.isEmpty ? "no-reply@tally.local" : contactEmail
        self.userAgent = "Tally for macOS (\(contact))"
        self.session = session
        self.endpoint = endpoint
    }

    /// Push a single time entry. The default project/task IDs come from the
    /// caller and are applied when the entry has no explicit projectRef.
    func push(
        _ entry: TimeEntry,
        defaultProjectID: String,
        defaultTaskID: String
    ) async -> PushResult {
        guard !token.isEmpty, !accountID.isEmpty else {
            return PushResult(entryID: entry.id, outcome: .failure(.missingCredentials))
        }
        // Resolve project/task. For MVP, we only use the defaults — projectRef
        // assignment in the notch isn't wired up yet.
        guard !defaultProjectID.isEmpty, !defaultTaskID.isEmpty else {
            return PushResult(entryID: entry.id, outcome: .failure(.missingDefaultProject))
        }
        guard let projectID = Int64(defaultProjectID) else {
            return PushResult(entryID: entry.id, outcome: .failure(.invalidIdentifier(defaultProjectID)))
        }
        guard let taskID = Int64(defaultTaskID) else {
            return PushResult(entryID: entry.id, outcome: .failure(.invalidIdentifier(defaultTaskID)))
        }

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(accountID, forHTTPHeaderField: "Harvest-Account-Id")
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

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

    /// Push a batch of entries sequentially. Returns one result per entry.
    /// Sequential (not parallel) to stay friendly to Harvest's rate limits.
    func pushBatch(
        _ entries: [TimeEntry],
        defaultProjectID: String,
        defaultTaskID: String
    ) async -> [PushResult] {
        var results: [PushResult] = []
        for entry in entries {
            let r = await push(entry, defaultProjectID: defaultProjectID, defaultTaskID: defaultTaskID)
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
