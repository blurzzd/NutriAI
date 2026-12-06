import SwiftData
import XCTest
@testable import NutriAI

@MainActor
final class WaterWeightDashboardTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        container = try TestFactory.makeInMemoryModelContainer()
        context = container.mainContext
    }

    override func tearDown() {
        container = nil
        context = nil
    }

    func testWaterTrackingAndAutomaticDateReset() throws {
        let profile = NutritionProfile(dailyWaterGoalMl: 2500)
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        let yesterdayWater = WaterEntry(amountMl: 1500, timestamp: yesterday, label: "Yesterday")
        let todayGlass = WaterEntry(amountMl: 250, timestamp: today, label: "Glass")
        let todayBottle = WaterEntry(amountMl: 500, timestamp: today, label: "Bottle")

        context.insert(yesterdayWater)
        context.insert(todayGlass)
        context.insert(todayBottle)
        try context.save()

        let allWater = try context.fetch(FetchDescriptor<WaterEntry>())
        let todaySummary = NutritionCalculator.dailySummary(for: today, meals: [], waterEntries: allWater, profile: profile, calendar: calendar)
        let yesterdaySummary = NutritionCalculator.dailySummary(for: yesterday, meals: [], waterEntries: allWater, profile: profile, calendar: calendar)

        // Daily progress isolates by calendar day (automatic reset on new date).
        XCTAssertEqual(todaySummary.waterConsumedMl, 750)
        XCTAssertEqual(yesterdaySummary.waterConsumedMl, 1500)
        XCTAssertEqual(todaySummary.waterFraction, 0.3, accuracy: 0.01)

        // Remove incorrect entry
        context.delete(todayGlass)
        try context.save()

        let updatedWater = try context.fetch(FetchDescriptor<WaterEntry>())
        let updatedSummary = NutritionCalculator.dailySummary(for: today, meals: [], waterEntries: updatedWater, profile: profile, calendar: calendar)
        XCTAssertEqual(updatedSummary.waterConsumedMl, 500)
    }

    func testWeightTrackingTrendAndNoInferredMeasurements() throws {
        let now = Date()
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: now)!

        // Empty state
        let emptyStats = NutritionCalculator.weightStats(entries: [], targetWeightKg: 70)
        XCTAssertNil(emptyStats.startingWeightKg)
        XCTAssertNil(emptyStats.currentWeightKg)
        XCTAssertNil(emptyStats.weeklyTrendKg)

        // Single entry: should NOT infer a weekly trend
        let first = WeightEntry(weightKg: 75.0, timestamp: sevenDaysAgo)
        let singleStats = NutritionCalculator.weightStats(entries: [first], targetWeightKg: 70)
        XCTAssertEqual(singleStats.startingWeightKg, 75.0)
        XCTAssertEqual(singleStats.currentWeightKg, 75.0)
        XCTAssertNil(singleStats.weeklyTrendKg)

        // Two entries 7 days apart: -0.7 kg/week exact trend
        let latest = WeightEntry(weightKg: 74.3, timestamp: now)
        context.insert(first)
        context.insert(latest)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<WeightEntry>())
        let stats = NutritionCalculator.weightStats(entries: fetched, targetWeightKg: 70)
        XCTAssertEqual(stats.startingWeightKg, 75.0)
        XCTAssertEqual(stats.currentWeightKg, 74.3)
        XCTAssertEqual(stats.totalChangeKg ?? 0, -0.7, accuracy: 0.01)
        XCTAssertEqual(stats.weeklyTrendKg ?? 0, -0.7, accuracy: 0.05)
    }

    func testDashboardAggregatesCategoriesAndAdditionalNutrients() throws {
        let profile = NutritionProfile(dailyCalorieGoal: 2200)
        let today = Date()

        let breakfast = MealEntry(
            name: "Oatmeal",
            category: .breakfast,
            timestamp: today,
            items: [FoodItemEntry(name: "Oats", calories: 350, protein: 14, carbs: 55, fat: 7, fiber: 8, sugar: 6, sodiumMg: 120, saturatedFat: 1.5)]
        )
        let drink = MealEntry(
            name: "Latte",
            category: .drinks,
            timestamp: today,
            items: [FoodItemEntry(name: "Latte", calories: 130, protein: 8, carbs: 13, fat: 4.5, fiber: 0, sugar: 11, sodiumMg: 115, saturatedFat: 3.0)]
        )

        let summary = NutritionCalculator.dailySummary(for: today, meals: [breakfast, drink], waterEntries: [], profile: profile)
        XCTAssertEqual(summary.caloriesConsumed, 480)
        XCTAssertEqual(summary.caloriesRemaining, 1720)
        XCTAssertEqual(summary.caloriesByCategory[.breakfast], 350)
        XCTAssertEqual(summary.caloriesByCategory[.drinks], 130)
        XCTAssertEqual(summary.fiberConsumed, 8)
        XCTAssertEqual(summary.sugarConsumed, 17)
        XCTAssertEqual(summary.sodiumConsumedMg, 235)
        XCTAssertEqual(summary.saturatedFatConsumed, 4.5)
    }

    func testAppLaunchProfileInitializationAndDataReset() throws {
        let mockKeychain = InMemoryKeychainStore(initialKey: "AIzaStoredKey")
        let appState = AppState(keychain: mockKeychain)

        XCTAssertTrue(appState.hasStoredAPIKey)

        let profile = appState.ensureProfile(in: context)
        XCTAssertFalse(profile.hasCompletedOnboarding)
        profile.hasCompletedOnboarding = true

        context.insert(MealEntry(name: "Salad", category: .lunch, items: [FoodItemEntry(name: "Salad", calories: 250)]))
        context.insert(WaterEntry(amountMl: 500))
        context.insert(WeightEntry(weightKg: 72))
        try context.save()

        appState.resetAllApplicationData(in: context, removeKey: true)

        XCTAssertFalse(appState.hasStoredAPIKey)
        XCTAssertEqual(try context.fetch(FetchDescriptor<MealEntry>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<WaterEntry>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<WeightEntry>()).count, 0)
        let freshProfiles = try context.fetch(FetchDescriptor<NutritionProfile>())
        XCTAssertEqual(freshProfiles.count, 1)
        XCTAssertFalse(freshProfiles[0].hasCompletedOnboarding)
    }
}
