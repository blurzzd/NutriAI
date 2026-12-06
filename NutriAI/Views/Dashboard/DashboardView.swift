import SwiftData
import SwiftUI

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @Query(sort: \MealEntry.timestamp, order: .reverse) private var allMeals: [MealEntry]
    @Query(sort: \WaterEntry.timestamp, order: .reverse) private var allWater: [WaterEntry]

    @State private var isShowingDatePicker = false
    @State private var isShowingNutrientCustomizer = false
    @State private var selectedMealForDetail: MealEntry?

    private var summary: NutritionCalculator.DailyNutritionSummary {
        NutritionCalculator.dailySummary(
            for: appState.selectedDate,
            meals: allMeals,
            waterEntries: allWater,
            profile: profile
        )
    }

    private var dayMeals: [MealEntry] {
        allMeals.filter { Calendar.current.isDate($0.timestamp, inSameDayAs: appState.selectedDate) }
    }

    private var isToday: Bool {
        Calendar.current.isDateInToday(appState.selectedDate)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    dateNavigationBar
                    calorieHeroCard
                    quickLoggingRow
                    macronutrientSection
                    if !profile.visibleAdditionalNutrients.isEmpty {
                        additionalNutrientsCard
                    }
                    waterDashboardCard
                    mealBreakdownCard
                    recentMealsSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(NutriTheme.canvas.ignoresSafeArea())
            .navigationTitle("NutriAI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !isToday {
                        Button("Today") {
                            withAnimation { appState.selectedDate = Date() }
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        appState.openScanner()
                    } label: {
                        Label("Scan Meal", systemImage: "camera.viewfinder")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .sheet(isPresented: $isShowingDatePicker) {
                NavigationStack {
                    DatePicker(
                        "Select Date",
                        selection: $appState.selectedDate,
                        in: ...Date(),
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .padding()
                    .navigationTitle("Choose Day")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isShowingDatePicker = false }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
            .sheet(isPresented: $isShowingNutrientCustomizer) {
                AdditionalNutrientsCustomizerSheet(profile: profile)
                    .presentationDetents([.medium])
            }
            .sheet(item: $selectedMealForDetail) { meal in
                NavigationStack {
                    MealDetailView(meal: meal, profile: profile)
                }
            }
        }
    }

    // MARK: - Date Header

    private var dateNavigationBar: some View {
        HStack {
            Button {
                if let prev = Calendar.current.date(byAdding: .day, value: -1, to: appState.selectedDate) {
                    withAnimation { appState.selectedDate = prev }
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(NutriTheme.surface)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                isShowingDatePicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.subheadline)
                        .foregroundStyle(NutriTheme.primary)
                    Text(formattedDateTitle)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(NutriTheme.surface)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                if let next = Calendar.current.date(byAdding: .day, value: 1, to: appState.selectedDate),
                   next <= Date() {
                    withAnimation { appState.selectedDate = next }
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .background(NutriTheme.surface)
                    .clipShape(Circle())
                    .opacity(isToday ? 0.35 : 1.0)
            }
            .buttonStyle(.plain)
            .disabled(isToday)
        }
    }

    private var formattedDateTitle: String {
        if Calendar.current.isDateInToday(appState.selectedDate) {
            return "Today, " + appState.selectedDate.formatted(.dateTime.month(.abbreviated).day())
        }
        if Calendar.current.isDateInYesterday(appState.selectedDate) {
            return "Yesterday, " + appState.selectedDate.formatted(.dateTime.month(.abbreviated).day())
        }
        return appState.selectedDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    // MARK: - Daily Calorie Hero Card

    private var calorieHeroCard: some View {
        NutriCard(padding: 20) {
            VStack(spacing: 16) {
                HStack(spacing: 20) {
                    ZStack {
                        ProgressRingView(
                            progress: summary.calorieProgressFraction,
                            color: summary.isOverCalorieGoal ? NutriTheme.dangerColor : NutriTheme.primary,
                            lineWidth: 14
                        )
                        .frame(width: 132, height: 132)

                        VStack(spacing: 2) {
                            if summary.isOverCalorieGoal {
                                Text("+\(Int(summary.calorieOverAmount.rounded()))")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(NutriTheme.dangerColor)
                                    .monospacedDigit()
                                Text("kcal over")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(NutriTheme.dangerColor)
                            } else {
                                Text("\(Int(max(0, summary.caloriesRemaining).rounded()))")
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .monospacedDigit()
                                Text("kcal left")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        calorieStatRow(
                            title: "Daily Goal",
                            value: "\(Int(summary.calorieGoal.rounded())) kcal",
                            icon: "target",
                            color: NutriTheme.primary
                        )
                        calorieStatRow(
                            title: "Consumed",
                            value: "\(Int(summary.caloriesConsumed.rounded())) kcal",
                            icon: "flame.fill",
                            color: NutriTheme.carbsColor
                        )
                        calorieStatRow(
                            title: "Completed",
                            value: "\(summary.calorieCompletionPercent)%",
                            icon: "chart.pie.fill",
                            color: summary.isOverCalorieGoal ? NutriTheme.dangerColor : NutriTheme.proteinColor
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if summary.isOverCalorieGoal {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(NutriTheme.dangerColor)
                        Text("You have exceeded your daily calorie target by \(Int(summary.calorieOverAmount.rounded())) kcal.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(NutriTheme.dangerColor)
                        Spacer()
                    }
                    .padding(10)
                    .background(NutriTheme.dangerColor.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                if profile.healthKitEnabled, let activeEnergy = appState.healthKit.todayActiveCalories, isToday {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.pink)
                        Text("Apple Health Active Energy today: \(Int(activeEnergy)) kcal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func calorieStatRow(title: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 26, height: 26)
                .background(color.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Quick Actions

    private var quickLoggingRow: some View {
        VStack(spacing: 10) {
            Button {
                appState.openScanner()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "camera.viewfinder")
                        .font(.title3.weight(.semibold))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Scan Food with Gemini AI")
                            .font(.headline.weight(.semibold))
                        Text(appState.hasStoredAPIKey ? "Photo analysis via \(GeminiModelCatalog.displayName(for: profile.selectedGeminiModel))" : "Configure your Gemini API key in Settings")
                            .font(.caption)
                            .opacity(0.88)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .buttonStyle(NutriPrimaryButtonStyle())

            HStack(spacing: 10) {
                Button {
                    appState.openFoodSearch()
                } label: {
                    Label("Search Food", systemImage: "magnifyingglass")
                }
                .buttonStyle(NutriSecondaryButtonStyle())

                Button {
                    appState.openManualEntry()
                } label: {
                    Label("Manual Entry", systemImage: "plus.square")
                }
                .buttonStyle(NutriSecondaryButtonStyle())
            }
        }
    }

    // MARK: - Macronutrients

    private var macronutrientSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            NutriSectionHeader(title: "Macronutrients")
            HStack(spacing: 10) {
                macroCard(
                    title: "Protein",
                    consumed: summary.proteinConsumed,
                    goal: summary.proteinGoal,
                    remaining: summary.proteinRemaining,
                    progress: summary.proteinFraction,
                    color: NutriTheme.proteinColor
                )
                macroCard(
                    title: "Carbs",
                    consumed: summary.carbsConsumed,
                    goal: summary.carbsGoal,
                    remaining: summary.carbsRemaining,
                    progress: summary.carbsFraction,
                    color: NutriTheme.carbsColor
                )
                macroCard(
                    title: "Fat",
                    consumed: summary.fatConsumed,
                    goal: summary.fatGoal,
                    remaining: summary.fatRemaining,
                    progress: summary.fatFraction,
                    color: NutriTheme.fatColor
                )
            }
        }
    }

    private func macroCard(
        title: String,
        consumed: Double,
        goal: Double,
        remaining: Double,
        progress: Double,
        color: Color
    ) -> some View {
        NutriCard(padding: 12) {
            VStack(spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ZStack {
                    ProgressRingView(progress: progress, color: color, lineWidth: 7)
                        .frame(width: 54, height: 54)
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                }
                Text("\(consumed.cleanString) / \(Int(goal.rounded()))g")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(remaining >= 0 ? "\(remaining.cleanString)g left" : "+\(abs(remaining).cleanString)g over")
                    .font(.caption2)
                    .foregroundStyle(remaining >= 0 ? .secondary : NutriTheme.warningColor)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Configurable Additional Nutrients

    private var additionalNutrientsCard: some View {
        NutriCard {
            VStack(alignment: .leading, spacing: 12) {
                NutriSectionHeader(title: "Additional Nutrients", actionTitle: "Customize") {
                    isShowingNutrientCustomizer = true
                }

                ForEach(profile.visibleAdditionalNutrients) { nutrient in
                    let (consumed, goal) = additionalNutrientValues(for: nutrient)
                    let fraction = goal > 0 ? min(1.0, consumed / goal) : 0
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(nutrient.displayName)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text("\(consumed.cleanString) / \(Int(goal.rounded())) \(nutrient.unit)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.secondary.opacity(0.14))
                                Capsule()
                                    .fill(colorForNutrient(nutrient))
                                    .frame(width: geo.size.width * fraction)
                            }
                        }
                        .frame(height: 7)
                    }
                }
            }
        }
    }

    private func additionalNutrientValues(for nutrient: AdditionalNutrient) -> (Double, Double) {
        switch nutrient {
        case .fiber: return (summary.fiberConsumed, profile.fiberGoalGrams)
        case .sugar: return (summary.sugarConsumed, profile.sugarGoalGrams)
        case .sodium: return (summary.sodiumConsumedMg, profile.sodiumGoalMg)
        case .saturatedFat: return (summary.saturatedFatConsumed, profile.saturatedFatGoalGrams)
        }
    }

    private func colorForNutrient(_ nutrient: AdditionalNutrient) -> Color {
        switch nutrient {
        case .fiber: return NutriTheme.fiberColor
        case .sugar: return NutriTheme.sugarColor
        case .sodium: return NutriTheme.carbsColor
        case .saturatedFat: return NutriTheme.fatColor
        }
    }

    // MARK: - Water Widget

    private var waterDashboardCard: some View {
        NutriCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Hydration", systemImage: "drop.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(NutriTheme.waterColor)
                    Spacer()
                    NavigationLink {
                        WaterTrackingView(profile: profile)
                    } label: {
                        Text("Details")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(NutriTheme.primary)
                    }
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(NutritionCalculator.formatWater(summary.waterConsumedMl, unitSystem: profile.unitSystem))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text("of \(NutritionCalculator.formatWater(summary.waterGoalMl, unitSystem: profile.unitSystem))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((summary.waterFraction * 100).rounded()))%")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NutriTheme.waterColor)
                        .monospacedDigit()
                }

                ProgressView(value: min(1.0, summary.waterFraction))
                    .tint(NutriTheme.waterColor)

                HStack(spacing: 8) {
                    let presets: [(String, Double)] = profile.unitSystem == .metric
                        ? [("+250 ml", 250), ("+500 ml", 500), ("+750 ml", 750)]
                        : [("+8 oz", NutritionCalculator.fluidOuncesToMl(8)),
                           ("+16 oz", NutritionCalculator.fluidOuncesToMl(16)),
                           ("+24 oz", NutritionCalculator.fluidOuncesToMl(24))]

                    ForEach(presets, id: \.0) { label, ml in
                        Button {
                            quickAddWater(ml: ml)
                        } label: {
                            Text(label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(NutriTheme.waterColor)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(NutriTheme.waterColor.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func quickAddWater(ml: Double) {
        let timestamp = Calendar.current.isDateInToday(appState.selectedDate) ? Date() : appState.selectedDate
        modelContext.insert(WaterEntry(amountMl: ml, timestamp: timestamp))
        try? modelContext.save()
    }

    // MARK: - Meal Breakdown

    private var mealBreakdownCard: some View {
        NutriCard {
            VStack(alignment: .leading, spacing: 12) {
                NutriSectionHeader(title: "Meals by Category", actionTitle: "Open Diary") {
                    appState.selectedTab = .diary
                }

                ForEach(MealCategory.allCases) { category in
                    let kcal = summary.caloriesByCategory[category] ?? 0
                    HStack(spacing: 12) {
                        Image(systemName: category.systemImage)
                            .font(.subheadline)
                            .foregroundStyle(NutriTheme.primary)
                            .frame(width: 30, height: 30)
                            .background(NutriTheme.primarySoft)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(category.displayName)
                                .font(.subheadline.weight(.semibold))
                            Text("\(Int(kcal.rounded())) kcal")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }

                        Spacer()

                        Menu {
                            Button {
                                appState.openScanner(category: category)
                            } label: {
                                Label("Scan with Gemini AI", systemImage: "camera.viewfinder")
                            }
                            Button {
                                appState.openFoodSearch(category: category)
                            } label: {
                                Label("Search Food Database", systemImage: "magnifyingglass")
                            }
                            Button {
                                appState.openManualEntry(category: category)
                            } label: {
                                Label("Manual Food Entry", systemImage: "plus.square")
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(NutriTheme.primary)
                        }
                    }
                    if category != MealCategory.allCases.last {
                        Divider()
                    }
                }
            }
        }
    }

    // MARK: - Recent Meals for Selected Day

    private var recentMealsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            NutriSectionHeader(title: isToday ? "Today's Meals" : "Logged Meals")

            if dayMeals.isEmpty {
                NutriCard(padding: 20) {
                    VStack(spacing: 10) {
                        Image(systemName: "fork.knife.circle")
                            .font(.system(size: 34))
                            .foregroundStyle(.secondary)
                        Text("No meals logged yet")
                            .font(.subheadline.weight(.semibold))
                        Text("Scan a meal photo with Gemini AI, search the nutrition database, or add a meal manually.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                ForEach(dayMeals) { meal in
                    Button {
                        selectedMealForDetail = meal
                    } label: {
                        MealSummaryRowCard(meal: meal)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Reusable Meal Row Card

struct MealSummaryRowCard: View {
    let meal: MealEntry

    var body: some View {
        NutriCard(padding: 14) {
            HStack(spacing: 12) {
                if let filename = meal.photoFilename,
                   let img = ImageStorageService.shared.loadMealPhoto(filename: filename) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    Image(systemName: meal.category.systemImage)
                        .font(.title3)
                        .foregroundStyle(NutriTheme.primary)
                        .frame(width: 52, height: 52)
                        .background(NutriTheme.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(meal.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(meal.totalCalories.rounded())) kcal")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                    }

                    HStack(spacing: 8) {
                        Text("\(meal.category.displayName) · \(meal.timestamp.formatted(date: .omitted, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        DataSourceBadge(source: meal.source)
                    }

                    HStack(spacing: 12) {
                        MacroMiniStat(label: "P", value: meal.totalProtein, color: NutriTheme.proteinColor)
                        MacroMiniStat(label: "C", value: meal.totalCarbs, color: NutriTheme.carbsColor)
                        MacroMiniStat(label: "F", value: meal.totalFat, color: NutriTheme.fatColor)
                        Spacer()
                        Text("\(meal.items.count) \(meal.items.count == 1 ? "item" : "items")")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

// MARK: - Additional Nutrients Customizer Sheet

struct AdditionalNutrientsCustomizerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var profile: NutritionProfile

    var body: some View {
        NavigationStack {
            List {
                Section("Visible on Dashboard") {
                    ForEach(AdditionalNutrient.allCases) { nutrient in
                        let isShown = profile.visibleAdditionalNutrients.contains(nutrient)
                        Toggle(isOn: Binding(
                            get: { isShown },
                            set: { enabled in
                                var list = profile.visibleAdditionalNutrients
                                if enabled && !list.contains(nutrient) {
                                    list.append(nutrient)
                                } else if !enabled {
                                    list.removeAll { $0 == nutrient }
                                }
                                profile.visibleAdditionalNutrients = list
                                try? modelContext.save()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(nutrient.displayName)
                                Text("Unit: \(nutrient.unit)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(NutriTheme.primary)
                    }
                }
            }
            .navigationTitle("Dashboard Nutrients")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
