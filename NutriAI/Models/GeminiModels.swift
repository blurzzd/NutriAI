import Foundation

// MARK: - Gemini Model Catalog

struct GeminiModelOption: Identifiable, Hashable, Codable {
    let id: String
    let displayName: String
    let summary: String
    let isRecommended: Bool

    init(id: String, displayName: String, summary: String, isRecommended: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.summary = summary
        self.isRecommended = isRecommended
    }
}

enum GeminiModelCatalog {
    static let defaultModelID = "gemini-2.5-flash"

    static let curatedModels: [GeminiModelOption] = [
        GeminiModelOption(
            id: "gemini-2.5-flash",
            displayName: "Gemini 2.5 Flash",
            summary: "Fast, accurate multimodal vision & structured nutrition output (Recommended).",
            isRecommended: true
        ),
        GeminiModelOption(
            id: "gemini-2.5-flash-lite",
            displayName: "Gemini 2.5 Flash-Lite",
            summary: "Lowest cost and latency for everyday meal photo scans."
        ),
        GeminiModelOption(
            id: "gemini-2.5-pro",
            displayName: "Gemini 2.5 Pro",
            summary: "Higher reasoning precision for complex multi-ingredient dishes."
        ),
        GeminiModelOption(
            id: "gemini-2.0-flash",
            displayName: "Gemini 2.0 Flash",
            summary: "Previous-generation fast multimodal model."
        )
    ]

    static func displayName(for modelID: String) -> String {
        if let match = curatedModels.first(where: { $0.id == modelID }) {
            return match.displayName
        }
        return modelID
    }
}

// MARK: - Connection Status

enum GeminiConnectionStatus: Equatable {
    case notConfigured
    case checking
    case connected(modelCount: Int, checkedAt: Date)
    case error(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var label: String {
        switch self {
        case .notConfigured: return "Not Configured"
        case .checking: return "Testing Connection…"
        case .connected: return "Connected"
        case .error: return "Connection Error"
        }
    }
}

// MARK: - Structured Nutrition Analysis Response

struct GeminiFoodAnalysisResponse: Codable, Equatable {
    let success: Bool
    let mealName: String
    let foods: [GeminiRecognizedFood]
    let total: GeminiNutritionTotals
    let overallConfidence: Double
    let requiresUserConfirmation: Bool
    let clarificationNeeded: String?

    enum CodingKeys: String, CodingKey {
        case success
        case mealName = "meal_name"
        case foods
        case total
        case overallConfidence = "overall_confidence"
        case requiresUserConfirmation = "requires_user_confirmation"
        case clarificationNeeded = "clarification_needed"
    }

    init(
        success: Bool,
        mealName: String,
        foods: [GeminiRecognizedFood],
        total: GeminiNutritionTotals,
        overallConfidence: Double,
        requiresUserConfirmation: Bool = true,
        clarificationNeeded: String? = nil
    ) {
        self.success = success
        self.mealName = mealName
        self.foods = foods
        self.total = total
        self.overallConfidence = min(max(overallConfidence, 0), 1)
        self.requiresUserConfirmation = requiresUserConfirmation
        self.clarificationNeeded = clarificationNeeded
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.success = try container.decodeIfPresent(Bool.self, forKey: .success) ?? false
        self.mealName = try container.decodeIfPresent(String.self, forKey: .mealName)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Scanned Meal"
        self.foods = try container.decodeIfPresent([GeminiRecognizedFood].self, forKey: .foods) ?? []
        let decodedTotal = try container.decodeIfPresent(GeminiNutritionTotals.self, forKey: .total)
        let computedTotal = GeminiNutritionTotals.sum(of: self.foods)
        // Always ensure totals stay mathematically consistent with the individual items.
        self.total = self.foods.isEmpty ? (decodedTotal ?? computedTotal) : computedTotal
        let rawConfidence = try container.decodeIfPresent(Double.self, forKey: .overallConfidence)
            ?? (self.foods.isEmpty ? 0 : self.foods.map(\.confidence).reduce(0, +) / Double(self.foods.count))
        self.overallConfidence = min(max(rawConfidence, 0), 1)
        self.requiresUserConfirmation = try container.decodeIfPresent(Bool.self, forKey: .requiresUserConfirmation) ?? true
        self.clarificationNeeded = try container.decodeIfPresent(String.self, forKey: .clarificationNeeded)
    }
}

struct GeminiRecognizedFood: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let servingDescription: String?
    let quantity: Double
    let unit: String
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let fiber: Double
    let sugar: Double
    let sodiumMg: Double
    let saturatedFat: Double
    let preparationMethod: String?
    let ingredients: [String]
    let confidence: Double
    let notes: String

    enum CodingKeys: String, CodingKey {
        case name
        case servingDescription = "serving_size"
        case quantity
        case unit
        case calories
        case protein
        case carbs
        case fat
        case fiber
        case sugar
        case sodiumMg = "sodium_mg"
        case saturatedFat = "saturated_fat"
        case preparationMethod = "preparation_method"
        case ingredients
        case confidence
        case notes
    }

