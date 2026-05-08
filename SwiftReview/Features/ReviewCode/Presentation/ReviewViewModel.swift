import Foundation
import SRCore
import SRFile
import SRContextDecider
import SRLLM

@Observable
final class ReviewViewModel {
    enum State {
        case idle
        case loading(fileName: String)
        case reviewing(fileName: String, decision: LLMDecision)
        case results(fileName: String, decision: LLMDecision, comments: [ReviewComment])
        case error(String)
    }

    var state: State = .idle
    var providerOverride: LLMRouter.ForceProvider? = nil

    private(set) var vpsBaseURL: URL
    private let fileReader = FileReader()
    private var router: LLMRouter

    init() {
        let stored = UserDefaults.standard.url(forKey: "vpsBaseURL")
            ?? URL(string: "http://localhost:8080")!
        vpsBaseURL = stored
        router = Self.makeRouter(vpsBaseURL: stored)
    }

    func loadFile(from url: URL) {
        Task { await performReview(url: url) }
    }

    func retry() {
        state = .idle
    }

    func updateVPSURL(_ url: URL) {
        vpsBaseURL = url
        UserDefaults.standard.set(url, forKey: "vpsBaseURL")
        router = Self.makeRouter(vpsBaseURL: url)
    }

    // MARK: - Private

    private static func makeRouter(vpsBaseURL: URL) -> LLMRouter {
        LLMRouter(
            local: FoundationLLMService(),
            cloud: CloudLLMService(baseURL: vpsBaseURL)
        )
    }

    @MainActor
    private func performReview(url: URL) async {
        let fileName = url.lastPathComponent
        state = .loading(fileName: fileName)

        // 1. Read file
        let rawContext: CodeContext
        do {
            rawContext = try await fileReader.read(from: url)
        } catch let e as ReviewError {
            state = .error(e.displayMessage)
            return
        } catch {
            state = .error(error.localizedDescription)
            return
        }

        // 2. Enrich with sensitivity + complexity
        let sensitivity = SensitivityScanner.scan(rawContext.code)
        let complexity   = ComplexityAnalyzer.analyze(
            lineCount: rawContext.lineCount,
            tokenEstimate: rawContext.tokenEstimate
        )
        let context = CodeContext(
            code: rawContext.code,
            fileName: rawContext.fileName,
            language: rawContext.language,
            lineCount: rawContext.lineCount,
            tokenEstimate: rawContext.tokenEstimate,
            sensitivityScore: sensitivity,
            complexity: complexity
        )

        // 3. Show routing state, then run
        state = .reviewing(fileName: fileName, decision: .useLocal(reason: "Routing…"))

        do {
            let result = try await router.route(context: context, force: providerOverride)
            state = .results(fileName: fileName, decision: result.decision, comments: result.comments)
        } catch let e as ReviewError {
            state = .error(e.displayMessage)
        } catch {
            state = .error(error.localizedDescription)
        }
    }
}
