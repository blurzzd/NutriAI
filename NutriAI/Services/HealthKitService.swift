import Foundation
import HealthKit

/// Optional Apple Health (HealthKit) integration for reading active energy burned and latest body mass.
/// Gracefully handles unavailability (Simulator, unsupported devices, or sideloaded builds without HealthKit entitlement).
@MainActor
final class HealthKitService: ObservableObject {
    static let shared = HealthKitService()

    @Published private(set) var isAvailable: Bool = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var isAuthorized: Bool = false
    @Published private(set) var todayActiveCalories: Double?
    @Published private(set) var latestHealthWeightKg: Double?
    @Published private(set) var statusMessage: String?

    private let store: HKHealthStore? = HKHealthStore.isHealthDataAvailable() ? HKHealthStore() : nil

    func requestAuthorization() async -> Bool {
        guard let store, HKHealthStore.isHealthDataAvailable() else {
            statusMessage = "Apple Health is not available on this device."
            isAuthorized = false
            return false
        }

        var readTypes = Set<HKObjectType>()
        if let activeEnergy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
            readTypes.insert(activeEnergy)
        }
        if let bodyMass = HKObjectType.quantityType(forIdentifier: .bodyMass) {
            readTypes.insert(bodyMass)
        }

        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            isAuthorized = true
            statusMessage = "Connected to Apple Health (read-only)."
            await refreshTodayMetrics()
            return true
        } catch {
            isAuthorized = false
            statusMessage = "Apple Health access unavailable: \(error.localizedDescription)"
            return false
        }
    }

    func refreshTodayMetrics() async {
        guard let store, isAuthorized else { return }
        async let energy = fetchTodayActiveCalories(store: store)
        async let weight = fetchLatestWeightKg(store: store)
        self.todayActiveCalories = await energy
        self.latestHealthWeightKg = await weight
    }

    private func fetchTodayActiveCalories(store: HKHealthStore) async -> Double? {
        guard let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else { return nil }
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: Date(), options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: energyType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, _ in
                let kcal = statistics?.sumQuantity()?.doubleValue(for: .kilocalorie())
                continuation.resume(returning: kcal?.rounded())
            }
            store.execute(query)
        }
    }

    private func fetchLatestWeightKg(store: HKHealthStore) async -> Double? {
        guard let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: weightType,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                guard let sample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                continuation.resume(returning: kg.rounded(toPlaces: 1))
            }
            store.execute(query)
        }
    }
}
