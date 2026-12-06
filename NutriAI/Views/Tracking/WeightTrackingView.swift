import Charts
import SwiftData
import SwiftUI

struct WeightTrackingView: View {
    enum TimeRange: String, CaseIterable {
        case week = "7D"
        case month = "30D"
        case quarter = "90D"
        case all = "All"

        var days: Int? {
            switch self {
            case .week: return 7
            case .month: return 30
            case .quarter: return 90
            case .all: return nil
            }
        }
    }

    @Environment(\.modelContext) private var modelContext
    @Bindable var profile: NutritionProfile
    @Query(sort: \WeightEntry.timestamp, order: .forward) private var allWeights: [WeightEntry]

    @State private var selectedRange: TimeRange = .month
    @State private var isShowingAddSheet = false
    @State private var entryToEdit: WeightEntry?

    private var stats: NutritionCalculator.WeightProgressStats {
        NutritionCalculator.weightStats(entries: allWeights, targetWeightKg: profile.targetWeightKg)
    }

    private var chartEntries: [WeightEntry] {
        guard let days = selectedRange.days else { return allWeights }
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return allWeights.filter { $0.timestamp >= cutoff }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Summary Stats Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    weightStatTile(
                        title: "Current",
                        value: stats.currentWeightKg.map { NutritionCalculator.formatWeight($0, unitSystem: profile.unitSystem) } ?? "—",
                        accent: NutriTheme.primary
                    )
                    weightStatTile(
                        title: "Target",
                        value: NutritionCalculator.formatWeight(stats.targetWeightKg, unitSystem: profile.unitSystem),
                        accent: NutriTheme.proteinColor
                    )
                    weightStatTile(
                        title: "Starting",
                        value: stats.startingWeightKg.map { NutritionCalculator.formatWeight($0, unitSystem: profile.unitSystem) } ?? "—",
                        accent: .secondary
                    )
                    weightStatTile(
                        title: "Total Change",
                        value: formattedDelta(stats.totalChangeKg),
                        accent: NutriTheme.carbsColor
                    )
                }

                // Weekly Trend Banner
                NutriCard(padding: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Weekly Trend")
                                .font(.subheadline.weight(.semibold))
                            Text(stats.weeklyTrendKg == nil
                                 ? "Log at least 2 entries on different days to calculate trend."
                                 : "Calculated strictly from your recorded entries.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(stats.weeklyTrendKg.map { "\(formattedDelta($0)) / wk" } ?? "—")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NutriTheme.primary)
                            .monospacedDigit()
                    }
                }

                Button {
                    isShowingAddSheet = true
                } label: {
                    Label("Log Weight Entry", systemImage: "plus.circle.fill")
                }
                .buttonStyle(NutriPrimaryButtonStyle())

                // Historical Weight Graph
                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Weight Progression")
                                .font(.headline.weight(.semibold))
                            Spacer()
                            Picker("Range", selection: $selectedRange) {
                                ForEach(TimeRange.allCases, id: \.self) { range in
                                    Text(range.rawValue).tag(range)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 190)
                        }

