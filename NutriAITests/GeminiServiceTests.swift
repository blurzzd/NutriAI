import XCTest
@testable import NutriAI

final class GeminiServiceTests: XCTestCase {
    private var session: URLSession!
    private var keychain: InMemoryKeychainStore!
    private var service: GeminiService!

    override func setUp() {
        super.setUp()
        MockURLProtocol.reset()
        session = TestFactory.makeMockURLSession()
        keychain = InMemoryKeychainStore(initialKey: "AIzaMockUserKey123")
        service = GeminiService(session: session, keychain: keychain)
    }

    override func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - API Key Validation & Model Selection

    func testValidateAPIKeySucceedsAndFiltersCompatibleModels() async throws {
        let modelsJSON = """
        {
          "models": [
            {
              "name": "models/gemini-2.5-flash",
              "displayName": "Gemini 2.5 Flash",
              "description": "Fast multimodal model",
              "supportedGenerationMethods": ["generateContent", "countTokens"]
            },
            {
              "name": "models/text-embedding-004",
              "displayName": "Embedding",
              "supportedGenerationMethods": ["embedContent"]
            },
            {
              "name": "models/gemini-2.5-pro",
              "displayName": "Gemini 2.5 Pro",
              "description": "Advanced reasoning model",
              "supportedGenerationMethods": ["generateContent"]
            }
          ]
        }
        """.data(using: .utf8)!

        MockURLProtocol.setHandler { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "AIzaCandidateKey")
            // API key must never be appended as a URL query parameter.
            XCTAssertFalse(request.url?.absoluteString.contains("AIzaCandidateKey") ?? true)
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, modelsJSON)
        }

        let models = try await service.validateAPIKey("AIzaCandidateKey")
        XCTAssertEqual(models.count, 2)
        XCTAssertEqual(models.first?.id, "gemini-2.5-flash")
        XCTAssertTrue(models.contains(where: { $0.id == "gemini-2.5-pro" }))
        XCTAssertFalse(models.contains(where: { $0.id.contains("embedding") }))
    }

    func testValidateAPIKeyRejectsUnauthorizedKey() async {
        let errorBody = """
        {"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}
        """.data(using: .utf8)!

        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!
            return (response, errorBody)
        }

        do {
            _ = try await service.validateAPIKey("bad-key")
            XCTFail("Expected invalidAPIKey error")
        } catch let error as GeminiServiceError {
            XCTAssertEqual(error, .invalidAPIKey)
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func testMissingAPIKeyThrowsBeforeNetworkCall() async {
        let emptyKeychain = InMemoryKeychainStore(initialKey: nil)
        let unconfiguredService = GeminiService(session: session, keychain: emptyKeychain)

        do {
            _ = try await unconfiguredService.analyzeFoodImageData(Data([0xFF, 0xD8, 0xFF]), modelID: "gemini-2.5-flash")
            XCTFail("Expected missingAPIKey")
        } catch let error as GeminiServiceError {
            XCTAssertEqual(error, .missingAPIKey)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        XCTAssertTrue(MockURLProtocol.capturedRequests.isEmpty)
    }

    // MARK: - Food Image Upload & Structured Response Parsing

    func testAnalyzeFoodImageParsesMultiFoodResponseAndReconcilesTotals() async throws {
        let structuredJSON = """
        {
          "success": true,
          "meal_name": "Chicken and rice",
          "foods": [
            {
              "name": "Grilled chicken breast",
              "serving_size": "1 medium breast",
              "quantity": 150,
              "unit": "g",
              "calories": 248,
              "protein": 46,
              "carbs": 0,
              "fat": 5,
              "fiber": 0,
              "sugar": 0,
              "sodium_mg": 110,
              "saturated_fat": 1.4,
              "preparation_method": "Grilled",
              "ingredients": ["chicken breast"],
              "confidence": 0.92,
              "notes": "Estimated grilled chicken breast portion"
            },
            {
              "name": "Cooked white rice",
              "serving_size": "1 cup",
              "quantity": 180,
              "unit": "g",
              "calories": 234,
              "protein": 4.3,
              "carbs": 51,
              "fat": 0.5,
              "fiber": 0.6,
              "sugar": 0.1,
              "sodium_mg": 4,
              "saturated_fat": 0.1,
              "preparation_method": "Steamed",
              "ingredients": ["white rice"],
              "confidence": 0.90,
              "notes": "Estimated cooked rice portion"
            }
          ],
          "total": {
            "calories": 999,
            "protein": 0,
            "carbs": 0,
            "fat": 0,
            "fiber": 0,
            "sugar": 0
          },
          "overall_confidence": 0.91,
          "requires_user_confirmation": true
        }
        """

        let envelope = try JSONSerialization.data(withJSONObject: [
            "candidates": [
                [
                    "content": [
                        "parts": [["text": structuredJSON]]
                    ]
                ]
            ]
        ])

        MockURLProtocol.setHandler { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.absoluteString.contains("models/gemini-2.5-flash:generateContent") ?? false)
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "AIzaMockUserKey123")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, envelope)
        }

        let image = TestFactory.makeTestImage(size: CGSize(width: 1800, height: 1200))
        let result = try await service.analyzeFoodImage(image, modelID: "gemini-2.5-flash", userNote: "No oil")

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.mealName, "Chicken and rice")
        XCTAssertEqual(result.foods.count, 2)
        // Totals must be reconciled consistently from individual foods (248 + 234 = 482, not 999).
        XCTAssertEqual(result.total.calories, 482.0, accuracy: 0.1)
        XCTAssertEqual(result.total.protein, 50.3, accuracy: 0.1)
        XCTAssertEqual(result.total.carbs, 51.0, accuracy: 0.1)
        XCTAssertEqual(result.total.fat, 5.5, accuracy: 0.1)
        XCTAssertEqual(result.overallConfidence, 0.91, accuracy: 0.01)
        XCTAssertTrue(result.requiresUserConfirmation)
    }

    func testMarkdownFencedJSONIsParsedCleanly() throws {
        let fenced = """
        ```json
        {
          "success": true,
          "meal_name": "Iced Latte",
          "foods": [
            {
              "name": "Iced Latte",
              "quantity": 350,
              "unit": "ml",
              "calories": 130,
              "protein": 7,
              "carbs": 12,
              "fat": 5,
              "fiber": 0,
              "sugar": 10,
              "confidence": 0.85,
              "notes": "Estimated with 2% milk"
            }
          ],
          "total": {"calories": 130, "protein": 7, "carbs": 12, "fat": 5, "fiber": 0, "sugar": 10},
          "overall_confidence": 0.85,
          "requires_user_confirmation": true
        }
        ```
        """
        let envelope = try JSONSerialization.data(withJSONObject: [
            "candidates": [["content": ["parts": [["text": fenced]]]]]
        ])
        let parsed = try GeminiService.parseAnalysisResponse(from: envelope)
        XCTAssertEqual(parsed.mealName, "Iced Latte")
        XCTAssertEqual(parsed.foods.count, 1)
    }

    // MARK: - Error States (Unclear Photo, Malformed JSON, Network, Rate Limits)

    func testUnclearPhotoDoesNotFabricateResults() async {
        let unclearJSON = """
        {
          "success": false,
          "meal_name": "Unknown",
          "foods": [],
          "total": {"calories": 0, "protein": 0, "carbs": 0, "fat": 0, "fiber": 0, "sugar": 0},
          "overall_confidence": 0.1,
          "requires_user_confirmation": true,
          "clarification_needed": "Image is too blurry to recognize food items."
        }
        """
        let envelope = try! JSONSerialization.data(withJSONObject: [
            "candidates": [["content": ["parts": [["text": unclearJSON]]]]]
        ])

        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, envelope)
        }

        do {
            _ = try await service.analyzeFoodImageData(Data([1, 2, 3]), modelID: "gemini-2.5-flash")
            XCTFail("Expected unclearImage error")
        } catch let error as GeminiServiceError {
            if case .unclearImage(let reason) = error {
                XCTAssertTrue(reason.contains("blurry"))
            } else {
                XCTFail("Expected unclearImage, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testMalformedJSONResponseThrowsMalformedError() async {
        let badEnvelope = try! JSONSerialization.data(withJSONObject: [
            "candidates": [["content": ["parts": [["text": "not valid json at all {{{"]]]]]
        ])

        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, badEnvelope)
        }

        do {
            _ = try await service.analyzeFoodImageData(Data([1, 2, 3]), modelID: "gemini-2.5-flash")
            XCTFail("Expected malformedResponse")
        } catch let error as GeminiServiceError {
            if case .malformedResponse = error {
                XCTAssertTrue(error.isRetryable)
            } else {
                XCTFail("Expected malformedResponse, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRateLimit429ParsesRetryAfterHeader() async {
        MockURLProtocol.setHandler { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 429,
                httpVersion: nil,
                headerFields: ["Retry-After": "30"]
            )!
            return (response, Data())
        }

        do {
            _ = try await service.analyzeFoodImageData(Data([1, 2, 3]), modelID: "gemini-2.5-flash")
            XCTFail("Expected rateLimited")
        } catch let error as GeminiServiceError {
            XCTAssertEqual(error, .rateLimited(retryAfterSeconds: 30))
            XCTAssertTrue(error.isRetryable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testNetworkFailureThrowsNetworkError() async {
        MockURLProtocol.setHandler { _ in
            throw URLError(.notConnectedToInternet)
        }

        do {
            _ = try await service.analyzeFoodImageData(Data([1, 2, 3]), modelID: "gemini-2.5-flash")
            XCTFail("Expected networkError")
        } catch let error as GeminiServiceError {
            if case .networkError = error {
                XCTAssertTrue(error.isRetryable)
            } else {
                XCTFail("Expected networkError, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testImagePreprocessorResizesLargePhotographs() {
        let large = TestFactory.makeTestImage(size: CGSize(width: 3000, height: 2000))
        let resized = ImagePreprocessor.resizeIfNeeded(large, maxDimension: 1280)
        XCTAssertLessThanOrEqual(max(resized.size.width, resized.size.height), 1280)
        XCTAssertNotNil(ImagePreprocessor.prepareJPEGData(from: large))
    }
}
