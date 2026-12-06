import Foundation
import UIKit

/// Direct client for Google's Gemini REST API using the user's own API key (BYOK).
/// No developer-operated proxy or shared API key is ever used.
final class GeminiService {
    static let baseURL = URL(string: "https://generativelanguage.googleapis.com/v1beta")!

    private let session: URLSession
    private let keychain: KeychainStoring

    init(
        session: URLSession = .shared,
        keychain: KeychainStoring = KeychainService.shared
    ) {
        self.session = session
        self.keychain = keychain
    }

    // MARK: - API Key Validation & Model Discovery

    /// Validates a candidate API key against Google's models endpoint and returns available Gemini models.
    func validateAPIKey(_ candidateKey: String) async throws -> [GeminiModelOption] {
        let trimmed = candidateKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw GeminiServiceError.missingAPIKey
        }
        return try await fetchAvailableModels(usingAPIKey: trimmed)
    }

    /// Tests connectivity with the currently stored Keychain API key and verifies the selected model.
    func testStoredConnection(selectedModel: String) async throws -> [GeminiModelOption] {
        guard let key = try? keychain.readAPIKey(), !key.isEmpty else {
            throw GeminiServiceError.missingAPIKey
        }
        let models = try await fetchAvailableModels(usingAPIKey: key)
        // Verify selected model endpoint if it isn't already in the returned page.
        if !models.contains(where: { $0.id == selectedModel }) {
            try await verifyModelReachable(modelID: selectedModel, apiKey: key)
        }
        return models
    }

    func fetchAvailableModels(usingAPIKey apiKey: String? = nil) async throws -> [GeminiModelOption] {
        let resolvedKey: String
        if let provided = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !provided.isEmpty {
            resolvedKey = provided
        } else if let stored = try? keychain.readAPIKey(), !stored.isEmpty {
            resolvedKey = stored
        } else {
            throw GeminiServiceError.missingAPIKey
        }

        let url = Self.baseURL.appendingPathComponent("models")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        // Pass API key via header rather than URL query parameters to avoid leaking it into URL logs.
        request.setValue(resolvedKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await performRequest(request)
        try validateHTTPResponse(response, data: data)

        guard let listResponse = try? JSONDecoder().decode(GeminiModelListAPIResponse.self, from: data) else {
            throw GeminiServiceError.malformedResponse("Unexpected model list format")
        }

        let compatible = listResponse.models
            .filter { model in
                let methods = model.supportedGenerationMethods ?? []
                let name = model.shortID.lowercased()
                return methods.contains("generateContent")
                    && name.contains("gemini")
                    && !name.contains("embedding")
                    && !name.contains("aqa")
                    && !name.contains("imagen")
                    && !name.contains("tts")
            }
            .map { apiModel in
                let curated = GeminiModelCatalog.curatedModels.first(where: { $0.id == apiModel.shortID })
                return GeminiModelOption(
                    id: apiModel.shortID,
                    displayName: curated?.displayName ?? (apiModel.displayName ?? apiModel.shortID),
                    summary: curated?.summary ?? (apiModel.description ?? "Supports multimodal generateContent"),
                    isRecommended: curated?.isRecommended ?? false
                )
            }

        if compatible.isEmpty {
            return GeminiModelCatalog.curatedModels
        }

        // Prioritize recommended & curated models at the top, followed by remaining models alphabetically.
        let curatedOrder = Dictionary(uniqueKeysWithValues: GeminiModelCatalog.curatedModels.enumerated().map { ($1.id, $0) })
        return compatible.sorted { lhs, rhs in
            let lRank = curatedOrder[lhs.id] ?? Int.max
            let rRank = curatedOrder[rhs.id] ?? Int.max
            if lRank != rRank { return lRank < rRank }
            return lhs.id < rhs.id
        }
    }

    private func verifyModelReachable(modelID: String, apiKey: String) async throws {
        let sanitizedModel = sanitizeModelID(modelID)
        let url = Self.baseURL.appendingPathComponent("models/\(sanitizedModel)")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let (data, response) = try await performRequest(request)
        try validateHTTPResponse(response, data: data)
    }

    // MARK: - Food Image Analysis

    func analyzeFoodImage(
        _ image: UIImage,
        modelID: String,
        userNote: String? = nil
    ) async throws -> GeminiFoodAnalysisResponse {
        guard let compressedData = ImagePreprocessor.prepareJPEGData(from: image) else {
            throw GeminiServiceError.imageEncodingFailed
        }
        return try await analyzeFoodImageData(
            compressedData,
            mimeType: "image/jpeg",
            modelID: modelID,
            userNote: userNote
        )
    }

    func analyzeFoodImageData(
        _ imageData: Data,
        mimeType: String = "image/jpeg",
        modelID: String,
        userNote: String? = nil
    ) async throws -> GeminiFoodAnalysisResponse {
        guard let apiKey = try? keychain.readAPIKey(), !apiKey.isEmpty else {
            throw GeminiServiceError.missingAPIKey
        }
        guard !imageData.isEmpty else {
            throw GeminiServiceError.imageEncodingFailed
        }

        let sanitizedModel = sanitizeModelID(modelID)
        let url = Self.baseURL.appendingPathComponent("models/\(sanitizedModel):generateContent")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let payload = Self.buildFoodAnalysisPayload(
            imageBase64: imageData.base64EncodedString(),
            mimeType: mimeType,
            userNote: userNote
        )

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        } catch {
            throw GeminiServiceError.imageEncodingFailed
        }

        let (data, response) = try await performRequest(request)
        try validateHTTPResponse(response, data: data)

        return try Self.parseAnalysisResponse(from: data)
    }

    // MARK: - Prompt & Structured Schema Construction

    static func foodAnalysisPrompt(userNote: String? = nil) -> String {
        var prompt = """
        You are an advanced food recognition and nutritional estimation system for NutriAI, an independent calorie and nutrition tracking application.

        Analyze the submitted photograph and identify all visible food and beverage items (including full meals, side dishes, snacks, desserts, packaged items with visible nutrition labels, restaurant dishes, and drinks).

        For every identifiable food or beverage item:
        - Identify the food clearly.
        - Estimate its serving size and weight in grams (or ml for beverages) where reasonably possible.
        - Identify visible ingredients only when visually supported.
        - Estimate calories (kcal), protein (g), carbohydrates (g), fat (g), fiber (g), sugar (g), sodium (mg), and saturated fat (g).
        - Identify the likely cooking or preparation method where visually apparent (e.g., grilled, baked, fried, raw, steamed).
        - Provide a confidence score between 0.0 and 1.0.
        - Explain any visual uncertainty in the notes field (such as hidden cooking oil, sauces, or obscured portions).

        Important rules:
        - If multiple distinct foods are visible, analyze each food separately. Do not merge distinct items into one entry unless the dish is genuinely a single mixed meal (such as a stew or smoothie).
        - Do not invent ingredients that cannot reasonably be inferred from the image.
        - Do not claim exact laboratory measurements; provide reasonable visual portion estimates.
        - Ensure total nutritional values equal the exact sum of the individual items.
        - If the photograph is blurry, dark, shows no food/beverages, or is too unclear to estimate reliably, set "success" to false, return an empty "foods" array, and explain what would help in "clarification_needed". Do not fabricate foods.
        - Always set "requires_user_confirmation" to true.
        Return ONLY valid JSON matching the requested schema.
        """

        if let note = userNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            prompt += "\n\nAdditional context provided by the user: \(note)"
        }

        return prompt
    }

    static func buildFoodAnalysisPayload(
        imageBase64: String,
        mimeType: String,
        userNote: String? = nil
    ) -> [String: Any] {
        let foodItemSchema: [String: Any] = [
            "type": "OBJECT",
            "properties": [
                "name": ["type": "STRING"],
                "serving_size": ["type": "STRING"],
                "quantity": ["type": "NUMBER"],
                "unit": ["type": "STRING"],
                "calories": ["type": "NUMBER"],
                "protein": ["type": "NUMBER"],
                "carbs": ["type": "NUMBER"],
                "fat": ["type": "NUMBER"],
                "fiber": ["type": "NUMBER"],
                "sugar": ["type": "NUMBER"],
                "sodium_mg": ["type": "NUMBER"],
                "saturated_fat": ["type": "NUMBER"],
                "preparation_method": ["type": "STRING"],
                "ingredients": [
                    "type": "ARRAY",
                    "items": ["type": "STRING"]
                ],
                "confidence": ["type": "NUMBER"],
                "notes": ["type": "STRING"]
            ],
            "required": ["name", "quantity", "unit", "calories", "protein", "carbs", "fat", "fiber", "sugar", "confidence", "notes"]
        ]

        let totalsSchema: [String: Any] = [
            "type": "OBJECT",
            "properties": [
                "calories": ["type": "NUMBER"],
                "protein": ["type": "NUMBER"],
                "carbs": ["type": "NUMBER"],
                "fat": ["type": "NUMBER"],
                "fiber": ["type": "NUMBER"],
                "sugar": ["type": "NUMBER"],
                "sodium_mg": ["type": "NUMBER"],
                "saturated_fat": ["type": "NUMBER"]
            ],
            "required": ["calories", "protein", "carbs", "fat", "fiber", "sugar"]
        ]

        let responseSchema: [String: Any] = [
            "type": "OBJECT",
            "properties": [
                "success": ["type": "BOOLEAN"],
                "meal_name": ["type": "STRING"],
                "foods": [
                    "type": "ARRAY",
                    "items": foodItemSchema
                ],
                "total": totalsSchema,
                "overall_confidence": ["type": "NUMBER"],
                "requires_user_confirmation": ["type": "BOOLEAN"],
                "clarification_needed": ["type": "STRING"]
            ],
            "required": ["success", "meal_name", "foods", "total", "overall_confidence", "requires_user_confirmation"]
        ]

        return [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": foodAnalysisPrompt(userNote: userNote)],
                        [
                            "inline_data": [
                                "mime_type": mimeType,
                                "data": imageBase64
                            ]
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.2,
                "responseMimeType": "application/json",
                "responseSchema": responseSchema
            ]
        ]
    }

    // MARK: - Response Parsing

    static func parseAnalysisResponse(from responseData: Data) throws -> GeminiFoodAnalysisResponse {
        let envelope: GeminiGenerateContentEnvelope
        do {
            envelope = try JSONDecoder().decode(GeminiGenerateContentEnvelope.self, from: responseData)
        } catch {
            throw GeminiServiceError.malformedResponse("Invalid Gemini API envelope")
        }

        if let blockReason = envelope.promptFeedback?.blockReason, !blockReason.isEmpty {
            throw GeminiServiceError.unclearImage(reason: "Gemini declined to process this photograph (\(blockReason)).")
        }

        guard let rawText = envelope.candidates?
            .first?
            .content?
            .parts?
            .compactMap(\.text)
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !rawText.isEmpty else {
            throw GeminiServiceError.malformedResponse("Empty response from Gemini")
        }

        let cleanedJSON = stripMarkdownCodeFences(from: rawText)
        guard let jsonData = cleanedJSON.data(using: .utf8) else {
            throw GeminiServiceError.malformedResponse("Could not encode model text as UTF-8")
        }

        let parsed: GeminiFoodAnalysisResponse
        do {
            parsed = try JSONDecoder().decode(GeminiFoodAnalysisResponse.self, from: jsonData)
        } catch {
            throw GeminiServiceError.malformedResponse("Structured nutrition JSON was incomplete or invalid")
        }

        if !parsed.success || parsed.foods.isEmpty {
            let reason = parsed.clarificationNeeded ?? "No food items could be clearly identified in this photograph. Please try another angle or better lighting."
            throw GeminiServiceError.unclearImage(reason: reason)
        }

        return parsed
    }

    static func stripMarkdownCodeFences(from text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.hasPrefix("```") {
            if let firstNewline = result.firstIndex(of: "\n") {
                result = String(result[result.index(after: firstNewline)...])
            }
            if result.hasSuffix("```") {
                result = String(result.dropLast(3))
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Networking Helpers

    private func performRequest(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw GeminiServiceError.networkError("Unexpected non-HTTP response")
            }
            return (data, http)
        } catch let error as GeminiServiceError {
            throw error
        } catch let urlError as URLError {
            throw GeminiServiceError.networkError(urlError.localizedDescription)
        } catch {
            throw GeminiServiceError.networkError(error.localizedDescription)
        }
    }

    private func validateHTTPResponse(_ response: HTTPURLResponse, data: Data) throws {
        let code = response.statusCode
        guard !(200...299).contains(code) else { return }

        let apiMessage = extractGoogleErrorMessage(from: data) ?? HTTPURLResponse.localizedString(forStatusCode: code)
        let lower = apiMessage.lowercased()

        if code == 401 || code == 403 || (code == 400 && (lower.contains("api key") || lower.contains("api_key_invalid"))) {
            throw GeminiServiceError.invalidAPIKey
        }

        if code == 429 {
            let retryHeader = response.value(forHTTPHeaderField: "Retry-After")
            let seconds = retryHeader.flatMap(Int.init)
            throw GeminiServiceError.rateLimited(retryAfterSeconds: seconds)
        }

        throw GeminiServiceError.serverError(statusCode: code, message: apiMessage)
    }

    private func extractGoogleErrorMessage(from data: Data) -> String? {
        guard let envelope = try? JSONDecoder().decode(GoogleAPIErrorEnvelope.self, from: data) else {
            return nil
        }
        return envelope.error?.message
    }

    private func sanitizeModelID(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("models/") {
            return String(trimmed.dropFirst("models/".count))
        }
        return trimmed.isEmpty ? GeminiModelCatalog.defaultModelID : trimmed
    }
}

