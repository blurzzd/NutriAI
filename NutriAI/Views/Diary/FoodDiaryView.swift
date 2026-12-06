import SwiftData
import SwiftUI

struct FoodDiaryView: View {
    enum DiaryMode: String, CaseIterable {
        case daily = "Daily Diary"
        case history = "Meal History"
    }

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    @Query(sort: \MealEntry.timestamp, order: .reverse) private var allMeals: [MealEntry]

    @State private var mode: DiaryMode = .daily
    @State private var historySearchText: String = ""
    @State private var historyCategoryFilter: MealCategory? = nil
    @State private var selectedMeal: MealEntry?

    private var dayMeals: [MealEntry] {
        allMeals.filter { Calendar.current.isDate($0.timestamp, inSameDayAs: appState.selectedDate) }
    }

    private var favoriteMeals: [MealEntry] {
        allMeals.filter(\.isFavorite)
    }

    private var filteredHistoryMeals: [MealEntry] {
        allMeals.filter { meal in
            if let cat = historyCategoryFilter, meal.category != cat {
                return false
            }
            let query = historySearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !query.isEmpty else { return true }
            if meal.name.lowercased().contains(query) { return true }
            return meal.items.contains { $0.name.lowercased().contains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("View Mode", selection: $mode) {
                    ForEach(DiaryMode.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if mode == .daily {
                    dailyDiaryList
                } else {
                    mealHistoryList
                }
            }
            .background(NutriTheme.canvas.ignoresSafeArea())
            .navigationTitle("Food Diary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            appState.openScanner()
                        } label: {
                            Label("Scan Meal with AI", systemImage: "camera.viewfinder")
                        }
                        Button {
                            appState.openFoodSearch()
                        } label: {
                            Label("Search Food Database", systemImage: "magnifyingglass")
                        }
                        Button {
                            appState.openManualEntry()
                        } label: {
                            Label("Manual Food Entry", systemImage: "plus.square")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(item: $selectedMeal) { meal in
                NavigationStack {
                    MealDetailView(meal: meal, profile: profile)
                }
            }
        }
    }

    // MARK: - Daily View

    private var dailyDiaryList: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Day Navigation Bar
                HStack {
                    Button {
                        if let prev = Calendar.current.date(byAdding: .day, value: -1, to: appState.selectedDate) {
                            appState.selectedDate = prev
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .padding(8)
                            .background(NutriTheme.surface)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()
                    Text(appState.selectedDate.formatted(date: .abbreviated, time: .omitted))
                        .font(.headline)
                    Spacer()

                    Button {
                        if let next = Calendar.current.date(byAdding: .day, value: 1, to: appState.selectedDate),
                           next <= Date() {
                            appState.selectedDate = next
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .padding(8)
                            .background(NutriTheme.surface)
                            .clipShape(Circle())
                            .opacity(Calendar.current.isDateInToday(appState.selectedDate) ? 0.35 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(Calendar.current.isDateInToday(appState.selectedDate))
                }

                // Frequent / Saved Meals Quick Reuse Strip
                if !favoriteMeals.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Frequent Meals (Tap to Reuse)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(favoriteMeals.prefix(10)) { fav in
                                    Button {
                                        duplicateMeal(fav)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 4) {
                                                Image(systemName: "star.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(.yellow)
                                                Text(fav.name)
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                            }
                                            Text("\(Int(fav.totalCalories.rounded())) kcal · + Log")
                                                .font(.caption2)
                                                .foregroundStyle(NutriTheme.primary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .background(NutriTheme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(NutriTheme.border, lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                // Category Sections
                ForEach(MealCategory.allCases) { category in
                    let meals = dayMeals.filter { $0.category == category }
                    let categoryCalories = meals.reduce(0) { $0 + $1.totalCalories }

                    NutriCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(category.displayName, systemImage: category.systemImage)
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text("\(Int(categoryCalories.rounded())) kcal")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                Menu {
                                    Button { appState.openScanner(category: category) } label: {
                                        Label("Scan with Gemini", systemImage: "camera.viewfinder")
                                    }
                                    Button { appState.openFoodSearch(category: category) } label: {
                                        Label("Search Database", systemImage: "magnifyingglass")
                                    }
                                    Button { appState.openManualEntry(category: category) } label: {
                                        Label("Manual Entry", systemImage: "plus.square")
                                    }
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(NutriTheme.primary)
                                }
                            }

                            if meals.isEmpty {
                                Text("No \(category.displayName.lowercased()) logged")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(meals) { meal in
                                    Divider()
                                    Button {
                                        selectedMeal = meal
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 3) {
                                                HStack(spacing: 6) {
                                                    Text(meal.name)
                                                        .font(.subheadline.weight(.semibold))
                                                        .foregroundStyle(.primary)
                                                    if meal.isFavorite {
                                                        Image(systemName: "star.fill")
                                                            .font(.caption2)
                                                            .foregroundStyle(.yellow)
                                                    }
                                                }
                                                HStack(spacing: 10) {
                                                    MacroMiniStat(label: "P", value: meal.totalProtein, color: NutriTheme.proteinColor)
                                                    MacroMiniStat(label: "C", value: meal.totalCarbs, color: NutriTheme.carbsColor)
                                                    MacroMiniStat(label: "F", value: meal.totalFat, color: NutriTheme.fatColor)
                                                }
                                            }
                                            Spacer()
                                            VStack(alignment: .trailing, spacing: 3) {
                                                Text("\(Int(meal.totalCalories.rounded())) kcal")
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(.primary)
                                                    .monospacedDigit()
                                                Text(meal.timestamp.formatted(date: .omitted, time: .shortened))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.vertical, 4)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button {
                                            duplicateMeal(meal)
                                        } label: {
                                            Label("Duplicate to Selected Day", systemImage: "doc.on.doc")
                                        }
                                        Button {
                                            meal.isFavorite.toggle()
                                            try? modelContext.save()
                                        } label: {
                                            Label(meal.isFavorite ? "Remove from Frequent" : "Save as Frequent Meal", systemImage: "star")
                                        }
                                        Button(role: .destructive) {
                                            appState.deleteMeal(meal, in: modelContext)
                                        } label: {
                                            Label("Delete Meal", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    // MARK: - Full Meal History View

    private var mealHistoryList: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search meal history…", text: $historySearchText)
                    .textInputAutocapitalization(.never)
                if !historySearchText.isEmpty {
                    Button { historySearchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .background(NutriTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryFilterChip(title: "All", isSelected: historyCategoryFilter == nil) {
                        historyCategoryFilter = nil
                    }
                    ForEach(MealCategory.allCases) { category in
                        categoryFilterChip(title: category.displayName, isSelected: historyCategoryFilter == category) {
                            historyCategoryFilter = category
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            if filteredHistoryMeals.isEmpty {
                ContentUnavailableView(
                    "No Recorded Meals",
                    systemImage: "fork.knife",
                    description: Text("Meals you scan, search, or enter manually will appear in your local history.")
                )
            } else {
                List {
                    ForEach(filteredHistoryMeals) { meal in
                        Button {
                            selectedMeal = meal
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(meal.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text("\(Int(meal.totalCalories.rounded())) kcal")
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                }
                                HStack {
                                    Text("\(meal.timestamp.formatted(date: .abbreviated, time: .shortened)) · \(meal.category.displayName)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    DataSourceBadge(source: meal.source)
                                }
                                HStack(spacing: 12) {
                                    MacroMiniStat(label: "P", value: meal.totalProtein, color: NutriTheme.proteinColor)
                                    MacroMiniStat(label: "C", value: meal.totalCarbs, color: NutriTheme.carbsColor)
                                    MacroMiniStat(label: "F", value: meal.totalFat, color: NutriTheme.fatColor)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                appState.deleteMeal(meal, in: modelContext)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                duplicateMeal(meal)
                            } label: {
                                Label("Duplicate", systemImage: "doc.on.doc")
                            }
                            .tint(NutriTheme.primary)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func categoryFilterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? NutriTheme.primary : NutriTheme.surface)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func duplicateMeal(_ meal: MealEntry) {
        let timestamp = Calendar.current.isDateInToday(appState.selectedDate) ? Date() : appState.selectedDate
        let copy = meal.duplicate(for: timestamp)
        modelContext.insert(copy)
        try? modelContext.save()
    }
}
