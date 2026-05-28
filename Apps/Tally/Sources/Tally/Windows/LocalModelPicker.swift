import SwiftUI
import SuggestionEngine

/// Compact dropdown + refresh control that fetches the installed model list
/// from a local LLM server (Ollama or LM Studio) and lets the user pick one
/// without typing the name. Falls back to a plain TextField if the server
/// is unreachable or returns no models.
struct LocalModelPicker: View {
    enum Provider {
        case ollama
        case lmStudio
    }

    let provider: Provider
    let endpoint: String
    @Binding var selectedModel: String

    @State private var models: [String] = []
    @State private var status: Status = .idle
    @State private var lastFetchedEndpoint: String = ""

    private enum Status: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !models.isEmpty {
                HStack {
                    Picker("Model", selection: $selectedModel) {
                        ForEach(models, id: \.self) { name in
                            Text(name).tag(name)
                        }
                        if !models.contains(selectedModel) && !selectedModel.isEmpty {
                            // Preserve a previously-saved value that's no longer
                            // in the live list, so the user doesn't see a blank.
                            Text("\(selectedModel) (not loaded)").tag(selectedModel)
                        }
                    }
                    .labelsHidden()
                    Button { Task { await refresh() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help("Refresh model list")
                    .controlSize(.small)
                }
            } else {
                HStack {
                    TextField(placeholderText, text: $selectedModel)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        Task { await refresh() }
                    } label: {
                        switch status {
                        case .loading:
                            ProgressView().controlSize(.small)
                        default:
                            Text("Load models")
                        }
                    }
                    .disabled(status == .loading)
                }
            }
            statusFooter
        }
        .onAppear { Task { await refreshIfNeeded() } }
        .onChange(of: endpoint) {
            Task { await refreshIfNeeded() }
        }
    }

    @ViewBuilder
    private var statusFooter: some View {
        switch status {
        case .failed(let msg):
            Text(msg)
                .font(.caption2)
                .foregroundStyle(.orange)
        case .loaded where models.isEmpty:
            Text(provider == .lmStudio
                 ? "Server is up but no model is loaded. Load one in LM Studio."
                 : "No models installed. Run `ollama pull <name>` first.")
                .font(.caption2)
                .foregroundStyle(Palette.bodyDim)
        default:
            EmptyView()
        }
    }

    // MARK: - Fetching

    private func refreshIfNeeded() async {
        // Avoid hammering the server on every SwiftUI render — only fetch if
        // we haven't successfully fetched this endpoint yet.
        guard lastFetchedEndpoint != endpoint || status == .idle else { return }
        await refresh()
    }

    private func refresh() async {
        guard let url = URL(string: endpoint) else {
            status = .failed("Invalid endpoint URL.")
            return
        }
        status = .loading
        do {
            let fetched: [String]
            switch provider {
            case .ollama:
                fetched = try await OllamaProvider.listModels(endpoint: url)
            case .lmStudio:
                fetched = try await LMStudioProvider.listModels(endpoint: url)
            }
            models = fetched
            status = .loaded
            lastFetchedEndpoint = endpoint
            // Auto-select the first model if nothing is set yet.
            if selectedModel.isEmpty, let first = fetched.first {
                selectedModel = first
            }
        } catch {
            status = .failed(prettyErrorMessage(for: error))
        }
    }

    private var placeholderText: String {
        switch provider {
        case .ollama: return "Start `ollama serve`, then click Load models"
        case .lmStudio: return "Start LM Studio + load a model, then click Load models"
        }
    }

    private func prettyErrorMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCannotConnectToHost
            || nsError.code == NSURLErrorCannotFindHost
            || nsError.code == NSURLErrorTimedOut
        {
            return provider == .lmStudio
                ? "Couldn't reach LM Studio — open it and start the server."
                : "Couldn't reach Ollama — run `ollama serve` first."
        }
        return "Couldn't fetch models: \(error.localizedDescription)"
    }
}
