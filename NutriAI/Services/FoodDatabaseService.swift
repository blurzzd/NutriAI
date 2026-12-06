import Foundation

/// Represents a food entry from the local curated USDA reference database or Open Food Facts.
struct DatabaseFoodItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let brand: String?
    let category: String
    let ingredients: [String]
    let servingSize: Double
    let servingUnit: String
    let servingDescription: String
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let fiber: Double
    let sugar: Double
    let sodiumMg: Double
    let saturatedFat: Double
    let source: NutritionDataSource

    enum CodingKeys: String, CodingKey {
        case id, name, brand, category, ingredients
        case servingSize = "serving_size"
        case servingUnit = "serving_unit"
        case servingDescription = "serving_description"
        case calories, protein, carbs, fat, fiber, sugar
        case sodiumMg = "sodium_mg"
        case saturatedFat = "saturated_fat"
        case source
    }

    init(
        id: String,
        name: String,
        brand: String? = nil,
        category: String = "General",
        ingredients: [String] = [],
        servingSize: Double,
        servingUnit: String,
        servingDescription: String,
        calories: Double,
        protein: Double,
        carbs: Double,
        fat: Double,
        fiber: Double = 0,
        sugar: Double = 0,
        sodiumMg: Double = 0,
        saturatedFat: Double = 0,
        source: NutritionDataSource = .usdaReference
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.category = category
        self.ingredients = ingredients
        self.servingSize = servingSize
        self.servingUnit = servingUnit
        self.servingDescription = servingDescription
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.sodiumMg = sodiumMg
        self.saturatedFat = saturatedFat
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        brand = try c.decodeIfPresent(String.self, forKey: .brand)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "General"
        ingredients = try c.decodeIfPresent([String].self, forKey: .ingredients) ?? []
        servingSize = try c.decode(Double.self, forKey: .servingSize)
        servingUnit = try c.decode(String.self, forKey: .servingUnit)
        servingDescription = try c.decode(String.self, forKey: .servingDescription)
        calories = try c.decode(Double.self, forKey: .calories)
        protein = try c.decode(Double.self, forKey: .protein)
        carbs = try c.decode(Double.self, forKey: .carbs)
        fat = try c.decode(Double.self, forKey: .fat)
        fiber = try c.decodeIfPresent(Double.self, forKey: .fiber) ?? 0
        sugar = try c.decodeIfPresent(Double.self, forKey: .sugar) ?? 0
        sodiumMg = try c.decodeIfPresent(Double.self, forKey: .sodiumMg) ?? 0
        saturatedFat = try c.decodeIfPresent(Double.self, forKey: .saturatedFat) ?? 0
        source = try c.decodeIfPresent(NutritionDataSource.self, forKey: .source) ?? .usdaReference
    }

    func toFoodItemEntry(servings: Double = 1.0) -> FoodItemEntry {
        let factor = max(0, servings)
        return FoodItemEntry(
            name: name,
            brand: brand,
            servingDescription: servingDescription,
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
            ingredients: ingredients,
            notes: "Source: \(source.badgeLabel)",
            source: source
        )
    }
}

/// Manages local curated USDA reference food search and optional live Open Food Facts public search.
final class FoodDatabaseService {
    static let shared = FoodDatabaseService()

    private let session: URLSession
    private(set) var localFoods: [DatabaseFoodItem]

    init(bundle: Bundle = .main, session: URLSession = .shared) {
        self.session = session
        self.localFoods = Self.loadBundledFoods(from: bundle)
    }

    init(foods: [DatabaseFoodItem], session: URLSession = .shared) {
        self.session = session
        self.localFoods = foods
    }

