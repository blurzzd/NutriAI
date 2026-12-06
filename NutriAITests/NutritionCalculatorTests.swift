import XCTest
@testable import NutriAI

final class NutritionCalculatorTests: XCTestCase {
    // MARK: - Mifflin-St Jeor BMR & TDEE

    func testMifflinStJeorBMRCalculations() {
        // Male: 10*80 + 6.25*180 - 5*30 + 5 = 800 + 1125 - 150 + 5 = 1780
        let maleBMR = NutritionCalculator.calculateBMR(weightKg: 80, heightCm: 180, age: 30, sex: .male)
        XCTAssertEqual(maleBMR, 1780, accuracy: 0.5)

        // Female: 10*60 + 6.25*165 - 5*28 - 161 = 600 + 1031.25 - 140 - 161 = 1330.25 -> 1330
        let femaleBMR = NutritionCalculator.calculateBMR(weightKg: 60, heightCm: 165, age: 28, sex: .female)
        XCTAssertEqual(femaleBMR, 1330, accuracy: 0.5)

        // Unspecified uses midpoint (-78)
        let unspecifiedBMR = NutritionCalculator.calculateBMR(weightKg: 70, heightCm: 170, age: 30, sex: .unspecified)
        XCTAssertEqual(unspecifiedBMR, 1535, accuracy: 1.0)
    }

    func testTDEEScalesWithActivityLevel() {
        let sedentary = NutritionCalculator.calculateTDEE(weightKg: 75, heightCm: 175, age: 30, sex: .male, activityLevel: .sedentary)
        let moderate = NutritionCalculator.calculateTDEE(weightKg: 75, heightCm: 175, age: 30, sex: .male, activityLevel: .moderatelyActive)
        let extra = NutritionCalculator.calculateTDEE(weightKg: 75, heightCm: 175, age: 30, sex: .male, activityLevel: .extraActive)

        XCTAssertLessThan(sedentary, moderate)
        XCTAssertLessThan(moderate, extra)
    }

    func testGoalTypeCalorieAdjustmentsAndManualOverride() {
        let maintain = NutritionCalculator.recommendedDailyCalories(
            weightKg: 80, heightCm: 180, age: 30, sex: .male,
            activityLevel: .moderatelyActive, goalType: .maintain, weeklyRateKg: 0.5
        )
        let lose = NutritionCalculator.recommendedDailyCalories(
            weightKg: 80, heightCm: 180, age: 30, sex: .male,
            activityLevel: .moderatelyActive, goalType: .lose, weeklyRateKg: 0.5
        )
        let gain = NutritionCalculator.recommendedDailyCalories(
            weightKg: 80, heightCm: 180, age: 30, sex: .male,
            activityLevel: .moderatelyActive, goalType: .gain, weeklyRateKg: 0.5
        )
        let custom = NutritionCalculator.recommendedDailyCalories(
            weightKg: 80, heightCm: 180, age: 30, sex: .male,
            activityLevel: .moderatelyActive, goalType: .custom, weeklyRateKg: 0, customCalories: 2350
        )

        // 0.5 kg/week * 7700 / 7 = 550 kcal/day delta
        XCTAssertEqual(maintain - lose, 550, accuracy: 2.0)
        XCTAssertEqual(gain - maintain, 550, accuracy: 2.0)
        XCTAssertEqual(custom, 2350)
    }

    // MARK: - Macronutrient Consistency

    func testMacroGramsFromPercentagesAndCalorieConsistency() {
        let grams = NutritionCalculator.macroGrams(
            dailyCalories: 2000,
            proteinPercent: 30,
            carbsPercent: 40,
            fatPercent: 30
        )
        // Protein: 600 / 4 = 150g, Carbs: 800 / 4 = 200g, Fat: 600 / 9 = 67g
        XCTAssertEqual(grams.protein, 150)
        XCTAssertEqual(grams.carbs, 200)
        XCTAssertEqual(grams.fat, 67)
        XCTAssertEqual(grams.totalCalories, 2003, accuracy: 5)

        let pcts = NutritionCalculator.macroPercentages(protein: 150, carbs: 200, fat: 67)
        XCTAssertEqual(pcts.protein + pcts.carbs + pcts.fat, 100, accuracy: 0.1)
    }

    // MARK: - Remaining Calories (Under & Over Goal)

    func testRemainingCaloriesAndOverGoalDetection() {
        let profile = NutritionProfile(dailyCalorieGoal: 2000, proteinGoalGrams: 150, carbsGoalGrams: 200, fatGoalGrams: 67)
        let meal1 = MealEntry(
            name: "Breakfast",
            category: .breakfast,
            items: [FoodItemEntry(name: "Oats", calories: 500, protein: 25, carbs: 65, fat: 15)]
        )

        let underSummary = NutritionCalculator.dailySummary(for: Date(), meals: [meal1], waterEntries: [], profile: profile)
        XCTAssertEqual(underSummary.caloriesRemaining, 1500)
        XCTAssertFalse(underSummary.isOverCalorieGoal)
        XCTAssertEqual(underSummary.calorieCompletionPercent, 25)

        let meal2 = MealEntry(
            name: "Feast",
            category: .dinner,
            items: [FoodItemEntry(name: "Steak & Fries", calories: 1800, protein: 90, carbs: 140, fat: 80)]
        )
        let overSummary = NutritionCalculator.dailySummary(for: Date(), meals: [meal1, meal2], waterEntries: [], profile: profile)
        XCTAssertEqual(overSummary.caloriesRemaining, -300)
        XCTAssertTrue(overSummary.isOverCalorieGoal)
        XCTAssertEqual(overSummary.calorieOverAmount, 300)
    }

    // MARK: - Unit Conversions

    func testUnitConversionsRoundTripAccurately() {
        let lb = NutritionCalculator.kgToPounds(75.0)
        XCTAssertEqual(lb, 165.3, accuracy: 0.2)
        XCTAssertEqual(NutritionCalculator.poundsToKg(lb), 75.0, accuracy: 0.1)

        let (ft, inch) = NutritionCalculator.cmToFeetAndInches(178.0)
        XCTAssertEqual(ft, 5)
        XCTAssertEqual(inch, 10)
        XCTAssertEqual(NutritionCalculator.feetAndInchesToCm(feet: 5, inches: 10), 177.8, accuracy: 0.1)

        let flOz = NutritionCalculator.mlToFluidOunces(500)
        XCTAssertEqual(flOz, 16.9, accuracy: 0.1)
        XCTAssertEqual(NutritionCalculator.fluidOuncesToMl(16), 473, accuracy: 1)

        let oz = NutritionCalculator.gramsToOunces(100)
        XCTAssertEqual(oz, 3.53, accuracy: 0.05)
        XCTAssertEqual(NutritionCalculator.ouncesToGrams(1), 28.3, accuracy: 0.1)
    }
}
