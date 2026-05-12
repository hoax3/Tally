import Foundation
import SuggestionEngine

public actor MockLLMProvider: LLMProvider {
    public nonisolated let providerID: String

    private var queuedResponses: [Result<LLMResponse, LLMError>]
    public private(set) var capturedRequests: [LLMRequest] = []

    public init(
        providerID: String = "mock",
        responses: [Result<LLMResponse, LLMError>] = []
    ) {
        self.providerID = providerID
        self.queuedResponses = responses
    }

    public func enqueue(_ result: Result<LLMResponse, LLMError>) {
        queuedResponses.append(result)
    }

    public func recordedRequests() -> [LLMRequest] { capturedRequests }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        capturedRequests.append(request)
        guard !queuedResponses.isEmpty else {
            throw LLMError.providerUnavailable
        }
        let next = queuedResponses.removeFirst()
        switch next {
        case .success(let response): return response
        case .failure(let err): throw err
        }
    }
}
