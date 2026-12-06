import Foundation
import SwiftData

@Model
final class CustomFood {
    var id: UUID
    var name: String
    var brand: String?
    var servingSize: Double
    var servingUnit: String
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double
    var sugar: Double
    var sodiumMg: Double
    var saturatedFat: Double
    var notes: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        brand: String? = nil,
        servingSize: Double = 100,
        servingUnit: String = "g",
        calories: Double = 0,
        protein: Double = 0,
        carbs: Double = 0,
        fat: Double = 0,
        fiber: Double = 0,
        sugar: Double = 0,
        sodiumMg: Double = 0,
        saturatedFat: Double = 0,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.servingSize = max(0.1, servingSize)
        self.servingUnit = servingUnit
        self.calories = max(0, calories)
        self.protein = max(0, protein)
        self.carbs = max(0, carbs)
        self.fat = max(0, fat)
        self.fiber = max(0, fiber)
        self.sugar = max(0, sugar)
        self.sodiumMg = max(0, sodiumMg)
        self.saturatedFat = max(0, saturatedFat)
        self.notes = notes
        self.createdAt = createdAt
    }

    func toFoodItemEntry(servings: Double = 1.0) -> FoodItemEntry {
        let factor = max(0, servings)
        return FoodItemEntry(
            name: name,
            brand: brand,
            servingDescription: "\(servingSize.cleanString) \(servingUnit)",
            quantity: (servingSize * factor).rounded(toPlaces: 1),
            unit: servingUnit,
            calories: (calories * factor).rounded(toPlaces: 1),
            protein: (protein * factor).rounded(toPlaces: 1),
            carbs: (carbs * factor).rounded(toPlaces: 1),
            fat: (fat * factor).rounded(toPlaces: 1),
            fiber: (fiber * factor).rounded(toPlaces: 1),
            sugar: (sugar * factor).rounded(toPlaces: 1),
            sodiumMg: (sodiumMg * factor).rounded(toPlaces: 1),
            saturatedFat: (saturatedFat * factor).rounded(toPlaces: 1),
            notes: notes,
            source: .customFood
        )
    }
}

extension Double {
    var cleanString: String {
        if truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", self)
        }
        return String(format: "%.1f", self)
    }
}
