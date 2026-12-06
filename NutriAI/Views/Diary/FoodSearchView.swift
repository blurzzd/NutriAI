import SwiftData
import SwiftUI

struct FoodSearchView: View {
    enum SearchScope: String, CaseIterable {
        case localDB = "Reference DB"
        case onlineOFF = "Online"
        case custom = "Custom"
        case recent = "Recent"
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    @Bindable var profile: NutritionProfile
    let initialCategory: MealCategory
    let targetDate: Date

    @Query(sort: \CustomFood.createdAt, order: .reverse) private var customFoods: [CustomFood]
    @Query(sort: \MealEntry.timestamp, order: .reverse) private var recentMeals: [MealEntry]

    @State private var searchText: String = ""
    @State private var scope: SearchScope = .localDB
    @State private var selectedFoodCategory: String = "All"
    @State private var onlineResults: [DatabaseFoodItem] = []
    @State private var isSearchingOnline: Bool = false
    @State private var onlineError: String?
    @State private var selectedItemForLogging: DatabaseFoodItem?

    private var localResults: [DatabaseFoodItem] {
        appState.foodDatabase.searchLocal(query: searchText, category: selectedFoodCategory)
    }

    private var filteredCustomFoods: [CustomFood] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return customFoods }
        return customFoods.filter {
            $0.name.lowercased().contains(q) || ($0.brand?.lowercased().contains(q) ?? false)
        }
    }

    private var recentFoodItems: [DatabaseFoodItem] {
        var seen = Set<String>()
        var list: [DatabaseFoodItem] = []
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for meal in recentMeals {
            for item in meal.items {
                let key = item.name.lowercased()
                guard !seen.contains(key) else { continue }
                if !q.isEmpty && !key.contains(q) { continue }
                seen.insert(key)
                list.append(DatabaseFoodItem(
                    id: "recent-\(item.id.uuidString)",
                    name: item.name,
                    brand: item.brand,
                    category: meal.category.displayName,
                    ingredients: item.ingredients,
                    servingSize: max(1, item.quantity),
                    servingUnit: item.unit,
                    servingDescription: item.servingDescription.isEmpty ? "\(item.quantity.cleanString) \(item.unit)" : item.servingDescription,
                    calories: item.calories,
                    protein: item.protein,
                    carbs: item.carbs,
                    fat: item.fat,
                    fiber: item.fiber,
                    sugar: item.sugar,
                    sodiumMg: item.sodiumMg,
                    saturatedFat: item.saturatedFat,
                    source: item.source
                ))
            }
        }
        return list
    }

    var body: some View {
        VStack(spacing: 10) {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search food, ingredient, brand, or meal…", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit {
                        if scope == .onlineOFF {
                            Task { await performOnlineSearch() }
                        }
                    }
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(11)
            .background(NutriTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 16)

            Picker("Database Source", selection: $scope) {
                ForEach(SearchScope.allCases, id: \.self) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            if scope == .localDB {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(appState.foodDatabase.availableCategories, id: \.self) { cat in
                            Button {
                                selectedFoodCategory = cat
                            } label: {
                                Text(cat)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selectedFoodCategory == cat ? .white : .primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedFoodCategory == cat ? NutriTheme.primary : NutriTheme.surface)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            resultListView
        }
        .background(NutriTheme.canvas.ignoresSafeArea())
        .navigationTitle("Search Foods")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
        .sheet(item: $selectedItemForLogging) { item in
            NavigationStack {
                FoodServingAddSheet(
                    item: item,
                    initialCategory: initialCategory,
                    targetDate: targetDate
                ) {
                    dismiss()
                }
            }
        }
    }

    @ViewBuilder
    private var resultListView: some View {
        switch scope {
        case .localDB:
            if localResults.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                List(localResults) { food in
                    foodRow(food)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }

        case .onlineOFF:
            VStack(spacing: 8) {
                HStack {
                    Text("Powered by Open Food Facts public database")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Search") {
                        Task { await performOnlineSearch() }
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(NutriTheme.primary)
                    .disabled(searchText.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 || isSearchingOnline)
                }
                .padding(.horizontal, 16)

                if isSearchingOnline {
                    Spacer()
                    ProgressView("Searching Open Food Facts…")
                    Spacer()
                } else if let onlineError {
                    ContentUnavailableView("Search Unavailable", systemImage: "wifi.slash", description: Text(onlineError))
                } else if onlineResults.isEmpty {
                    ContentUnavailableView(
                        "Search Packaged Products",
                        systemImage: "barcode.viewfinder",
                        description: Text("Enter a brand or product name and tap Search to query real Open Food Facts nutrition records.")
                    )
                } else {
                    List(onlineResults) { food in
                        foodRow(food)
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }

        case .custom:
            if filteredCustomFoods.isEmpty {
                ContentUnavailableView(
                    "No Custom Foods Yet",
                    systemImage: "star.square",
                    description: Text("Enable \"Save as Custom Food\" during Manual Entry to build your reusable food list.")
                )
            } else {
                List(filteredCustomFoods) { custom in
                    let mapped = DatabaseFoodItem(
                        id: "custom-\(custom.id.uuidString)",
                        name: custom.name,
                        brand: custom.brand,
                        category: "Custom",
                        servingSize: custom.servingSize,
                        servingUnit: custom.servingUnit,
                        servingDescription: "\(custom.servingSize.cleanString) \(custom.servingUnit)",
                        calories: custom.calories,
                        protein: custom.protein,
                        carbs: custom.carbs,
                        fat: custom.fat,
                        fiber: custom.fiber,
                        sugar: custom.sugar,
                        sodiumMg: custom.sodiumMg,
                        saturatedFat: custom.saturatedFat,
                        source: .customFood
                    )
                    foodRow(mapped)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }

        case .recent:
            if recentFoodItems.isEmpty {
                ContentUnavailableView(
                    "No Recent Foods",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Foods you have previously logged will appear here for fast reuse.")
                )
            } else {
                List(recentFoodItems) { food in
                    foodRow(food)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func foodRow(_ food: DatabaseFoodItem) -> some View {
        Button {
            selectedItemForLogging = food
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        HStack(spacing: 6) {
                            if let brand = food.brand, !brand.isEmpty {
                                Text(brand)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(NutriTheme.primary)
                            }
                            Text(food.servingDescription)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text("\(Int(food.calories.rounded())) kcal")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                }

                HStack(spacing: 10) {
                    MacroMiniStat(label: "P", value: food.protein, color: NutriTheme.proteinColor)
                    MacroMiniStat(label: "C", value: food.carbs, color: NutriTheme.carbsColor)
                    MacroMiniStat(label: "F", value: food.fat, color: NutriTheme.fatColor)
                    Spacer()
                    DataSourceBadge(source: food.source)
                }
            }
            .padding(.vertical, 3)
        }
    }

    private func performOnlineSearch() async {
        isSearchingOnline = true
        onlineError = nil
        do {
            onlineResults = try await appState.foodDatabase.searchOpenFoodFacts(query: searchText)
        } catch {
            onlineError = "Could not reach Open Food Facts (\(error.localizedDescription)). Reference DB works offline."
        }
        isSearchingOnline = false
    }
}

// MARK: - Serving Size & Quantity Selector Sheet

struct FoodServingAddSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let item: DatabaseFoodItem
    let targetDate: Date
    let onAdded: () -> Void

    @State private var selectedCategory: MealCategory
    @State private var servings: Double = 1.0

    init(
        item: DatabaseFoodItem,
        initialCategory: MealCategory,
        targetDate: Date,
        onAdded: @escaping () -> Void
    ) {
        self.item = item
        self.targetDate = targetDate
        self.onAdded = onAdded
        _selectedCategory = State(initialValue: initialCategory)
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.name)
                        .font(.headline)
                    if let brand = item.brand, !brand.isEmpty {
                        Text(brand).font(.subheadline).foregroundStyle(.secondary)
                    }
                    DataSourceBadge(source: item.source)
                }
                .padding(.vertical, 4)
            }

            Section("Portion & Meal") {
                Picker("Meal Category", selection: $selectedCategory) {
                    ForEach(MealCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.systemImage).tag(category)
                    }
                }

                HStack {
                    Text("Servings (\(item.servingDescription))")
                        .font(.subheadline)
                    Spacer()
                    TextField("1.0", value: $servings, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 72)
                }

                HStack(spacing: 8) {
                    ForEach([0.5, 1.0, 1.5, 2.0], id: \.self) { mult in
                        Button("\(mult.cleanString)×") {
                            servings = mult
                        }
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(servings == mult ? NutriTheme.primary : NutriTheme.surfaceElevated)
                        .foregroundStyle(servings == mult ? .white : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("Calculated Nutrition") {
                HStack {
                    Text("Calories")
                    Spacer()
                    Text("\(Int((item.calories * servings).rounded())) kcal")
                        .fontWeight(.bold)
                        .foregroundStyle(NutriTheme.primary)
                        .monospacedDigit()
                }
                nutritionLine("Protein", grams: item.protein * servings)
                nutritionLine("Carbohydrates", grams: item.carbs * servings)
                nutritionLine("Fat", grams: item.fat * servings)
                nutritionLine("Fiber", grams: item.fiber * servings)
                nutritionLine("Sugar", grams: item.sugar * servings)
                HStack {
                    Text("Sodium")
                    Spacer()
                    Text("\(Int((item.sodiumMg * servings).rounded())) mg")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .navigationTitle("Add Food")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add") {
                    let foodEntry = item.toFoodItemEntry(servings: servings)
                    let timestamp = Calendar.current.isDateInToday(targetDate) ? Date() : targetDate
                    let meal = MealEntry(
                        name: item.name,
                        category: selectedCategory,
                        timestamp: timestamp,
                        source: item.source,
                        items: [foodEntry]
                    )
                    modelContext.insert(meal)
                    try? modelContext.save()
                    dismiss()
                    onAdded()
                }
                .fontWeight(.semibold)
            }
        }
    }

    private func nutritionLine(_ label: String, grams: Double) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text("\(grams.cleanString) g")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}
