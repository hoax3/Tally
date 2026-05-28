import Foundation

/// Retains the most recent LLM request/response for the privacy panel.
public actor LastLLMCallStore {
    public static let shared = LastLLMCallStore()

    public struct Record: Sendable {
        public let request: LLMRequest
        public let responsePreview: String
        public let providerID: String
        public let recordedAt: Date

        public init(request: LLMRequest, responsePreview: String, providerID: String, recordedAt: Date) {
            self.request = request
            self.responsePreview = responsePreview
            self.providerID = providerID
            self.recordedAt = recordedAt
        }
    }

    private var last: Record?

    private init() {}

    public func record(request: LLMRequest, response: LLMResponse) {
        last = Record(
            request: request,
            responsePreview: String(response.rawText.prefix(4000)),
            providerID: response.providerID,
            recordedAt: Date()
        )
    }

    public func current() -> Record? {
        last
    }

    public func clear() {
        last = nil
    }
}
