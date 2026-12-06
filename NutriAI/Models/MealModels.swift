import Foundation
import SwiftData

@Model
final class MealEntry {
    var id: UUID
    var name: String
    var categoryRaw: String
    var timestamp: Date
    var notes: String
    var sourceRaw: String
    var overallConfidence: Double?
    var photoFilename: String?
    var isFavorite: Bool

    @Relationship(deleteRule: .cascade, inverse: \FoodItemEntry.meal)
    var items: [FoodItemEntry]

    init(
        id: UUID = UUID(),
        name: String,
        category: MealCategory = .lunch,
        timestamp: Date = Date(),
        notes: String = "",
        source: NutritionDataSource = .manual,
        overallConfidence: Double? = nil,
        photoFilename: String? = nil,
        isFavorite: Bool = false,
        items: [FoodItemEntry] = []
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = category.rawValue
        self.timestamp = timestamp
        self.notes = notes
        self.sourceRaw = source.rawValue
        self.overallConfidence = overallConfidence
        self.photoFilename = photoFilename
        self.isFavorite = isFavorite
        self.items = items
    }

    var category: MealCategory {
        get { MealCategory(rawValue: categoryRaw) ?? .custom }
        set { categoryRaw = newValue.rawValue }
    }

    var source: NutritionDataSource {
        get { NutritionDataSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    var totalCalories: Double {
        items.reduce(0) { $0 + $1.calories }
    }

    var totalProtein: Double {
        items.reduce(0) { $0 + $1.protein }
    }

    var totalCarbs: Double {
        items.reduce(0) { $0 + $1.carbs }
    }

    var totalFat: Double {
        items.reduce(0) { $0 + $1.fat }
    }

    var totalFiber: Double {
        items.reduce(0) { $0 + $1.fiber }
    }

    var totalSugar: Double {
        items.reduce(0) { $0 + $1.sugar }
    }

    var totalSodiumMg: Double {
        items.reduce(0) { $0 + $1.sodiumMg }
    }

    var totalSaturatedFat: Double {
        items.reduce(0) { $0 + $1.saturatedFat }
    }

    func duplicate(for date: Date = Date()) -> MealEntry {
        let copiedItems = items.map { item in
            FoodItemEntry(
                name: item.name,
                brand: item.brand,
                servingDescription: item.servingDescription,
                quantity: item.quantity,
                unit: item.unit,
                calories: item.calories,
                protein: item.protein,
                carbs: item.carbs,
                fat: item.fat,
                fiber: item.fiber,
                sugar: item.sugar,
                sodiumMg: item.sodiumMg,
                saturatedFat: item.saturatedFat,
                preparationMethod: item.preparationMethod,
                ingredients: item.ingredients,
                confidence: item.confidence,
                notes: item.notes,
                source: item.source
            )
        }
        return MealEntry(
            name: name,
            category: category,
            timestamp: date,
            notes: notes,
            source: source,
            overallConfidence: overallConfidence,
            photoFilename: nil,
            isFavorite: false,
            items: copiedItems
        )
    }
}

@Model
final class FoodItemEntry {
    var id: UUID
    var name: String
    var brand: String?
    var servingDescription: String
    var quantity: Double
    var unit: String
    var calories: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var fiber: Double
    var sugar: Double
    var sodiumMg: Double
    var saturatedFat: Double
    var preparationMethod: String?
    var ingredients: [String]
    var confidence: Double?
    var notes: String
    var sourceRaw: String
    var meal: MealEntry?

    init(
        id: UUID = UUID(),
        name: String,
        brand: String? = nil,
        servingDescription: String = "",
        quantity: Double = 100,
        unit: String = "g",
        calories: Double = 0,
        protein: Double = 0,
        carbs: Double = 0,
        fat: Double = 0,
        fiber: Double = 0,
        sugar: Double = 0,
        sodiumMg: Double = 0,
        saturatedFat: Double = 0,
        preparationMethod: String? = nil,
        ingredients: [String] = [],
        confidence: Double? = nil,
        notes: String = "",
        source: NutritionDataSource = .manual,
        meal: MealEntry? = nil
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.servingDescription = servingDescription
        self.quantity = max(0, quantity)
        self.unit = unit
        self.calories = max(0, calories)
        self.protein = max(0, protein)
        self.carbs = max(0, carbs)
        self.fat = max(0, fat)
        self.fiber = max(0, fiber)
        self.sugar = max(0, sugar)
        self.sodiumMg = max(0, sodiumMg)
        self.saturatedFat = max(0, saturatedFat)
        self.preparationMethod = preparationMethod
        self.ingredients = ingredients
        self.confidence = confidence
        self.notes = notes
        self.sourceRaw = source.rawValue
        self.meal = meal
    }

    var source: NutritionDataSource {
        get { NutritionDataSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    /// Scales all nutritional metrics proportionally when the user edits the quantity.
    func scaleNutrients(toNewQuantity newQuantity: Double) {
        let clampedNew = max(0, newQuantity)
        guard quantity > 0 else {
            quantity = clampedNew
            return
        }
        let ratio = clampedNew / quantity
        quantity = clampedNew
        calories = (calories * ratio).rounded(toPlaces: 1)
        protein = (protein * ratio).rounded(toPlaces: 1)
        carbs = (carbs * ratio).rounded(toPlaces: 1)
        fat = (fat * ratio).rounded(toPlaces: 1)
        fiber = (fiber * ratio).rounded(toPlaces: 1)
        sugar = (sugar * ratio).rounded(toPlaces: 1)
        sodiumMg = (sodiumMg * ratio).rounded(toPlaces: 1)
        saturatedFat = (saturatedFat * ratio).rounded(toPlaces: 1)
    }
}

extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}
