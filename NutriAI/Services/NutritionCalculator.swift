import Foundation

/// Documented nutrition, energy requirement (Mifflin-St Jeor), macronutrient consistency,
/// daily summary, weight trend, and unit conversion engine.
enum NutritionCalculator {
    // MARK: - Unit Conversions

    static let kgPerPound = 0.45359237
    static let poundsPerKg = 2.20462262185
    static let cmPerInch = 2.54
    static let mlPerFluidOunce = 29.5735295625
    static let gramsPerOunce = 28.349523125
    /// Approximate energy equivalent per kg of body weight change (~7700 kcal/kg).
    static let kcalPerKgBodyWeight = 7700.0

    static func kgToPounds(_ kg: Double) -> Double {
        (kg * poundsPerKg).rounded(toPlaces: 1)
    }

    static func poundsToKg(_ pounds: Double) -> Double {
        (pounds * kgPerPound).rounded(toPlaces: 2)
    }

    static func cmToFeetAndInches(_ cm: Double) -> (feet: Int, inches: Int) {
        let totalInches = Int((cm / cmPerInch).rounded())
        return (totalInches / 12, totalInches % 12)
    }

    static func feetAndInchesToCm(feet: Int, inches: Int) -> Double {
        let totalInches = Double(max(0, feet) * 12 + max(0, inches))
        return (totalInches * cmPerInch).rounded(toPlaces: 1)
    }

    static func mlToFluidOunces(_ ml: Double) -> Double {
        (ml / mlPerFluidOunce).rounded(toPlaces: 1)
    }

    static func fluidOuncesToMl(_ flOz: Double) -> Double {
        (flOz * mlPerFluidOunce).rounded(toPlaces: 0)
    }

    static func gramsToOunces(_ grams: Double) -> Double {
        (grams / gramsPerOunce).rounded(toPlaces: 2)
    }

    static func ouncesToGrams(_ ounces: Double) -> Double {
        (ounces * gramsPerOunce).rounded(toPlaces: 1)
    }

    static func formatWeight(_ kg: Double, unitSystem: UnitSystem) -> String {
        switch unitSystem {
        case .metric:
            return String(format: "%.1f kg", kg)
        case .imperial:
            return String(format: "%.1f lb", kgToPounds(kg))
        }
    }

    static func formatWater(_ ml: Double, unitSystem: UnitSystem) -> String {
        switch unitSystem {
        case .metric:
            if ml >= 1000 {
                return String(format: "%.2f L", ml / 1000.0)
            }
            return String(format: "%.0f ml", ml)
        case .imperial:
            return String(format: "%.0f fl oz", mlToFluidOunces(ml))
        }
    }

    // MARK: - Energy Requirements (Mifflin-St Jeor Equation)

    /// Mifflin-St Jeor Basal Metabolic Rate (BMR) in kcal/day.
    /// Male:   10*weight(kg) + 6.25*height(cm) - 5*age + 5
    /// Female: 10*weight(kg) + 6.25*height(cm) - 5*age - 161
    /// Unspecified: midpoint offset (-78)
    static func calculateBMR(
        weightKg: Double,
        heightCm: Double,
        age: Int,
        sex: BiologicalSex
    ) -> Double {
        let base = 10.0 * max(20, weightKg) + 6.25 * max(90, heightCm) - 5.0 * Double(max(13, age))
        let offset: Double
        switch sex {
        case .male: offset = 5.0
        case .female: offset = -161.0
        case .unspecified: offset = -78.0
        }
        return max(800, base + offset).rounded()
    }

    /// Total Daily Energy Expenditure (TDEE) = BMR * Activity Multiplier.
    static func calculateTDEE(
        weightKg: Double,
        heightCm: Double,
        age: Int,
        sex: BiologicalSex,
        activityLevel: ActivityLevel
    ) -> Double {
        let bmr = calculateBMR(weightKg: weightKg, heightCm: heightCm, age: age, sex: sex)
        return (bmr * activityLevel.multiplier).rounded()
    }

    /// Recommended daily calorie target based on TDEE, goal type, and desired weekly rate of change.
    /// Enforces conservative lower floor (1200 kcal for female, 1400 for unspecified, 1500 for male)
    /// while remaining fully overrideable by the user.
    static func recommendedDailyCalories(
        weightKg: Double,
        heightCm: Double,
        age: Int,
        sex: BiologicalSex,
        activityLevel: ActivityLevel,
        goalType: WeightGoalType,
        weeklyRateKg: Double,
        customCalories: Double? = nil
    ) -> Double {
        if goalType == .custom, let custom = customCalories, custom > 0 {
            return custom.rounded()
        }

        let tdee = calculateTDEE(
            weightKg: weightKg,
            heightCm: heightCm,
            age: age,
            sex: sex,
            activityLevel: activityLevel
        )

        let clampedRate = min(max(weeklyRateKg, 0), 1.0)
        let dailyDelta = (clampedRate * kcalPerKgBodyWeight) / 7.0

        let rawTarget: Double
        switch goalType {
        case .lose:
            rawTarget = tdee - dailyDelta
        case .maintain:
            rawTarget = tdee
        case .gain:
            rawTarget = tdee + dailyDelta
        case .custom:
            rawTarget = customCalories ?? tdee
        }

        let floorCalories: Double
        switch sex {
        case .female: floorCalories = 1200
        case .unspecified: floorCalories = 1350
        case .male: floorCalories = 1500
        }

        return max(floorCalories, rawTarget).rounded()
    }

