import Foundation
import SwiftData

@Model
final class NutritionProfile {
    var id: UUID
    var hasCompletedOnboarding: Bool
    var unitSystemRaw: String
    var age: Int
    var heightCm: Double
    var currentWeightKg: Double
    var targetWeightKg: Double
    var biologicalSexRaw: String
    var activityLevelRaw: String
    var goalTypeRaw: String
    /// Desired weekly change magnitude in kg/week (positive value; sign inferred from goalType).
    var weeklyRateKg: Double
    var isManualCalorieOverride: Bool
    var dailyCalorieGoal: Double
    var macroTargetModeRaw: String
    var proteinPercent: Double
    var carbsPercent: Double
    var fatPercent: Double
    var proteinGoalGrams: Double
    var carbsGoalGrams: Double
    var fatGoalGrams: Double
    var fiberGoalGrams: Double
    var sugarGoalGrams: Double
    var sodiumGoalMg: Double
    var saturatedFatGoalGrams: Double
    var dailyWaterGoalMl: Double
    var visibleAdditionalNutrientsRaw: [String]
    var saveMealPhotos: Bool
    var healthKitEnabled: Bool
    var selectedGeminiModel: String
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        hasCompletedOnboarding: Bool = false,
        unitSystem: UnitSystem = .metric,
        age: Int = 28,
        heightCm: Double = 172,
        currentWeightKg: Double = 72,
        targetWeightKg: Double = 70,
        biologicalSex: BiologicalSex = .unspecified,
        activityLevel: ActivityLevel = .moderatelyActive,
        goalType: WeightGoalType = .maintain,
        weeklyRateKg: Double = 0.45,
        isManualCalorieOverride: Bool = false,
        dailyCalorieGoal: Double = 2100,
        macroTargetMode: MacroTargetMode = .percentage,
        proteinPercent: Double = 30,
        carbsPercent: Double = 40,
        fatPercent: Double = 30,
        proteinGoalGrams: Double = 158,
        carbsGoalGrams: Double = 210,
        fatGoalGrams: Double = 70,
        fiberGoalGrams: Double = 28,
        sugarGoalGrams: Double = 50,
        sodiumGoalMg: Double = 2300,
        saturatedFatGoalGrams: Double = 20,
        dailyWaterGoalMl: Double = 2500,
        visibleAdditionalNutrients: [AdditionalNutrient] = [.fiber, .sugar],
        saveMealPhotos: Bool = false,
        healthKitEnabled: Bool = false,
        selectedGeminiModel: String = GeminiModelCatalog.defaultModelID,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.unitSystemRaw = unitSystem.rawValue
        self.age = age
        self.heightCm = heightCm
        self.currentWeightKg = currentWeightKg
        self.targetWeightKg = targetWeightKg
        self.biologicalSexRaw = biologicalSex.rawValue
        self.activityLevelRaw = activityLevel.rawValue
        self.goalTypeRaw = goalType.rawValue
        self.weeklyRateKg = weeklyRateKg
        self.isManualCalorieOverride = isManualCalorieOverride
        self.dailyCalorieGoal = dailyCalorieGoal
        self.macroTargetModeRaw = macroTargetMode.rawValue
        self.proteinPercent = proteinPercent
        self.carbsPercent = carbsPercent
        self.fatPercent = fatPercent
        self.proteinGoalGrams = proteinGoalGrams
        self.carbsGoalGrams = carbsGoalGrams
        self.fatGoalGrams = fatGoalGrams
        self.fiberGoalGrams = fiberGoalGrams
        self.sugarGoalGrams = sugarGoalGrams
        self.sodiumGoalMg = sodiumGoalMg
        self.saturatedFatGoalGrams = saturatedFatGoalGrams
        self.dailyWaterGoalMl = dailyWaterGoalMl
        self.visibleAdditionalNutrientsRaw = visibleAdditionalNutrients.map(\.rawValue)
        self.saveMealPhotos = saveMealPhotos
        self.healthKitEnabled = healthKitEnabled
        self.selectedGeminiModel = selectedGeminiModel
        self.updatedAt = updatedAt
    }

    var unitSystem: UnitSystem {
        get { UnitSystem(rawValue: unitSystemRaw) ?? .metric }
        set { unitSystemRaw = newValue.rawValue }
    }

    var biologicalSex: BiologicalSex {
        get { BiologicalSex(rawValue: biologicalSexRaw) ?? .unspecified }
        set { biologicalSexRaw = newValue.rawValue }
    }

    var activityLevel: ActivityLevel {
        get { ActivityLevel(rawValue: activityLevelRaw) ?? .moderatelyActive }
        set { activityLevelRaw = newValue.rawValue }
    }

    var goalType: WeightGoalType {
        get { WeightGoalType(rawValue: goalTypeRaw) ?? .maintain }
        set { goalTypeRaw = newValue.rawValue }
    }

    var macroTargetMode: MacroTargetMode {
        get { MacroTargetMode(rawValue: macroTargetModeRaw) ?? .percentage }
        set { macroTargetModeRaw = newValue.rawValue }
    }

    var visibleAdditionalNutrients: [AdditionalNutrient] {
        get { visibleAdditionalNutrientsRaw.compactMap(AdditionalNutrient.init(rawValue:)) }
        set { visibleAdditionalNutrientsRaw = newValue.map(\.rawValue) }
    }
}
