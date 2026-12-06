import SwiftData
import SwiftUI

struct GeminiSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @State private var newAPIKeyInput: String = ""
    @State private var customModelInput: String = ""
    @State private var isWorking: Bool = false
    @State private var feedbackMessage: String?
    @State private var isFeedbackError: Bool = false
    @State private var showRemoveConfirm: Bool = false

    var body: some View {
        Form {
            // Connection Status
            Section("Connection Status") {
                HStack {
                    Image(systemName: statusIcon)
                        .font(.title3)
                        .foregroundStyle(statusColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.geminiStatus.label)
                            .font(.subheadline.weight(.semibold))
                        Text("Selected model: \(profile.selectedGeminiModel)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isWorking {
                        ProgressView()
                    }
                }

                if let errorMsg = appState.lastGeminiError {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Last API Error")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NutriTheme.dangerColor)
                        Text(errorMsg)
                            .font(.caption)
                            .foregroundStyle(NutriTheme.dangerColor)
                    }
                }

                if appState.hasStoredAPIKey {
                    Button {
                        Task { await testOrReconnect() }
                    } label: {
                        Label(
                            appState.geminiStatus.isConnected ? "Test API Connection" : "Reconnect to Gemini",
                            systemImage: "arrow.triangle.2.circlepath"
                        )
                    }
                    .disabled(isWorking)
                }
            }

            // API Key Input (Keychain Only)
            Section {
                SecureField(
                    appState.hasStoredAPIKey ? "Enter new key to replace stored key…" : "Paste your Gemini API key (AIza…)",
                    text: $newAPIKeyInput
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Button {
                    Task { await saveAndValidateKey() }
                } label: {
                    Label(
                        appState.hasStoredAPIKey ? "Validate & Replace API Key" : "Validate & Save API Key",
                        systemImage: "checkmark.shield.fill"
                    )
                }
                .disabled(isWorking || newAPIKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if appState.hasStoredAPIKey {
                    Button(role: .destructive) {
                        showRemoveConfirm = true
                    } label: {
                        Label("Remove Stored API Key", systemImage: "trash")
                    }
                }

                if let feedbackMessage {
                    Text(feedbackMessage)
                        .font(.caption)
                        .foregroundStyle(isFeedbackError ? NutriTheme.dangerColor : NutriTheme.primary)
                }
            } header: {
                Text("Personal Gemini API Key (BYOK)")
            } footer: {
                Text("Stored exclusively in the iOS Keychain on this device. Never written to UserDefaults, logs, analytics, or external servers.")
            }

            // Model Selection
            Section {
                ForEach(appState.availableModels) { model in
                    Button {
                        profile.selectedGeminiModel = model.id
                        try? modelContext.save()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(model.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    if model.isRecommended {
                                        Text("Recommended")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(NutriTheme.primary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(NutriTheme.primarySoft)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(model.id)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(model.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            if profile.selectedGeminiModel == model.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(NutriTheme.primary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    TextField("Custom model ID (e.g. gemini-2.5-flash)", text: $customModelInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Use") {
                        let cleaned = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleaned.isEmpty else { return }
                        profile.selectedGeminiModel = cleaned
                        try? modelContext.save()
                        customModelInput = ""
                    }
                    .disabled(customModelInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } header: {
                Text("Gemini Model")
            } footer: {
                Text("Models are fetched dynamically from your Google AI Studio account when testing your connection, or you can enter any future Gemini vision-capable model ID.")
            }

            // Google AI Studio Link & Billing Notice
            Section("Google AI Studio & Billing") {
                if let url = URL(string: "https://aistudio.google.com/app/apikey") {
                    Link(destination: url) {
                        Label("Get or Manage API Key in Google AI Studio", systemImage: "arrow.up.right.square")
                    }
                }
                Text("Food photographs are transmitted directly from your device to Google's Gemini API using your own key. API requests count against your Google AI Studio quota and may incur usage fees under Google's pricing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Gemini AI Settings")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Remove Gemini API Key?", isPresented: $showRemoveConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Remove Key", role: .destructive) {
                appState.removeAPIKey()
                feedbackMessage = "API key removed from iOS Keychain."
                isFeedbackError = false
            }
        } message: {
            Text("Your key will be deleted from Apple Keychain. Manual logging and food search remain available.")
        }
    }

    private var statusIcon: String {
        switch appState.geminiStatus {
        case .connected: return "checkmark.circle.fill"
        case .checking: return "arrow.triangle.2.circlepath.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .notConfigured: return "key.slash.fill"
        }
    }

    private var statusColor: Color {
        switch appState.geminiStatus {
        case .connected: return NutriTheme.primary
        case .checking: return NutriTheme.carbsColor
        case .error: return NutriTheme.dangerColor
        case .notConfigured: return .secondary
        }
    }

    private func saveAndValidateKey() async {
        isWorking = true
        feedbackMessage = nil
        let result = await appState.validateAndSaveAPIKey(newAPIKeyInput)
        isWorking = false
        switch result {
        case .success(let models):
            newAPIKeyInput = ""
            isFeedbackError = false
            feedbackMessage = "API key verified and saved securely in Apple Keychain (\(models.count) models available)."
            if !models.contains(where: { $0.id == profile.selectedGeminiModel }), let first = models.first {
                profile.selectedGeminiModel = first.id
                try? modelContext.save()
            }
        case .failure(let error):
            isFeedbackError = true
            feedbackMessage = error.localizedDescription
        }
    }

    private func testOrReconnect() async {
        isWorking = true
        feedbackMessage = nil
        await appState.testConnection(selectedModel: profile.selectedGeminiModel)
        isWorking = false
        if appState.geminiStatus.isConnected {
            isFeedbackError = false
            feedbackMessage = "Connected to Gemini API using model \(profile.selectedGeminiModel)."
        } else {
            isFeedbackError = true
            feedbackMessage = appState.lastGeminiError ?? "Connection check failed."
        }
    }
}