    // MARK: - Macronutrient Targets & Consistency

    struct MacroGrams: Equatable {
        let protein: Double
        let carbs: Double
        let fat: Double

        var totalCalories: Double {
            (protein * 4.0 + carbs * 4.0 + fat * 9.0).rounded()
        }
    }

    struct MacroPercentages: Equatable {
        let protein: Double
        let carbs: Double
        let fat: Double
    }

    /// Converts calorie goal and macro percentages (normalized to sum to 100%) into daily gram targets.
    /// Uses standard Atwater factors: Protein 4 kcal/g, Carbs 4 kcal/g, Fat 9 kcal/g.
    static func macroGrams(
        dailyCalories: Double,
        proteinPercent: Double,
        carbsPercent: Double,
        fatPercent: Double
    ) -> MacroGrams {
        let sum = max(1, proteinPercent + carbsPercent + fatPercent)
        let pNorm = max(0, proteinPercent) / sum
        let cNorm = max(0, carbsPercent) / sum
        let fNorm = max(0, fatPercent) / sum

        let proteinG = ((dailyCalories * pNorm) / 4.0).rounded()
        let carbsG = ((dailyCalories * cNorm) / 4.0).rounded()
        let fatG = ((dailyCalories * fNorm) / 9.0).rounded()

        return MacroGrams(protein: proteinG, carbs: carbsG, fat: fatG)
    }

    /// Computes total calories and consistent macro percentages from explicit gram targets.
    static func caloriesFromMacros(protein: Double, carbs: Double, fat: Double) -> Double {
        (max(0, protein) * 4.0 + max(0, carbs) * 4.0 + max(0, fat) * 9.0).rounded()
    }

    static func macroPercentages(protein: Double, carbs: Double, fat: Double) -> MacroPercentages {
        let total = caloriesFromMacros(protein: protein, carbs: carbs, fat: fat)
        guard total > 0 else {
            return MacroPercentages(protein: 30, carbs: 40, fat: 30)
        }
        let pPct = ((max(0, protein) * 4.0 / total) * 100.0).rounded()
        let cPct = ((max(0, carbs) * 4.0 / total) * 100.0).rounded()
        let fPct = max(0, 100.0 - pPct - cPct)
        return MacroPercentages(protein: pPct, carbs: cPct, fat: fPct)
    }

    // MARK: - Daily Dashboard Aggregation

    struct DailyNutritionSummary: Equatable {
        let date: Date
        let calorieGoal: Double
        let caloriesConsumed: Double
        let proteinGoal: Double
        let proteinConsumed: Double
        let carbsGoal: Double
        let carbsConsumed: Double
        let fatGoal: Double
        let fatConsumed: Double
        let fiberConsumed: Double
        let sugarConsumed: Double
        let sodiumConsumedMg: Double
        let saturatedFatConsumed: Double
        let waterGoalMl: Double
        let waterConsumedMl: Double
        let caloriesByCategory: [MealCategory: Double]

        /// Remaining calories = Daily calorie goal - Calories consumed. Negative when over goal.
        var caloriesRemaining: Double {
            (calorieGoal - caloriesConsumed).rounded(toPlaces: 1)
        }

        var isOverCalorieGoal: Bool {
            caloriesConsumed > calorieGoal && calorieGoal > 0
        }

        var calorieOverAmount: Double {
            max(0, caloriesConsumed - calorieGoal).rounded(toPlaces: 1)
        }

        var calorieProgressFraction: Double {
            guard calorieGoal > 0 else { return 0 }
            return caloriesConsumed / calorieGoal
        }

        var calorieCompletionPercent: Int {
            Int((calorieProgressFraction * 100).rounded())
        }

        var proteinRemaining: Double { (proteinGoal - proteinConsumed).rounded(toPlaces: 1) }
        var carbsRemaining: Double { (carbsGoal - carbsConsumed).rounded(toPlaces: 1) }
        var fatRemaining: Double { (fatGoal - fatConsumed).rounded(toPlaces: 1) }

