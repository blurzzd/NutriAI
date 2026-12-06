import SwiftData
import SwiftUI

struct MealDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    @Bindable var meal: MealEntry
    @Bindable var profile: NutritionProfile

    @State private var isEditing = false
    @State private var showDeleteConfirm = false
    @State private var showDuplicateToast = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let filename = meal.photoFilename,
                   let img = appState.imageStorage.loadMealPhoto(filename: filename) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                if meal.source.isAIGenerated {
                    EstimateDisclaimerBanner(compact: true)
                }

                NutriCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(meal.name)
                                    .font(.title3.weight(.bold))
                                Text("\(meal.category.displayName) · \(meal.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                meal.isFavorite.toggle()
                                try? modelContext.save()
                            } label: {
                                Image(systemName: meal.isFavorite ? "star.fill" : "star")
                                    .font(.title3)
                                    .foregroundStyle(meal.isFavorite ? .yellow : .secondary)
                            }
                        }

                        HStack(spacing: 8) {
                            DataSourceBadge(source: meal.source)
                            if let conf = meal.overallConfidence {
                                ConfidenceBadge(confidence: conf)
                            }
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Total Calories")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("\(Int(meal.totalCalories.rounded())) kcal")
                                    .font(.title2.weight(.bold))
                                    .foregroundStyle(NutriTheme.primary)
                                    .monospacedDigit()
                            }
                            Spacer()
                            HStack(spacing: 14) {
                                statColumn("Protein", value: "\(meal.totalProtein.cleanString)g", color: NutriTheme.proteinColor)
                                statColumn("Carbs", value: "\(meal.totalCarbs.cleanString)g", color: NutriTheme.carbsColor)
                                statColumn("Fat", value: "\(meal.totalFat.cleanString)g", color: NutriTheme.fatColor)
                            }
                        }

                        Divider()

                        HStack(spacing: 16) {
                            Text("Fiber: \(meal.totalFiber.cleanString)g")
                            Text("Sugar: \(meal.totalSugar.cleanString)g")
                            Text("Sodium: \(Int(meal.totalSodiumMg.rounded()))mg")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                        if !meal.notes.isEmpty {
                            Text(meal.notes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                NutriSectionHeader(title: "Food Items (\(meal.items.count))")

                ForEach(meal.items) { item in
                    NutriCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.subheadline.weight(.semibold))
                                    Text("\(item.quantity.cleanString) \(item.unit)" + (item.preparationMethod.map { " · \($0)" } ?? ""))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(Int(item.calories.rounded())) kcal")
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                            }
                            HStack(spacing: 12) {
                                MacroMiniStat(label: "P", value: item.protein, color: NutriTheme.proteinColor)
                                MacroMiniStat(label: "C", value: item.carbs, color: NutriTheme.carbsColor)
                                MacroMiniStat(label: "F", value: item.fat, color: NutriTheme.fatColor)
                                Spacer()
                                DataSourceBadge(source: item.source)
                            }
                            if !item.notes.isEmpty {
                                Text(item.notes)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        let copy = meal.duplicate(for: Date())
                        modelContext.insert(copy)
                        try? modelContext.save()
                        showDuplicateToast = true
                    } label: {
                        Label("Duplicate to Today", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(NutriSecondaryButtonStyle())

                    Button {
                        isEditing = true
                    } label: {
                        Label("Edit Meal", systemImage: "pencil")
                    }
                    .buttonStyle(NutriPrimaryButtonStyle())
                }

                if showDuplicateToast {
                    Text("Duplicated meal to today's diary.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NutriTheme.primary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("Delete Meal", systemImage: "trash")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .foregroundStyle(NutriTheme.dangerColor)
            }
            .padding(16)
        }
        .background(NutriTheme.canvas.ignoresSafeArea())
        .navigationTitle("Meal Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                MealEditorView(meal: meal, profile: profile)
            }
        }
        .alert("Delete this meal?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                appState.deleteMeal(meal, in: modelContext)
                dismiss()
            }
        } message: {
            Text("This removes \"\(meal.name)\" and updates your daily nutrition totals.")
        }
    }

    private func statColumn(_ title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }
}
