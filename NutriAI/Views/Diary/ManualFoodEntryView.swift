import SwiftData
import SwiftUI

struct ManualFoodEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var profile: NutritionProfile
    let initialCategory: MealCategory
    let targetDate: Date
    var onSaved: (() -> Void)? = nil

    @State private var foodName: String = ""
    @State private var brand: String = ""
    @State private var selectedCategory: MealCategory
    @State private var servingSize: Double = 100
    @State private var servingUnit: String = "g"
    @State private var servingsCount: Double = 1
    @State private var calories: Double = 0
    @State private var protein: Double = 0
    @State private var carbs: Double = 0
    @State private var fat: Double = 0
    @State private var fiber: Double = 0
    @State private var sugar: Double = 0
    @State private var sodiumMg: Double = 0
    @State private var saturatedFat: Double = 0
    @State private var notes: String = ""
    @State private var saveAsCustomFood: Bool = false

    init(
        profile: NutritionProfile,
        initialCategory: MealCategory,
        targetDate: Date,
        onSaved: (() -> Void)? = nil
    ) {
        self.profile = profile
        self.initialCategory = initialCategory
        self.targetDate = targetDate
        self.onSaved = onSaved
        _selectedCategory = State(initialValue: initialCategory)
    }

    private var canSave: Bool {
        !foodName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section("Food Information") {
                TextField("Food Name (required)", text: $foodName)
                TextField("Brand (optional)", text: $brand)
                Picker("Meal Category", selection: $selectedCategory) {
                    ForEach(MealCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.systemImage).tag(category)
                    }
                }
            }

            Section("Serving & Quantity") {
                HStack {
                    Text("Serving Size")
                    Spacer()
                    TextField("100", value: $servingSize, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                    TextField("g", text: $servingUnit)
                        .frame(width: 60)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Number of Servings")
                    Spacer()
                    TextField("1", value: $servingsCount, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                }
            }

            Section("Nutrition per Serving") {
                metricField("Calories (kcal)", value: $calories)
                metricField("Protein (g)", value: $protein)
                metricField("Carbohydrates (g)", value: $carbs)
                metricField("Fat (g)", value: $fat)
                metricField("Fiber (g)", value: $fiber)
                metricField("Sugar (g)", value: $sugar)
                metricField("Sodium (mg)", value: $sodiumMg)
                metricField("Saturated Fat (g)", value: $saturatedFat)
            }

            Section("Notes & Reuse") {
                TextField("Optional notes", text: $notes, axis: .vertical)
                    .lineLimit(2...4)
                Toggle("Save as Custom Food for future reuse", isOn: $saveAsCustomFood)
                    .tint(NutriTheme.primary)
            }

            if servingsCount != 1 {
                Section("Total Logged (\(servingsCount.cleanString)× servings)") {
                    HStack {
                        Text("Calories")
                        Spacer()
                        Text("\(Int((calories * servingsCount).rounded())) kcal")
                            .fontWeight(.bold)
                            .foregroundStyle(NutriTheme.primary)
                    }
                    HStack(spacing: 14) {
                        MacroMiniStat(label: "P", value: protein * servingsCount, color: NutriTheme.proteinColor)
                        MacroMiniStat(label: "C", value: carbs * servingsCount, color: NutriTheme.carbsColor)
                        MacroMiniStat(label: "F", value: fat * servingsCount, color: NutriTheme.fatColor)
                    }
                }
            }
        }
        .navigationTitle("Manual Food Entry")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add to Diary") {
                    saveManualMeal()
                }
                .fontWeight(.semibold)
                .disabled(!canSave)
            }
        }
    }

    private func metricField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }

    private func saveManualMeal() {
        let trimmedName = foodName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let factor = max(0.05, servingsCount)

        if saveAsCustomFood {
            let custom = CustomFood(
                name: trimmedName,
                brand: trimmedBrand.isEmpty ? nil : trimmedBrand,
                servingSize: servingSize,
                servingUnit: servingUnit,
                calories: calories,
                protein: protein,
                carbs: carbs,
                fat: fat,
                fiber: fiber,
                sugar: sugar,
                sodiumMg: sodiumMg,
                saturatedFat: saturatedFat,
                notes: notes
            )
            modelContext.insert(custom)
        }

        let item = FoodItemEntry(
            name: trimmedName,
            brand: trimmedBrand.isEmpty ? nil : trimmedBrand,
            servingDescription: "\(servingSize.cleanString) \(servingUnit)",
            quantity: (servingSize * factor).rounded(toPlaces: 1),
            unit: servingUnit,
            calories: (calories * factor).rounded(toPlaces: 1),
            protein: (protein * factor).rounded(toPlaces: 1),
            carbs: (carbs * factor).rounded(toPlaces: 1),
            fat: (fat * factor).rounded(toPlaces: 1),
            fiber: (fiber * factor).rounded(toPlaces: 1),
            sugar: (sugar * factor).rounded(toPlaces: 1),
            sodiumMg: (sodiumMg * factor).rounded(toPlaces: 1),
            saturatedFat: (saturatedFat * factor).rounded(toPlaces: 1),
            notes: notes,
            source: saveAsCustomFood ? .customFood : .manual
        )

        let timestamp = Calendar.current.isDateInToday(targetDate) ? Date() : targetDate
        let meal = MealEntry(
            name: trimmedName,
            category: selectedCategory,
            timestamp: timestamp,
            notes: notes,
            source: saveAsCustomFood ? .customFood : .manual,
            items: [item]
        )
        modelContext.insert(meal)
        try? modelContext.save()
        onSaved?()
        dismiss()
    }
}