                        if chartEntries.isEmpty {
                            Text("No weight entries recorded in this range.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 140)
                        } else {
                            let targetDisplay = displayValue(profile.targetWeightKg)
                            Chart {
                                ForEach(chartEntries) { entry in
                                    LineMark(
                                        x: .value("Date", entry.timestamp),
                                        y: .value("Weight", displayValue(entry.weightKg))
                                    )
                                    .foregroundStyle(NutriTheme.primary)
                                    .lineStyle(StrokeStyle(lineWidth: 2.5))

                                    PointMark(
                                        x: .value("Date", entry.timestamp),
                                        y: .value("Weight", displayValue(entry.weightKg))
                                    )
                                    .foregroundStyle(NutriTheme.primary)
                                }

                                RuleMark(y: .value("Target", targetDisplay))
                                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                                    .foregroundStyle(NutriTheme.proteinColor)
                                    .annotation(position: .top, alignment: .trailing) {
                                        Text("Target \(targetDisplay.cleanString) \(profile.unitSystem.weightUnit)")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(NutriTheme.proteinColor)
                                    }
                            }
                            .chartYScale(domain: .automatic(includesZero: false))
                            .frame(height: 210)
                        }
                    }
                }

                // Weight History List
                NutriCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Recorded History (\(allWeights.count))")
                            .font(.headline.weight(.semibold))

                        if allWeights.isEmpty {
                            Text("Add your current weight to begin tracking trends locally.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(allWeights.reversed()) { entry in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(NutritionCalculator.formatWeight(entry.weightKg, unitSystem: profile.unitSystem))
                                            .font(.subheadline.weight(.bold))
                                            .monospacedDigit()
                                        Text(entry.timestamp.formatted(date: .abbreviated, time: .shortened) + (entry.note.isEmpty ? "" : " · \(entry.note)"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        entryToEdit = entry
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.subheadline)
                                            .foregroundStyle(NutriTheme.primary)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.trailing, 8)

                                    Button(role: .destructive) {
                                        modelContext.delete(entry)
                                        try? modelContext.save()
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.subheadline)
                                            .foregroundStyle(NutriTheme.dangerColor)
                                    }
                                    .buttonStyle(.plain)
                                }
                                if entry.id != allWeights.first?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(NutriTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingAddSheet) {
            WeightEntryFormSheet(profile: profile, existingEntry: nil)
        }
        .sheet(item: $entryToEdit) { entry in
            WeightEntryFormSheet(profile: profile, existingEntry: entry)
        }
    }

    private func weightStatTile(title: String, value: String, accent: Color) -> some View {
        NutriCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func displayValue(_ kg: Double) -> Double {
        profile.unitSystem == .metric ? kg.rounded(toPlaces: 1) : NutritionCalculator.kgToPounds(kg)
    }

    private func formattedDelta(_ deltaKg: Double?) -> String {
        guard let deltaKg else { return "—" }
        let val = profile.unitSystem == .metric ? deltaKg : (deltaKg * NutritionCalculator.poundsPerKg).rounded(toPlaces: 1)
        let prefix = val > 0 ? "+" : ""
        return String(format: "%@%.1f %@", prefix, val, profile.unitSystem.weightUnit)
    }
}

struct WeightEntryFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var profile: NutritionProfile
    let existingEntry: WeightEntry?

    @State private var weightDisplay: Double = 70.0
    @State private var date: Date = Date()
    @State private var note: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Weight Measurement") {
                    HStack {
                        Text("Weight (\(profile.unitSystem.weightUnit))")
                        Spacer()
                        TextField("0.0", value: $weightDisplay, format: .number.precision(.fractionLength(1)))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                    DatePicker("Date & Time", selection: $date, in: ...Date())
                    TextField("Optional note (e.g., morning weigh-in)", text: $note)
                }
            }
            .navigationTitle(existingEntry == nil ? "Log Weight" : "Edit Weight")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let existing = existingEntry {
                    weightDisplay = profile.unitSystem == .metric
                        ? existing.weightKg
                        : NutritionCalculator.kgToPounds(existing.weightKg)
                    date = existing.timestamp
                    note = existing.note
                } else {
                    weightDisplay = profile.unitSystem == .metric
                        ? profile.currentWeightKg
                        : NutritionCalculator.kgToPounds(profile.currentWeightKg)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let kg = profile.unitSystem == .metric
                            ? weightDisplay
                            : NutritionCalculator.poundsToKg(weightDisplay)
                        if let existing = existingEntry {
                            existing.weightKg = max(1, kg)
                            existing.timestamp = date
                            existing.note = note
                        } else {
                            let newEntry = WeightEntry(weightKg: max(1, kg), timestamp: date, note: note)
                            modelContext.insert(newEntry)
                            profile.currentWeightKg = max(1, kg)
                        }
                        try? modelContext.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
