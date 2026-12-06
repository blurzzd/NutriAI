import Foundation
import SwiftData
import SwiftUI

enum AppTab: Int, Hashable {
    case dashboard = 0
    case diary = 1
    case progress = 2
    case settings = 3
}

/// Central observable app coordinator for Gemini BYOK status, navigation state, and shared native services.
@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .dashboard
    @Published var selectedDate: Date = Date()
    @Published var isShowingScanner: Bool = false
    @Published var scannerCategory: MealCategory = MealCategory.suggestedForCurrentTime()
    @Published var isShowingQuickSearch: Bool = false
    @Published var isShowingManualEntry: Bool = false
    @Published var quickEntryCategory: MealCategory = MealCategory.suggestedForCurrentTime()

    @Published private(set) var hasStoredAPIKey: Bool = false
    @Published var geminiStatus: GeminiConnectionStatus = .notConfigured
    @Published var availableModels: [GeminiModelOption] = GeminiModelCatalog.curatedModels
    @Published var lastGeminiError: String?

    let keychain: KeychainStoring
    let geminiService: GeminiService
    let foodDatabase: FoodDatabaseService
    let imageStorage: ImageStorageService
    let healthKit: HealthKitService

    init(
        keychain: KeychainStoring = KeychainService.shared,
        geminiService: GeminiService? = nil,
        foodDatabase: FoodDatabaseService = .shared,
        imageStorage: ImageStorageService = .shared,
        healthKit: HealthKitService = .shared
    ) {
        self.keychain = keychain
        self.geminiService = geminiService ?? GeminiService(keychain: keychain)
        self.foodDatabase = foodDatabase
        self.imageStorage = imageStorage
        self.healthKit = healthKit
        refreshAPIKeyStatus()
    }

    func refreshAPIKeyStatus() {
        let exists = keychain.hasAPIKey()
        hasStoredAPIKey = exists
        if !exists {
            geminiStatus = .notConfigured
            lastGeminiError = nil
        } else if case .notConfigured = geminiStatus {
            geminiStatus = .connected(modelCount: availableModels.count, checkedAt: Date())
        }
    }

    /// Validates a user-supplied Gemini API key against Google's API and stores it in Keychain only on success.
    func validateAndSaveAPIKey(_ rawKey: String) async -> Result<[GeminiModelOption], GeminiServiceError> {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let err = GeminiServiceError.missingAPIKey
            lastGeminiError = err.localizedDescription
            geminiStatus = .error(err.localizedDescription)
            return .failure(err)
        }

        geminiStatus = .checking
        lastGeminiError = nil

        do {
            let models = try await geminiService.validateAPIKey(trimmed)
            try keychain.saveAPIKey(trimmed)
            availableModels = models.isEmpty ? GeminiModelCatalog.curatedModels : models
            hasStoredAPIKey = true
            geminiStatus = .connected(modelCount: availableModels.count, checkedAt: Date())
            return .success(availableModels)
        } catch let serviceError as GeminiServiceError {
            lastGeminiError = serviceError.localizedDescription
            geminiStatus = .error(serviceError.localizedDescription)
            return .failure(serviceError)
        } catch {
            let wrapped = GeminiServiceError.networkError(error.localizedDescription)
            lastGeminiError = wrapped.localizedDescription
            geminiStatus = .error(wrapped.localizedDescription)
            return .failure(wrapped)
        }
    }

    func testConnection(selectedModel: String) async {
        guard keychain.hasAPIKey() else {
            hasStoredAPIKey = false
            geminiStatus = .notConfigured
            lastGeminiError = GeminiServiceError.missingAPIKey.localizedDescription
            return
        }

        geminiStatus = .checking
        lastGeminiError = nil

        do {
            let models = try await geminiService.testStoredConnection(selectedModel: selectedModel)
            availableModels = models.isEmpty ? GeminiModelCatalog.curatedModels : models
            hasStoredAPIKey = true
            geminiStatus = .connected(modelCount: availableModels.count, checkedAt: Date())
        } catch let serviceError as GeminiServiceError {
            lastGeminiError = serviceError.localizedDescription
            geminiStatus = .error(serviceError.localizedDescription)
        } catch {
            lastGeminiError = error.localizedDescription
            geminiStatus = .error(error.localizedDescription)
        }
    }

    func removeAPIKey() {
        try? keychain.deleteAPIKey()
        hasStoredAPIKey = false
        geminiStatus = .notConfigured
        lastGeminiError = nil
        availableModels = GeminiModelCatalog.curatedModels
    }

    func openScanner(category: MealCategory? = nil) {
        scannerCategory = category ?? MealCategory.suggestedForCurrentTime()
        isShowingScanner = true
    }

    func openFoodSearch(category: MealCategory? = nil) {
        quickEntryCategory = category ?? MealCategory.suggestedForCurrentTime()
        isShowingQuickSearch = true
    }

    func openManualEntry(category: MealCategory? = nil) {
        quickEntryCategory = category ?? MealCategory.suggestedForCurrentTime()
        isShowingManualEntry = true
    }

    /// Ensures exactly one NutritionProfile record exists in SwiftData.
    @discardableResult
    func ensureProfile(in context: ModelContext) -> NutritionProfile {
        let descriptor = FetchDescriptor<NutritionProfile>()
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let profile = NutritionProfile()
        context.insert(profile)
        try? context.save()
        return profile
    }

    func deleteMeal(_ meal: MealEntry, in context: ModelContext) {
        if let filename = meal.photoFilename {
            imageStorage.deleteMealPhoto(filename: filename)
        }
        context.delete(meal)
        try? context.save()
    }

    func deleteAllFoodHistory(in context: ModelContext) {
        let meals = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        for meal in meals {
            context.delete(meal)
        }
        imageStorage.deleteAllMealPhotos()
        try? context.save()
    }

    func deleteAllStoredPhotos(in context: ModelContext) {
        let meals = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        for meal in meals where meal.photoFilename != nil {
            meal.photoFilename = nil
        }
        imageStorage.deleteAllMealPhotos()
        try? context.save()
    }

    func resetAllApplicationData(in context: ModelContext, removeKey: Bool = true) {
        deleteAllFoodHistory(in: context)

        let customFoods = (try? context.fetch(FetchDescriptor<CustomFood>())) ?? []
        for item in customFoods { context.delete(item) }

        let water = (try? context.fetch(FetchDescriptor<WaterEntry>())) ?? []
        for item in water { context.delete(item) }

        let weights = (try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []
        for item in weights { context.delete(item) }

        let profiles = (try? context.fetch(FetchDescriptor<NutritionProfile>())) ?? []
        for profile in profiles { context.delete(profile) }

        if removeKey {
            removeAPIKey()
        }

        let fresh = NutritionProfile()
        context.insert(fresh)
        try? context.save()
        selectedDate = Date()
        selectedTab = .dashboard
    }
}
