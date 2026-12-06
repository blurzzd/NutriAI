import SwiftData
import SwiftUI

@main
struct NutriAIApp: App {
    @StateObject private var appState = AppState()

    let modelContainer: ModelContainer

    init() {
        let schema = Schema([
            NutritionProfile.self,
            MealEntry.self,
            FoodItemEntry.self,
            CustomFood.self,
            WaterEntry.self,
            WeightEntry.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            self.modelContainer = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // Fallback to in-memory container if disk store cannot be opened so app never crashes on launch.
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            self.modelContainer = try! ModelContainer(for: schema, configurations: [fallback])
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .modelContainer(modelContainer)
        }
    }
}
