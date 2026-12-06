import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Query private var profiles: [NutritionProfile]

    var body: some View {
        Group {
            if let profile = profiles.first {
                if profile.hasCompletedOnboarding {
                    MainTabView(profile: profile)
                        .transition(.opacity)
                } else {
                    OnboardingFlowView(profile: profile)
                        .transition(.opacity)
                }
            } else {
                ProgressView("Preparing NutriAI…")
                    .tint(NutriTheme.primary)
                    .task {
                        appState.ensureProfile(in: modelContext)
                    }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: profiles.first?.hasCompletedOnboarding)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            // Automatically roll dashboard & daily water/calorie progress forward when the calendar day changes.
            appState.selectedDate = Date()
        }
    }
}
