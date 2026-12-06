import SwiftData
import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            DashboardView(profile: profile)
                .tabItem {
                    Label("Today", systemImage: "house.fill")
                }
                .tag(AppTab.dashboard)

            FoodDiaryView(profile: profile)
                .tabItem {
                    Label("Diary", systemImage: "fork.knife")
                }
                .tag(AppTab.diary)

            NutritionStatisticsView(profile: profile)
                .tabItem {
                    Label("Progress", systemImage: "chart.xyaxis.line")
                }
                .tag(AppTab.progress)

            SettingsView(profile: profile)
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
        .tint(NutriTheme.primary)
        .fullScreenCover(isPresented: $appState.isShowingScanner) {
            FoodCameraView(
                profile: profile,
                initialCategory: appState.scannerCategory,
                targetDate: appState.selectedDate
            )
        }
        .sheet(isPresented: $appState.isShowingQuickSearch) {
            NavigationStack {
                FoodSearchView(
                    profile: profile,
                    initialCategory: appState.quickEntryCategory,
                    targetDate: appState.selectedDate
                )
            }
        }
        .sheet(isPresented: $appState.isShowingManualEntry) {
            NavigationStack {
                ManualFoodEntryView(
                    profile: profile,
                    initialCategory: appState.quickEntryCategory,
                    targetDate: appState.selectedDate
                )
            }
        }
        .task {
            appState.refreshAPIKeyStatus()
            if profile.healthKitEnabled {
                _ = await appState.healthKit.requestAuthorization()
            }
        }
    }
}
