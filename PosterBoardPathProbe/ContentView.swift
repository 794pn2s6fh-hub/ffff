import SwiftUI
import UIKit

struct ContentView: View {
    @State private var isRunning = false
    @State private var path: String?
    @State private var logText = "Ready.\nRun the MCMAppDataContainer test first."
    @State private var resultTitle = "Not tested"
    @State private var resultSymbol = "questionmark.circle"
    @State private var activeMethod = "MCMAppDataContainer"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("PosterBoard Container")
                            .font(.title2.weight(.bold))
                        Text("Private API diagnostic · iOS 26–27")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Bundle ID: com.apple.PosterBoard")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        runProbe(useMCM: true)
                    } label: {
                        HStack(spacing: 9) {
                            if isRunning && activeMethod == "MCMAppDataContainer" {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "shippingbox")
                            }
                            Text(isRunning && activeMethod == "MCMAppDataContainer" ? "Checking MCM…" : "Test MCM Data Container")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isRunning)

                    Button {
                        runProbe(useMCM: false)
                    } label: {
                        HStack(spacing: 9) {
                            if isRunning && activeMethod == "LSApplicationProxy" {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            Text("Repeat LSApplicationProxy Test")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isRunning)

                    VStack(alignment: .leading, spacing: 10) {
                        Label(resultTitle, systemImage: resultSymbol)
                            .font(.headline)
                        if let path {
                            Text(path)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                UIPasteboard.general.string = path
                            } label: {
                                Label("Copy path", systemImage: "doc.on.doc")
                            }
                            .buttonStyle(.bordered)
                        } else if !isRunning {
                            Text("No container path returned yet.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Diagnostic log")
                                .font(.headline)
                            Spacer()
                            Button("Clear") {
                                logText = "Log cleared."
                            }
                            .font(.caption)
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                        }
                        Text(logText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Scope")
                            .font(.headline)
                        Text("The MCM test calls MCMAppDataContainer.containerWithIdentifier:createIfNecessary:existed:error: for com.apple.PosterBoard with createIfNecessary = NO, then reads only the returned object's url property. It does not create a missing container, enumerate containers, read metadata, inspect the filesystem, or use MobileInstallationProxy, LocalDevice, pairing files, or exploits.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("PB Path Probe")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
    }

    private func runProbe(useMCM: Bool) {
        isRunning = true
        path = nil
        activeMethod = useMCM ? "MCMAppDataContainer" : "LSApplicationProxy"
        resultTitle = "Running \(activeMethod)…"
        resultSymbol = "hourglass"
        logText = "Starting \(activeMethod) lookup…"

        DispatchQueue.global(qos: .userInitiated).async {
            let result = useMCM ? PosterBoardLookup.runMCM() : PosterBoardLookup.runLS()
            let success = result["success"] as? Bool ?? false
            let returnedPath = result["path"] as? String
            let returnedLog = result["log"] as? String ?? "No diagnostic text returned."

            DispatchQueue.main.async {
                isRunning = false
                path = returnedPath
                logText = returnedLog
                if success, returnedPath != nil {
                    resultTitle = "Path returned"
                    resultSymbol = "checkmark.circle.fill"
                } else {
                    resultTitle = "Path unavailable"
                    resultSymbol = "xmark.circle"
                }
            }
        }
    }
}
