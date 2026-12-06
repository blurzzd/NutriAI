import SwiftData
import SwiftUI

struct PrivacySettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @State private var storedPhotoCount: Int = 0
    @State private var showDeletePhotosConfirm = false
    @State private var showDeleteHistoryConfirm = false
    @State private var showDeleteKeyConfirm = false
    @State private var showResetAllConfirm = false
    @State private var statusBanner: String?

    var body: some View {
        Form {
            Section("How NutriAI Handles Your Data") {
                disclosureItem(
                    icon: "iphone",
                    title: "Local-First Storage",
                    detail: "Your food diary, custom foods, goals, water intake, and weight logs stay locally on this device using SwiftData. No NutriAI account or developer server exists."
                )
                disclosureItem(
                    icon: "camera.viewfinder",
                    title: "Meal Photo Transmission to Google Gemini",
                    detail: "Only photographs you explicitly submit for AI scanning are sent directly from your iPhone to Google's Gemini API using your own API key so Gemini can estimate foods and nutrients. Google API usage may incur costs under your Google AI Studio plan."
                )
                disclosureItem(
                    icon: "key.fill",
                    title: "Keychain API Key Storage",
                    detail: "Your Gemini API key is stored solely in Apple Keychain and never logged or sent anywhere except Google's Gemini API endpoint."
                )
            }

            Section {
                Toggle("Save Meal Photos in History", isOn: $profile.saveMealPhotos)
                    .tint(NutriTheme.primary)
                    .onChange(of: profile.saveMealPhotos) { _, _ in
                        try? modelContext.save()
                    }
            } header: {
                Text("Photo Retention")
            } footer: {
                Text("Off by default. When disabled, scanned food photographs are discarded immediately after AI analysis finishes.")
            }

            Section("Data Management & Deletion") {
                Button(role: .destructive) {
                    showDeletePhotosConfirm = true
                } label: {
                    HStack {
                        Label("Delete Stored Meal Photos", systemImage: "photo.badge.minus")
                        Spacer()
                        Text("\(storedPhotoCount)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(storedPhotoCount == 0)

                Button(role: .destructive) {
                    showDeleteHistoryConfirm = true
                } label: {
                    Label("Delete All Food History", systemImage: "trash")
                }

                Button(role: .destructive) {
                    showDeleteKeyConfirm = true
                } label: {
                    Label("Remove Gemini API Key", systemImage: "key.slash")
                }
                .disabled(!appState.hasStoredAPIKey)

                Button(role: .destructive) {
                    showResetAllConfirm = true
                } label: {
                    Label("Reset All Application Data", systemImage: "exclamationmark.triangle.fill")
                }
            }

            if let statusBanner {
                Section {
                    Text(statusBanner)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NutriTheme.primary)
                }
            }
        }
        .navigationTitle("Privacy & Data")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            storedPhotoCount = appState.imageStorage.storedPhotoCount()
        }
        .alert("Delete All Stored Photos?", isPresented: $showDeletePhotosConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Photos", role: .destructive) {
                appState.deleteAllStoredPhotos(in: modelContext)
                storedPhotoCount = appState.imageStorage.storedPhotoCount()
                statusBanner = "All stored meal photographs were deleted."
            }
        } message: {
            Text("Your meal nutrition records remain intact; only the saved image files will be deleted.")
        }
        .alert("Delete All Food History?", isPresented: $showDeleteHistoryConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Food History", role: .destructive) {
                appState.deleteAllFoodHistory(in: modelContext)
                storedPhotoCount = appState.imageStorage.storedPhotoCount()
                statusBanner = "All meal history and meal photos were deleted."
            }
        } message: {
            Text("This permanently deletes all recorded meals and associated meal photos from this device.")
        }
        .alert("Remove Gemini API Key?", isPresented: $showDeleteKeyConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Remove Key", role: .destructive) {
                appState.removeAPIKey()
                statusBanner = "Gemini API key deleted from Apple Keychain."
            }
        }
        .alert("Reset All Application Data?", isPresented: $showResetAllConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Reset Everything", role: .destructive) {
                appState.resetAllApplicationData(in: modelContext, removeKey: true)
            }
        } message: {
            Text("This permanently removes all meals, custom foods, water logs, weight entries, photos, goals, and your stored Gemini API key, and returns NutriAI to onboarding.")
        }
    }

    private func disclosureItem(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(NutriTheme.primary)
                .frame(width: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}