    private static func loadBundledFoods(from bundle: Bundle) -> [DatabaseFoodItem] {
        guard let url = bundle.url(forResource: "foods_database", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([DatabaseFoodItem].self, from: data) else {
            return []
        }
        return decoded
    }

    /// Searches local curated database by name, brand, ingredient, or category.
    func searchLocal(query: String, category: String? = nil) -> [DatabaseFoodItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base: [DatabaseFoodItem]
        if let cat = category, !cat.isEmpty, cat != "All" {
            base = localFoods.filter { $0.category.caseInsensitiveCompare(cat) == .orderedSame }
        } else {
            base = localFoods
        }

        guard !trimmed.isEmpty else { return base }

        let tokens = trimmed.split(separator: " ").map(String.init)
        return base.filter { food in
            let haystack = [
                food.name,
                food.brand ?? "",
                food.category,
                food.ingredients.joined(separator: " ")
            ].joined(separator: " ").lowercased()

            return tokens.allSatisfy { haystack.contains($0) }
        }
        .sorted { lhs, rhs in
            let lStarts = lhs.name.lowercased().hasPrefix(trimmed)
            let rStarts = rhs.name.lowercased().hasPrefix(trimmed)
            if lStarts != rStarts { return lStarts }
            return lhs.name < rhs.name
        }
    }

    var availableCategories: [String] {
        let unique = Set(localFoods.map(\.category))
        return ["All"] + unique.sorted()
    }

    /// Optional public search against Open Food Facts (no API key required; real product data only).
    func searchOpenFoodFacts(query: String) async throws -> [DatabaseFoodItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        var components = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        components.queryItems = [
            URLQueryItem(name: "search_terms", value: trimmed),
            URLQueryItem(name: "search_simple", value: "1"),
            URLQueryItem(name: "action", value: "process"),
            URLQueryItem(name: "json", value: "1"),
            URLQueryItem(name: "page_size", value: "15"),
            URLQueryItem(name: "fields", value: "code,product_name,brands,serving_size,nutriments,ingredients_text")
        ]

        guard let url = components.url else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("NutriAI-iOS/1.0 (Local-First Nutrition Tracker)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return []
        }

        let decoded = try JSONDecoder().decode(OFFSearchResponse.self, from: data)
        return decoded.products.compactMap { product -> DatabaseFoodItem? in
            guard let rawName = product.productName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawName.isEmpty,
                  let kcal = product.nutriments?.energyKcal100g,
                  kcal >= 0 else {
                return nil
            }
            let ingredients = (product.ingredientsText ?? "")
                .split(separator: ",")
                .prefix(8)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            return DatabaseFoodItem(
                id: "off-\(product.code ?? UUID().uuidString)",
                name: rawName,
                brand: product.brands?.split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) },
                category: "Packaged",
                ingredients: ingredients,
                servingSize: 100,
                servingUnit: "g",
                servingDescription: "100 g (per label)",
                calories: kcal.rounded(toPlaces: 1),
                protein: (product.nutriments?.proteins100g ?? 0).rounded(toPlaces: 1),
                carbs: (product.nutriments?.carbohydrates100g ?? 0).rounded(toPlaces: 1),
                fat: (product.nutriments?.fat100g ?? 0).rounded(toPlaces: 1),
                fiber: (product.nutriments?.fiber100g ?? 0).rounded(toPlaces: 1),
                sugar: (product.nutriments?.sugars100g ?? 0).rounded(toPlaces: 1),
                sodiumMg: ((product.nutriments?.sodium100g ?? 0) * 1000.0).rounded(toPlaces: 1),
                saturatedFat: (product.nutriments?.saturatedFat100g ?? 0).rounded(toPlaces: 1),
                source: .openFoodFacts
            )
        }
    }
}

private struct OFFSearchResponse: Decodable {
    let products: [OFFProduct]
}

private struct OFFProduct: Decodable {
    let code: String?
    let productName: String?
    let brands: String?
    let servingSize: String?
    let ingredientsText: String?
    let nutriments: OFFNutriments?

    enum CodingKeys: String, CodingKey {
        case code
        case productName = "product_name"
        case brands
        case servingSize = "serving_size"
        case ingredientsText = "ingredients_text"
        case nutriments
    }
}

private struct OFFNutriments: Decodable {
    let energyKcal100g: Double?
    let proteins100g: Double?
    let carbohydrates100g: Double?
    let fat100g: Double?
    let fiber100g: Double?
    let sugars100g: Double?
    let sodium100g: Double?
    let saturatedFat100g: Double?

    enum CodingKeys: String, CodingKey {
        case energyKcal100g = "energy-kcal_100g"
        case proteins100g = "proteins_100g"
        case carbohydrates100g = "carbohydrates_100g"
        case fat100g = "fat_100g"
        case fiber100g = "fiber_100g"
        case sugars100g = "sugars_100g"
        case sodium100g = "sodium_100g"
        case saturatedFat100g = "saturated-fat_100g"
    }
}
