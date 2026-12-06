import SwiftData
import SwiftUI

struct FoodAnalysisView: View {
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    let image: UIImage
    let userHint: String
    let initialCategory: MealCategory
    let targetDate: Date
    let onRetake: () -> Void
    let onMealSaved: () -> Void

    @State private var isAnalyzing: Bool = false
    @State private var hasSubmittedOnce: Bool = false
    @State private var analysisResult: GeminiFoodAnalysisResponse?
    @State private var errorState: GeminiServiceError?
    @State private var isShowingGeminiSettings = false
    @State private var isShowingManualFallback = false

    var body: some View {
        Group {
            if let result = analysisResult {
                FoodRecognitionReviewView(
                    profile: profile,
                    capturedImage: image,
                    analysis: result,
                    initialCategory: initialCategory,
                    targetDate: targetDate,
                    onMealSaved: onMealSaved
                )
            } else {
                analysisStatusView
            }
        }
        .navigationBarBackButtonHidden(isAnalyzing)
        .task {
            if !hasSubmittedOnce {
                hasSubmittedOnce = true
                await runAnalysis()
            }
        }
        .sheet(isPresented: $isShowingGeminiSettings) {
            NavigationStack {
                GeminiSettingsView(profile: profile)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isShowingGeminiSettings = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $isShowingManualFallback) {
            NavigationStack {
                ManualFoodEntryView(
                    profile: profile,
                    initialCategory: initialCategory,
                    targetDate: targetDate,
                    onSaved: onMealSaved
                )
            }
        }
    }

    private var analysisStatusView: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 280)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        if isAnalyzing {
                            ZStack {
                                Color.black.opacity(0.35)
                                VStack(spacing: 12) {
                                    ProgressView()
                                        .scaleEffect(1.3)
                                        .tint(.white)
                                    Text("Analyzing with Gemini…")
                                        .font(.headline.weight(.semibold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        }
                    }

                if isAnalyzing {
                    NutriCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(NutriTheme.primary)
                                Text("Estimating foods & nutrition")
                                    .font(.headline)
                                Spacer()
                            }
                            Text("Sending compressed image directly to \(GeminiModelCatalog.displayName(for: profile.selectedGeminiModel)) using your personal Keychain API key.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            EstimateDisclaimerBanner(compact: true)
                        }
                    }
                } else if let error = errorState {
                    NutriCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.title3)
                                    .foregroundStyle(NutriTheme.dangerColor)
                                Text(errorTitle(for: error))
                                    .font(.headline)
                            }
                            Text(error.localizedDescription)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            VStack(spacing: 10) {
                                if error == .invalidAPIKey || error == .missingAPIKey {
                                    Button("Configure Gemini API Key") {
                                        isShowingGeminiSettings = true
                                    }
                                    .buttonStyle(NutriPrimaryButtonStyle())
                                } else {
                                    Button("Retry Analysis") {
                                        Task { await runAnalysis() }
                                    }
                                    .buttonStyle(NutriPrimaryButtonStyle())
                                }

                                HStack(spacing: 10) {
                                    Button("Retake Photo") {
                                        onRetake()
                                    }
                                    .buttonStyle(NutriSecondaryButtonStyle())

                                    Button("Log Manually") {
                                        isShowingManualFallback = true
                                    }
                                    .buttonStyle(NutriSecondaryButtonStyle())
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(NutriTheme.canvas.ignoresSafeArea())
        .navigationTitle("AI Food Analysis")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func errorTitle(for error: GeminiServiceError) -> String {
        switch error {
        case .missingAPIKey: return "API Key Not Configured"
        case .invalidAPIKey: return "Invalid Gemini API Key"
        case .rateLimited: return "Gemini Rate Limit Reached"
        case .networkError: return "Network Connection Failed"
        case .unclearImage: return "Could Not Identify Food Clearly"
        case .malformedResponse: return "Unexpected AI Response"
        case .serverError: return "Gemini Service Error"
        case .imageEncodingFailed: return "Image Processing Failed"
        }
    }

    private func runAnalysis() async {
        // Guard against duplicate in-flight submissions.
        guard !isAnalyzing else { return }
        isAnalyzing = true
        errorState = nil

        do {
            let result = try await appState.geminiService.analyzeFoodImage(
                image,
                modelID: profile.selectedGeminiModel,
                userNote: userHint
            )
            analysisResult = result
        } catch let serviceError as GeminiServiceError {
            errorState = serviceError
            appState.lastGeminiError = serviceError.localizedDescription
        } catch {
            let wrapped = GeminiServiceError.networkError(error.localizedDescription)
            errorState = wrapped
            appState.lastGeminiError = wrapped.localizedDescription
        }

        isAnalyzing = false
    }
}