    init(
        id: UUID = UUID(),
        name: String,
        servingDescription: String? = nil,
        quantity: Double,
        unit: String,
        calories: Double,
        protein: Double,
        carbs: Double,
        fat: Double,
        fiber: Double = 0,
        sugar: Double = 0,
        sodiumMg: Double = 0,
        saturatedFat: Double = 0,
        preparationMethod: String? = nil,
        ingredients: [String] = [],
        confidence: Double = 0.75,
        notes: String = ""
    ) {
        self.id = id
        self.name = name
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
        self.confidence = min(max(confidence, 0), 1)
        self.notes = notes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.name = try container.decode(String.self, forKey: .name).trimmingCharacters(in: .whitespacesAndNewlines)
        self.servingDescription = try container.decodeIfPresent(String.self, forKey: .servingDescription)
        self.quantity = max(0, try container.decodeIfPresent(Double.self, forKey: .quantity) ?? 1)
        self.unit = try container.decodeIfPresent(String.self, forKey: .unit) ?? "serving"
        self.calories = max(0, try container.decodeIfPresent(Double.self, forKey: .calories) ?? 0)
        self.protein = max(0, try container.decodeIfPresent(Double.self, forKey: .protein) ?? 0)
        self.carbs = max(0, try container.decodeIfPresent(Double.self, forKey: .carbs) ?? 0)
        self.fat = max(0, try container.decodeIfPresent(Double.self, forKey: .fat) ?? 0)
        self.fiber = max(0, try container.decodeIfPresent(Double.self, forKey: .fiber) ?? 0)
        self.sugar = max(0, try container.decodeIfPresent(Double.self, forKey: .sugar) ?? 0)
        self.sodiumMg = max(0, try container.decodeIfPresent(Double.self, forKey: .sodiumMg) ?? 0)
        self.saturatedFat = max(0, try container.decodeIfPresent(Double.self, forKey: .saturatedFat) ?? 0)
        self.preparationMethod = try container.decodeIfPresent(String.self, forKey: .preparationMethod)
        self.ingredients = try container.decodeIfPresent([String].self, forKey: .ingredients) ?? []
        self.confidence = min(max(try container.decodeIfPresent(Double.self, forKey: .confidence) ?? 0.7, 0), 1)
        self.notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
    }
}

struct GeminiNutritionTotals: Codable, Equatable {
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let fiber: Double
    let sugar: Double
    let sodiumMg: Double
    let saturatedFat: Double

    enum CodingKeys: String, CodingKey {
        case calories
        case protein
        case carbs
        case fat
        case fiber
        case sugar
        case sodiumMg = "sodium_mg"
        case saturatedFat = "saturated_fat"
    }

    init(
        calories: Double = 0,
        protein: Double = 0,
        carbs: Double = 0,
        fat: Double = 0,
        fiber: Double = 0,
        sugar: Double = 0,
        sodiumMg: Double = 0,
        saturatedFat: Double = 0
    ) {
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.sodiumMg = sodiumMg
        self.saturatedFat = saturatedFat
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.calories = max(0, try container.decodeIfPresent(Double.self, forKey: .calories) ?? 0)
        self.protein = max(0, try container.decodeIfPresent(Double.self, forKey: .protein) ?? 0)
        self.carbs = max(0, try container.decodeIfPresent(Double.self, forKey: .carbs) ?? 0)
        self.fat = max(0, try container.decodeIfPresent(Double.self, forKey: .fat) ?? 0)
        self.fiber = max(0, try container.decodeIfPresent(Double.self, forKey: .fiber) ?? 0)
        self.sugar = max(0, try container.decodeIfPresent(Double.self, forKey: .sugar) ?? 0)
        self.sodiumMg = max(0, try container.decodeIfPresent(Double.self, forKey: .sodiumMg) ?? 0)
        self.saturatedFat = max(0, try container.decodeIfPresent(Double.self, forKey: .saturatedFat) ?? 0)
    }

    static func sum(of foods: [GeminiRecognizedFood]) -> GeminiNutritionTotals {
        GeminiNutritionTotals(
            calories: foods.reduce(0) { $0 + $1.calories }.rounded(toPlaces: 1),
            protein: foods.reduce(0) { $0 + $1.protein }.rounded(toPlaces: 1),
            carbs: foods.reduce(0) { $0 + $1.carbs }.rounded(toPlaces: 1),
            fat: foods.reduce(0) { $0 + $1.fat }.rounded(toPlaces: 1),
            fiber: foods.reduce(0) { $0 + $1.fiber }.rounded(toPlaces: 1),
            sugar: foods.reduce(0) { $0 + $1.sugar }.rounded(toPlaces: 1),
            sodiumMg: foods.reduce(0) { $0 + $1.sodiumMg }.rounded(toPlaces: 1),
            saturatedFat: foods.reduce(0) { $0 + $1.saturatedFat }.rounded(toPlaces: 1)
        )
    }
}