// MARK: - Image Preprocessor

enum ImagePreprocessor {
    static func prepareJPEGData(
        from image: UIImage,
        maxDimension: CGFloat = 1280,
        compressionQuality: CGFloat = 0.78
    ) -> Data? {
        let resized = resizeIfNeeded(image, maxDimension: maxDimension)
        if let data = resized.jpegData(compressionQuality: compressionQuality), data.count <= 2_500_000 {
            return data
        }
        return resized.jpegData(compressionQuality: 0.58)
    }

    static func resizeIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let longestSide = max(size.width, size.height)
        guard longestSide > maxDimension else { return image }

        let scale = maxDimension / longestSide
        let newSize = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - Internal Gemini Wire DTOs

private struct GeminiModelListAPIResponse: Decodable {
    let models: [GeminiModelAPIItem]
}

private struct GeminiModelAPIItem: Decodable {
    let name: String
    let displayName: String?
    let description: String?
    let supportedGenerationMethods: [String]?

    var shortID: String {
        if name.hasPrefix("models/") {
            return String(name.dropFirst("models/".count))
        }
        return name
    }
}

private struct GeminiGenerateContentEnvelope: Decodable {
    let candidates: [Candidate]?
    let promptFeedback: PromptFeedback?

    struct Candidate: Decodable {
        let content: Content?
    }

    struct Content: Decodable {
        let parts: [Part]?
    }

    struct Part: Decodable {
        let text: String?
    }

    struct PromptFeedback: Decodable {
        let blockReason: String?
    }
}

private struct GoogleAPIErrorEnvelope: Decodable {
    let error: GoogleAPIErrorBody?

    struct GoogleAPIErrorBody: Decodable {
        let code: Int?
        let message: String?
        let status: String?
    }
}
