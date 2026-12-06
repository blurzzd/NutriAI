import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @State private var isShowingNutrientCustomizer = false

    var body: some View {
        NavigationStack {
            List {
                // Gemini AI BYOK Section
                Section("AI Food Recognition (BYOK)") {
                    NavigationLink {
                        GeminiSettingsView(profile: profile)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.title3)
                                .foregroundStyle(NutriTheme.primary)
                                .frame(width: 32, height: 32)
                                .background(NutriTheme.primarySoft)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Gemini API Configuration")
                                    .font(.subheadline.weight(.semibold))
                                Text(GeminiModelCatalog.displayName(for: profile.selectedGeminiModel))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            connectionPill
                        }
                    }
                }

                // Nutrition & Goals
                Section("Nutrition & Tracking") {
                    NavigationLink {
                        GoalConfigurationView(profile: profile)
                    } label: {
                        Label("Goals & Personal Profile", systemImage: "target")
                    }

                    Button {
                        isShowingNutrientCustomizer = true
                    } label: {
                        HStack {
                            Label("Dashboard Nutrients", systemImage: "checklist")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(profile.visibleAdditionalNutrients.count) active")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Picker("Measurement Units", selection: Binding(
                        get: { profile.unitSystem },
                        set: {
                            profile.unitSystem = $0
                            try? modelContext.save()
                        }
                    )) {
                        Text("Metric (kg, cm, ml)").tag(UnitSystem.metric)
                        Text("Imperial (lb, ft/in, fl oz)").tag(UnitSystem.imperial)
                    }
                }

                // Apple Health Optional Integration
                Section {
                    Toggle(isOn: Binding(
                        get: { profile.healthKitEnabled },
                        set: { newValue in
                            profile.healthKitEnabled = newValue
                            try? modelContext.save()
                            if newValue {
                                Task {
                                    let ok = await appState.healthKit.requestAuthorization()
                                    if !ok {
                                        profile.healthKitEnabled = false
                                        try? modelContext.save()
                                    }
                                }
                            }
                        }
                    )) {
                        Label("Apple Health (Read-Only)", systemImage: "heart.fill")
                    }
                    .tint(NutriTheme.primary)

                    if let msg = appState.healthKit.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Apple Health Integration")
                } footer: {
                    Text("Optional. Reads today's Active Energy and latest body weight with your explicit permission. Unsigned sideloaded builds without HealthKit entitlement will gracefully disable this option.")
                }

                // Privacy & Data
                Section("Privacy & Local Data") {
                    NavigationLink {
                        PrivacySettingsView(profile: profile)
                    } label: {
                        Label("Privacy & Data Controls", systemImage: "lock.shield.fill")
                    }
                }

                // About
                Section("About NutriAI") {
                    HStack {
                        Text("Architecture")
                        Spacer()
                        Text("Local-First · BYOK")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Analytics & Tracking")
                        Spacer()
                        Text("None")
                            .foregroundStyle(NutriTheme.primary)
                    }
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isShowingNutrientCustomizer) {
                AdditionalNutrientsCustomizerSheet(profile: profile)
                    .presentationDetents([.medium])
            }
        }
    }

    private var connectionPill: some View {
        let (text, color): (String, Color) = {
            switch appState.geminiStatus {
            case .connected: return ("Connected", NutriTheme.primary)
            case .checking: return ("Checking", NutriTheme.carbsColor)
            case .error: return ("Error", NutriTheme.dangerColor)
            case .notConfigured: return ("Not Set", .secondary)
            }
        }()

        return Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
}