// MARK: - Editable Draft Food for Review Screen

struct EditableScannedFood: Identifiable, Equatable {
    var id: UUID
    var name: String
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
    var preparationMethod: String
    var ingredients: [String]
    var confidence: Double?
    var notes: String
    var source: NutritionDataSource

    init(from recognized: GeminiRecognizedFood) {
        self.id = recognized.id
        self.name = recognized.name
        self.servingDescription = recognized.servingDescription ?? "\(recognized.quantity.cleanString) \(recognized.unit)"
        self.quantity = recognized.quantity
        self.unit = recognized.unit
        self.calories = recognized.calories
        self.protein = recognized.protein
        self.carbs = recognized.carbs
        self.fat = recognized.fat
        self.fiber = recognized.fiber
        self.sugar = recognized.sugar
        self.sodiumMg = recognized.sodiumMg
        self.saturatedFat = recognized.saturatedFat
        self.preparationMethod = recognized.preparationMethod ?? ""
        self.ingredients = recognized.ingredients
        self.confidence = recognized.confidence
        self.notes = recognized.notes
        self.source = .aiEstimate
    }

    init(
        id: UUID = UUID(),
        name: String = "",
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
        preparationMethod: String = "",
        ingredients: [String] = [],
        confidence: Double? = nil,
        notes: String = "",
        source: NutritionDataSource = .manual
    ) {
        self.id = id
        self.name = name
        self.servingDescription = servingDescription
        self.quantity = quantity
        self.unit = unit
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.sodiumMg = sodiumMg
        self.saturatedFat = saturatedFat
        self.preparationMethod = preparationMethod
        self.ingredients = ingredients
        self.confidence = confidence
        self.notes = notes
        self.source = source
    }

    mutating func rescale(to newQuantity: Double) {
        let clamped = max(0, newQuantity)
        guard quantity > 0 else {
            quantity = clamped
            return
        }
        let ratio = clamped / quantity
        quantity = clamped
        calories = (calories * ratio).rounded(toPlaces: 1)
        protein = (protein * ratio).rounded(toPlaces: 1)
        carbs = (carbs * ratio).rounded(toPlaces: 1)
        fat = (fat * ratio).rounded(toPlaces: 1)
        fiber = (fiber * ratio).rounded(toPlaces: 1)
        sugar = (sugar * ratio).rounded(toPlaces: 1)
        sodiumMg = (sodiumMg * ratio).rounded(toPlaces: 1)
        saturatedFat = (saturatedFat * ratio).rounded(toPlaces: 1)
    }

    func toFoodItemEntry() -> FoodItemEntry {
        FoodItemEntry(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Unnamed Food" : name,
            servingDescription: servingDescription.isEmpty ? "\(quantity.cleanString) \(unit)" : servingDescription,
            quantity: quantity,
            unit: unit,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat,
            fiber: fiber,
            sugar: sugar,
            sodiumMg: sodiumMg,
            saturatedFat: saturatedFat,
            preparationMethod: preparationMethod.isEmpty ? nil : preparationMethod,
            ingredients: ingredients,
            confidence: confidence,
            notes: notes,
            source: source
        )
    }
}

// MARK: - Service Errors

enum GeminiServiceError: LocalizedError, Equatable {
    case missingAPIKey
    case invalidAPIKey
    case rateLimited(retryAfterSeconds: Int?)
    case networkError(String)
    case serverError(statusCode: Int, message: String)
    case malformedResponse(String)
    case unclearImage(reason: String)
    case imageEncodingFailed

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "No Gemini API key is configured. Add your personal key in Settings → Gemini AI."
        case .invalidAPIKey:
            return "Your Gemini API key was rejected by Google. Check that the key is active in Google AI Studio and try again."
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "Gemini API rate limit reached. Please wait \(seconds) seconds and try again."
            }
            return "Gemini API rate limit or quota reached. Wait a moment or check your Google AI Studio quota."
        case .networkError(let detail):
            return "Network connection failed: \(detail)"
        case .serverError(let code, let message):
            return "Gemini API returned HTTP \(code): \(message)"
        case .malformedResponse(let detail):
            return "Could not parse a valid nutritional breakdown from Gemini (\(detail)). You can retry or log this meal manually."
        case .unclearImage(let reason):
            return reason.isEmpty
                ? "The photo was too unclear to identify food reliably. Try retaking in better lighting or enter the meal manually."
                : reason
        case .imageEncodingFailed:
            return "Failed to prepare the photograph for analysis."
        }
    }

    var isRetryable: Bool {
        switch self {
        case .rateLimited, .networkError, .serverError, .malformedResponse:
            return true
        case .missingAPIKey, .invalidAPIKey, .unclearImage, .imageEncodingFailed:
            return false
        }
    }
}
