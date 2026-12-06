import SwiftData
import SwiftUI

struct FoodRecognitionReviewView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    let capturedImage: UIImage
    let analysis: GeminiFoodAnalysisResponse
    let initialCategory: MealCategory
    let targetDate: Date
    let onMealSaved: () -> Void

    @State private var mealName: String
    @State private var selectedCategory: MealCategory
    @State private var mealNotes: String = ""
    @State private var editableFoods: [EditableScannedFood]
    @State private var editingFoodIndex: Int?
    @State private var isAddingManualItem = false

    init(
        profile: NutritionProfile,
        capturedImage: UIImage,
        analysis: GeminiFoodAnalysisResponse,
        initialCategory: MealCategory,
        targetDate: Date,
        onMealSaved: @escaping () -> Void
    ) {
        self.profile = profile
        self.capturedImage = capturedImage
        self.analysis = analysis
        self.initialCategory = initialCategory
        self.targetDate = targetDate
        self.onMealSaved = onMealSaved
        _mealName = State(initialValue: analysis.mealName)
        _selectedCategory = State(initialValue: initialCategory)
        _editableFoods = State(initialValue: analysis.foods.map(EditableScannedFood.init(from:)))
    }

    private var totalCalories: Double { editableFoods.reduce(0) { $0 + $1.calories } }
    private var totalProtein: Double { editableFoods.reduce(0) { $0 + $1.protein } }
    private var totalCarbs: Double { editableFoods.reduce(0) { $0 + $1.carbs } }
    private var totalFat: Double { editableFoods.reduce(0) { $0 + $1.fat } }
    private var totalFiber: Double { editableFoods.reduce(0) { $0 + $1.fiber } }
    private var totalSugar: Double { editableFoods.reduce(0) { $0 + $1.sugar } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                EstimateDisclaimerBanner()

                // Photo & Meal Metadata Card
                NutriCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            Image(uiImage: capturedImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            VStack(alignment: .leading, spacing: 6) {
                                TextField("Meal Name", text: $mealName)
                                    .font(.headline.weight(.bold))
                                HStack(spacing: 6) {
                                    DataSourceBadge(source: .aiEstimate)
                                    ConfidenceBadge(confidence: analysis.overallConfidence)
                                }
                            }
                        }

                        Divider()

                        HStack {
                            Text("Meal Category")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Picker("Category", selection: $selectedCategory) {
                                ForEach(MealCategory.allCases) { category in
                                    Label(category.displayName, systemImage: category.systemImage).tag(category)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                }

                // Total Nutrition Summary
                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Estimated Meal Total")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(Int(totalCalories.rounded())) kcal")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(NutriTheme.primary)
                                .monospacedDigit()
                        }

                        HStack(spacing: 10) {
                            macroTile("Protein", value: totalProtein, color: NutriTheme.proteinColor)
                            macroTile("Carbs", value: totalCarbs, color: NutriTheme.carbsColor)
                            macroTile("Fat", value: totalFat, color: NutriTheme.fatColor)
                        }

                        HStack(spacing: 16) {
                            Text("Fiber: \(totalFiber.cleanString)g")
                            Text("Sugar: \(totalSugar.cleanString)g")
                            Spacer()
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    }
                }

                // Detected Items List
                NutriSectionHeader(title: "Detected Items (\(editableFoods.count))", actionTitle: "+ Add Item") {
                    isAddingManualItem = true
                }

                ForEach(Array(editableFoods.enumerated()), id: \.element.id) { index, item in
                    NutriCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.subheadline.weight(.bold))
                                    Text("\(item.quantity.cleanString) \(item.unit)" + (item.preparationMethod.isEmpty ? "" : " · \(item.preparationMethod)"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("\(Int(item.calories.rounded())) kcal")
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                    if let conf = item.confidence {
                                        ConfidenceBadge(confidence: conf)
                                    }
                                }
                            }

                            HStack(spacing: 12) {
                                MacroMiniStat(label: "P", value: item.protein, color: NutriTheme.proteinColor)
                                MacroMiniStat(label: "C", value: item.carbs, color: NutriTheme.carbsColor)
                                MacroMiniStat(label: "F", value: item.fat, color: NutriTheme.fatColor)
                                Spacer()
                            }

                            if !item.ingredients.isEmpty {
                                Text("Visible ingredients: \(item.ingredients.joined(separator: ", "))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            if !item.notes.isEmpty {
                                Text(item.notes)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .italic()
                            }

                            HStack(spacing: 12) {
                                Button {
                                    editingFoodIndex = index
                                } label: {
                                    Label("Edit Portion & Macros", systemImage: "pencil")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(NutriTheme.primary)
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                if editableFoods.count > 1 {
                                    Button(role: .destructive) {
                                        withAnimation {
                                            editableFoods.remove(at: index)
                                        }
                                    } label: {
                                        Label("Remove", systemImage: "trash")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(NutriTheme.dangerColor)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.top, 2)
                        }
                    }
                }

                // Explicit confirmation action (never auto-adds unverified meals)
                Button {
                    confirmAndSaveMeal()
                } label: {
                    Label("Confirm & Add to Food Diary", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(NutriPrimaryButtonStyle())
                .disabled(editableFoods.isEmpty)
                .padding(.top, 4)

                Text(profile.saveMealPhotos
                     ? "Meal Photo History is enabled: this photo will be stored locally on your device."
                     : "Meal Photo History is off: this photograph will be discarded immediately after saving.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(NutriTheme.canvas.ignoresSafeArea())
        .navigationTitle("Review AI Estimate")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: Binding(
            get: { editingFoodIndex != nil },
            set: { if !$0 { editingFoodIndex = nil } }
        )) {
            if let idx = editingFoodIndex, editableFoods.indices.contains(idx) {
                EditableFoodItemSheet(item: $editableFoods[idx])
            }
        }
        .sheet(isPresented: $isAddingManualItem) {
            AddDraftFoodItemSheet { newItem in
                editableFoods.append(newItem)
            }
        }
    }

    private func macroTile(_ title: String, value: Double, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(value.cleanString)g")
                .font(.headline.weight(.bold))
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func confirmAndSaveMeal() {
        let savedFilename: String? = profile.saveMealPhotos
            ? appState.imageStorage.saveMealPhoto(capturedImage)
            : nil

        let timestamp = Calendar.current.isDateInToday(targetDate) ? Date() : targetDate
        let trimmedName = mealName.trimmingCharacters(in: .whitespacesAndNewlines)
        let foodEntries = editableFoods.map { $0.toFoodItemEntry() }

        let meal = MealEntry(
            name: trimmedName.isEmpty ? "Scanned Meal" : trimmedName,
            category: selectedCategory,
            timestamp: timestamp,
            notes: mealNotes,
            source: .aiEstimate,
            overallConfidence: analysis.overallConfidence,
            photoFilename: savedFilename,
            items: foodEntries
        )
        modelContext.insert(meal)
        try? modelContext.save()
        onMealSaved()
    }
}

// MARK: - Edit Single Detected Food Item Sheet

struct EditableFoodItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var item: EditableScannedFood

    @State private var draft: EditableScannedFood
    @State private var autoScaleNutrients: Bool = true

    init(item: Binding<EditableScannedFood>) {
        self._item = item
        self._draft = State(initialValue: item.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Food Details") {
                    TextField("Food Name", text: $draft.name)
                    HStack {
                        Text("Quantity")
                        Spacer()
                        TextField("Qty", value: Binding(
                            get: { draft.quantity },
                            set: { newQty in
                                if autoScaleNutrients {
                                    draft.rescale(to: newQty)
                                } else {
                                    draft.quantity = max(0, newQty)
                                }
                            }
                        ), format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                    }
                    TextField("Unit (g, oz, ml, serving)", text: $draft.unit)
                    Toggle("Scale nutrition proportionally with quantity", isOn: $autoScaleNutrients)
                        .tint(NutriTheme.primary)
                    TextField("Preparation method (optional)", text: $draft.preparationMethod)
                }

                Section("Nutritional Values") {
                    numberRow("Calories (kcal)", value: $draft.calories)
                    numberRow("Protein (g)", value: $draft.protein)
                    numberRow("Carbs (g)", value: $draft.carbs)
                    numberRow("Fat (g)", value: $draft.fat)
                    numberRow("Fiber (g)", value: $draft.fiber)
                    numberRow("Sugar (g)", value: $draft.sugar)
                    numberRow("Sodium (mg)", value: $draft.sodiumMg)
                    numberRow("Saturated Fat (g)", value: $draft.saturatedFat)
                }

                Section("Notes") {
                    TextField("Optional notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Edit Food Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        item = draft
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func numberRow(_ label: String, value: Binding<Double>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }
}

struct AddDraftFoodItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: (EditableScannedFood) -> Void

    @State private var draft = EditableScannedFood(
        name: "",
        quantity: 100,
        unit: "g",
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        source: .manual
    )

    var body: some View {
        NavigationStack {
            Form {
                Section("New Item") {
                    TextField("Food name", text: $draft.name)
                    HStack {
                        Text("Quantity")
                        Spacer()
                        TextField("100", value: $draft.quantity, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                    TextField("Unit (g, ml, piece)", text: $draft.unit)
                }
                Section("Nutrition") {
                    numberRow("Calories (kcal)", value: $draft.calories)
                    numberRow("Protein (g)", value: $draft.protein)
                    numberRow("Carbs (g)", value: $draft.carbs)
                    numberRow("Fat (g)", value: $draft.fat)
                    numberRow("Fiber (g)", value: $draft.fiber)
                    numberRow("Sugar (g)", value: $draft.sugar)
                }
            }
            .navigationTitle("Add Food Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func numberRow(_ label: String, value: Binding<Double>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }
}
