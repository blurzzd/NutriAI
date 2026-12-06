import SwiftData
import SwiftUI

struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @State private var step: Int = 0
    @State private var apiKeyInput: String = ""
    @State private var isValidatingKey: Bool = false
    @State private var validationError: String?
    @State private var isKeyValidated: Bool = false
    @State private var heightFeet: Int = 5
    @State private var heightInches: Int = 8
    @State private var displayWeight: Double = 72
    @State private var displayTargetWeight: Double = 70
    @State private var manualCaloriesText: String = "2100"

    private let totalSteps = 4

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Step Progress Header
                HStack(spacing: 8) {
                    ForEach(0..<totalSteps, id: \.self) { index in
                        Capsule()
                            .fill(index <= step ? NutriTheme.primary : Color.secondary.opacity(0.2))
                            .frame(height: 5)
                            .animation(.easeInOut(duration: 0.25), value: step)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)

                TabView(selection: $step) {
                    welcomeStep.tag(0)
                    personalInfoStep.tag(1)
                    nutritionGoalsStep.tag(2)
                    geminiSetupStep.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.25), value: step)
            }
            .background(NutriTheme.canvas.ignoresSafeArea())
            .onAppear {
                syncDisplayValuesFromProfile()
                isKeyValidated = appState.hasStoredAPIKey
            }
        }
    }

    // MARK: - Step 0: Welcome

    private var welcomeStep: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 16)

                ZStack {
                    Circle()
                        .fill(NutriTheme.primarySoft)
                        .frame(width: 116, height: 116)
                    ProgressRingView(progress: 0.78, color: NutriTheme.primary, lineWidth: 8)
                        .frame(width: 96, height: 96)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(NutriTheme.primary)
                }

                VStack(spacing: 10) {
                    Text("Welcome to NutriAI")
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                    Text("Snap a photo of any meal to estimate calories and macros—powered directly by your own Google Gemini API key.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }

                VStack(spacing: 12) {
                    onboardingFeatureRow(
                        icon: "sparkles",
                        color: NutriTheme.primary,
                        title: "AI Meal Photo Recognition",
                        subtitle: "Identify multiple foods, estimate portions, calories, macros, fiber, sugar, and cooking methods."
                    )
                    onboardingFeatureRow(
                        icon: "lock.shield.fill",
                        color: NutriTheme.proteinColor,
                        title: "Local-First & Bring Your Own Key",
                        subtitle: "No account or developer servers. Your diary stays on your iPhone and your API key lives in Apple Keychain."
                    )
                    onboardingFeatureRow(
                        icon: "checkmark.seal.fill",
                        color: NutriTheme.carbsColor,
                        title: "Full Control & Transparent Estimates",
                        subtitle: "AI values are estimates. Edit every food item and portion before adding it to your diary."
                    )
                }

                NutriCard(padding: 14) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(NutriTheme.primary)
                        Text("When you scan a meal, that photograph is sent directly from your iPhone to Google's Gemini API using your personal API key. Photos are not saved after analysis unless you enable Meal Photo History in Privacy Settings.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button("Get Started") {
                    withAnimation { step = 1 }
                }
                .buttonStyle(NutriPrimaryButtonStyle())
            }
            .padding(20)
        }
    }

    // MARK: - Step 1: Personal Info

    private var personalInfoStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("About You")
                        .font(.title.weight(.bold))
                    Text("Used locally to estimate your daily energy needs using the Mifflin-St Jeor equation.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Units")
                            .font(.subheadline.weight(.semibold))
                        Picker("Units", selection: Binding(
                            get: { profile.unitSystem },
                            set: { newSystem in
                                profile.unitSystem = newSystem
                                syncDisplayValuesFromProfile()
                            }
                        )) {
                            Text("Metric (kg, cm)").tag(UnitSystem.metric)
                            Text("Imperial (lb, ft/in)").tag(UnitSystem.imperial)
                        }
                        .pickerStyle(.segmented)

                        Divider()

                        HStack {
                            Text("Age")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Stepper("\(profile.age) years", value: $profile.age, in: 13...100)
                                .fixedSize()
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Biological Sex (optional, for BMR equation)")
                                .font(.subheadline.weight(.medium))
                            Picker("Biological Sex", selection: Binding(
                                get: { profile.biologicalSex },
                                set: { profile.biologicalSex = $0; recalculateTargets() }
                            )) {
                                ForEach(BiologicalSex.allCases) { sex in
                                    Text(sex.displayName).tag(sex)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        Divider()

                        if profile.unitSystem == .metric {
                            HStack {
                                Text("Height")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Stepper("\(Int(profile.heightCm.rounded())) cm", value: $profile.heightCm, in: 120...230, step: 1)
                                    .fixedSize()
                            }
                        } else {
                            HStack {
                                Text("Height")
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Picker("Feet", selection: $heightFeet) {
                                    ForEach(4...7, id: \.self) { ft in Text("\(ft) ft").tag(ft) }
                                }
                                .pickerStyle(.menu)
                                Picker("Inches", selection: $heightInches) {
                                    ForEach(0...11, id: \.self) { inch in Text("\(inch) in").tag(inch) }
                                }
                                .pickerStyle(.menu)
                            }
                            .onChange(of: heightFeet) { _, _ in
                                profile.heightCm = NutritionCalculator.feetAndInchesToCm(feet: heightFeet, inches: heightInches)
                                recalculateTargets()
                            }
                            .onChange(of: heightInches) { _, _ in
                                profile.heightCm = NutritionCalculator.feetAndInchesToCm(feet: heightFeet, inches: heightInches)
                                recalculateTargets()
                            }
                        }

                        Divider()

                        HStack {
                            Text("Current Weight")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            TextField("Weight", value: $displayWeight, format: .number.precision(.fractionLength(1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 72)
                                .textFieldStyle(.roundedBorder)
                            Text(profile.unitSystem.weightUnit)
                                .foregroundStyle(.secondary)
                        }
                        .onChange(of: displayWeight) { _, newValue in
                            profile.currentWeightKg = profile.unitSystem == .metric ? newValue : NutritionCalculator.poundsToKg(newValue)
                            recalculateTargets()
                        }

                        HStack {
                            Text("Target Weight")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            TextField("Target", value: $displayTargetWeight, format: .number.precision(.fractionLength(1)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 72)
                                .textFieldStyle(.roundedBorder)
                            Text(profile.unitSystem.weightUnit)
                                .foregroundStyle(.secondary)
                        }
                        .onChange(of: displayTargetWeight) { _, newValue in
                            profile.targetWeightKg = profile.unitSystem == .metric ? newValue : NutritionCalculator.poundsToKg(newValue)
                        }
                    }
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Activity Level")
                            .font(.subheadline.weight(.semibold))
                        ForEach(ActivityLevel.allCases) { level in
                            Button {
                                profile.activityLevel = level
                                recalculateTargets()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(level.displayName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(level.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: profile.activityLevel == level ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(profile.activityLevel == level ? NutriTheme.primary : .secondary)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                            if level != ActivityLevel.allCases.last {
                                Divider()
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button("Back") { withAnimation { step = 0 } }
                        .buttonStyle(NutriSecondaryButtonStyle())
                    Button("Continue") {
                        recalculateTargets()
                        withAnimation { step = 2 }
                    }
                    .buttonStyle(NutriPrimaryButtonStyle())
                }
            }
            .padding(20)
        }
    }

    // MARK: - Step 2: Nutrition Goals

    private var nutritionGoalsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Daily Nutrition Goals")
                        .font(.title.weight(.bold))
                    Text("Estimated from your profile using Mifflin-St Jeor. You can adjust any target at any time.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Primary Goal")
                            .font(.subheadline.weight(.semibold))

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(WeightGoalType.allCases) { type in
                                Button {
                                    profile.goalType = type
                                    profile.isManualCalorieOverride = (type == .custom)
                                    recalculateTargets()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: type.systemImage)
                                        Text(type.displayName)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 8)
                                    .foregroundStyle(profile.goalType == type ? .white : .primary)
                                    .background(profile.goalType == type ? NutriTheme.primary : NutriTheme.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if profile.goalType == .lose || profile.goalType == .gain {
                            Divider()
                            VStack(alignment: .leading, spacing: 6) {
                                let rateLabel: String = {
                                    if profile.unitSystem == .metric {
                                        return String(format: "%.2f kg / week", profile.weeklyRateKg)
                                    }
                                    return String(format: "%.1f lb / week", NutritionCalculator.kgToPounds(profile.weeklyRateKg))
                                }()
                                HStack {
                                    Text("Weekly Pace")
                                        .font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text(rateLabel)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(NutriTheme.primary)
                                        .monospacedDigit()
                                }
                                Slider(value: $profile.weeklyRateKg, in: 0.2...0.9, step: 0.05)
                                    .tint(NutriTheme.primary)
                                    .onChange(of: profile.weeklyRateKg) { _, _ in recalculateTargets() }
                            }
                        }
                    }
                }

                NutriCard {
                    VStack(spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Daily Calorie Target")
                                    .font(.subheadline.weight(.semibold))
                                Text(profile.isManualCalorieOverride ? "Custom override active" : "Calculated from TDEE")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(profile.dailyCalorieGoal.rounded())) kcal")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(NutriTheme.primary)
                                .monospacedDigit()
                        }

                        Toggle("Manually override calorie target", isOn: $profile.isManualCalorieOverride)
                            .tint(NutriTheme.primary)
                            .font(.subheadline)
                            .onChange(of: profile.isManualCalorieOverride) { _, override in
                                if !override {
                                    recalculateTargets()
                                } else {
                                    manualCaloriesText = String(Int(profile.dailyCalorieGoal.rounded()))
                                }
                            }

                        if profile.isManualCalorieOverride {
                            HStack {
                                Text("Custom kcal / day")
                                    .font(.subheadline)
                                Spacer()
                                TextField("2000", text: $manualCaloriesText)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 96)
                                    .textFieldStyle(.roundedBorder)
                                    .onChange(of: manualCaloriesText) { _, text in
                                        if let val = Double(text), val >= 800, val <= 8000 {
                                            profile.dailyCalorieGoal = val
                                            syncMacrosFromPercentages()
                                        }
                                    }
                            }
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Macronutrient Split")
                                .font(.subheadline.weight(.semibold))
                            HStack(spacing: 8) {
                                macroPresetButton("Balanced", p: 30, c: 40, f: 30)
                                macroPresetButton("High Protein", p: 35, c: 35, f: 30)
                                macroPresetButton("Lower Carb", p: 35, c: 25, f: 40)
                            }
                            HStack(spacing: 12) {
                                macroPill("Protein", grams: profile.proteinGoalGrams, pct: profile.proteinPercent, color: NutriTheme.proteinColor)
                                macroPill("Carbs", grams: profile.carbsGoalGrams, pct: profile.carbsPercent, color: NutriTheme.carbsColor)
                                macroPill("Fat", grams: profile.fatGoalGrams, pct: profile.fatPercent, color: NutriTheme.fatColor)
                            }
                        }

                        Divider()

                        HStack {
                            Text("Daily Water Goal")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(NutritionCalculator.formatWater(profile.dailyWaterGoalMl, unitSystem: profile.unitSystem))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(NutriTheme.waterColor)
                                .monospacedDigit()
                        }
                        Slider(value: $profile.dailyWaterGoalMl, in: 1200...4500, step: 100)
                            .tint(NutriTheme.waterColor)
                    }
                }

                Text("Note: Calorie and macronutrient targets are general wellness estimates, not medical or clinical nutrition advice.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Button("Back") { withAnimation { step = 1 } }
                        .buttonStyle(NutriSecondaryButtonStyle())
                    Button("Continue") { withAnimation { step = 3 } }
                        .buttonStyle(NutriPrimaryButtonStyle())
                }
            }
            .padding(20)
        }
    }

    // MARK: - Step 3: Gemini BYOK Setup

    private var geminiSetupStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Connect Google Gemini")
                        .font(.title.weight(.bold))
                    Text("NutriAI uses Bring Your Own Key (BYOK). Add your personal Google Gemini API key to enable AI meal scanning.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("How to get your free or pay-as-you-go API key")
                            .font(.subheadline.weight(.semibold))
                        stepBullet(1, "Open Google AI Studio and sign in with your Google account.")
                        stepBullet(2, "Select \"Get API key\" and tap \"Create API key\".")
                        stepBullet(3, "Copy the key and paste it securely below. NutriAI saves it exclusively in Apple Keychain.")

                        if let url = URL(string: "https://aistudio.google.com/app/apikey") {
                            Link(destination: url) {
                                Label("Open Google AI Studio", systemImage: "arrow.up.right.square.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(NutriTheme.primary)
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Gemini API Key")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if isKeyValidated {
                                Label("Verified in Keychain", systemImage: "checkmark.shield.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(NutriTheme.primary)
                            }
                        }

                        SecureField("AIza…", text: $apiKeyInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(NutriTheme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        HStack {
                            Text("Model")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Picker("Model", selection: $profile.selectedGeminiModel) {
                                ForEach(appState.availableModels) { model in
                                    Text(model.displayName).tag(model.id)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        if let validationError {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(NutriTheme.dangerColor)
                                Text(validationError)
                                    .font(.caption)
                                    .foregroundStyle(NutriTheme.dangerColor)
                            }
                        }

                        Button {
                            Task { await validateKey() }
                        } label: {
                            HStack {
                                if isValidatingKey {
                                    ProgressView().tint(.white)
                                }
                                Text(isValidatingKey ? "Validating with Gemini…" : (isKeyValidated ? "Re-Validate Key" : "Validate & Save API Key"))
                            }
                        }
                        .buttonStyle(NutriPrimaryButtonStyle(tint: isKeyValidated ? NutriTheme.proteinColor : NutriTheme.primary))
                        .disabled(isValidatingKey || apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                NutriCard(padding: 14) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.secondary)
                        Text("Photos you scan are transmitted directly to Google's Gemini API under your API key. Google API usage may incur charges depending on your Google AI Studio plan. You can change or delete your key at any time in Settings.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(spacing: 10) {
                    Button("Continue to NutriAI") {
                        completeOnboarding()
                    }
                    .buttonStyle(NutriPrimaryButtonStyle())
                    .disabled(!isKeyValidated)
                    .opacity(isKeyValidated ? 1.0 : 0.48)

                    Button("Continue without AI for now (Manual & Search only)") {
                        completeOnboarding()
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)

                    Button("Back") { withAnimation { step = 2 } }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Helpers

    private func onboardingFeatureRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        NutriCard(padding: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)
                    .background(color.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func stepBullet(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(NutriTheme.primary)
                .clipShape(Circle())
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func macroPresetButton(_ title: String, p: Double, c: Double, f: Double) -> some View {
        let isSelected = Int(profile.proteinPercent) == Int(p) && Int(profile.carbsPercent) == Int(c) && Int(profile.fatPercent) == Int(f)
        return Button {
            profile.proteinPercent = p
            profile.carbsPercent = c
            profile.fatPercent = f
            syncMacrosFromPercentages()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isSelected ? NutriTheme.primarySoft : NutriTheme.surfaceElevated)
                .foregroundStyle(isSelected ? NutriTheme.primary : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func macroPill(_ name: String, grams: Double, pct: Double, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text("\(Int(grams.rounded()))g")
                .font(.headline.weight(.bold))
                .foregroundStyle(color)
                .monospacedDigit()
            Text("\(Int(pct.rounded()))%")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func syncDisplayValuesFromProfile() {
        let (ft, inch) = NutritionCalculator.cmToFeetAndInches(profile.heightCm)
        heightFeet = max(4, min(7, ft))
        heightInches = max(0, min(11, inch))
        displayWeight = profile.unitSystem == .metric
            ? profile.currentWeightKg.rounded(toPlaces: 1)
            : NutritionCalculator.kgToPounds(profile.currentWeightKg)
        displayTargetWeight = profile.unitSystem == .metric
            ? profile.targetWeightKg.rounded(toPlaces: 1)
            : NutritionCalculator.kgToPounds(profile.targetWeightKg)
        manualCaloriesText = String(Int(profile.dailyCalorieGoal.rounded()))
    }

    private func recalculateTargets() {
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
            manualCaloriesText = String(Int(profile.dailyCalorieGoal.rounded()))
        }
        syncMacrosFromPercentages()
    }

    private func syncMacrosFromPercentages() {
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

    private func validateKey() async {
        isValidatingKey = true
        validationError = nil
        let result = await appState.validateAndSaveAPIKey(apiKeyInput)
        isValidatingKey = false
        switch result {
        case .success(let models):
            isKeyValidated = true
            if !models.contains(where: { $0.id == profile.selectedGeminiModel }), let first = models.first {
                profile.selectedGeminiModel = first.id
            }
        case .failure(let error):
            isKeyValidated = false
            validationError = error.localizedDescription
        }
    }

    private func completeOnboarding() {
        recalculateTargets()
        profile.hasCompletedOnboarding = true
        profile.updatedAt = Date()

        // Seed initial weight measurement from onboarding weight if none exists yet.
        let existingWeights = (try? modelContext.fetch(FetchDescriptor<WeightEntry>())) ?? []
        if existingWeights.isEmpty {
            modelContext.insert(WeightEntry(weightKg: profile.currentWeightKg, timestamp: Date(), note: "Starting weight"))
        }
        try? modelContext.save()
    }
}
