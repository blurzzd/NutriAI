import SwiftData
import SwiftUI

struct MealEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable var meal: MealEntry
    @Bindable var profile: NutritionProfile

    @State private var itemToEdit: FoodItemEntry?
    @State private var isAddingItem = false

    var body: some View {
        Form {
            Section("Meal Information") {
                TextField("Meal Name", text: $meal.name)
                Picker("Category", selection: Binding(
                    get: { meal.category },
                    set: { meal.category = $0 }
                )) {
                    ForEach(MealCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.systemImage).tag(category)
                    }
                }
                DatePicker("Date & Time", selection: $meal.timestamp)
                Toggle("Frequent / Favorite Meal", isOn: $meal.isFavorite)
                    .tint(NutriTheme.primary)
                TextField("Notes", text: $meal.notes, axis: .vertical)
                    .lineLimit(2...4)
            }

            Section {
                ForEach(meal.items) { item in
                    Button {
                        itemToEdit = item
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("\(item.quantity.cleanString) \(item.unit) · P \(item.protein.cleanString)g · C \(item.carbs.cleanString)g · F \(item.fat.cleanString)g")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(item.calories.rounded())) kcal")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(NutriTheme.primary)
                                .monospacedDigit()
                        }
                    }
                }
                .onDelete(perform: deleteItems)

                Button {
                    isAddingItem = true
                } label: {
                    Label("Add Food Item", systemImage: "plus.circle.fill")
                        .foregroundStyle(NutriTheme.primary)
                }
            } header: {
                Text("Items (\(meal.items.count)) · Total \(Int(meal.totalCalories.rounded())) kcal")
            }
        }
        .navigationTitle("Edit Meal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    try? modelContext.save()
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
        .sheet(item: $itemToEdit) { item in
            NavigationStack {
                PersistedFoodItemEditorSheet(item: item)
            }
        }
        .sheet(isPresented: $isAddingItem) {
            AddDraftFoodItemSheet { draft in
                let newEntry = draft.toFoodItemEntry()
                newEntry.meal = meal
                meal.items.append(newEntry)
                try? modelContext.save()
            }
        }
    }

    private func deleteItems(at offsets: IndexSet) {
        for idx in offsets {
            let removed = meal.items[idx]
            modelContext.delete(removed)
        }
        meal.items.remove(atOffsets: offsets)
        try? modelContext.save()
    }
}

struct PersistedFoodItemEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var item: FoodItemEntry

    @State private var autoScale: Bool = true
    @State private var quantityInput: Double = 100

    var body: some View {
        Form {
            Section("Item & Portion") {
                TextField("Food Name", text: $item.name)
                HStack {
                    Text("Quantity")
                    Spacer()
                    TextField("Qty", value: $quantityInput, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                        .onChange(of: quantityInput) { _, newValue in
                            if autoScale {
                                item.scaleNutrients(toNewQuantity: newValue)
                            } else {
                                item.quantity = max(0, newValue)
                            }
                        }
                }
                TextField("Unit", text: $item.unit)
                Toggle("Auto-scale macros with quantity", isOn: $autoScale)
                    .tint(NutriTheme.primary)
            }

            Section("Nutrition") {
                metricRow("Calories (kcal)", value: $item.calories)
                metricRow("Protein (g)", value: $item.protein)
                metricRow("Carbs (g)", value: $item.carbs)
                metricRow("Fat (g)", value: $item.fat)
                metricRow("Fiber (g)", value: $item.fiber)
                metricRow("Sugar (g)", value: $item.sugar)
                metricRow("Sodium (mg)", value: $item.sodiumMg)
                metricRow("Saturated Fat (g)", value: $item.saturatedFat)
            }
        }
        .navigationTitle("Edit Food Item")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            quantityInput = item.quantity
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }

    private func metricRow(_ label: String, value: Binding<Double>) -> some View {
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
