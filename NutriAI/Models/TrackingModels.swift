import Foundation
import SwiftData

@Model
final class WaterEntry {
    var id: UUID
    /// Always stored internally in milliliters (ml) for clean metric/imperial conversion.
    var amountMl: Double
    var timestamp: Date
    var label: String

    init(
        id: UUID = UUID(),
        amountMl: Double,
        timestamp: Date = Date(),
        label: String = "Water"
    ) {
        self.id = id
        self.amountMl = max(0, amountMl)
        self.timestamp = timestamp
        self.label = label
    }
}

@Model
final class WeightEntry {
    var id: UUID
    /// Always stored internally in kilograms (kg) for clean metric/imperial conversion.
    var weightKg: Double
    var timestamp: Date
    var note: String

    init(
        id: UUID = UUID(),
        weightKg: Double,
        timestamp: Date = Date(),
        note: String = ""
    ) {
        self.id = id
        self.weightKg = max(1, weightKg)
        self.timestamp = timestamp
        self.note = note
    }
}
