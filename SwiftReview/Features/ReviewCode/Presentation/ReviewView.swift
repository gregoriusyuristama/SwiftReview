import SwiftUI
import SRCore
import SRLLM
import SRUI

struct ReviewView: View {
    @State private var viewModel = ReviewViewModel()
    @State private var showSettings = false

    var body: some View {
        HSplitView {
            leftPanel
                .frame(minWidth: 280, idealWidth: 340, maxWidth: 440)
            rightPanel
                .frame(minWidth: 320, maxWidth: .infinity)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if case .results(_, let decision, _) = viewModel.state {
                    ProviderBadgeView(decision: decision)
                }

                Picker("Provider", selection: $viewModel.providerOverride) {
                    Text("Auto").tag(Optional<LLMRouter.ForceProvider>.none)
                    Text("⚡ Local").tag(Optional<LLMRouter.ForceProvider>.some(.local))
                    Text("☁️ Cloud").tag(Optional<LLMRouter.ForceProvider>.some(.cloud))
                }
                .pickerStyle(.segmented)
                .help("Override automatic provider selection")

                Button { showSettings = true } label: {
                    Image(systemName: "gear")
                }
                .help("Settings")
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(vpsBaseURL: viewModel.vpsBaseURL) { url in
                viewModel.updateVPSURL(url)
            }
        }
    }

    // MARK: - Panels

    private var leftPanel: some View {
        VStack(spacing: 0) {
            panelHeader("Source File")
            Divider()
            DropZoneView { url in viewModel.loadFile(from: url) }
                .padding(16)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var rightPanel: some View {
        VStack(spacing: 0) {
            panelHeader("Review")
            Divider()
            resultContent
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func panelHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
    }

    // MARK: - Result states

    @ViewBuilder
    private var resultContent: some View {
        switch viewModel.state {
        case .idle:
            placeholder(icon: "doc.text.magnifyingglass", message: "Drop a file to start review")

        case .loading(let fileName):
            spinner(message: "Reading \(fileName)…")

        case .reviewing(let fileName, _):
            spinner(message: "Reviewing \(fileName)…")

        case .results(_, _, let comments):
            if comments.isEmpty {
                placeholder(icon: "checkmark.seal", message: "No issues found!")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(comments) { comment in
                            ReviewCommentRowView(comment: comment)
                        }
                    }
                    .padding(16)
                }
            }

        case .error(let message):
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 36))
                    .foregroundStyle(.red)
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Try Again") { viewModel.retry() }
                    .buttonStyle(.bordered)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func placeholder(icon: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func spinner(message: String) -> some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    ReviewView()
}
