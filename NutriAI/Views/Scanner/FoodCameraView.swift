import PhotosUI
import SwiftData
import SwiftUI

struct FoodCameraView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @Bindable var profile: NutritionProfile

    let initialCategory: MealCategory
    let targetDate: Date

    @StateObject private var camera = CameraManager()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var userHint: String = ""
    @State private var activeAnalysisImage: UIImage?
    @State private var isShowingGeminiSettings = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if let captured = camera.capturedImage {
                    photoConfirmationStage(image: captured)
                } else {
                    liveCameraStage
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        camera.stopSession()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(8)
                            .background(.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(camera.capturedImage == nil ? "Scan Meal" : "Confirm Photo")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if camera.capturedImage == nil && camera.isFlashSupported {
                        Button {
                            camera.isFlashEnabled.toggle()
                        } label: {
                            Image(systemName: camera.isFlashEnabled ? "bolt.fill" : "bolt.slash.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(camera.isFlashEnabled ? .yellow : .white)
                                .padding(8)
                                .background(.black.opacity(0.5))
                                .clipShape(Circle())
                        }
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: Binding(
                get: { activeAnalysisImage != nil },
                set: { if !$0 { activeAnalysisImage = nil } }
            )) {
                if let image = activeAnalysisImage {
                    FoodAnalysisView(
                        profile: profile,
                        image: image,
                        userHint: userHint,
                        initialCategory: initialCategory,
                        targetDate: targetDate,
                        onRetake: {
                            activeAnalysisImage = nil
                            camera.retake()
                        },
                        onMealSaved: {
                            camera.stopSession()
                            dismiss()
                        }
                    )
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
            .onAppear {
                camera.checkPermissionsAndConfigure()
            }
            .onDisappear {
                camera.stopSession()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        camera.setImportedImage(image)
                    }
                    selectedPhotoItem = nil
                }
            }
        }
    }

    // MARK: - Live Camera Stage

    private var liveCameraStage: some View {
        ZStack {
            switch camera.authState {
            case .authorized:
                CameraPreviewView(session: camera.session)
                    .ignoresSafeArea()
                viewfinderOverlay

            case .denied:
                cameraPermissionFallback(
                    icon: "camera.fill",
                    title: "Camera Access Required",
                    message: "Enable camera access in iOS Settings to photograph meals, or choose a meal photo from your Photo Library."
                )

            case .unavailable:
                cameraPermissionFallback(
                    icon: "photo.on.rectangle.angled",
                    title: "Camera Unavailable",
                    message: "No live camera is available on this device or simulator. Import a meal photograph from your Photo Library to test Gemini AI scanning."
                )

            case .unknown:
                ProgressView("Starting camera…")
                    .tint(.white)
                    .foregroundStyle(.white)
            }

            VStack {
                if !appState.hasStoredAPIKey {
                    missingKeyBanner
                        .padding(.top, 56)
                        .padding(.horizontal, 16)
                }

                Spacer()

                VStack(spacing: 16) {
                    Text("Center your plate or drink in clear lighting for best portion estimates")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.black.opacity(0.55))
                        .clipShape(Capsule())

                    HStack(spacing: 36) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            VStack(spacing: 4) {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.title3)
                                Text("Library")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 52)
                            .background(.black.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Button {
                            camera.capturePhoto()
                        } label: {
                            ZStack {
                                Circle()
                                    .strokeBorder(.white, lineWidth: 4)
                                    .frame(width: 76, height: 76)
                                Circle()
                                    .fill(camera.authState == .authorized ? .white : .white.opacity(0.35))
                                    .frame(width: 62, height: 62)
                            }
                        }
                        .disabled(camera.authState != .authorized)

                        Button {
                            isShowingGeminiSettings = true
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: appState.hasStoredAPIKey ? "sparkles" : "key.fill")
                                    .font(.title3)
                                Text("Gemini")
                                    .font(.caption2.weight(.medium))
                            }
                            .foregroundStyle(appState.hasStoredAPIKey ? NutriTheme.primary : .orange)
                            .frame(width: 60, height: 52)
                            .background(.black.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding(.bottom, 28)
            }
        }
    }

    private var viewfinderOverlay: some View {
        GeometryReader { geo in
            let boxSize = min(geo.size.width * 0.80, 320)
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [14, 10]))
                    .frame(width: boxSize, height: boxSize)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .allowsHitTesting(false)
    }

    private func cameraPermissionFallback(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 42))
                .foregroundStyle(NutriTheme.primary)
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                Label("Choose Photo from Library", systemImage: "photo.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(NutriTheme.primary)
                    .clipShape(Capsule())
            }
            .padding(.top, 6)
        }
        .padding(.bottom, 120)
    }

    // MARK: - Photo Confirmation Stage

    private func photoConfirmationStage(image: UIImage) -> some View {
        VStack(spacing: 16) {
            Spacer(minLength: 48)

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)

            if !appState.hasStoredAPIKey {
                missingKeyBanner
                    .padding(.horizontal, 16)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Optional context (improves estimate)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                TextField("e.g., cooked in olive oil, oat milk latte, 200g chicken", text: $userHint)
                    .padding(12)
                    .background(.white.opacity(0.12))
                    .foregroundStyle(.white)
                    .tint(NutriTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(.horizontal, 16)

            HStack(spacing: 12) {
                Button {
                    camera.retake()
                } label: {
                    Label("Retake", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.white.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Button {
                    if appState.hasStoredAPIKey {
                        activeAnalysisImage = image
                    } else {
                        isShowingGeminiSettings = true
                    }
                } label: {
                    Label(appState.hasStoredAPIKey ? "Analyze with Gemini" : "Add API Key", systemImage: "sparkles")
                }
                .buttonStyle(NutriPrimaryButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private var missingKeyBanner: some View {
        Button {
            isShowingGeminiSettings = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "key.fill")
                    .foregroundStyle(.orange)
                Text("Add your personal Gemini API key to analyze meal photos.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                Spacer()
                Text("Set Up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
            }
            .padding(12)
            .background(.black.opacity(0.75))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.orange.opacity(0.6), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
