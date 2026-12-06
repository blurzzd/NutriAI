import Foundation

// MARK: - Unit System & Measurement Preferences

enum UnitSystem: String, Codable, CaseIterable, Identifiable {
    case metric
    case imperial

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .metric: return "Metric (kg, cm, ml)"
        case .imperial: return "Imperial (lb, ft/in, fl oz)"
        }
    }

    var weightUnit: String {
        self == .metric ? "kg" : "lb"
    }

    var shortHeightUnit: String {
        self == .metric ? "cm" : "ft/in"
    }

    var foodMassUnit: String {
        self == .metric ? "g" : "oz"
    }

    var waterUnit: String {
        self == .metric ? "ml" : "fl oz"
    }
}

// MARK: - Biological Sex (for Mifflin-St Jeor BMR equation)

enum BiologicalSex: String, Codable, CaseIterable, Identifiable {
    case female
    case male
    case unspecified

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .female: return "Female"
        case .male: return "Male"
        case .unspecified: return "Prefer not to say"
        }
    }
}

// MARK: - Activity Level

enum ActivityLevel: String, Codable, CaseIterable, Identifiable {
    case sedentary
    case lightlyActive
    case moderatelyActive
    case veryActive
    case extraActive

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sedentary: return "Sedentary"
        case .lightlyActive: return "Lightly Active"
        case .moderatelyActive: return "Moderately Active"
        case .veryActive: return "Very Active"
        case .extraActive: return "Extra Active"
        }
    }

    var subtitle: String {
        switch self {
        case .sedentary: return "Desk job, little or no structured exercise"
        case .lightlyActive: return "Light exercise 1–3 days/week"
        case .moderatelyActive: return "Moderate exercise 3–5 days/week"
        case .veryActive: return "Hard exercise 6–7 days/week"
        case .extraActive: return "Physical job or twice-daily training"
        }
    }

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .lightlyActive: return 1.375
        case .moderatelyActive: return 1.55
        case .veryActive: return 1.725
        case .extraActive: return 1.9
        }
    }
}

// MARK: - Weight Goal Type

enum WeightGoalType: String, Codable, CaseIterable, Identifiable {
    case lose
    case maintain
    case gain
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lose: return "Weight Loss"
        case .maintain: return "Maintain Weight"
        case .gain: return "Weight Gain"
        case .custom: return "Custom Target"
        }
    }

    var systemImage: String {
        switch self {
        case .lose: return "arrow.down.circle.fill"
        case .maintain: return "equal.circle.fill"
        case .gain: return "arrow.up.circle.fill"
        case .custom: return "slider.horizontal.3"
        }
    }
}

// MARK: - Meal Category

enum MealCategory: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snacks
    case drinks
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        case .snacks: return "Snacks"
        case .drinks: return "Drinks"
        case .custom: return "Custom"
        }
    }

    var systemImage: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.stars.fill"
        case .snacks: return "carrot.fill"
        case .drinks: return "cup.and.saucer.fill"
        case .custom: return "fork.knife.circle.fill"
        }
    }

    static func suggestedForCurrentTime(_ date: Date = Date()) -> MealCategory {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 4..<11: return .breakfast
        case 11..<15: return .lunch
        case 15..<17: return .snacks
        case 17..<22: return .dinner
        default: return .snacks
        }
    }
}

// MARK: - Data Source Tagging (Distinguishes AI Estimates vs Database vs Manual)

enum NutritionDataSource: String, Codable, CaseIterable, Identifiable {
    case aiEstimate
    case usdaReference
    case openFoodFacts
    case customFood
    case manual

    var id: String { rawValue }

    var badgeLabel: String {
        switch self {
        case .aiEstimate: return "AI Estimate"
        case .usdaReference: return "USDA Reference"
        case .openFoodFacts: return "Open Food Facts"
        case .customFood: return "Custom Food"
        case .manual: return "Manual Entry"
        }
    }

    var isAIGenerated: Bool {
        self == .aiEstimate
    }
}

// MARK: - Additional Dashboard Nutrients

enum AdditionalNutrient: String, Codable, CaseIterable, Identifiable {
    case fiber
    case sugar
    case sodium
    case saturatedFat

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fiber: return "Fiber"
        case .sugar: return "Sugar"
        case .sodium: return "Sodium"
        case .saturatedFat: return "Saturated Fat"
        }
    }

    var unit: String {
        switch self {
        case .sodium: return "mg"
        case .fiber, .sugar, .saturatedFat: return "g"
        }
    }

    var defaultDailyTarget: Double {
        switch self {
        case .fiber: return 28
        case .sugar: return 50
        case .sodium: return 2300
        case .saturatedFat: return 20
        }
    }
}

// MARK: - Macro Input Mode

enum MacroTargetMode: String, Codable, CaseIterable, Identifiable {
    case percentage
    case grams

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .percentage: return "Percentages (%)"
        case .grams: return "Grams (g)"
        }
    }
}
