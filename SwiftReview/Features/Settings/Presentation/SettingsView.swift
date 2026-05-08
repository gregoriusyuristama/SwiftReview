import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    let initialURL: URL
    let onSave: (URL) -> Void

    @State private var urlString: String
    @State private var healthStatus: String? = nil
    @State private var isTesting = false

    init(vpsBaseURL: URL, onSave: @escaping (URL) -> Void) {
        self.initialURL = vpsBaseURL
        self.onSave = onSave
        self._urlString = State(initialValue: vpsBaseURL.absoluteString)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Settings")
                .font(.title2.weight(.semibold))

            GroupBox("Cloud Provider (VPS)") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Base URL")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("http://your-vps:8080", text: $urlString)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.callout, design: .monospaced))

                    HStack(spacing: 12) {
                        Button(isTesting ? "Testing…" : "Test Connection") {
                            testConnection()
                        }
                        .disabled(isTesting || parsedURL == nil)

                        if let status = healthStatus {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(status.hasPrefix("✓") ? Color.green : Color.red)
                        }
                    }
                }
                .padding(4)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    if let url = parsedURL {
                        onSave(url)
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(parsedURL == nil)
            }
        }
        .padding(24)
        .frame(width: 420, height: 260)
    }

    private var parsedURL: URL? { URL(string: urlString) }

    private func testConnection() {
        guard let url = parsedURL else { return }
        isTesting = true
        healthStatus = nil

        Task {
            defer { isTesting = false }
            do {
                let (data, response) = try await URLSession.shared.data(
                    from: url.appendingPathComponent("api/health")
                )
                if let http = response as? HTTPURLResponse, http.statusCode == 200,
                   let body = String(data: data, encoding: .utf8) {
                    healthStatus = "✓ \(body.trimmingCharacters(in: .whitespacesAndNewlines))"
                } else {
                    healthStatus = "✗ Unexpected response"
                }
            } catch {
                healthStatus = "✗ \(error.localizedDescription)"
            }
        }
    }
}
