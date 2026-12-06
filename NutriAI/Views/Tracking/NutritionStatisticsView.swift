import Charts
import SwiftData
import SwiftUI

struct NutritionStatisticsView: View {
    enum ProgressTab: String, CaseIterable {
        case analytics = "Nutrition"
        case weight = "Weight"
        case water = "Water"
    }

    enum AnalyticsSpan: Int, CaseIterable {
        case sevenDays = 7
        case thirtyDays = 30

        var label: String { "\(rawValue) Days" }
    }

    @Bindable var profile: NutritionProfile
    @Query(sort: \MealEntry.timestamp, order: .reverse) private var allMeals: [MealEntry]

    @State private var selectedSection: ProgressTab = .analytics
    @State private var span: AnalyticsSpan = .sevenDays

    private var dailyPoints: [DailyChartPoint] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<span.rawValue).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let dayMeals = allMeals.filter { cal.isDate($0.timestamp, inSameDayAs: day) }
            return DailyChartPoint(
                date: day,
                calories: dayMeals.reduce(0) { $0 + $1.totalCalories },
                protein: dayMeals.reduce(0) { $0 + $1.totalProtein },
                carbs: dayMeals.reduce(0) { $0 + $1.totalCarbs },
                fat: dayMeals.reduce(0) { $0 + $1.totalFat }
            )
        }
    }

    private var loggedDays: [DailyChartPoint] {
        dailyPoints.filter { $0.calories > 0 }
    }

    private var averageCalories: Double {
        guard !loggedDays.isEmpty else { return 0 }
        return loggedDays.reduce(0) { $0 + $1.calories } / Double(loggedDays.count)
    }

    private var averageProtein: Double {
        guard !loggedDays.isEmpty else { return 0 }
        return loggedDays.reduce(0) { $0 + $1.protein } / Double(loggedDays.count)
    }

    private var averageCarbs: Double {
        guard !loggedDays.isEmpty else { return 0 }
        return loggedDays.reduce(0) { $0 + $1.carbs } / Double(loggedDays.count)
    }

    private var averageFat: Double {
        guard !loggedDays.isEmpty else { return 0 }
        return loggedDays.reduce(0) { $0 + $1.fat } / Double(loggedDays.count)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $selectedSection) {
                    ForEach(ProgressTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                switch selectedSection {
                case .analytics:
                    nutritionAnalyticsScroll
                case .weight:
                    WeightTrackingView(profile: profile)
                case .water:
                    WaterTrackingView(profile: profile)
                }
            }
            .background(NutriTheme.canvas.ignoresSafeArea())
            .navigationTitle("Progress & Stats")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var nutritionAnalyticsScroll: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Timeframe", selection: $span) {
                    ForEach(AnalyticsSpan.allCases, id: \.self) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                // Averages Summary
                HStack(spacing: 10) {
                    avgTile("Avg Calories", value: "\(Int(averageCalories.rounded())) kcal", color: NutriTheme.primary)
                    avgTile("Logged Days", value: "\(loggedDays.count) / \(span.rawValue)", color: NutriTheme.proteinColor)
                }

                // Daily Calories Bar Chart vs Goal
                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Daily Calorie Intake")
                                .font(.headline.weight(.semibold))
                            Spacer()
                            Text("Goal: \(Int(profile.dailyCalorieGoal.rounded())) kcal")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Chart {
                            ForEach(dailyPoints) { point in
                                BarMark(
                                    x: .value("Day", point.date, unit: .day),
                                    y: .value("Calories", point.calories)
                                )
                                .foregroundStyle(
                                    point.calories > profile.dailyCalorieGoal
                                        ? NutriTheme.dangerColor.gradient
                                        : NutriTheme.primary.gradient
                                )
                                .cornerRadius(5)
                            }
                            RuleMark(y: .value("Daily Goal", profile.dailyCalorieGoal))
                                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                .foregroundStyle(.secondary)
                        }
                        .frame(height: 200)
                    }
                }

                // Macro Distribution Donut
                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Average Macronutrient Split")
                            .font(.headline.weight(.semibold))

                        if loggedDays.isEmpty {
                            Text("Log meals to visualize your macronutrient balance.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 120)
                        } else {
                            let slices: [MacroSlice] = [
                                MacroSlice(name: "Protein", calories: averageProtein * 4, grams: averageProtein, color: NutriTheme.proteinColor),
                                MacroSlice(name: "Carbs", calories: averageCarbs * 4, grams: averageCarbs, color: NutriTheme.carbsColor),
                                MacroSlice(name: "Fat", calories: averageFat * 9, grams: averageFat, color: NutriTheme.fatColor)
                            ]

                            HStack(spacing: 20) {
                                Chart(slices) { slice in
                                    SectorMark(
                                        angle: .value("Calories", slice.calories),
                                        innerRadius: .ratio(0.60),
                                        angularInset: 2
                                    )
                                    .foregroundStyle(slice.color)
                                    .cornerRadius(4)
                                }
                                .frame(width: 140, height: 140)

                                VStack(alignment: .leading, spacing: 10) {
                                    let totalKcal = max(1, slices.reduce(0) { $0 + $1.calories })
                                    ForEach(slices) { slice in
                                        HStack(spacing: 8) {
                                            Circle().fill(slice.color).frame(width: 10, height: 10)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(slice.name).font(.subheadline.weight(.semibold))
                                                Text("\(slice.grams.cleanString)g · \(Int((slice.calories / totalKcal * 100).rounded()))%")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .monospacedDigit()
                                            }
                                        }
                                    }
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func avgTile(_ title: String, value: String, color: Color) -> some View {
        NutriCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DailyChartPoint: Identifiable {
    var id: Date { date }
    let date: Date
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
}

private struct MacroSlice: Identifiable {
    let id = UUID()
    let name: String
    let calories: Double
    let grams: Double
    let color: Color
}
