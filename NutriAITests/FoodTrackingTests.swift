import SwiftData
import XCTest
@testable import NutriAI

@MainActor
final class FoodTrackingTests: XCTestCase {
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

    func testAddEditDuplicateAndDeleteMealPersistence() throws {
        let chicken = FoodItemEntry(name: "Grilled Chicken", quantity: 150, unit: "g", calories: 248, protein: 46, carbs: 0, fat: 5, source: .aiEstimate)
        let rice = FoodItemEntry(name: "White Rice", quantity: 180, unit: "g", calories: 234, protein: 4.3, carbs: 51, fat: 0.5, source: .aiEstimate)
        let meal = MealEntry(name: "Chicken & Rice", category: .lunch, source: .aiEstimate, items: [chicken, rice])

        context.insert(meal)
        try context.save()

        var fetched = try context.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.totalCalories ?? 0, 482, accuracy: 0.1)
        XCTAssertEqual(fetched.first?.category, .lunch)

        // Edit meal category & item quantity with proportional scaling
        meal.category = .dinner
        chicken.scaleNutrients(toNewQuantity: 300)
        try context.save()

        XCTAssertEqual(chicken.calories, 496, accuracy: 0.1)
        XCTAssertEqual(chicken.protein, 92, accuracy: 0.1)
        XCTAssertEqual(meal.totalCalories, 730, accuracy: 0.1)
        XCTAssertEqual(meal.category, .dinner)

        // Duplicate meal
        let duplicate = meal.duplicate(for: Date())
        context.insert(duplicate)
        try context.save()

        fetched = try context.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(fetched.count, 2)
        XCTAssertEqual(duplicate.items.count, 2)
        XCTAssertEqual(duplicate.totalCalories, meal.totalCalories, accuracy: 0.1)

        // Delete original meal (cascade removes its items)
        context.delete(meal)
        try context.save()

        fetched = try context.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(fetched.count, 1)
    }

    func testCustomFoodCreationAndServingCalculation() throws {
        let smoothie = CustomFood(
            name: "Homemade Protein Shake",
            brand: "Kitchen",
            servingSize: 350,
            servingUnit: "ml",
            calories: 320,
            protein: 32,
            carbs: 28,
            fat: 8,
            fiber: 5,
            sugar: 9
        )
        context.insert(smoothie)
        try context.save()

        let stored = try context.fetch(FetchDescriptor<CustomFood>())
        XCTAssertEqual(stored.count, 1)

        let entry = smoothie.toFoodItemEntry(servings: 1.5)
        XCTAssertEqual(entry.quantity, 525, accuracy: 0.1)
        XCTAssertEqual(entry.calories, 480, accuracy: 0.1)
        XCTAssertEqual(entry.protein, 48, accuracy: 0.1)
        XCTAssertEqual(entry.source, .customFood)
    }

    func testEditableScannedFoodProportionalRescale() {
        var draft = EditableScannedFood(
            name: "Avocado",
            quantity: 100,
            unit: "g",
            calories: 160,
            protein: 2,
            carbs: 8.5,
            fat: 14.7,
            fiber: 6.7,
            sugar: 0.7,
            source: .aiEstimate
        )
        draft.rescale(to: 50)
        XCTAssertEqual(draft.quantity, 50)
        XCTAssertEqual(draft.calories, 80, accuracy: 0.1)
        XCTAssertEqual(draft.fat, 7.4, accuracy: 0.1)
    }

    func testFoodDatabaseSearchByNameIngredientBrandAndCategory() {
        let db = FoodDatabaseService(bundle: Bundle(for: FoodDatabaseService.self))
        // Ensure bundled JSON loads cleanly in app bundle.
        XCTAssertGreaterThan(db.localFoods.count, 50)

        // Search by name
        let salmonResults = db.searchLocal(query: "salmon")
        XCTAssertTrue(salmonResults.contains(where: { $0.name.lowercased().contains("salmon") }))

        // Search by brand
        let brandResults = db.searchLocal(query: "Chipotle")
        XCTAssertFalse(brandResults.isEmpty)
        XCTAssertEqual(brandResults.first?.source, .usdaReference)

        // Search by ingredient
        let ingredientResults = db.searchLocal(query: "tamarind")
        XCTAssertTrue(ingredientResults.contains(where: { $0.name.contains("Pad Thai") }))

        // Category filter
        let drinkResults = db.searchLocal(query: "", category: "Drinks")
        XCTAssertFalse(drinkResults.isEmpty)
        XCTAssertTrue(drinkResults.allSatisfy { $0.category == "Drinks" })
    }
}
