import SwiftData
import SwiftUI

struct GoalConfigurationView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var profile: NutritionProfile

    @State private var weightDisplay: Double = 70
    @State private var targetWeightDisplay: Double = 70
    @State private var heightFeet: Int = 5
    @State private var heightInches: Int = 8

    private var calculatedTDEE: Double {
        NutritionCalculator.calculateTDEE(
            weightKg: profile.currentWeightKg,
            heightCm: profile.heightCm,
            age: profile.age,
            sex: profile.biologicalSex,
            activityLevel: profile.activityLevel
        )
    }

    private var macroDerivedCalories: Double {
        NutritionCalculator.caloriesFromMacros(
            protein: profile.proteinGoalGrams,
            carbs: profile.carbsGoalGrams,
            fat: profile.fatGoalGrams
        )
    }

    var body: some View {
        Form {
            Section("Personal Profile") {
                Stepper("Age: \(profile.age) years", value: $profile.age, in: 13...100)
                    .onChange(of: profile.age) { _, _ in recalculateIfAuto() }

                Picker("Biological Sex", selection: Binding(
                    get: { profile.biologicalSex },
                    set: { profile.biologicalSex = $0; recalculateIfAuto() }
                )) {
                    ForEach(BiologicalSex.allCases) { sex in
                        Text(sex.displayName).tag(sex)
                    }
                }

                if profile.unitSystem == .metric {
                    Stepper("Height: \(Int(profile.heightCm.rounded())) cm", value: $profile.heightCm, in: 120...230, step: 1)
                        .onChange(of: profile.heightCm) { _, _ in recalculateIfAuto() }
                } else {
                    HStack {
                        Text("Height")
                        Spacer()
                        Picker("Feet", selection: $heightFeet) {
                            ForEach(4...7, id: \.self) { Text("\($0) ft").tag($0) }
                        }
                        .pickerStyle(.menu)
                        Picker("Inches", selection: $heightInches) {
                            ForEach(0...11, id: \.self) { Text("\($0) in").tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    .onChange(of: heightFeet) { _, _ in updateImperialHeight() }
                    .onChange(of: heightInches) { _, _ in updateImperialHeight() }
                }

                HStack {
                    Text("Current Weight (\(profile.unitSystem.weightUnit))")
                    Spacer()
                    TextField("Weight", value: $weightDisplay, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                }
                .onChange(of: weightDisplay) { _, val in
                    profile.currentWeightKg = profile.unitSystem == .metric ? val : NutritionCalculator.poundsToKg(val)
                    recalculateIfAuto()
                }

                HStack {
                    Text("Target Weight (\(profile.unitSystem.weightUnit))")
                    Spacer()
                    TextField("Target", value: $targetWeightDisplay, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                }
                .onChange(of: targetWeightDisplay) { _, val in
                    profile.targetWeightKg = profile.unitSystem == .metric ? val : NutritionCalculator.poundsToKg(val)
                    save()
                }

                Picker("Activity Level", selection: Binding(
                    get: { profile.activityLevel },
                    set: { profile.activityLevel = $0; recalculateIfAuto() }
                )) {
                    ForEach(ActivityLevel.allCases) { level in
                        Text(level.displayName).tag(level)
                    }
                }
            }

            Section {
                Picker("Goal Type", selection: Binding(
                    get: { profile.goalType },
                    set: {
                        profile.goalType = $0
                        profile.isManualCalorieOverride = ($0 == .custom)
                        recalculateIfAuto()
                    }
                )) {
                    ForEach(WeightGoalType.allCases) { type in
                        Text(type.displayName).tag(type)
                    }
                }

                if profile.goalType == .lose || profile.goalType == .gain {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Weekly Pace")
                            Spacer()
                            Text(profile.unitSystem == .metric
                                 ? String(format: "%.2f kg/wk", profile.weeklyRateKg)
                                 : String(format: "%.1f lb/wk", NutritionCalculator.kgToPounds(profile.weeklyRateKg)))
                                .foregroundStyle(NutriTheme.primary)
                        }
                        Slider(value: $profile.weeklyRateKg, in: 0.2...0.9, step: 0.05)
                            .tint(NutriTheme.primary)
                            .onChange(of: profile.weeklyRateKg) { _, _ in recalculateIfAuto() }
                    }
                }

                HStack {
                    Text("Estimated TDEE (Mifflin-St Jeor)")
                    Spacer()
                    Text("\(Int(calculatedTDEE.rounded())) kcal")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                Toggle("Manual Calorie Override", isOn: $profile.isManualCalorieOverride)
                    .tint(NutriTheme.primary)
                    .onChange(of: profile.isManualCalorieOverride) { _, override in
                        if !override { recalculateIfAuto() }
                    }

                HStack {
                    Text("Daily Calorie Goal (kcal)")
                    Spacer()
                    if profile.isManualCalorieOverride {
                        TextField("2000", value: $profile.dailyCalorieGoal, format: .number.precision(.fractionLength(0)))
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .onChange(of: profile.dailyCalorieGoal) { _, _ in
                                if profile.macroTargetMode == .percentage {
                                    syncGramsFromPercentages()
                                }
                                save()
                            }
                    } else {
                        Text("\(Int(profile.dailyCalorieGoal.rounded())) kcal")
                            .fontWeight(.bold)
                            .foregroundStyle(NutriTheme.primary)
                            .monospacedDigit()
                    }
                }
            } header: {
                Text("Daily Energy Target")
            } footer: {
                Text("Estimated energy targets are informational only and do not constitute medical advice.")
            }

            Section {
                Picker("Configuration Mode", selection: Binding(
                    get: { profile.macroTargetMode },
                    set: { profile.macroTargetMode = $0; save() }
                )) {
                    ForEach(MacroTargetMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if profile.macroTargetMode == .percentage {
                    percentageSlider("Protein", value: $profile.proteinPercent, color: NutriTheme.proteinColor)
                    percentageSlider("Carbohydrates", value: $profile.carbsPercent, color: NutriTheme.carbsColor)
                    percentageSlider("Fat", value: $profile.fatPercent, color: NutriTheme.fatColor)

                    let pctSum = Int((profile.proteinPercent + profile.carbsPercent + profile.fatPercent).rounded())
                    HStack {
                        Text("Percentage Sum")
                        Spacer()
                        Text("\(pctSum)%")
                            .foregroundStyle(pctSum == 100 ? NutriTheme.primary : NutriTheme.warningColor)
                            .fontWeight(.semibold)
                    }
                } else {
                    gramField("Protein (g)", value: $profile.proteinGoalGrams)
                    gramField("Carbohydrates (g)", value: $profile.carbsGoalGrams)
                    gramField("Fat (g)", value: $profile.fatGoalGrams)
                }

                HStack {
                    Text("Macro Calorie Sum")
                    Spacer()
                    Text("\(Int(macroDerivedCalories.rounded())) kcal")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            } header: {
                Text("Macronutrient Targets")
            }

            Section("Hydration & Additional Targets") {
                HStack {
                    Text("Daily Water Goal")
                    Spacer()
                    Text(NutritionCalculator.formatWater(profile.dailyWaterGoalMl, unitSystem: profile.unitSystem))
                        .foregroundStyle(NutriTheme.waterColor)
                        .fontWeight(.semibold)
                }
                Slider(value: $profile.dailyWaterGoalMl, in: 1000...5000, step: 100)
                    .tint(NutriTheme.waterColor)
                    .onChange(of: profile.dailyWaterGoalMl) { _, _ in save() }

                gramField("Fiber Goal (g)", value: $profile.fiberGoalGrams)
                gramField("Sugar Limit (g)", value: $profile.sugarGoalGrams)
                gramField("Sodium Limit (mg)", value: $profile.sodiumGoalMg)
                gramField("Saturated Fat Limit (g)", value: $profile.saturatedFatGoalGrams)
            }
        }
        .navigationTitle("Nutrition Goals")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            syncDisplayFields()
        }
    }

    private func percentageSlider(_ title: String, value: Binding<Double>, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.wrappedValue.rounded()))%")
                    .foregroundStyle(color)
                    .fontWeight(.semibold)
                    .monospacedDigit()
            }
            Slider(value: value, in: 10...65, step: 5)
                .tint(color)
                .onChange(of: value.wrappedValue) { _, _ in
                    syncGramsFromPercentages()
                    save()
                }
        }
    }

    private func gramField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0)))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 85)
                .onChange(of: value.wrappedValue) { _, _ in
                    if profile.macroTargetMode == .grams {
                        let pcts = NutritionCalculator.macroPercentages(
                            protein: profile.proteinGoalGrams,
                            carbs: profile.carbsGoalGrams,
                            fat: profile.fatGoalGrams
                        )
                        profile.proteinPercent = pcts.protein
                        profile.carbsPercent = pcts.carbs
                        profile.fatPercent = pcts.fat
                        if profile.isManualCalorieOverride {
                            profile.dailyCalorieGoal = macroDerivedCalories
                        }
                    }
                    save()
                }
        }
    }

    private func syncDisplayFields() {
        weightDisplay = profile.unitSystem == .metric
            ? profile.currentWeightKg.rounded(toPlaces: 1)
            : NutritionCalculator.kgToPounds(profile.currentWeightKg)
        targetWeightDisplay = profile.unitSystem == .metric
            ? profile.targetWeightKg.rounded(toPlaces: 1)
            : NutritionCalculator.kgToPounds(profile.targetWeightKg)
        let (ft, inch) = NutritionCalculator.cmToFeetAndInches(profile.heightCm)
        heightFeet = max(4, min(7, ft))
        heightInches = max(0, min(11, inch))
    }

    private func updateImperialHeight() {
        profile.heightCm = NutritionCalculator.feetAndInchesToCm(feet: heightFeet, inches: heightInches)
        recalculateIfAuto()
    }

    private func recalculateIfAuto() {
        if !profile.isManualCalorieOverride {
            profile.dailyCalorieGoal = NutritionCalculator.recommendedDailyCalories(
                weightKg: profile.currentWeightKg,
                heightCm: profile.heightCm,
                age: profile.age,
                sex: profile.biologicalSex,
                activityLevel: profile.activityLevel,
                goalType: profile.goalType,
                weeklyRateKg: profile.weeklyRateKg
            )
        }
        if profile.macroTargetMode == .percentage {
            syncGramsFromPercentages()
        }
        save()
    }

    private func syncGramsFromPercentages() {
        let grams = NutritionCalculator.macroGrams(
            dailyCalories: profile.dailyCalorieGoal,
            proteinPercent: profile.proteinPercent,
            carbsPercent: profile.carbsPercent,
            fatPercent: profile.fatPercent
        )
        profile.proteinGoalGrams = grams.protein
        profile.carbsGoalGrams = grams.carbs
        profile.fatGoalGrams = grams.fat
    }

    private func save() {
        profile.updatedAt = Date()
        try? modelContext.save()
    }
}