        var proteinFraction: Double { proteinGoal > 0 ? proteinConsumed / proteinGoal : 0 }
        var carbsFraction: Double { carbsGoal > 0 ? carbsConsumed / carbsGoal : 0 }
        var fatFraction: Double { fatGoal > 0 ? fatConsumed / fatGoal : 0 }
        var waterFraction: Double { waterGoalMl > 0 ? waterConsumedMl / waterGoalMl : 0 }
    }

    static func dailySummary(
        for date: Date,
        meals: [MealEntry],
        waterEntries: [WaterEntry],
        profile: NutritionProfile,
        calendar: Calendar = .current
    ) -> DailyNutritionSummary {
        let dayMeals = meals.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
        let dayWater = waterEntries.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }

        var byCategory: [MealCategory: Double] = [:]
        for category in MealCategory.allCases {
            byCategory[category] = 0
        }
        for meal in dayMeals {
            byCategory[meal.category, default: 0] += meal.totalCalories
        }

        return DailyNutritionSummary(
            date: date,
            calorieGoal: profile.dailyCalorieGoal,
            caloriesConsumed: dayMeals.reduce(0) { $0 + $1.totalCalories }.rounded(toPlaces: 1),
            proteinGoal: profile.proteinGoalGrams,
            proteinConsumed: dayMeals.reduce(0) { $0 + $1.totalProtein }.rounded(toPlaces: 1),
            carbsGoal: profile.carbsGoalGrams,
            carbsConsumed: dayMeals.reduce(0) { $0 + $1.totalCarbs }.rounded(toPlaces: 1),
            fatGoal: profile.fatGoalGrams,
            fatConsumed: dayMeals.reduce(0) { $0 + $1.totalFat }.rounded(toPlaces: 1),
            fiberConsumed: dayMeals.reduce(0) { $0 + $1.totalFiber }.rounded(toPlaces: 1),
            sugarConsumed: dayMeals.reduce(0) { $0 + $1.totalSugar }.rounded(toPlaces: 1),
            sodiumConsumedMg: dayMeals.reduce(0) { $0 + $1.totalSodiumMg }.rounded(toPlaces: 1),
            saturatedFatConsumed: dayMeals.reduce(0) { $0 + $1.totalSaturatedFat }.rounded(toPlaces: 1),
            waterGoalMl: profile.dailyWaterGoalMl,
            waterConsumedMl: dayWater.reduce(0) { $0 + $1.amountMl }.rounded(toPlaces: 0),
            caloriesByCategory: byCategory
        )
    }

    // MARK: - Weight Progression Analytics (Strict Local Data, No Inferred Measurements)

    struct WeightProgressStats: Equatable {
        let startingWeightKg: Double?
        let currentWeightKg: Double?
        let targetWeightKg: Double
        let totalChangeKg: Double?
        /// Rate of change per week based strictly on real logged entries spanning >= 1 day.
        let weeklyTrendKg: Double?
        let entryCount: Int

        var remainingToTargetKg: Double? {
            guard let current = currentWeightKg else { return nil }
            return (targetWeightKg - current).rounded(toPlaces: 2)
        }
    }

    static func weightStats(
        entries: [WeightEntry],
        targetWeightKg: Double
    ) -> WeightProgressStats {
        let sorted = entries.sorted { $0.timestamp < $1.timestamp }
        guard let first = sorted.first, let latest = sorted.last else {
            return WeightProgressStats(
                startingWeightKg: nil,
                currentWeightKg: nil,
                targetWeightKg: targetWeightKg,
                totalChangeKg: nil,
                weeklyTrendKg: nil,
                entryCount: 0
            )
        }

        let totalChange = sorted.count >= 2 ? (latest.weightKg - first.weightKg).rounded(toPlaces: 2) : 0.0

        // Calculate weekly trend strictly from actual logged measurements in the last 14 days (or full span if shorter).
        var weeklyTrend: Double? = nil
        if sorted.count >= 2 {
            let fourteenDaysBeforeLatest = latest.timestamp.addingTimeInterval(-14 * 86_400)
            let windowEntries = sorted.filter { $0.timestamp >= fourteenDaysBeforeLatest }
            let referenceFirst = windowEntries.count >= 2 ? windowEntries.first! : first
            let elapsedDays = latest.timestamp.timeIntervalSince(referenceFirst.timestamp) / 86_400.0
            if elapsedDays >= 1.0 {
                let delta = latest.weightKg - referenceFirst.weightKg
                weeklyTrend = ((delta / elapsedDays) * 7.0).rounded(toPlaces: 2)
            }
        }

        return WeightProgressStats(
            startingWeightKg: first.weightKg,
            currentWeightKg: latest.weightKg,
            targetWeightKg: targetWeightKg,
            totalChangeKg: totalChange,
            weeklyTrendKg: weeklyTrend,
            entryCount: sorted.count
        )
    }
}
