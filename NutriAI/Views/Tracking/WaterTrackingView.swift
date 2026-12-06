import Charts
import SwiftData
import SwiftUI

struct WaterTrackingView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @Query(sort: \WaterEntry.timestamp, order: .reverse) private var allWater: [WaterEntry]

    @State private var customAmountText: String = ""
    @State private var isEditingGoal: Bool = false

    private var dayEntries: [WaterEntry] {
        allWater.filter { Calendar.current.isDate($0.timestamp, inSameDayAs: appState.selectedDate) }
    }

    private var todayTotalMl: Double {
        dayEntries.reduce(0) { $0 + $1.amountMl }
    }

    private var progress: Double {
        profile.dailyWaterGoalMl > 0 ? todayTotalMl / profile.dailyWaterGoalMl : 0
    }

    private var last7DaysData: [(date: Date, totalMl: Double)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let sum = allWater
                .filter { cal.isDate($0.timestamp, inSameDayAs: day) }
                .reduce(0) { $0 + $1.amountMl }
            return (day, sum)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Hero Hydration Ring
                NutriCard(padding: 20) {
                    VStack(spacing: 14) {
                        ZStack {
                            ProgressRingView(progress: progress, color: NutriTheme.waterColor, lineWidth: 14)
                                .frame(width: 144, height: 144)
                            VStack(spacing: 4) {
                                Image(systemName: "drop.fill")
                                    .foregroundStyle(NutriTheme.waterColor)
                                Text(NutritionCalculator.formatWater(todayTotalMl, unitSystem: profile.unitSystem))
                                    .font(.title3.weight(.bold))
                                    .monospacedDigit()
                                Text("of \(NutritionCalculator.formatWater(profile.dailyWaterGoalMl, unitSystem: profile.unitSystem))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Button(isEditingGoal ? "Hide Goal Editor" : "Adjust Daily Water Goal") {
                            withAnimation { isEditingGoal.toggle() }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NutriTheme.waterColor)

                        if isEditingGoal {
                            VStack(spacing: 6) {
                                Slider(value: $profile.dailyWaterGoalMl, in: 1000...5000, step: 100)
                                    .tint(NutriTheme.waterColor)
                                    .onChange(of: profile.dailyWaterGoalMl) { _, _ in
                                        try? modelContext.save()
                                    }
                                Text("Goal resets automatically each calendar day.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                // Quick Add Presets
                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Quick Add")
                            .font(.headline.weight(.semibold))

                        let presets: [(String, Double, String)] = profile.unitSystem == .metric
                            ? [("Glass (250 ml)", 250, "Glass"),
                               ("Bottle (500 ml)", 500, "Bottle"),
                               ("Large (750 ml)", 750, "Large Bottle"),
                               ("1 Liter", 1000, "1L Flask")]
                            : [("Cup (8 oz)", NutritionCalculator.fluidOuncesToMl(8), "Cup"),
                               ("Bottle (16 oz)", NutritionCalculator.fluidOuncesToMl(16), "Bottle"),
                               ("Tumbler (24 oz)", NutritionCalculator.fluidOuncesToMl(24), "Tumbler"),
                               ("32 oz", NutritionCalculator.fluidOuncesToMl(32), "32 oz Flask")]

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(presets, id: \.0) { title, ml, label in
                                Button {
                                    addWater(ml: ml, label: label)
                                } label: {
                                    HStack {
                                        Image(systemName: "plus.circle.fill")
                                        Text(title)
                                            .font(.subheadline.weight(.semibold))
                                    }
                                    .foregroundStyle(NutriTheme.waterColor)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(NutriTheme.waterColor.opacity(0.11))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider()

                        HStack(spacing: 10) {
                            TextField(
                                profile.unitSystem == .metric ? "Custom ml (e.g. 350)" : "Custom fl oz (e.g. 12)",
                                text: $customAmountText
                            )
                            .keyboardType(.decimalPad)
                            .padding(10)
                            .background(NutriTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            Button("Add") {
                                addCustomWater()
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(NutriTheme.waterColor)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .disabled(Double(customAmountText) == nil)
                        }
                    }
                }

                // 7-Day History Chart
                NutriCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("7-Day Hydration History")
                            .font(.headline.weight(.semibold))

                        Chart {
                            ForEach(last7DaysData, id: \.date) { point in
                                BarMark(
                                    x: .value("Day", point.date, unit: .day),
                                    y: .value("Intake", displayWaterValue(point.totalMl))
                                )
                                .foregroundStyle(NutriTheme.waterColor.gradient)
                                .cornerRadius(6)
                            }
                            RuleMark(y: .value("Goal", displayWaterValue(profile.dailyWaterGoalMl)))
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                .foregroundStyle(NutriTheme.primary)
                        }
                        .frame(height: 170)
                        .chartXAxis {
                            AxisMarks(values: .stride(by: .day)) { value in
                                AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                            }
                        }
                    }
                }

                // Today's Entries
                NutriCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Logged Entries (\(dayEntries.count))")
                            .font(.headline.weight(.semibold))

                        if dayEntries.isEmpty {
                            Text("No water entries logged for this day yet.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(dayEntries) { entry in
                                HStack {
                                    Image(systemName: "drop.fill")
                                        .foregroundStyle(NutriTheme.waterColor)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(NutritionCalculator.formatWater(entry.amountMl, unitSystem: profile.unitSystem))
                                            .font(.subheadline.weight(.semibold))
                                            .monospacedDigit()
                                        Text("\(entry.label) · \(entry.timestamp.formatted(date: .omitted, time: .shortened))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        modelContext.delete(entry)
                                        try? modelContext.save()
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption)
                                            .foregroundStyle(NutriTheme.dangerColor)
                                    }
                                    .buttonStyle(.plain)
                                }
                                if entry.id != dayEntries.last?.id {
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
        .navigationTitle("Water Tracking")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func displayWaterValue(_ ml: Double) -> Double {
        profile.unitSystem == .metric ? ml : NutritionCalculator.mlToFluidOunces(ml)
    }

    private func addWater(ml: Double, label: String) {
        let timestamp = Calendar.current.isDateInToday(appState.selectedDate) ? Date() : appState.selectedDate
        modelContext.insert(WaterEntry(amountMl: ml, timestamp: timestamp, label: label))
        try? modelContext.save()
    }

    private func addCustomWater() {
        guard let raw = Double(customAmountText), raw > 0 else { return }
        let ml = profile.unitSystem == .metric ? raw : NutritionCalculator.fluidOuncesToMl(raw)
        addWater(ml: ml, label: "Custom")
        customAmountText = ""
    }
}
